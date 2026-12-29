vim9script
scriptencoding utf-8

import autoload 'copilot_chat/auth.vim' as auth
import autoload 'copilot_chat/buffer.vim' as _buffer
import autoload 'copilot_chat/models.vim' as models

def UserStatsClose(winid: number, key: string): number
  if key ==? "\<Esc>" || key ==? 'q'
    popup_close(winid)
    return 1
  endif

  return 1
enddef

export def GetUsage(): void
  auth.VerifySignin()
  var device_token_file: string = $'{g:copilot_chat_data_dir}/.device_token'
  var bearer_token: string = join(readfile(device_token_file), "\n")
  var token_headers: list<string> = [
    'Accept: application/json',
    'Accept-Encoding: gzip,deflate,br',
    'Content-Type: application/json',
    $'Authorization: token {bearer_token}'
  ]

  var command: any = HttpCommand('GET', 'https://api.github.com/copilot_internal/user', token_headers, {})
  var output: list<string> = []
  job_start(command, {
    'out_cb': (channel, msg) => output->add(msg),
    'exit_cb': (job, status) => HandleUserUsageExit(output, status)
  })
enddef

def HandleUserUsageExit(output: list<string>, status: number): void
  if status == 0
    var raw_response: string = join(output, '')
    var response: any = json_decode(raw_response)
    var display_items: list<string> = []
    display_items->add('Copilot Plan: ' .. response['copilot_plan'])
    display_items->add('Chat messages: ' .. response['quota_snapshots']['chat']['unlimited'])

    var premium_interactions: dict<any> = response['quota_snapshots']['premium_interactions']
    var total_count: any = premium_interactions['entitlement']
    var used_count: any = total_count - premium_interactions['remaining']
    display_items->add('Premium Requests Used: ' .. used_count .. ' / ' .. total_count)
    display_items->add('Quota resets at: ' .. response['quota_reset_date'])

    var options: dict<any> = {
      'border': [1, 1, 1, 1],
      'borderchars': ['─', '│', '─', '│', '┌', '┐', '┘', '└'],
      'borderhighlight': ['DiffAdd'],
      'highlight': 'PopupNormal',
      'padding': [1, 1, 1, 1],
      'pos': 'center',
      'minwidth': 50,
      'title': 'Copilot User Info',
      'filter': UserStatsClose,
      'close': 'button'
    }
    popup_create(display_items, options)
  endif
enddef

var curl_output: list<string> = []

export def AsyncRequest(messages: list<any>, file_list: list<any>): job
  curl_output = []
  var url: string = 'https://api.githubcopilot.com/chat/completions'

  # for knowledge bases its just an attachment as the content
  # {'content': '<attachment id="kb:Name">\n#kb:\n</attachment>', 'role': 'user'}
  # for files similar
  for file in file_list
    var file_content: list<string> = readfile(file)
    var full_path: string = fnamemodify(file, ': p')
    # TODO: get the filetype instead of just markdown
    var attachment_content: string = '<attachment id="' .. file .. '">\n````markdown\n<!-- filepath: ' .. full_path .. ' -->\n' .. join(file_content, "\n") .. '\n```</attachment>'
    add(messages, {'content': attachment_content, 'role': 'user'})
  endfor

  var data: string = json_encode({
    'intent': false,
    'model': models.Current(),
    'temperature': 0,
    'top_p': 1,
    'n': 1,
    'stream': true,
    'messages': messages
  })

  var tmpfile: string = tempname()
  writefile([data], tmpfile)

  var curl_cmd: list<string> = [
    'curl',
    '-s',
    '-X',
    'POST',
    '-H',
    'Content-Type: application/json',
    '-H', 'Authorization: Bearer ' .. g:copilot_chat_token,
    '-H', 'Editor-Version: vscode/1.107.0',
    '-H', 'Editor-Plugin-Version: copilot-chat/0.36.2025121601',
    '-d',
    $'@{tmpfile}',
    url
  ]

  var job: job = job_start(curl_cmd, {
     'out_cb': function('HandleJobOutput'),
     'exit_cb': function('HandleJobClose'),
     'err_cb': function('HandleJobError')
     })

  _buffer.WaitingForResponse()

  return job
enddef

def HandleJobOutput(channel: any, msg: any): void
  if type(msg) == v:t_list
    for data in msg
      if data =~? '^data: {'
        add(curl_output, data)
      endif
    endfor
  else
    add(curl_output, msg)
  endif
enddef

def HandleJobClose(channel: any, msg: any): void
  deletebufline(g:copilot_chat_active_buffer, '$')
  var result: string = ''
  for line in curl_output
    if line =~? '^data: {'
      var json_completion: any = json_decode(strcharpart(line, 6))
      try
        var content: any = json_completion.choices[0].delta.content
        if type(content) != type(v:null)
          result ..= content
        endif
      catch
        result ..= "\n"
      endtry
    elseif line =~? 'error'
      result ..= line
    endif
  endfor

  var response: list<string> = split(result, "\n")
  var width: number = winwidth(0) - 2 - getwininfo(win_getid())[0].textoff
  var response_start: number = line('$') + 1

  _buffer.AppendMessage(_buffer.Separator('assistant'))
  _buffer.AppendMessage(response)
  _buffer.AddInputSeparator(false)
  if bufnr() != g:copilot_chat_active_buffer
    return
  endif

  var wrap_width: number = width + 2
  var softwrap_lines: number = 0
  for line in response
    if strwidth(line) > wrap_width
      softwrap_lines += float2nr(ceil(strwidth(line) / wrap_width))
    else
      softwrap_lines += 1
    endif
  endfor

  var total_response_length: number = softwrap_lines + 2
  var height: number = winheight(0)
  if total_response_length >= height
    execute 'normal! ' .. response_start .. 'Gzt'
  else
    execute 'normal! G'
  endif
  setcursorcharpos(0, 3)
  redraw
enddef

def HandleJobError(channel: any, msg: list<any>): void
  if type(msg) == v:t_list
    var filtered_errors: list<any> = filter(copy(msg), '!empty(v:val)')
    if len(filtered_errors) > 0
      echom filtered_errors
    endif
  else
    echom msg
  endif
enddef

export def FetchModels(): void
  if exists('g:copilot_chat_test_mode')
    return
  endif

  var chat_headers: list<string> = [
    $'Authorization: Bearer {g:copilot_chat_token}',
    'Editor-Version: vscode/1.107.0',
    'Editor-Plugin-Version: copilot-chat/0.36.2025121601',
    'x-github-api-version: 2025-10-01'
  ]

  var command: any = HttpCommand('GET', 'https://api.githubcopilot.com/models', chat_headers, {})
  var output: list<string> = []
  job_start(command, {
    'out_cb': (channel, msg) => output->add(msg),
    'exit_cb': (job, status) => HandleFetchModelsExit(output, status)
  })
enddef

def HandleFetchModelsExit(output: list<string>, status: number): void
  if status == 0
    try
      var response: string = join(output, '')
      var model_list: list<any> = []
      var model_multipliers: dict<any> = {}
      var json_response: any = json_decode(response)
      for item in json_response.data
        if has_key(item, 'id')
          model_list->add(item.id)
          model_multipliers[item.id] = item.billing.multiplier
        endif
      endfor
      g:copilot_chat_available_models = model_list
      g:copilot_chat_model_multipliers = model_multipliers
    catch
      # fetch models response failed
    endtry
  else
    auth.GetTokens()
  endif
enddef

export def HttpCommand(method: string, url: string, headers: list<any>, body: any): any
  if has('win32')
    var command: string = ''
    command ..= 'powershell -Command "'
    command ..= '$headers = @{'
    for header in headers
      var parts: list<string> = split(header, ': ')
      var key: string = parts[0]
      var value: string = parts[1]
      command ..= "'" .. key .. "'='" .. value .. "';"
    endfor
    command ..= '};'
    if method !=# 'GET'
      command ..= '$body = ConvertTo-Json @{'
      for obj in keys(body)
        command ..= obj .. "='" .. body[obj] .. "';"
      endfor
      command ..= '};'
    endif
    command ..= "Invoke-WebRequest -Uri '" .. url .. "' -Method " .. method .. " -Headers $headers -Body $body -ContentType 'application/json' -UseBasicParsing | Select-Object -ExpandProperty Content"
    command ..= '"'
    return command
  else
    var command: list<string> = ['curl', '-s', '-X', method, '--compressed']
    for header in headers
      command->add('-H')
      command->add(header)
    endfor

    if method !=# 'GET'
      var token_data: string = json_encode(body)
      command->add('-d')
      command->add(token_data)
    endif
    command->add(url)

    return command
  endif
enddef
