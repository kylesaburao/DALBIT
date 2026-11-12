#!/bin/zsh
# The Rust workspace's check (brief 62 "Quality"): picks the crates to test, then cargo fmt --check and
# cargo clippy --all-targets -- -D warnings over the whole workspace, then cargo test for the picked crates, stopping at
# the first failure. The checkset crate picks them (tools/rs/README.md "Build and check"): the crates the change
# touches and every crate that depends on one, everything when a workspace-wide file changed or with --all, nothing
# when no crate changed; its line prints first, after `check.sh: `. CHECK_BASE names the base to diff from (else the
# merge-base with origin/main). Every step runs under machine-pool slots (tools/rs/README.md "mhold"): the script runs
# itself again through HOLD (`slots HOLD_PROFILE`, one take for the whole check) with HELD_MARK set, so cargo's jobs
# and test threads are capped at the slots it holds, or at a lower CARGO_BUILD_JOBS or RUST_TEST_THREADS from the
# environment (set CARGO_BUILD_JOBS=2 while the director has announced a delivery regeneration), and the pool's
# waiting line prints first when it queues. Ends on one line, `check.sh: PASS` or `check.sh: FAIL at <step>` (`hold`,
# `select`, `fmt`, `clippy` or `test`), and exits with 0 or the failing step's code.
# Run: tools/rs/check.sh [--all]

HOLD=bin/mhold  # holds the check's pool slots
HOLD_PROFILE=check
HELD_MARK=MOONLIGHT_CHECK_HELD  # set on this script's own run under HOLD
HOLD_FAILED_EXIT=125  # mhold's FAILED_EXIT (mhold/src/main.rs): it couldn't hold the slots or start the check; no step
                      # exits with it (cargo's failures are 1 and 101)

self=${0:A}  # before the cd, which a relative $0 is read against
cd "${self:h}" || { print -r -- "check.sh: FAIL at cd"; exit 1 }
if [[ -z ${(P)HELD_MARK-} ]]; then
  ./$HOLD --help > /dev/null || { code=$?; print -r -- "check.sh: FAIL at hold"; exit $code }  # its build
  env "$HELD_MARK=1" ./$HOLD slots $HOLD_PROFILE -- zsh $self "$@"
  code=$?
  (( code == HOLD_FAILED_EXIT )) && print -r -- "check.sh: FAIL at hold"
  exit $code
fi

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
