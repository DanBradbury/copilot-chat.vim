vim9script
# Ported from config.vader.

import autoload 'copilot_chat/config.vim'

# config.vim reads config.json once, when the script is sourced, so the test
# points the data dir at a temporary one and sources the script again.
def ReloadConfigFrom(dir: string)
  g:copilot_chat_data_dir = dir
  runtime autoload/copilot_chat/config.vim
enddef

def g:Test_config_reads_multiline_json()
  var original_dir = g:copilot_chat_data_dir
  var dir = tempname()
  mkdir(dir, 'p')
  writefile([
    '{',
    '  "model": "gpt-4",',
    '  "temperature": 0.7',
    '}',
  ], dir .. '/config.json')

  try
    ReloadConfigFrom(dir)
    assert_equal('gpt-4', config.GetValue('model', 'default'))
    assert_equal(0.7, config.GetValue('temperature', '0'))
    assert_equal('fallback', config.GetValue('missing', 'fallback'))
  finally
    ReloadConfigFrom(original_dir)
    delete(dir, 'rf')
  endtry
enddef
