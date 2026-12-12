#!/bin/sh
# Run the test suite headless. Usage: ./run-tests.sh [test-name-regex]
#   COVERAGE=1 ./run-tests.sh   also prints line coverage
#   VIM=/path/to/vim ./run-tests.sh   use a specific Vim
# The trailing `cquit 2` only runs if test/run.vim itself errors out, so a
# broken runner fails fast instead of waiting at the Ex prompt.
cd "$(dirname "$0")" || exit 2
TEST_FILTER="${1:-}" exec "${VIM:-vim}" -Nu NONE -i NONE --not-a-term -es \
  -S test/run.vim -c 'cquit 2' </dev/null
