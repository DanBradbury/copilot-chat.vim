vim9script
# Native Vim9 test runner for copilot-chat.vim (no external test framework).
#
# Usage, from the repository root:
#   vim -Nu NONE -i NONE --not-a-term -es -S test/run.vim
#
# Environment variables:
#   TEST_FILTER=regex   only run tests whose name matches
#   COVERAGE=1          profile the plugin and print line coverage
#
# Steps:
#   1. Isolate: temporary $HOME and data dir, test mode (no sign-in or token
#      requests) and, on Unix, a stub curl first in $PATH, so nothing touches
#      the network or your real ~/.vim/copilot-chat data.
#   2. Compile check: :defcompile every function in plugin/ and autoload/,
#      so type errors in code no test runs still fail CI.
#   3. Run every global function named Test_* from test/test_*.vim. Failed
#      assert_*() calls land in v:errors; uncaught exceptions also fail.
#   4. Print a summary and exit non-zero if anything failed.

const root: string = expand('<sfile>:p:h:h')
const coverage: bool = !empty($COVERAGE)
var output: list<string> = []

def Print(line: string)
  output->add(line)
  if has('unix')
    # /dev/stdout is missing on some headless setups; results.log still
    # records the run, and a failed write must not change the exit code.
    silent! writefile([line], '/dev/stdout', 'a')
  endif
enddef

def Finish(failures: number)
  # stdout is not available to a native Windows Vim in Ex mode, so the
  # results also go to a file there.
  writefile(output, root .. '/test/results.log')
  if failures > 0
    cquit 1
  endif
  qall!
enddef

# ---------------------------------------------------------------------------
# 1. Isolated environment
# ---------------------------------------------------------------------------
&runtimepath = root .. ',' .. &runtimepath .. ',' .. root .. '/after'
set nomore noswapfile hidden
# The chat uses box-drawing characters; don't depend on the locale of the machine.
set encoding=utf-8
filetype plugin indent on
syntax on

# A throwaway $HOME, so paths built from ~ (history.vim hard-codes
# ~/.vim/copilot-chat/history) never touch your real files.
const sandbox: string = tempname()
$HOME = sandbox .. '/home'
mkdir($HOME, 'p')

g:copilot_chat_test_mode = 1
g:copilot_chat_data_dir = sandbox .. '/copilot-chat'
mkdir(g:copilot_chat_data_dir, 'p')
if has('unix')
  $PATH = root .. '/test/bin:' .. $PATH
endif

if coverage
  execute 'profile start' fnameescape(root .. '/test/profile.log')
  execute 'profile! file' fnameescape(root) .. '/plugin/*'
  execute 'profile! file' fnameescape(root) .. '/autoload/*'
endif

runtime plugin/copilot_chat.vim
# Snapshot before any test command runs, so a later test can assert that
# loading the plugin did not start sign-in.
g:copilot_chat_test_signin_at_load = get(g:, 'copilot_chat_signin_started', false)

# ---------------------------------------------------------------------------
# 2. Compile check
# ---------------------------------------------------------------------------
var compile_errors: list<string> = []
const sources: list<string> = glob(root .. '/plugin/*.vim', true, true)
  + glob(root .. '/autoload/**/*.vim', true, true)
for path in sources
  var rel = path[len(root) + 1 :]->tr('\', '/')
  try
    var pattern = '\V' .. escape(rel, '\') .. '\$'
    var info = getscriptinfo({name: pattern})
    if info->empty()
      # Load autoload scripts that no import has pulled in yet. Scripts that
      # are already loaded are left alone: sourcing them again would
      # invalidate their compiled functions (E1149).
      execute 'runtime' fnameescape(rel)
      info = getscriptinfo({name: pattern})
    endif
    for fn in info->empty() ? [] : getscriptinfo({sid: info[0].sid})[0].functions
      try
        execute 'defcompile' fn
      catch
        compile_errors->add($'{rel}: {fn}: {v:exception}')
      endtry
    endfor
  catch
    compile_errors->add($'{rel}: {v:exception}')
  endtry
endfor

Print('Compile check: ' .. (empty(compile_errors) ? 'ok' : $'{len(compile_errors)} error(s)'))
for e in compile_errors
  Print('  ' .. e)
endfor

# ---------------------------------------------------------------------------
# 3. Tests
# ---------------------------------------------------------------------------
for file in glob(root .. '/test/test_*.vim', true, true)
  execute 'source' fnameescape(file)
endfor

const tests: list<string> = getcompletion('Test_', 'function')
  ->map((_, n) => substitute(n, '(.*', '', ''))
  ->filter((_, n) => empty($TEST_FILTER) || n =~ '\v' .. $TEST_FILTER)
  ->sort()

def Teardown()
  popup_clear(true)
  silent! only!
  silent! :%bwipe!
  messages clear
  g:copilot_chat_active_buffer = -1
enddef

var failed = len(compile_errors) > 0 || empty(tests) ? 1 : 0
var passed = 0
for name in tests
  v:errors = []
  var start = reltime()
  try
    call('g:' .. name, [])
  catch
    v:errors->add($'Uncaught exception: {v:exception} @ {v:throwpoint}')
  endtry
  var ms = float2nr(reltimefloat(reltime(start)) * 1000)
  if empty(v:errors)
    passed += 1
    Print($'PASS {name} ({ms}ms)')
  else
    failed += 1
    Print($'FAIL {name} ({ms}ms)')
    for e in v:errors
      Print('    ' .. substitute(e, '^.\{-}\(line \d\+: \)', '\1', ''))
    endfor
  endif
  Teardown()
endfor

Print($'{passed} passed, {len(tests) - passed} failed, {len(tests)} total')

# ---------------------------------------------------------------------------
# 4. Coverage (optional)
# ---------------------------------------------------------------------------
if coverage
  profile dump
  import './coverage.vim' as cov
  for line in cov.Report(root, root .. '/test/profile.log', root .. '/test/coverage-missed.txt')
    Print(line)
  endfor
endif

Finish(failed)
