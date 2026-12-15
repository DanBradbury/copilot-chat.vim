vim9script
# Ported from syntax.vader.

import './helpers.vim' as h

def g:Test_new_chat_highlights_welcome_and_separator()
  CopilotChatOpen
  assert_equal('CopilotWelcome', h.SyntaxAt(1, 1))
  assert_equal('', h.SyntaxAt(2, 1))
  assert_equal('CopilotUser', h.SyntaxAt(3, 1))
  assert_equal('CopilotSeparatorLine', h.SyntaxAt(3, 4))
enddef

# vim-trailing-whitespace must ignore the chat without losing other exclusions.
def g:Test_chat_is_excluded_from_trailing_whitespace_plugin()
  const had_setting: bool = exists('g:extra_whitespace_ignored_filetypes')
  const saved: list<string> = had_setting ? copy(g:extra_whitespace_ignored_filetypes) : []
  try
    g:extra_whitespace_ignored_filetypes = ['help']
    CopilotChatOpen
    CopilotChatOpen
    assert_equal(['help', 'copilot_chat'], g:extra_whitespace_ignored_filetypes)
  finally
    if had_setting
      g:extra_whitespace_ignored_filetypes = saved
    else
      unlet! g:extra_whitespace_ignored_filetypes
    endif
  endtry
enddef

const HAS_PROPS: bool = has('textprop') && has('patch-9.0.1000')

def g:Test_markdown_reply_is_styled_and_yanks_original_text()
  CopilotChatOpen
  var reply: list<string> = ['Copilot ───', '# Example', '**bold** and `raw`', '- item',
    '```py', 'def hello():', '    return "λ"', '```', '> note', 'You ───', '# prompt']
  append('$', reply)
  copilot_chat#markdown#Refresh()
  assert_equal('pythonStatement', h.SyntaxAt(10, 1))
  assert_equal(1, synconcealed(7, 1)[0])
  if HAS_PROPS
    assert_equal(1, synconcealed(9, 1)[0])
    assert_equal(1, synconcealed(12, 1)[0])
    assert_equal(1, len(filter(prop_list(9), (_, p) => p.type ==# 'CopilotCodeLabel')))
    # The background spans the line even when there is no room for padding.
    var shade: list<dict<any>> = filter(prop_list(10),
      (_, p) => p.type ==# 'CopilotCodeShade' && !p.start && !p.end)
    assert_equal(1, len(shade))
    assert_equal(1, shade[0].col)
    assert_true(shade[0].length >= strlen(getline(10)))
  endif

  execute 'CopilotChatPretty'
  assert_equal(0, synconcealed(9, 1)[0])
  assert_equal([], filter(prop_list(10), (_, p) => p.type ==# 'CopilotCodeShade'))
  assert_equal('', h.SyntaxAt(6, 3))
  execute 'CopilotChatPretty'
  assert_equal('CopilotHeading', h.SyntaxAt(6, 3))
  assert_equal([1, ''], synconcealed(6, 1)[: 1])
  assert_equal([1, ''], synconcealed(6, 2)[: 1])
  assert_equal(0, synconcealed(6, 3)[0])
  assert_equal('CopilotBold', h.SyntaxAt(7, 3))
  assert_equal('CopilotInline', h.SyntaxAt(7, 15))
  assert_equal('CopilotBullet', h.SyntaxAt(8, 1))
  assert_equal('pythonStatement', h.SyntaxAt(10, 1))
  assert_equal('CopilotQuote', h.SyntaxAt(13, 3))
  assert_equal('', h.SyntaxAt(15, 3))

  # Ordinary yanks keep the Markdown source.
  execute ':7yank a'
  assert_equal(reply[2], getreg('a', 1, 1)[0])
  # :CopilotChatYankCode copies only the code, not the fences.
  cursor(10, 1)
  execute 'CopilotChatYankCode'
  assert_equal(reply[5 : 6], getreg('"', 1, 1))
  assert_equal(reply, getline(5, '$'))
enddef

def g:Test_yank_code_respects_nested_fences_and_message_boundaries()
  CopilotChatOpen
  append('$', ['~~~~', '~~~', '', '  text  ', '~~~~', '```', 'unfinished', 'You ───', '```'])
  cursor(9, 1)
  execute 'CopilotChatYankCode a'
  assert_equal(['~~~', '', '  text  '], getreg('a', 1, 1))
  cursor(11, 1)
  execute 'CopilotChatYankCode a'
  assert_equal(['~~~', '', '  text  '], getreg('a', 1, 1))
enddef

def g:Test_theme_headings_rules_and_navigation_stay_outside_code_and_prompts()
  CopilotChatOpen
  append('$', ['Copilot ───', '# Rust basics', '## 1. Hello', '```', '# in code', '---', '```',
    '---', '### 2. Variables', 'You ───', '# prompt'])
  copilot_chat#markdown#Refresh()
  assert_equal('CopilotAssistant', h.SyntaxAt(5, 1))
  assert_equal('CopilotHeading', h.SyntaxAt(6, 3))
  assert_equal('CopilotNumber', h.SyntaxAt(7, 4))
  assert_equal('CopilotSection', h.SyntaxAt(7, 7))
  assert_equal('CopilotCodeBlock', h.SyntaxAt(10, 1))
  if HAS_PROPS
    assert_equal('CopilotRule', h.SyntaxAt(12, 1))
    assert_equal(1, len(filter(prop_list(12), (_, p) => p.type ==# 'CopilotRule')))
  endif

  # ]] and [[ move between headings, ]c and [c between code blocks.
  cursor(7, 1)
  execute 'normal ]]'
  assert_equal(13, line('.'))
  execute 'normal [c'
  assert_equal(9, line('.'))
  execute 'normal [['
  assert_equal(7, line('.'))
  execute 'normal ]c'
  assert_equal(9, line('.'))

  # Re-applying the colorscheme restores the colors and leaves the text alone.
  var original: list<string> = getline(1, '$')
  var heading: string = synIDattr(hlID('CopilotHeading'), 'fg#', 'gui')
  highlight clear CopilotHeading
  doautocmd ColorScheme
  assert_equal(heading, synIDattr(hlID('CopilotHeading'), 'fg#', 'gui'))
  assert_equal(original, getline(1, '$'))
enddef

def g:Test_completed_reply_renders_at_once_and_keeps_markdown_examples_literal()
  CopilotChatOpen
  vertical resize 60
  var example: list<string> = ['```python', 'def hello():', '    print("Hello!")', '```']
  append('$', ['Copilot ───', '```markdown', 'Some ~~text~~', '```', '```markdown'] + example
    + ['```', '**Rendered Output:**'] + example)
  copilot_chat#buffer#AddInputSeparator(0)
  assert_equal('CopilotCodeBlock', h.SyntaxAt(7, 6))
  assert_equal(0, synconcealed(7, 6)[0])
  assert_equal(0, synconcealed(13, 1)[0])
  assert_equal('CopilotBold', h.SyntaxAt(15, 3))
  assert_equal('pythonStatement', h.SyntaxAt(17, 1))
  if HAS_PROPS
    var markdown_label: dict<any> = filter(prop_list(6), (_, p) => p.type ==# 'CopilotCodeLabel')[0]
    var python_label: dict<any> = filter(prop_list(16), (_, p) => p.type ==# 'CopilotCodeLabel')[0]
    if has_key(markdown_label, 'text')
      var width: number = winwidth(0) - getwininfo(win_getid())[0].textoff
      # A fence wider than half the split reserves space only in its own panel.
      if strdisplaywidth(getline(6)) * 2 <= width
        assert_equal(strlen(markdown_label.text), strlen(python_label.text))
      else
        assert_equal(max([1, width - strdisplaywidth(getline(6)) - 1]), strlen(markdown_label.text))
        assert_equal(max([1, width - strdisplaywidth(getline(16)) - 1]), strlen(python_label.text))
      endif
    endif
  endif
  cursor(11, 1)
  execute 'CopilotChatYankCode a'
  assert_equal(example, getreg('a', 1, 1))
enddef
