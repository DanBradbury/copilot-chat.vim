vim9script
# Sign-in and token handling.

import autoload 'copilot_chat/auth.vim'

def g:Test_plugin_load_does_not_start_signin()
  assert_false(g:copilot_chat_test_signin_at_load)
enddef

def g:Test_open_chat_starts_signin()
  CopilotChatOpen
  assert_true(get(g:, 'copilot_chat_signin_started', false))
enddef

def g:Test_test_mode_skips_token_requests()
  # Before this fix SubmitMessage() -> GetTokens() started the device-login
  # flow (a request to github.com, then input()) even in test mode.
  var before = job_info()->len()
  auth.GetTokens()
  assert_equal(before, job_info()->len())
  assert_false(filereadable(g:copilot_chat_data_dir .. '/.device_token'))
enddef
