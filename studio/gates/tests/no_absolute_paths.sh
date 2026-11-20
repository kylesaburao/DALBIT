#!/bin/sh
# No tracked file holds an absolute home path (docs/ops/rules.md "No absolute paths", the user, 2026-11-20: "Please
# generalize the file and folder paths in this repo, as I want to be able to move the folder in the future"): a macOS
# or Linux home folder followed by a name and a slash. Code, scripts, agent files, skills and docs name a path relative
# to the checkout (<repo>/...) or to $MOONLIGHT_ROOT. The failure it catches: a tracked file that names a home path,
# which stops the repo working once its folder moves. Run from the repo root:
#     sh studio/gates/tests/no_absolute_paths.sh
# It lists each offending file and line and exits 1; it first proves the pattern flags a home path and passes a
# relative one. It reads the repo and writes nothing.
# Selection: which_suites picks a suite when a path it names changes, so the roots are named in ROOTS below (comments
# aren't read) and every file under them selects this suite.
set -e
# Each class holds the slash, so this file's own text never matches the pattern.
PATTERN='[/]Users/[^/[:space:]]+/|[/]home/[^/[:space:]]+/'
# Every tracked root; the scan itself covers the whole tree.
ROOTS='docs/** tools/** studio/** plans/** .claude/** reference-images/** CLAUDE.md README.md USER_REQUIRED_ACTIONS.md default.project.json'
# The files allowed to hold one, exactly: frozen Python (no Python edits, docs/ops/rules.md "Tooling is Rust"), whose
# fixtures and defaults name a path the guard may not rewrite.
ALLOWED_1='docs/detail-notes/seoul/s1-handover/tp5build/gen_dryrun.py'
ALLOWED_2='tools/dash/tests/test_procview.py'

bad="see $(printf '%s%s' '/Us' 'ers/someone/')file"
good='see <repo>/file and $MOONLIGHT_ROOT/uploads'
printf '%s\n' "$bad" | grep -qE -e "$PATTERN" || { echo "FAIL: the pattern missed a planted home path"; exit 1; }
if printf '%s\n' "$good" | grep -qE -e "$PATTERN"; then echo "FAIL: the pattern flagged a relative path"; exit 1; fi

hits=$(git grep -nIE -e "$PATTERN" -- . ":(exclude)$ALLOWED_1" ":(exclude)$ALLOWED_2" || true)
if [ -n "$hits" ]; then
  printf '%s\n' "$hits"
  echo "FAIL: tracked files hold an absolute home path; name it <repo>/... or \$MOONLIGHT_ROOT/... (docs/ops/rules.md \"No absolute paths\")"
  exit 1
fi
echo "PASS: no tracked file holds an absolute home path"
