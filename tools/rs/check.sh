#!/bin/zsh
# The Rust workspace's check (brief 62 "Quality"): picks the crates to test, then cargo fmt --check and
# cargo clippy --all-targets -- -D warnings over the whole workspace, then cargo test for the picked crates, stopping at
# the first failure. The checkset crate picks them (tools/rs/README.md "Build and check"): the crates the change
# touches and every crate that depends on one, everything when a workspace-wide file changed or with --all, nothing
# when no crate changed; its line prints first, after `check.sh: `. CHECK_BASE names the base to diff from (else the
# merge-base with origin/main). CARGO_BUILD_JOBS passes through from the environment (set it to 2 while the director
# has announced a delivery regeneration). Ends on one line, `check.sh: PASS` or `check.sh: FAIL at <step>` (`select`,
# `fmt`, `clippy` or `test`), and exits with 0 or the failing step's code. Before any cargo run it refuses a
# CARGO_TARGET_DIR that is the machine's shared build folder itself (SHARED_KEY's value on WRAPPER's line; a trailing
# / dropped, TMP_LINK read as TMP_REAL), where one checkout's build runs another checkout's code: one
# `check.sh: FAIL at target: <why and the allowed route>` line, exit REFUSED_EXIT. Then, when CAP is on PATH, it runs
# the cargo target cap (tools/rs/README.md "mtargets") quietly over the wrappers' shared folder: its lines print before
# the selection's only when it deleted a target or the total stays over the cap, and it never stops the check.
# Run: tools/rs/check.sh [--all]

WRAPPER=bin/run_suites  # names the machine's shared build folder on its SHARED_KEY line
SHARED_KEY=SHARED_TARGET=
TMP_LINK=/tmp  # macOS's link to TMP_REAL, so a path under either names the same folder
TMP_REAL=/private/tmp
REFUSED_EXIT=1
CAP=mtargets  # the cargo target cap, installed on PATH (tools/rs/README.md "Installed binaries"); skipped when absent

cd "${0:A:h}" || { print -r -- "check.sh: FAIL at cd"; exit 1 }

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
command -v $CAP > /dev/null && $CAP --quiet --shared $shared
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
