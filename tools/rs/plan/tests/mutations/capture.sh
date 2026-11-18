#!/bin/sh
# Recaptures this folder's fixtures from the frozen Python tools (plans/render_plan.py, plans/npc_approaches.py).
#
#   sh tools/rs/plan/tests/mutations/capture.sh [SCRATCH_DIR [NAME...]]
#
# Builds SCRATCH_DIR/plans/render_plan.py (a fresh temporary folder when omitted) from the repository's copy with two
# edits, so the repository's Python is never touched: `def build(` is renamed `_build_orig(`, and wrapper.txt is
# inserted before the `__main__` block. Its `build()` runs the original, so the sheet is drawn unchanged, then
# executes the statements of the file named by $PLAN_MUTATION (a `*.mut` here) as module-level code, so they edit the
# registries (`reg`, `reg_sector`, `target`, `OBST`, `TARGETS`) and the globals the reports read. SCRATCH_DIR/studio
# links to the repository's studio, where `_vitrine_report` reads Kit.
#
# Per mutation NAME it writes NAME.checks.out (the stdout of `render_plan.py OUT.svg`: the sheet's WxH line, then the
# checks' lines) and NAME.approaches.out (the stdout of `npc_approaches.py --plan` the mutated copy), except for a
# mutation whose first line is `# render only`. With no PLAN_MUTATION it first checks that the wrapper changes nothing:
# its stdout must equal ../fixtures/checks.out and its survey ../fixtures/approaches.out (the path on the survey's
# first line aside).
#
# With NAMEs it recaptures only those mutations.
#
# The oracle is Python 3.15 (the version that wrote the clean fixtures).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../../../.." && pwd)
scratch=${1:-$(mktemp -d)}
if [ $# -gt 0 ]; then shift; fi
mkdir -p "$scratch/plans"
ln -sfn "$repo/studio" "$scratch/studio"
cp "$repo/plans/npc_approaches.py" "$scratch/plans/npc_approaches.py"
sed 's/^def build(/def _build_orig(/' "$repo/plans/render_plan.py" |
  awk 'FNR == NR { w = w $0 "\n"; next } /^if __name__ == "__main__":/ { printf "%s", w } { print }' \
    "$here/wrapper.txt" - >"$scratch/plans/render_plan.py"
cd "$scratch"

drop_path() { sed '1s/(.*)$/(<plan file>)/'; }

env -u PLAN_MUTATION python3 -I plans/render_plan.py "$scratch/clean.svg" | cmp - "$here/../fixtures/checks.out"
drop_path <"$here/../fixtures/approaches.out" >"$scratch/clean_approaches.want"
env -u PLAN_MUTATION python3 -I plans/npc_approaches.py --plan plans/render_plan.py | drop_path |
  cmp - "$scratch/clean_approaches.want"

if [ $# -eq 0 ]; then
  set -- $(for m in "$here"/*.mut; do basename "$m" .mut; done)
fi
for name in "$@"; do
  mut=$here/$name.mut
  # a mutation that raises still leaves its stdout up to the raise
  PLAN_MUTATION=$mut python3 -I plans/render_plan.py "$scratch/$name.svg" >"$here/$name.checks.out" 2>"$scratch/$name.err" || true
  if ! grep -q '^# render only' "$mut"; then
    PLAN_MUTATION=$mut python3 -I plans/npc_approaches.py --plan plans/render_plan.py | drop_path >"$here/$name.approaches.out"
  fi
  echo "$name: $(grep -c . "$here/$name.checks.out") check lines"
done
