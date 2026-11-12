#!/bin/zsh
# The Rust workspace's check (brief 62 "Quality"): picks the crates to test, then cargo fmt --check and
# cargo clippy --all-targets -- -D warnings over the whole workspace, then cargo test for the picked crates, stopping at
# the first failure. The checkset crate picks them (tools/rs/README.md "Build and check"): the crates the change
# touches and every crate that depends on one, everything when a workspace-wide file changed or with --all, nothing
# when no crate changed; its line prints first, after `check.sh: `. CHECK_BASE names the base to diff from (else the
# merge-base with origin/main). CARGO_BUILD_JOBS passes through from the environment (set it to 2 while the director
# has announced a delivery regeneration). Ends on one line, `check.sh: PASS` or `check.sh: FAIL at <step>` (`select`,
# `fmt`, `clippy` or `test`), and exits with 0 or the failing step's code.
# Run: tools/rs/check.sh [--all]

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

out=$(cargo run -q -p checkset -- "$@")
code=$?
if (( code != 0 )); then
  print -r -- "check.sh: FAIL at select"
  exit $code
fi
picked=("${(@f)out}")  # the selection's line, then cargo test's arguments one per line
print -r -- "check.sh: $picked[1]"
test_args=("${(@)picked[2,-1]}")

step fmt cargo fmt --check
step clippy cargo clippy --all-targets -- -D warnings
if (( $#test_args )); then
  step test cargo test "${(@)test_args}"
fi
print -r -- "check.sh: PASS"
