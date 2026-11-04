#!/bin/bash
# Seoul merge-train pre-check (brief 42).
# Usage: precheck.sh <base-ref> <ref> [<ref> ...]
# Run from anywhere inside the repo (or set REPO). It:
#   1. makes a throwaway detached worktree at <scratch>/pc-<timestamp> on <base-ref>;
#   2. merges each ref in order (--no-edit), resolving conflicts by the train's rules:
#        generated plans (studio/context/SeoulPlan*.luau, DalbitShared/SeoulShowPlan.luau,
#        studio/context/DistrictPlan.luau): take ours (regenerated below);
#        studio/Workspace.README.lua: union of both sides, section-numbered blocks in number order;
#        anything else: stop, print the conflicted files and the worktree path, exit 2;
#   3. regenerates seoul_plan.py and district_plan.py and commits them in the throwaway worktree;
#   4. runs seoul_plan.py --check and run_suites.py --only seoul --only district;
#   5. prints a summary (every FAIL and WARN line with its section prefix, suite counts and failing
#      suite names), then PRECHECK DONE.
# It never pushes, never touches studio/gates/code_quality_baseline.json, and leaves the worktree in place.
set -u

if [ $# -lt 2 ]; then
    echo "usage: $0 <base-ref> <ref> [<ref> ...]" >&2
    exit 64
fi
BASE=$1
shift

SCRATCH=$(cd "$(dirname "$0")" && pwd)
REPO=${REPO:-$(git rev-parse --show-toplevel)}
STAMP=$(date +%Y%m%d-%H%M%S)
WT="$SCRATCH/pc-$STAMP"
LOGS="$WT-logs"
BASELINE=studio/gates/code_quality_baseline.json
README=studio/Workspace.README.lua
mkdir -p "$LOGS"

is_generated() {
    case "$1" in
        studio/context/SeoulPlan*.luau|studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau|studio/context/DistrictPlan.luau) return 0 ;;
        *) return 1 ;;
    esac
}

# Union of a conflicted file's hunks: each hunk's two sides split into blocks at lines like "33.2 STADIUM"
# (a numbered heading over a ---- or ==== underline), and the blocks of both sides written in heading-number order (ours first on a tie or
# when a side has no numbered heading).
union_file() {
    python3 - "$1" <<'PY'
import re, sys
path = sys.argv[1]
text = open(path, encoding="utf-8").read()
HUNK = re.compile(r"^<<<<<<< [^\n]*\n(.*?)^=======\n(.*?)^>>>>>>> [^\n]*\n", re.M | re.S)
HEAD = re.compile(r"^(\d+(?:\.\d+)*)\.? [^\n]*\n[-=]{3,}$", re.M)   # a numbered heading over its underline

def key(block):
    m = HEAD.match(block)
    return tuple(int(x) for x in m.group(1).split(".")) if m else None

def blocks(side):
    starts = [m.start() for m in HEAD.finditer(side)]
    if not starts:
        return [side]
    cuts = ([0] if starts[0] else []) + starts + [len(side)]
    return [side[a:b] for a, b in zip(cuts, cuts[1:]) if side[a:b]]

def merge(m):
    ours, theirs = blocks(m.group(1)), blocks(m.group(2))
    both = ours + theirs
    # sorted() is stable: on the same number both blocks stay, ours first; nothing is dropped.
    parts = sorted(both, key=key) if all(key(b) is not None for b in both) else both
    joined = ""
    for p in parts:
        if joined and not joined.endswith("\n\n"):
            joined += "\n"
        joined += p
    return joined

new, n = HUNK.subn(merge, text)
open(path, "w", encoding="utf-8").write(new)
print(f"README union: {n} hunk(s) in {path}")
PY
}

# Every exit goes through finish, so the run always ends with PRECHECK DONE.
finish() {
    echo "worktree $WT (left in place)"
    echo "logs $LOGS"
    echo "PRECHECK DONE"
    exit "$1"
}
stop() {
    echo "STOP: $*"
    finish 2
}

echo "base $BASE ($(git -C "$REPO" rev-parse --short "$BASE")), refs: $*"
git -C "$REPO" worktree add --detach "$WT" "$BASE" >"$LOGS/worktree.log" 2>&1 \
    || { cat "$LOGS/worktree.log"; stop "worktree add failed"; }
cd "$WT" || stop "cannot enter $WT"

MERGES=()
for REF in "$@"; do
    SHA=$(git rev-parse --short "$REF" 2>/dev/null) || stop "unknown ref $REF"
    if git merge --no-edit "$REF" >"$LOGS/merge-$SHA.log" 2>&1; then
        MERGES+=("$REF ($SHA): clean")
        continue
    fi
    CONFLICTS=$(git diff --name-only --diff-filter=U)
    [ -n "$CONFLICTS" ] || { cat "$LOGS/merge-$SHA.log"; stop "merge of $REF failed without conflicts"; }
    OTHER=()
    RESOLVED=()
    while IFS= read -r F; do
        if is_generated "$F"; then
            if git checkout --ours -- "$F" && git add -- "$F"; then RESOLVED+=("$F (ours)"); else OTHER+=("$F (generated, no ours side)"); fi
        elif [ "$F" = "$README" ]; then
            union_file "$F" >>"$LOGS/merge-$SHA.log"
            if grep -qE '^(<<<<<<<|>>>>>>>) ' "$F"; then OTHER+=("$F (union failed)"); else git add -- "$F"; RESOLVED+=("$F (union)"); fi
        elif [ "$F" = "$BASELINE" ]; then
            OTHER+=("$F (baseline: take the lower count per entry by hand)")
        else
            OTHER+=("$F")
        fi
    done <<<"$CONFLICTS"
    if [ ${#OTHER[@]} -gt 0 ]; then
        echo "merging $REF ($SHA) left conflicts this script does not resolve (merge left in progress):"
        printf '  %s\n' "${OTHER[@]}"
        [ ${#RESOLVED[@]} -gt 0 ] && printf '  resolved: %s\n' "${RESOLVED[@]}"
        stop "code conflict in $REF"
    fi
    git commit --no-edit -q || stop "commit of $REF's merge failed"
    MERGES+=("$REF ($SHA): conflicts resolved: ${RESOLVED[*]}")
done

python3 studio/context/seoul_plan.py >"$LOGS/regen_seoul.log" 2>&1
REGEN_SEOUL=$?
(cd studio/context && python3 district_plan.py "$LOGS/d.svg" DistrictPlan.luau) >"$LOGS/regen_district.log" 2>&1
REGEN_DISTRICT=$?
git add -- studio/context/SeoulPlan*.luau studio/context/DistrictPlan.luau \
    studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau
git diff --cached --quiet || git commit -q -m "precheck: regenerate SeoulPlan and DistrictPlan"
python3 studio/context/seoul_plan.py --check >"$LOGS/check.log" 2>&1
CHECK=$?
python3 studio/gates/run_suites.py --only seoul --only district >"$LOGS/suites.log" 2>&1
SUITES=$?

echo
echo "== PRECHECK SUMMARY (base $BASE, head $(git rev-parse --short HEAD))"
printf 'merge %s\n' "${MERGES[@]}"
echo "regen seoul_plan.py exit $REGEN_SEOUL ($(tail -1 "$LOGS/regen_seoul.log")); district_plan.py exit $REGEN_DISTRICT ($(grep -E 'checks (PASS|FAIL)' "$LOGS/regen_district.log" | tail -1))"
echo "check seoul_plan.py --check exit $CHECK ($(tail -1 "$LOGS/check.log"))"
echo "suites exit $SUITES: $(grep -E '^DONE ' "$LOGS/suites.log" || echo "no DONE line")"
# FAIL and WARN lines keep their own section prefix ("FAIL Towers: ...", "WARN seoul_site: ..."); each is tagged with
# where it came from: [check] seoul_plan.py --check, [district] district_plan.py, [<suite>] a failing suite's tail.
python3 - "$LOGS/check.log" "$LOGS/regen_district.log" "$LOGS/suites.log" <<'PY'
import re, sys
FW = re.compile(r"^\s*(FAIL|WARN)\b")
SUITE = re.compile(r"^(PASS|FAIL) (\S+)")
check, district, suites = sys.argv[1:]
out = []
for tag, path in (("check", check), ("district", district)):
    out += [f"  [{tag}] {l.strip()}" for l in open(path, encoding="utf-8", errors="replace") if FW.match(l)]
suite, fails = None, []
for l in open(suites, encoding="utf-8", errors="replace"):
    m = SUITE.match(l)
    if m:
        suite = m.group(2)
        if m.group(1) == "FAIL":
            fails.append(suite)
    elif FW.match(l):
        out.append(f"  [{suite}] {l.strip()}")
print("failing suites: " + (", ".join(fails) if fails else "none"))
print("FAIL/WARN lines:" + ("" if out else " none"))
for l in out:
    print(l)
PY
git diff --quiet "$BASE" HEAD -- "$BASELINE" \
    || echo "NOTE the merged refs change $BASELINE (their commits; this script never writes it)"
finish 0
