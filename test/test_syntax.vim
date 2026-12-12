vim9script
# Ported from syntax.vader.

import './helpers.vim' as h

def g:Test_new_chat_highlights_welcome_and_separator()
  CopilotChatOpen
  assert_equal('CopilotWelcome', h.SyntaxAt(1, 1))
  assert_equal('', h.SyntaxAt(2, 1))
  assert_equal('CopilotSeparatorIcon', h.SyntaxAt(3, 1))
  assert_equal('CopilotSeparatorLine', h.SyntaxAt(3, 4))
enddef
