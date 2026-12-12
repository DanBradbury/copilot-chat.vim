vim9script
# Sign-in and token handling.

import autoload 'copilot_chat/auth.vim'

def g:Test_test_mode_skips_token_requests()
  # Before this fix SubmitMessage() -> GetTokens() started the device-login
  # flow (a request to github.com, then input()) even in test mode.
  var before = job_info()->len()
  auth.GetTokens()
  assert_equal(before, job_info()->len())
  assert_false(filereadable(g:copilot_chat_data_dir .. '/.device_token'))
enddef
