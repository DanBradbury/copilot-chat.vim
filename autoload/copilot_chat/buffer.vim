vim9script
scriptencoding utf-8

import autoload 'copilot_chat/auth.vim' as auth
import autoload 'copilot_chat/config.vim' as config
import autoload 'copilot_chat/theme.vim' as theme
import autoload 'copilot_chat/markdown.vim' as markdown

var chat_count: number = 1
var completion_active: number = 0
var file_list_cache: list<string> = []
var file_list_cache_time: number = 0
var copilot_list_chat_buffer: number = get(g:, 'copilot_list_chat_buffer', 0)
var copilot_chat_open_on_toggle: number = get(g:, 'copilot_chat_open_on_toggle', 1)
export const SEPARATOR = '^\%(You\|Copilot\) ─\+$'

def WindowSplit(): void
  var position: string = config.GetValue('window_position', 'right')
  if exists('g:copilot_chat_window_position')
    position = g:copilot_chat_window_position
  endif

  # Create split based on position
  if position ==# 'right'
    rightbelow vsplit
  elseif position ==# 'left'
    leftabove vsplit
  elseif position ==# 'top'
    topleft split
  elseif position ==# 'bottom'
    botright split
  endif
enddef

export def Create(): void
  auth.VerifySignin()
  WindowSplit()

  enew

  setlocal buftype=nofile
  setlocal bufhidden=hide
  setlocal noswapfile
  # vim-trailing-whitespace checks this list on FileType and insert transitions.
  if exists('g:extra_whitespace_ignored_filetypes') && index(g:extra_whitespace_ignored_filetypes, 'copilot_chat') < 0
    add(g:extra_whitespace_ignored_filetypes, 'copilot_chat')
  endif
  setlocal filetype=copilot_chat
  if !copilot_list_chat_buffer
    setlocal nobuflisted
  endif

  # Set buffer name
  execute 'file CopilotChat-' .. chat_count
  chat_count += 1

  # Save buffer number for reference
  g:copilot_chat_active_buffer = bufnr('%')
  WelcomeMessage()
enddef

export def HasActiveChat(): bool
  if g:copilot_chat_active_buffer == -1
    return false
  endif

  if !bufexists(g:copilot_chat_active_buffer)
    return false
  endif

  var buf: list<dict<any>> = getbufinfo(g:copilot_chat_active_buffer)
  if empty(buf)
    return false
  endif

  return true
enddef

export def FocusActiveChat(): void
  var current_buf: number = bufnr('%')
  if !HasActiveChat()
    return
  endif

  var copilot_chat_winnr_in_current_tab: number = bufwinnr(g:copilot_chat_active_buffer)
  if copilot_chat_winnr_in_current_tab != -1
    win_gotoid(win_getid(copilot_chat_winnr_in_current_tab))
    return
  endif

  # Not found in current visible windows, so create a new split
  WindowSplit()
  execute 'buffer ' .. g:copilot_chat_active_buffer
enddef

export def ToggleActiveChat(): void
  if !HasActiveChat()
    if copilot_chat_open_on_toggle
      Create()
    endif
    return
  endif

  if bufnr('%') == g:copilot_chat_active_buffer
    close
  else
    FocusActiveChat()
  endif
enddef

export def Separator(role: string): string
  var label: string = role ==# 'assistant' ? 'Copilot ' : 'You '
  var width: number = winwidth(0) - getwininfo(win_getid())[0].textoff
  return label .. repeat('─', max([1, (width - strlen(label)) / strdisplaywidth('─')]))
enddef

export def AddInputSeparator(move_to_end: bool = true): void
  AppendMessage(Separator('user'))
  AppendMessage('')
  # A job callback may run while the user is idle or editing another split.
  # Render the completed transcript now instead of waiting for TextChanged.
  var buf: number = g:copilot_chat_active_buffer
  var win: number = bufwinid(buf)
  if win != -1
    win_execute(win, 'call copilot_chat#markdown#Refresh()')
    if move_to_end
      win_execute(win, 'normal! G')
    endif
    redraw
  endif
enddef

export def WaitingForResponse(): void
  var buf: number = g:copilot_chat_active_buffer
  AppendMessage('Waiting for response')
  var step: number = 0
  timer_start(500, (timer) => {
    var last = getbufline(buf, '$')
    if empty(last) || last[0] !~# '^Waiting for response\.*$'
      timer_stop(timer)
      return
    endif
    setbufline(buf, '$', 'Waiting for response' .. repeat('.', step % 3 + 1))
    step = (step + 1) % 9
    theme.WaitingColor(step)
  }, {repeat: -1})
enddef

export def AddSelection(): void
  if !HasActiveChat()
    if !g:copilot_chat_create_on_add_selection
      return
    endif
    # TODO: copilot_chat#buffer#create should take an argument to
    # indicate if it should make the new buffer active or not.
    Create()
    execute winnr() .. ' wincmd w'
  endif

  # Save the current register and selection type
  var save_reg: string = @"
  var save_regtype: string = getregtype('"')
  var filetype: string = &filetype

  # Get the visual selection
  normal! gv"xy

  # Get the content of the visual selection
  var selection: string = getreg('x')

  # Restore the original register and selection type
  setreg('"', save_reg, save_regtype)
  AppendMessage('```' .. filetype)
  AppendMessage(split(selection, "\n"))
  AppendMessage('```')

  # Goto to the active chat buffer, either old or newly created.
  if g:copilot_chat_jump_to_chat_on_add_selection == 1
    FocusActiveChat()
  endif
enddef

export def AppendMessage(message: any): void
  appendbufline(g:copilot_chat_active_buffer, '$', message)
enddef

export def WelcomeMessage(): void
  appendbufline(g:copilot_chat_active_buffer, 0, 'Welcome to Copilot Chat!')
  AddInputSeparator()
enddef

export def SetActive(buf: any): void
  var safe_buf: number = str2nr(buf)
  if safe_buf == 0
    safe_buf = bufnr('%')
  endif

  if g:copilot_chat_active_buffer == safe_buf
    return
  endif

  var bufinfo: list<dict<any>> = getbufinfo(safe_buf)
  if empty(bufinfo)
    echom 'Invlid buffer number'
    return
  endif

  # Check if the buffer is valid
  if getbufvar(safe_buf, '&filetype') !=# 'copilot_chat'
    echom 'Buffer is not a Copilot Chat buffer'
    return
  endif

  g:copilot_chat_active_buffer = safe_buf
enddef

export def OnDelete(bufnr_string: string): void
  var bufnr: number = str2nr(bufnr_string)
  if g:copilot_chat_zombie_buffer != -1
    var bufinfo: list<dict<any>> = getbufinfo(g:copilot_chat_zombie_buffer)
    if !empty(bufinfo) # Check if the buffer wasn't wiped out by the user
      execute 'bwipeout' .. g:copilot_chat_zombie_buffer
    endif
    g:copilot_chat_zombie_buffer = -1
  endif

  if g:copilot_chat_active_buffer != bufnr
    return
  endif
  # Unset the active chat buffer
  g:copilot_chat_zombie_buffer = g:copilot_chat_active_buffer
  g:copilot_chat_active_buffer = -1
enddef

export def Resize(): void
  if g:copilot_chat_active_buffer == -1
    return
  endif
  var current_tab: number = tabpagenr()

  for tabnr in range(1, tabpagenr('$'))
    execute 'normal!' tabnr .. 'gt'
    var current_window: number = winnr()

    for winnr in range(1, winnr('$'))
      execute $':{winnr} wincmd w'
      if &filetype !=# 'copilot_chat'
        continue
      endif
      for n in range(1, line('$'))
        var row: string = getline(n)
        if row =~# SEPARATOR
          var updated: string = Separator(row =~# '^Copilot ' ? 'assistant' : 'user')
          if updated !=# row
            setline(n, updated)
          endif
        endif
      endfor
      markdown.Refresh()
    endfor

    execute ':' .. current_window .. ' wincmd w'
  endfor

  execute 'normal! ' .. current_tab .. 'gt'
enddef

export def CheckForMacro(): void
  var current_line: string = getline('.')
  var cursor_pos: number = col('.')
  var before_cursor: string = strpart(current_line, 0, cursor_pos)
  if current_line =~# '/tab all'
    # Get the position where the pattern starts
    var pattern_start: number = match(before_cursor, '/tab all')

    # Delete the pattern
    cursor(line('.'), pattern_start + 1)
    execute 'normal! d' .. len('/tab all') .. 'l'

    # Generate list of tabs with #file: prefix, excluding current buffer
    var tab_list: list<string> = []
    for i in range(1, tabpagenr('$'))
      var buffers: list<number> = tabpagebuflist(i)
      for buf in buffers
        var filename: string = bufname(buf)
        # Only add if it's not the current buffer and has a filename
        if filename !=# '' && filename !~# 'CopilotChat'
          # Use the relative path format instead of just the base filename
          add(tab_list, $'#file: {filename}')
        endif
      endfor
      #let winnr = tabpagewinnr(i)
      #let buf_nr = buflist[winnr - 1]
      #let filename = bufname(buf_nr)

    endfor

    # Insert the tab list at cursor position, one per line
    if len(tab_list) > 0
      # Add a newline at the end of the text to be inserted
      var tabs_text: string = join(tab_list, "\n") .. "\n"
      execute 'normal! i' .. tabs_text
    else
      execute "normal! iNo other tabs found\n"
    endif

    # Position cursor on the empty line
    cursor(line('.'), 1)

  elseif current_line =~# '/buf all'
    # Get the position where the pattern starts
    var pattern_start: number = match(before_cursor, '/buf all')

    # Delete the pattern
    cursor(line('.'), pattern_start + 1)
    execute 'normal! d' .. len('/buf all') .. 'l'

    # Generate list of buffers with #file: prefix, excluding current buffer
    var buf_list: list<string> = []
    for i in range(1, bufnr('$'))
      var filename: string = bufname(i)
      # Only add if it's not the current buffer, has a filename and is listed
      if buflisted(i) > 0 && filename !=# '' && filename !~# 'CopilotChat'
        # Use the relative path format instead of just the base filename
        add(buf_list, $'#file: {filename}')
      endif
    endfor

    if len(buf_list) > 0
      var bufs_text: string = join(buf_list, "\n") .. "\n"
      execute 'normal! i' .. bufs_text
    else
      execute "normal! iNo buffers found\n"
    endif

    # Position cursor on the empty line
    cursor(line('.'), 1)
  elseif current_line =~# '#file:'
    if completion_active == 1 && !pumvisible()
      completion_active = 0
    endif
    if completion_active == 0
      # TODO: should be resetting this after we do this
      # let saved_completeopt = &completeopt
      # timer_start(0, {-> execute('let &completeopt = "' . saved_completeopt . '"')})
      set completeopt=menu,menuone,noinsert,noselect
      var line: string = getline('.')
      var start: number = match(line, '#file:') + 6
      var typed: string = strpart(line, start, col('.') - start - 1)
      if typed !=# '' && filereadable(typed) && !isdirectory(typed)
        return
      endif

      # Cache file list to avoid repeated git/glob calls
      var current_time: number = localtime()
      var cache_expired: bool = file_list_cache_time == 0 || (current_time - file_list_cache_time) > g:copilot_chat_file_cache_timeout
      if empty(file_list_cache) || cache_expired
        system('git rev-parse --is-inside-work-tree 2>/dev/null')

        if v:shell_error == 0  # We are in a git repo
          file_list_cache = systemlist('git ls-files --cached --others --exclude-standard')
        else
          file_list_cache = glob('**/*', 0, 1)
        endif
        file_list_cache_time = current_time
      endif

      # Filter out directories and prepare completion items
      var matches: list<string> = []
      for file in file_list_cache
        if !isdirectory(file) && file =~? typed
          add(matches, file)
        endif
      endfor

      # Show the completion menu
      complete(start + 1, matches)
      completion_active = 1
    endif
  endif
enddef
