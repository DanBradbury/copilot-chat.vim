vim9script
scriptencoding utf-8

import autoload 'copilot_chat.vim' as base
import autoload 'copilot_chat/buffer.vim' as _buffer

# Histories live in g:copilot_chat_data_dir/history. Older versions always
# used ~/.vim/copilot-chat/history; keep reading that while the new folder
# does not exist yet, so existing histories (e.g. on Windows, where the data
# dir defaults to ~/vimfiles/copilot-chat) are not lost.
def HistoryDir(): string
  var dir: string = g:copilot_chat_data_dir .. '/history'
  var legacy: string = expand('~/.vim/copilot-chat/history', 1)
  if !isdirectory(dir) && isdirectory(legacy)
    return legacy
  endif
  return dir
enddef

export def Save(name: string): string
  var history_dir: string = HistoryDir()
  if !isdirectory(history_dir)
    mkdir(history_dir, 'p')
  endif

  # Default to current date/time if no name provided
  var filename: string = empty(name) ? strftime('%Y%m%d_%H%M%S') : name
  var history_file: string = history_dir .. '/' .. filename .. '.json'

  # Get chat content
  var chat_content: list<dict<any>> = []
  var current_message: dict<any> = {'role': '', 'content': ''}

  var rows: list<string> = getbufline(g:copilot_chat_active_buffer, 1, '$')
  if !empty(rows) && rows[-1] =~# '^Waiting for response\.*$'
    remove(rows, -1)
  endif
  for line in rows
    if line =~# _buffer.SEPARATOR
      if !empty(current_message.content)
        add(chat_content, current_message)
      endif
      var role: string = line =~# '^Copilot ' ? 'assistant' : 'user'
      current_message = {role: role, content: ''}
      continue
    endif

    if !empty(current_message.role)
      # Skip empty lines at the start of messages
      if empty(current_message.content) && empty(line)
        continue
      endif
      current_message.content ..= (empty(current_message.content) ? '' : "\n") .. line
    endif
  endfor

  # Add the last message if it exists
  if !empty(current_message.content) && !empty(current_message.role)
    add(chat_content, current_message)
  endif

  # Save as JSON file
  writefile([json_encode(chat_content)], history_file)
  echo 'Chat history saved to ' .. history_file
  return filename
enddef

export def Load(name: string): number
  var history_dir: string = HistoryDir()
  if !isdirectory(history_dir)
    mkdir(history_dir, 'p')
    echo 'No chat history found'
    return 0
  endif

  if empty(name)
    List()
    return 0
  endif

  var history_file: string = history_dir .. '/' .. name .. '.json'

  if !filereadable(history_file)
    echo 'Chat history "' .. name .. '" not found'
    return 0
  endif

  var chat_content: list<dict<any>> = json_decode(join(readfile(history_file), "\n"))

  base.OpenChat()

  var first_message: bool = true
  for message in chat_content
    if first_message
      first_message = false
    else
      appendbufline(g:copilot_chat_active_buffer, '$', _buffer.Separator(message.role))
    endif

    appendbufline(g:copilot_chat_active_buffer, '$', split(message.content, "\n"))
  endfor

  _buffer.AddInputSeparator()
  return 1
enddef

export def Get(): list<string>
  var history_dir: string = HistoryDir()
  if !isdirectory(history_dir)
    mkdir(history_dir, 'p')
    return []
  endif

  return map(glob(history_dir .. '/*.json', 0, 1), 'fnamemodify(v:val, ":t:r")')
enddef

export def Complete(arg_lead: string, cmd_line: any, cursor_pos: number): list<string>
  # matchfuzzy() returns nothing for an empty pattern, so list everything.
  return empty(arg_lead) ? Get() : matchfuzzy(Get(), arg_lead)
enddef

export def List(): void
  var histories: list<string> = Get()

  if empty(histories)
    echom 'No saved chat histories'
    return
  endif

  echo 'Available chat histories:'
  for history in histories
    echom '- ' .. history
  endfor
enddef
