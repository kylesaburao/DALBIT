#!/bin/sh
# Inlines the library as a function of a virtual clock and a mock require into the mock test, then runs it.
cd "$(dirname "$0")/.." || exit 1
{
  echo 'local function build(_VCLOCK, _MOCKREQ)'
  perl -pe 's/local clock = os.clock/local clock = _VCLOCK/; s/\brequire\(/_MOCKREQ(/g' src/ArrivalLag.lib.luau
  echo 'end'
  grep -v 'lib_mocked' tests/mock_test.luau
} > tests/mock_run.luau
luau tests/mock_run.luau
