# Contributing to copilot-chat.vim
Contributions are what makes the open source community such an amazing place to learn, inspire, and create. Any contributions you make are greatly appreciated.

## House rules
- Before submitting a new issue or PR, check if it already exists in issues or PRs.

## Developing
The development branch is `main`. This is the branch that all pull requests should be made against.

To develop locally:
1. Fork this repository on your own GitHub account and then clone it to your local device
2. Create a new branch
```
git checkout -b my_new_branch
```
3. Make changes in repo as required
4. Run `move.sh` to save changes to plugin location for testing

## Testing
Tests are plain Vim9 script with no test framework to install. Every global
function named `Test_*` in `test/test_*.vim` is a test, and it uses Vim's
built-in `assert_*()` functions (`:help assert-functions`). Shared helpers
live in `test/helpers.vim`.

The runner (`test/run.vim`) keeps tests away from your real setup: it uses a
temporary `$HOME` and data directory, turns on `g:copilot_chat_test_mode`
(which skips sign-in and token requests), and on Unix puts a stub `curl` first
in `$PATH`, so nothing reaches the network. Before running tests it compiles every `:def`
function in `plugin/` and `autoload/`, so a type error fails the run even in
code no test calls.

### Running tests
```
./run-tests.sh                 # all tests
./run-tests.sh 'toggle|config' # only tests whose name matches (regex)
COVERAGE=1 ./run-tests.sh      # also print line and function coverage
VIM_BIN=/path/to/vim ./run-tests.sh
```
The exit code is non-zero if anything failed. Results are also written to
`test/results.log` (with a native Windows Vim this file is the only output).
With `COVERAGE=1`, lines that never ran are listed in
`test/coverage-missed.txt`; open them with `:cfile test/coverage-missed.txt`.

### Writing a test
```vim
vim9script
import './helpers.vim' as h

def g:Test_open_creates_chat_buffer()
  CopilotChatOpen
  assert_equal('copilot_chat', &filetype)
  assert_equal('CopilotWelcome', h.SyntaxAt(1, 1))
enddef
```
After each test the runner closes popups and wipes all buffers.

## Linting
Linting is done with the Rust [vinter](https://github.com/DanBradbury/vinter) CLI.
This is a linter for Vim scripts that checks for common mistakes and style issues.
Do not install the Ruby gem named `vinter`. CI pins a reviewed commit
(see `.github/workflows/lint.yml`). From a vinter checkout of that commit:

```
cargo install --locked --path rust --bin vinter
```

Or install the same revision directly:

```
cargo install --locked --git https://github.com/DanBradbury/vinter --rev 5d5d4b1497a771a0e9dc12bacb76665cff6d6626 --bin vinter
```

To check your code (tests are not linted):
```
vinter . --exclude=test,tests
```
CI runs this on every pull request, so fix any errors before committing.

## Making a Pull Request
- If your PR refers to or fixes an issue, be sure to add `fixes #XXX` to the PR description. Replacing `XXX` with the respective issue number.

[issues]: https://github.com/DanBradbury/copilot-chat.vim/issues
[PRs]: https://github.com/DanBradbury/copilot-chat.vim/pulls

## Maintainer Merge Policy (for maintainers only)
To ensure a clean and linear commit history, we follow a rebase-and-push policy. Maintainers do not use GitHub's "Merge Pull Request" button.

### How maintainers merge PRs
1. Fetch the contributor’s branch
```
git remote add contributor https://github.com/username/their-fork.git
git fetch contributor
git checkout -b pr-branch contributor/branch-name
```
2. Rebase onto `main` (squash / reword as needed `git rebase -i origin/main`)
3. Push to `main`
```
git checkout main
git merge --ff-only pr-branch
git push origin main
```
4. Close open PR on GitHub with comment referencing the commit
> Merged via rebase in commit `abcd123`
