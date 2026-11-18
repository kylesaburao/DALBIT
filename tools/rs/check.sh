#!/bin/zsh
# The Rust workspace's check (brief 62 "Quality"): picks the crates to check, then cargo fmt --check and
# cargo clippy --all-targets -- -D warnings for the picked crates (`-p` each, clippy without their dependencies), then
# cargo test for them, stopping at the first failure. The checkset crate picks them (tools/rs/README.md "Build and
# check"): the crates the change touches and every crate that depends on one; the whole workspace (its fmt and clippy
# too) only with --all or when a workspace-wide file changed (checkset's EVERYTHING_FILES, its one home); nothing when no
# crate changed; and for a data-only change (checkset's data map) one crate's test programs that read the changed data.
# Its line prints first, after `check.sh: `, then `check.sh: crates: <all, none, partial or the picked names>` (partial:
# programs of one crate, which proves no crate; a stamp of a clean tree keys on this line, tools/land.sh). CHECK_BASE names
# the base to diff from (else the merge-base with origin/main).
#   --select                         prints those two lines and stops, running no check
#   --meet <base> <main tip> <branch tip>  picks the crates both main's changes (base to main tip) and the branch's (since
#                                    their merge-base, to the branch tip) reach: tools/land.sh's catch-up after a rebase
# Before any cargo run it refuses a CARGO_TARGET_DIR that is the machine's shared build
# folder itself (SHARED_KEY's value on WRAPPER's line; a trailing / dropped, TMP_LINK read as TMP_REAL), where one
# checkout's build runs another checkout's code: one `check.sh: FAIL at target: <why and the allowed route>` line, exit
# REFUSED_EXIT. Then, when CAP is on PATH, it runs the cargo target cap (tools/rs/README.md "mtargets") quietly over the
# wrappers' shared folder: its lines print before the selection's only when it deleted a target or the total stays
# over the cap, and it never stops the check. Every cargo step runs under machine-pool slots (tools/rs/README.md
# "mhold"): the script runs itself again through HOLD (`slots HOLD_PROFILE`, one take for the whole check) with
# HELD_MARK set, so cargo's jobs and test threads are capped at the slots it holds, or at a lower CARGO_BUILD_JOBS or
# RUST_TEST_THREADS from the environment (set CARGO_BUILD_JOBS=2 while the director has announced a delivery
# regeneration), and the pool's waiting line prints first when it queues. Ends on one line, `check.sh: PASS` or
# `check.sh: FAIL at <step>` (`target`, `hold`, `select`, `fmt`, `clippy` or `test`), and exits with 0 or the failing
# step's code.
# Run: tools/rs/check.sh [--all | --select | --meet <base> <main tip> <branch tip>]

WRAPPER=bin/run_suites  # names the machine's shared build folder on its SHARED_KEY line
SHARED_KEY=SHARED_TARGET=
TMP_LINK=/tmp  # macOS's link to TMP_REAL, so a path under either names the same folder
TMP_REAL=/private/tmp
REFUSED_EXIT=1
CAP=mtargets  # the cargo target cap, installed on PATH (tools/rs/README.md "Installed binaries"); skipped when absent
HOLD=bin/mhold  # holds the check's pool slots
HOLD_PROFILE=check
HELD_MARK=MOONLIGHT_CHECK_HELD  # set on this script's own run under HOLD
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

select_only=0
args=()
for arg in "$@"; do
  [[ $arg == --select ]] && select_only=1 || args+=("$arg")
done
out=$(cargo run -q -p checkset -- "${(@)args}")
code=$?
if (( code != 0 )); then
  print -r -- "check.sh: FAIL at select"
  exit $code
fi
picked=("${(@f)out}")  # the selection's line, then cargo test's arguments one per line
print -r -- "check.sh: $picked[1]"
test_args=("${(@)picked[2,-1]}")

# The crates the arguments name, for fmt and clippy: `-p <crate>` per crate, once each when test programs are named
# too; `all` for --workspace; `none` for no test.
crates=()
pkgs=()
if (( ! $#test_args )); then
  crate_word=none
elif [[ $test_args[1] == --workspace ]]; then
  crate_word=all
else
  for (( i = 1; i < $#test_args; i++ )); do
    [[ $test_args[i] == -p ]] && crates+=($test_args[i+1])
  done
  for name in ${(u)crates}; do pkgs+=(-p $name); done
  crate_word=${(j: :)${(u)crates}}
  [[ ${test_args[(Ie)--test]} == 0 ]] || crate_word=partial
fi
print -r -- "check.sh: crates: $crate_word"
(( select_only )) && exit 0

if [[ $crate_word == none ]]; then
  :  # no crate to check
elif [[ $crate_word == all ]]; then
  step fmt cargo fmt --check
  step clippy cargo clippy --all-targets -- -D warnings
  step test cargo test "${(@)test_args}"
else
  step fmt cargo fmt --check "${(@)pkgs}"
  step clippy cargo clippy "${(@)pkgs}" --all-targets -- --no-deps -D warnings
  step test cargo test "${(@)test_args}"
fi
print -r -- "check.sh: PASS"
