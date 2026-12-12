vim9script
# Shared helpers for the test/test_*.vim files.

# Name of the syntax group at a position, like Vader's SyntaxAt().
export def SyntaxAt(lnum: number, col: number): string
  return synID(lnum, col, 1)->synIDattr('name')
enddef

# The most recent line of :messages output.
export def LastMessage(): string
  var lines = execute('messages')->split("\n")
  return empty(lines) ? '' : lines[-1]
enddef

# Remove saved chat histories so each test starts with none.
export def ClearHistory()
  delete(g:copilot_chat_data_dir .. '/history', 'rf')
enddef

# Set the globals the plugin normally gets from the models API.
export def StubModels()
  g:copilot_chat_available_models = ['gpt4']
  g:copilot_chat_model_multipliers = {gpt4: '1'}
enddef
