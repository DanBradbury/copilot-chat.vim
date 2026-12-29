vim9script
scriptencoding utf-8

export def Setup(): void
  b:copilot_chat_pretty = get(g:, 'copilot_chat_pretty', 1)
  command! -buffer CopilotChatPretty Toggle()
  command! -buffer -register CopilotChatYankCode Yank(<q-reg>)
  augroup CopilotChatMarkdown
    autocmd! * <buffer>
    autocmd TextChanged,TextChangedI,Syntax <buffer> Schedule()
    autocmd BufWinEnter <buffer> Refresh()
    autocmd BufWinEnter <buffer> Display()
  augroup END
  Display()
  Schedule()
enddef

def Display(): void
  if has('conceal')
    if b:copilot_chat_pretty
      setlocal conceallevel=2 concealcursor=n
    else
      setlocal conceallevel=0
    endif
  endif
enddef

def Toggle(): void
  b:copilot_chat_pretty = !b:copilot_chat_pretty
  Display()
  execute 'setlocal syntax=copilot_chat'
  Refresh()
enddef

def Schedule(): void
  timer_stop(get(b:, 'copilot_markdown_timer', -1))
  var buf: number = bufnr()
  b:copilot_markdown_timer = timer_start(g:copilot_chat_syntax_debounce_ms, (_) => {
    var win = bufwinid(buf)
    if win != -1 && getbufvar(buf, '&filetype') ==# 'copilot_chat'
      win_execute(win, 'call copilot_chat#markdown#Refresh()')
      redraw
    endif
  })
enddef

# Fence positions are one-based and inclusive. Never cross a message boundary.
def Scan(): dict<any>
  var headings: list<number> = []
  var rules: list<number> = []
  var reply: bool = false
  var blocks: list<dict<any>> = []
  var start: number = 0
  var fence: string = ''
  var lang: string = ''
  var nested: bool = false
  var rows: list<string> = getline(1, '$')
  var n: number = 0
  for row in rows
    n += 1
    if row =~# '^\%(You\|Copilot\) ─\+$'
      start = 0
      nested = false
      reply = row =~# '^Copilot '
    elseif start == 0
      if reply && row =~# '^#\{1,6}\s'
        add(headings, n)
      elseif reply && row =~# '^---\+\s*$'
        add(rules, n)
      endif
      fence = matchstr(row, '^\s*\zs\%(`\{3,}\|\~\{3,}\)')
      if !empty(fence)
        start = n
        lang = matchstr(trim(row)[len(fence) :], '^\s*\zs[a-zA-Z0-9_+#-]\+\ze\%(\s\|$\)')
      endif
    elseif row =~# '^\s*' .. escape(fence, '~') .. '\+\s*$'
      # Some replies use the same delimiter for a Markdown example and
      # its inner code. Only pair the two closes if both are present.
      if nested && n < len(rows) && rows[n] =~# '^\s*' .. escape(fence, '~') .. '\+\s*$'
        nested = false
        continue
      endif
      nested = false
      add(blocks, {first: start, last: n, lang: lang})
      start = 0
    elseif index(['markdown', 'md'], tolower(lang)) >= 0 && row =~# '^\s*' .. escape(fence, '~') .. '\s*\w'
      nested = true
    endif
  endfor
  return {blocks: blocks, headings: headings, rules: rules}
enddef

def Yank(reg: string): void
  for block in Scan().blocks
    if block.first <= line('.') && line('.') <= block.last
      if block.last == block.first + 1
        echo 'Empty code block'
        return
      endif
      execute $':{block.first + 1},{block.last - 1}yank {reg}'
      return
    endif
  endfor
  echo 'Place the cursor in a complete fenced code block'
enddef

const aliases = {
  'c++': 'cpp', 'c#': 'cs', js: 'javascript', ts: 'typescript', py: 'python', bash: 'sh', rb: 'ruby',
}

def IncludeLanguage(name: string): string
  var lang: string = get(aliases, tolower(name), tolower(name))
  # Markdown examples must display their delimiters literally. Including
  # Vim's Markdown syntax would conceal them and shorten the rendered row.
  if lang ==# 'markdown' || lang ==# 'md'
    return ''
  endif
  if lang !~# '^[a-z0-9_]\+$' || lang ==# 'copilot_chat'
    return ''
  endif
  var cluster: string = '@CopilotLang_' .. lang
  if index(b:copilot_languages, lang) == -1
    if empty(globpath(&runtimepath, 'syntax/' .. lang .. '.vim'))
      return ''
    endif
    unlet! b:current_syntax
    try
      execute $'syntax include {cluster} syntax/{lang}.vim'
    catch
      # Some filetype scripts cannot be embedded. Keep the plain code block.
      return ''
    finally
      b:current_syntax = 'copilot_chat'
    endtry
    add(b:copilot_languages, lang)
  endif
  return ' contains=' .. cluster
enddef

def DrawPanel(block: dict<any>, width: number, size: number): void
  var label: string = empty(block.lang) ? '' : block.lang .. '  '
  if strlen(label) > size
    label = ''
  endif
  prop_add(block.first, 1, {type: 'CopilotCodeLabel', text: repeat(' ', size - strlen(label)) .. label})
  prop_add(block.last, 1, {type: 'CopilotCodeShade', text: repeat(' ', size)})
  for n in range(block.first + 1, block.last - 1)
    var row: string = getline(n)
    var inset: number = empty(row) || size < 5 ? 0 : 2
    if inset > 0
      prop_add(n, 1, {type: 'CopilotCodeShade', text: '  '})
    endif
    var used: number = inset + strdisplaywidth(row, inset)
    if &wrap && used > width
      used = (used - 1) % width + 1
    endif
    var pad: number = size - used
    if pad > 0
      prop_add(n, 0, {type: 'CopilotCodeShade', text: repeat(' ', pad)})
    endif
  endfor
enddef

export def Refresh(): void
  if !exists('b:copilot_languages')
    return
  endif
  timer_stop(get(b:, 'copilot_markdown_timer', -1))
  if get(b:, 'copilot_has_blocks', false)
    syntax clear CopilotCodeBlock
  endif
  b:copilot_has_blocks = false
  var panel: bool = b:copilot_chat_pretty && has('textprop') && has('conceal') && has('patch-9.0.1000')
  var width: number = max([1, winwidth(0) - getwininfo(win_getid())[0].textoff])
  if has('textprop')
    if empty(prop_type_get('CopilotCodeShade', {bufnr: bufnr()}))
      prop_type_add('CopilotCodeShade', {bufnr: bufnr(), highlight: 'CopilotCodeShade', combine: true})
      prop_type_add('CopilotRule', {bufnr: bufnr(), highlight: 'CopilotRule'})
      prop_type_add('CopilotCodeLabel', {bufnr: bufnr(), highlight: 'CopilotCodeLabel'})
    endif
    prop_remove({types: ['CopilotCodeShade', 'CopilotCodeLabel', 'CopilotRule'], all: true}, 1, line('$'))
  endif
  var markup: dict<any> = Scan()
  # Vim counts hidden fences when wrapping virtual text. Reserve the same
  # margin for each language, without letting long info strings shrink all panels.
  var reserved: number = 0
  if panel
    for block in markup.blocks
      block.margin = max([strdisplaywidth(getline(block.first)), strdisplaywidth(getline(block.last))])
      if block.margin <= width / 2
        reserved = max([reserved, block.margin])
      endif
    endfor
  endif
  for block in markup.blocks
    var contains: string = IncludeLanguage(block.lang)
    execute 'syntax region CopilotCodeBlock matchgroup=CopilotCodeLang keepend'
      .. (panel ? ' concealends' : '')
      .. ' start=/\%' .. block.first .. 'l^.*/ matchgroup=CopilotCodeFence end=/\%' .. block.last .. 'l^.*/' .. contains
    b:copilot_has_blocks = true
    if b:copilot_chat_pretty && has('textprop')
      if panel
        var size: number = max([1, width - max([reserved, block.margin]) - 1])
        DrawPanel(block, width, size)
      endif
      prop_add(block.first, 1, {type: 'CopilotCodeShade', end_lnum: block.last, end_col: strlen(getline(block.last)) + 1})
    endif
  endfor
  if panel
    for n in markup.rules
      var cells: number = width - strdisplaywidth(getline(n)) - 1
      prop_add(n, 1, {type: 'CopilotRule', text: repeat('─', max([1, cells / strdisplaywidth('─')]))})
    endfor
  endif
enddef

export def Jump(code: bool, forward: bool): void
  var markup: dict<any> = Scan()
  var targets: list<number> = code ? [] : markup.headings
  if code
    for block in markup.blocks
      if block.last > block.first + 1
        add(targets, block.first + 1)
      endif
    endfor
  endif
  for n in (forward ? targets : reverse(targets))
    if forward ? n > line('.') : n < line('.')
      normal! m'
      cursor(n, 1)
      return
    endif
  endfor
enddef
