vim9script
# Chat buffer behaviour.

import autoload 'copilot_chat/buffer.vim'
import './helpers.vim' as h

def g:Test_resize_keeps_cursor_position(): void
  # Resize() redraws separators with :substitute, which used to leave the
  # cursor on the last separator line.
  h.StubModels()
  CopilotChat first question
  append('$', ['', 'more text', 'and more'])
  cursor(1, 3)
  buffer.Resize()
  assert_equal([1, 3], [line('.'), col('.')])
enddef
