vim9script

import autoload 'copilot_chat/api.vim' as api
import autoload 'copilot_chat/config.vim' as config

var device_token_file: string = $'{g:copilot_chat_data_dir}/.device_token'
var chat_token_file: string = $'{g:copilot_chat_data_dir}/.chat_token'

export def VerifySignin(): void
  g:copilot_chat_signin_started = true
  GetTokens()
enddef

def TokenHasExpired(): bool
  return localtime() > TokenExpiryEpoch(g:copilot_chat_token)
enddef

def TokenExpiryEpoch(chat_token: string): number
  try
    var expiry_epoch: string = split(split(chat_token, ';')[1], '=')[1]
    return str2nr(expiry_epoch)
  catch
    return 0
  endtry
enddef

def ScheduleTokenRefresh(): void
  var expiry_epoch: number = TokenExpiryEpoch(g:copilot_chat_token)
  var margin: number = 60
  var delay_ms: number = (expiry_epoch - localtime() - margin) * 1000
  timer_start(delay_ms, (_) => GetAccessToken())
enddef

export def GetTokens(): void
  if exists('g:copilot_chat_test_mode')
    return
  endif

  if filereadable(chat_token_file)
    g:copilot_chat_token = join(readfile(chat_token_file), "\n")
    if TokenHasExpired()
      GetAccessToken()
    else
      ScheduleTokenRefresh()
      api.FetchModels()
    endif
  else
    config.CreateDataDir()
    if filereadable(device_token_file)
      GetAccessToken()
    else
      var token_url: string = 'https://github.com/login/device/code'
      var headers: list<string> = [
        'Accept: application/json',
        'Accept-Encoding: gzip, deflate, br',
        'Content-Type: application/json',
      ]
      var data: dict<any> = {
        'client_id': 'Iv1.b507a08c87ecfe98',
        'scope': 'read: user'
      }
      var command: any = api.HttpCommand('POST', token_url, headers, data)
      job_start(command, {'out_cb': function('HandleDeviceToken')})
    endif
  endif
enddef

def GetAccessToken(): void
  var bearer_token: string = join(readfile(device_token_file), "\n")
  var token_url: string = 'https://api.github.com/copilot_internal/v2/token'
  var token_headers: list<string> = [
    'Accept: application/json',
    'Accept-Encoding: gzip,deflate,br',
    'Content-Type: application/json',
    $'Authorization: token {bearer_token}'
  ]
  var token_data: dict<any> = {
    'client_id': 'Iv1.b507a08c87ecfe98',
    'scope': 'read:user'
  }
  var output: list<string> = []
  var command: any = api.HttpCommand('GET', token_url, token_headers, token_data)
  job_start(command, {
    'out_cb': (channel, msg) => output->add(msg),
    'exit_cb': (job, status) => HandleGetTokenExit(output, status)
  })
enddef

def HandleGetTokenExit(lines: list<string>, status: number): void
  try
    var json_response: any = json_decode(join(lines, ''))
    var chat_token: any = json_response.token
    writefile([chat_token], chat_token_file)
    g:copilot_chat_token = chat_token
    ScheduleTokenRefresh()
    api.FetchModels()
  catch
    # get token failed
  endtry
enddef

def HandleDeviceToken(channel: any, response: any): void
  var json_response: any = json_decode(response)
  var device_code: any = json_response.device_code
  var user_code: any = json_response.user_code
  var verification_uri: any = json_response.verification_uri

  CopyToClipboard(user_code)
  OpenUrl(verification_uri)
  input($"Please go to {verification_uri} and paste the code (added to your clipboard already): {user_code}\nPress Enter to continue when completed...\n")

  var token_poll_url: string = 'https://github.com/login/oauth/access_token'
  var token_poll_data: dict<any> = {
    'client_id': 'Iv1.b507a08c87ecfe98',
    'device_code': device_code,
    'grant_type': 'urn:ietf:params:oauth:grant-type:device_code'
  }
  var token_headers: list<string> = [
    'Accept: application/json',
    'Accept-Encoding: gzip,deflate,br',
    'Content-Type: application/json'
  ]

  var access_token_command: any = api.HttpCommand('POST', token_poll_url, token_headers, token_poll_data)
  job_start(access_token_command, {'out_cb': function('HandleAccessToken')})
enddef

def HandleAccessToken(channel: any, response: string): void
  var json_response: any = json_decode(response)
  var token: any = json_response.access_token
  writefile([token], device_token_file)
  echom 'Copilot Chat Device Registration Successful!'
  GetAccessToken()
enddef

def OpenUrl(url: string): void
  if has('mac') || has('macunix')
    execute '!open ' .. url
  elseif has('win32') || has('win64')
    execute '!start ' .. url
  elseif has('unix')
    execute '!xdg-open ' .. url
  endif
enddef

def CopyToClipboard(text: string): void
  if has('clipboard') && has('clipboard_working')
    # setreg() instead of `@+ = text`: in a :def function a register name
    # is checked at compile time, so on a Vim without +clipboard the whole
    # function (and the sign-in flow calling it) failed with E354.
    try
      setreg('+', text)
      setreg('*', text)
    catch
      echom 'Registers not available - text not copied'
    endtry
  else
    if has('mac') || has('macunix')
      system('pbcopy', text)
    elseif has('unix')
      system('xclip -selection clipboard', text)
    elseif has('win32') || has('win64')
      system('clip.exe', text)
    else
      echom 'Clipboard not available - text not copied'
    endif
  endif
enddef
