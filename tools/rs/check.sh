#!/bin/zsh
# The Rust workspace's check (brief 62 "Quality"): cargo fmt --check, cargo clippy --all-targets -- -D warnings, then
# cargo test, stopping at the first failure. CARGO_BUILD_JOBS passes through from the environment (set it to 2 while
# the director has announced a delivery regeneration). Ends on one line, `check.sh: PASS` or
# `check.sh: FAIL at <step>`, and exits with 0 or the failing step's code.
# Run: tools/rs/check.sh

cd "${0:A:h}" || { print -r -- "check.sh: FAIL at cd"; exit 1 }
[[ -n "${CARGO_BUILD_JOBS-}" ]] && export CARGO_BUILD_JOBS

step() {
  local name=$1
  shift
  "$@"
  local code=$?
  if (( code != 0 )); then
    print -r -- "check.sh: FAIL at $name"
    exit $code
  fi
}

step fmt cargo fmt --check
step clippy cargo clippy --all-targets -- -D warnings
step test cargo test
print -r -- "check.sh: PASS"
