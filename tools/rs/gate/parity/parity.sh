#!/bin/zsh
# The fast gate's parity harness (docs/ops/rules.md "The fast gate": a full and an incremental run at the same sha give
# byte-identical output). At <sha>, in a detached worktree of <repo> it makes, it runs:
#   (a) the Python gate, studio/gates/tests/code_quality_test.py, as the sha has it;
#   (b) the Rust gate with --full (no cache);
#   (c) the Rust gate incremental, warm from a Rust run at <prev-sha> in the same worktree (the shared cache);
# each as the gate and as --dump-analyze, and with --with-rebaseline also --rebaseline, each rebaseline in a fresh
# worktree of its own (a rebaseline writes the baseline; nothing here restores it). It compares stdout, stderr, the
# exit code, the dump and the written baseline byte for byte, pairwise. A difference is a FAIL; one made only of the
# machine pool's wait lines or analyze batch fallback NOTEs (timing, not counts) is a FAIL marked so, never ignored.
#
#   tools/rs/gate/parity/parity.sh [--keep] [--with-rebaseline] [--bin <code_quality>] [--python-gate <file>] \
#       <repo> <prev-sha> <sha> <outdir>
#
# <repo>: any folder of the repo holding both shas. <outdir>: a new folder for the logs; per run it gets
# <run>.out, <run>.err, <run>.code (and <run>.dump.json, <run>.baseline.json); the summary is <outdir>/parity.txt.
# The worktrees are <outdir>/wt (and wt-<run> for rebaselines), removed at the end unless --keep. --bin defaults to
# tools/rs/target/release/code_quality beside this script (build it first: cargo build --release -p gate).
# --python-gate runs that Python gate file read-only in place of the sha's own (python_gate.zsh: its source fed on
# stdin, its __file__ inside the worktree), for a fixture repo that has no copy of the gate. Heavy: run it as its own background job with a log; it
# takes slots of the machine pool like any gate run. Every exit ends on a DONE line: `DONE exit 0` (every comparison
# PASS), `DONE exit 1` (a FAIL, or a worktree step that failed) or `DONE exit 2` (a usage error).

emulate -L zsh
setopt pipe_fail no_unset

here=${0:A:h}

# Stops early with a reason on stderr; the run still ends on its DONE line.
stop() { print -u2 -r -- "parity: $1"; print -r -- "DONE exit $2"; exit $2 }
bin=$here/../../target/release/code_quality
python_gate=""
keep=0
with_rebaseline=0
while (( $# > 4 )); do
  case $1 in
    --keep) keep=1; shift ;;
    --with-rebaseline) with_rebaseline=1; shift ;;
    --bin) bin=${2:A}; shift 2 ;;
    --python-gate) python_gate=${2:A}; shift 2 ;;
    *) stop "unknown option $1" 2 ;;
  esac
done
(( $# == 4 )) || stop "usage: parity.sh [options] <repo> <prev-sha> <sha> <outdir>" 2
repo=${1:A}; prev=$2; sha=$3; outdir=${4:A}
[[ -x $bin ]] || stop "no gate binary at $bin" 2
[[ -e $outdir ]] && stop "$outdir exists; give a new folder" 2
mkdir -p $outdir || stop "$outdir not made" 2
summary=$outdir/parity.txt
fails=0
worktrees=()

# Lines that may differ between runs without a count differing: the pool's waits and the batch fallback notes.
timing='^(waiting for lock |lock taken$|waiting for the multi-slot lock |NOTE analyze batch of )'

say() { print -r -- "$*" | tee -a $summary }

add_worktree() {  # <dir> <sha>
  git -C $repo worktree add -q --detach $1 $2 || { say "FAIL worktree $1 at $2"; stop "worktree not added" 1 }
  worktrees+=($1)
}

source $here/python_gate.zsh

# The Python gate with arguments, in the current folder (a worktree).
python_run() {
  if [[ -n $python_gate ]]; then
    python_gate_run $python_gate "$@"
  else
    python3 studio/gates/tests/code_quality_test.py "$@"
  fi
}

# run <name> <python|rust> <args...>: stdout, stderr and the exit code to <outdir>/<name>.*; a dump goes to
# <outdir>/dump.json (one path for every run, so the "wrote" line matches) and is moved to <name>.dump.json.
run() {
  local name=$1 kind=$2; shift 2
  print -r -- "parity: $name" >&2
  if [[ $kind == python ]]; then
    python_run "$@" > $outdir/$name.out 2> $outdir/$name.err
  else
    $bin "$@" > $outdir/$name.out 2> $outdir/$name.err
  fi
  print -r -- $? > $outdir/$name.code
  [[ -e $outdir/dump.json ]] && mv $outdir/dump.json $outdir/$name.dump.json
  return 0
}

compare() {  # <a> <b> <ext>
  local a=$outdir/$1.$3 b=$outdir/$2.$3
  if cmp -s $a $b; then
    say "PASS $3 $1 == $2"
    return
  fi
  (( fails++ ))
  local only_timing=1 line
  while IFS= read -r line; do
    [[ $line == [\<\>]\ * ]] || continue
    [[ ${line[3,-1]} =~ $timing ]] || only_timing=0
  done < <(diff $a $b)
  if (( only_timing )) && [[ $3 == out ]]; then
    say "FAIL $3 $1 != $2 (only pool-wait or batch-fallback lines differ: timing, not counts)"
  else
    say "FAIL $3 $1 != $2"
  fi
  diff $a $b | head -40 | sed 's/^/  /' | tee -a $summary
}

say "parity: repo $repo, prev $prev, sha $sha, bin $bin, python ${python_gate:-the sha's own}"
wt=$outdir/wt
add_worktree $wt $prev
cd $wt || stop "no worktree $wt" 1
run warm rust
say "warm run at $prev exited $(<$outdir/warm.code)"
git -C $wt checkout -q --detach $sha || { say "FAIL checkout $sha"; stop "checkout failed" 1 }
dump=$outdir/dump.json
run incr-dump rust --dump-analyze $dump
run incr rust
run full rust --full
run full-dump rust --full --dump-analyze $dump
run py python
run py-dump python --dump-analyze $dump
for pair in "py full" "py incr" "full incr"; do
  for ext in out err code; do compare ${=pair} $ext; done
done
for pair in "py-dump full-dump" "py-dump incr-dump" "full-dump incr-dump"; do
  for ext in out err code dump.json; do compare ${=pair} $ext; done
done

if (( with_rebaseline )); then
  for spec in "py-rebase python" "full-rebase rust --full" "incr-rebase rust"; do
    parts=(${=spec}); name=${parts[1]}
    add_worktree $outdir/wt-$name $sha
    cd $outdir/wt-$name || stop "no worktree $outdir/wt-$name" 1
    run $name ${parts[2]} ${parts[3,-1]} --rebaseline
    cp studio/gates/code_quality_baseline.json $outdir/$name.baseline.json
  done
  for pair in "py-rebase full-rebase" "py-rebase incr-rebase" "full-rebase incr-rebase"; do
    for ext in out err code baseline.json; do compare ${=pair} $ext; done
  done
fi

cd $outdir
if (( ! keep )); then
  for w in $worktrees; do git -C $repo worktree remove --force $w; done
fi
say "parity: $(grep -c '^PASS' $summary) PASS, $fails FAIL"
print -r -- "DONE exit $(( fails > 0 ))" | tee -a $summary
exit $(( fails > 0 ))
