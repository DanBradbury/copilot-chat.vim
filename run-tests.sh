#!/bin/sh
# Run the test suite headless. Usage: ./run-tests.sh [test-name-regex]
#   COVERAGE=1 ./run-tests.sh   also prints line coverage
#   VIM_BIN=/path/to/vim ./run-tests.sh   use a specific Vim
#   (not $VIM: Vim reads that to find its own runtime files)
# The trailing `cquit 2` only runs if test/run.vim itself errors out, so a
# broken runner fails fast instead of waiting at the Ex prompt.
cd "$(dirname "$0")" || exit 2
TEST_FILTER="${1:-}" exec "${VIM_BIN:-vim}" -Nu NONE -i NONE --not-a-term -es \
  -S test/run.vim -c 'cquit 2' </dev/null
