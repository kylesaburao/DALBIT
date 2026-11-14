#!/bin/zsh
# The Rust workspace's check (brief 62 "Quality"): picks the crates to test, then cargo fmt --check and
# cargo clippy --all-targets -- -D warnings over the whole workspace, then cargo test for the picked crates, stopping at
# the first failure. The checkset crate picks them (tools/rs/README.md "Build and check"): the crates the change
# touches and every crate that depends on one, everything when a workspace-wide file changed or with --all, nothing
# when no crate changed, and for a data-only change (checkset's data map) the test programs that read the changed data
# and then, when it is the towers bake's data, the towers check (`cargo run` with the arguments on checkset's RUN_MARK
# line, after the tests); its line prints first, after `check.sh: `. CHECK_BASE names the base to diff from (else the
# merge-base with origin/main). Before any cargo run it refuses a CARGO_TARGET_DIR that is the machine's shared build
# folder itself (SHARED_KEY's value on WRAPPER's line; a trailing / dropped, TMP_LINK read as TMP_REAL), where one
# checkout's build runs another checkout's code: one `check.sh: FAIL at target: <why and the allowed route>` line, exit
# REFUSED_EXIT. Then, when CAP is on PATH, it runs the cargo target cap (tools/rs/README.md "mtargets") quietly over the
# wrappers' shared folder: its lines print before the selection's only when it deleted a target or the total stays
# over the cap, and it never stops the check. Every cargo step runs under machine-pool slots (tools/rs/README.md
# "mhold"): the script runs itself again through HOLD (`slots HOLD_PROFILE`, one take for the whole check) with
# HELD_MARK set, so cargo's jobs and test threads are capped at the slots it holds, or at a lower CARGO_BUILD_JOBS or
# RUST_TEST_THREADS from the environment (set CARGO_BUILD_JOBS=2 while the director has announced a delivery
# regeneration), and the pool's waiting line prints first when it queues. Ends on one line, `check.sh: PASS` or
# `check.sh: FAIL at <step>` (`target`, `hold`, `select`, `fmt`, `clippy`, `test` or `run`), and exits with 0 or the
# failing step's code. `--touches <from> <to>` (tools/land.sh's question) only builds and runs checkset's TOUCHES
# (checkset's main.rs) under `slots TOUCH_PROFILE --quiet` after the target check, with its output and exit code.
# Run: tools/rs/check.sh [--all]
#      tools/rs/check.sh --touches <from> <to>

WRAPPER=bin/run_suites  # names the machine's shared build folder on its SHARED_KEY line
SHARED_KEY=SHARED_TARGET=
TMP_LINK=/tmp  # macOS's link to TMP_REAL, so a path under either names the same folder
TMP_REAL=/private/tmp
REFUSED_EXIT=1
CAP=mtargets  # the cargo target cap, installed on PATH (tools/rs/README.md "Installed binaries"); skipped when absent
HOLD=bin/mhold  # holds the check's pool slots
HOLD_PROFILE=check
HELD_MARK=MOONLIGHT_CHECK_HELD  # set on this script's own run under HOLD
TOUCHES=--touches  # checkset's TOUCHES_FLAG (checkset/src/main.rs)
TOUCH_PROFILE=build
RUN_MARK="+run "  # checkset's RUN_MARK (checkset/src/select.rs): starts its line of `cargo run` arguments
HOLD_FAILED_EXIT=125  # mhold's FAILED_EXIT (mhold/src/main.rs): it couldn't hold the slots or start the check; no step
                      # exits with it (cargo's failures are 1 and 101)

self=${0:A}  # before the cd, which a relative $0 is read against
cd "${self:h}" || { print -r -- "check.sh: FAIL at cd"; exit 1 }

folder() {  # $1 as one name per folder: absolute, with no trailing /, TMP_LINK read as TMP_REAL
  local p=${1:a}
  [[ $p == "$TMP_LINK" || $p == "$TMP_LINK"/* ]] && p=$TMP_REAL${p#"$TMP_LINK"}
  print -r -- $p
}

shared=
while IFS= read -r line; do
  [[ $line == "$SHARED_KEY"* ]] && { shared=${${line#"$SHARED_KEY"}%%[[:space:]]*}; break }
done < $WRAPPER
if [[ -z $shared ]]; then
  print -r -- "check.sh: FAIL at target: no $SHARED_KEY line in $WRAPPER"
  exit $REFUSED_EXIT
fi
if [[ -n ${CARGO_TARGET_DIR-} && "$(folder $CARGO_TARGET_DIR)" == "$(folder $shared)" ]]; then
  print -r -- "check.sh: FAIL at target: CARGO_TARGET_DIR is the shared folder $shared, where one checkout's build \
runs another checkout's code (docs/BUILDER.md: each checkout builds with its own cargo target): leave \
CARGO_TARGET_DIR unset for the in-tree target, or use a folder of your own"
  exit $REFUSED_EXIT
fi
if [[ ${1-} == $TOUCHES ]]; then
  ./$HOLD slots $TOUCH_PROFILE --quiet -- cargo run -q -p checkset -- "$@"
  exit $?
fi
if [[ -z ${(P)HELD_MARK-} ]]; then
  command -v $CAP > /dev/null && $CAP --quiet --shared $shared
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
picked=("${(@f)out}")  # the selection's line, then a RUN_MARK line or none, then cargo test's arguments one per line
print -r -- "check.sh: $picked[1]"
test_args=()
run_args=()
for line in "${(@)picked[2,-1]}"; do
  if [[ $line == "$RUN_MARK"* ]]; then
    run_args=(${=${line#"$RUN_MARK"}})
  else
    test_args+=("$line")
  fi
done

step fmt cargo fmt --check
step clippy cargo clippy --all-targets -- -D warnings
if (( $#test_args )); then
  step test cargo test "${(@)test_args}"
fi
if (( $#run_args )); then
  step run cargo run "${(@)run_args}"
fi
print -r -- "check.sh: PASS"
