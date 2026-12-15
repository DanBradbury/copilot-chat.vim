vim9script
# Ported from commands.vader: each step of the old single flow is its own
# test, so one failure no longer hides the rest.

import './helpers.vim' as h

def StartChat(prompt: string)
  h.StubModels()
  execute 'CopilotChat' prompt
enddef

def g:Test_list_reports_no_histories()
  h.ClearHistory()
  CopilotChatList
  assert_equal('No saved chat histories', h.LastMessage())
enddef

def g:Test_start_chat_renders_prompt_and_waits()
  StartChat('which model am i talking to?')
  assert_match('^CopilotChat-\d\+$', bufname('%'))
  assert_equal('copilot_chat', &filetype)
  assert_equal('Welcome to Copilot Chat!', getline(1))
  assert_equal('CopilotWelcome', h.SyntaxAt(1, 1))
  assert_equal('', h.SyntaxAt(2, 1))
  assert_equal('CopilotUser', h.SyntaxAt(3, 1))
  assert_equal('CopilotSeparatorLine', h.SyntaxAt(3, 4))
  assert_equal('', h.SyntaxAt(4, 1))
  assert_equal('which model am i talking to?', getline(5))
  assert_equal('CopilotWaiting', h.SyntaxAt(6, 1))
  assert_equal('Waiting for response', getline('$'))
enddef

def g:Test_save_list_and_load_history()
  h.ClearHistory()
  StartChat('which model am i talking to?')
  var original = bufname('%')
  CopilotChatSave magical-magic
  CopilotChatList
  assert_equal('- magical-magic', h.LastMessage())

  CopilotChatLoad magical-magic
  assert_notequal(original, bufname('%'))
  assert_match('^CopilotChat-\d\+$', bufname('%'))
  assert_equal('which model am i talking to?', getline(5))
enddef

def g:Test_config_opens_config_json()
  CopilotChatConfig
  assert_match('copilot-chat[/\\]config\.json$', bufname('%'))
enddef

def g:Test_toggle_returns_to_active_chat()
  StartChat('hello')
  var chat = bufname('%')
  CopilotChatConfig
  assert_notequal(chat, bufname('%'))
  CopilotChatToggle
  assert_equal(chat, bufname('%'))
enddef

def g:Test_reset_clears_conversation()
  StartChat('hello')
  CopilotChatReset
  assert_equal('', h.SyntaxAt(6, 1))
  assert_notmatch('hello', getline(1, '$')->join("\n"))
enddef

def g:Test_models_popup_opens_and_closes_with_q()
  StartChat('hello')
  var before = len(popup_list())
  CopilotChatModels
  assert_equal(before + 1, len(popup_list()))
  feedkeys('q', 'x')
  assert_equal(before, len(popup_list()))
enddef

def g:Test_open_then_submit_typed_message()
  h.StubModels()
  CopilotChatOpen
  assert_match('^CopilotChat-\d\+$', bufname('%'))
  normal! Giheyo
  assert_equal('heyo', getline(4))
  CopilotChatSubmit
  assert_equal('CopilotWaiting', h.SyntaxAt(5, 1))
enddef

def g:Test_set_active_then_submit()
  StartChat('first')
  var first = bufnr('%')
  CopilotChatReset
  CopilotChatOpen
  assert_notequal(first, bufnr('%'))

  execute 'buffer' first
  normal! Gileon
  CopilotChatSetActive
  assert_equal(first, g:copilot_chat_active_buffer)
  CopilotChatSubmit
  assert_equal('leon', getline(4))
  assert_equal('CopilotWaiting', h.SyntaxAt(5, 1))
enddef
