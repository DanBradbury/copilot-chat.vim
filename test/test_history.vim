vim9script
# Chat history storage and :CopilotChatLoad completion.

import './helpers.vim' as h

def SaveChat(name: string)
  h.StubModels()
  execute 'CopilotChat' 'hello from' name
  execute 'CopilotChatSave' name
enddef

def g:Test_history_is_saved_in_data_dir()
  h.ClearHistory()
  SaveChat('stored-here')
  assert_true(filereadable(g:copilot_chat_data_dir .. '/history/stored-here.json'))
enddef

def g:Test_history_falls_back_to_legacy_dir()
  # Before this fix histories always went to ~/.vim/copilot-chat/history.
  h.ClearHistory()
  var legacy = expand('~/.vim/copilot-chat/history')
  mkdir(legacy, 'p')
  writefile(['[{"role": "user", "content": "old chat"}]'], legacy .. '/old-chat.json')
  try
    CopilotChatList
    assert_equal('- old-chat', h.LastMessage())
    CopilotChatLoad old-chat
    assert_equal(['old chat'], getline(1, '$')->filter((_, l) => l == 'old chat'))
  finally
    delete(expand('~/.vim'), 'rf')
  endtry
enddef

def g:Test_load_completes_saved_histories()
  h.ClearHistory()
  SaveChat('alpha-chat')
  SaveChat('beta-chat')
  assert_equal(['alpha-chat', 'beta-chat'], getcompletion('CopilotChatLoad ', 'cmdline')->sort())
  assert_equal(['beta-chat'], getcompletion('CopilotChatLoad bet', 'cmdline'))
enddef
