#!/bin/zsh
# Makes the parity fixture: a small git repo at <dir> (which must not exist) with the real repo's tool configs and
# Roblox definitions, and its commits, then prints their shas as `prev`, `sha`, `lint` and `down` lines:
#   prev: a clean strict tree (a require by name, a chain to a sibling, a string require, a mirror symlink, an
#         excluded tests folder), and its baseline, written by the Python gate's own --rebaseline;
#   sha:  (on prev) Types' exported field changes type (its dependents' counts rise with no edit of their own), a
#         non-strict new file with a literal access and a StyLua hunk, a file that doesn't parse, a computed require
#         luau-lsp can't resolve, and Chain deleted (STALE);
#   lint: (on sha) a file with selene warnings, so the totals carry selene counts;
#   down: (on prev, branch `down`) a clean new file and Chain deleted, so --rebaseline writes the baseline (ADDED,
#         REMOVED, RATCHET DOWN ONLY).
# The Python gate is taken from <ref>, a commit of the real repo from before the switch deleted it (671063080, the
# acceptance's base, has it): its code_quality_test.py and the machine_lock.py it imports are written with `git show`
# into <dir>.python-gate/ (which must not exist either), and the last line prints that copy as `python-gate <path>`.
# Nothing reads the live tree's Python gate. Then, each pair a run of its own (the copy is only read, fed on stdin):
#   P=<the python-gate path>
#   tools/rs/gate/parity/parity.sh --python-gate $P <dir> <prev> <sha> <out1>
#   tools/rs/gate/parity/parity.sh --python-gate $P <dir> <sha> <lint> <out2>
#   tools/rs/gate/parity/parity.sh --with-rebaseline --python-gate $P <dir> <prev> <down> <out3>
#   tools/rs/gate/parity/fixture.sh <ref> <dir>

emulate -L zsh
setopt err_exit no_unset

# The Python gate's files at <ref>, by their repo paths.
PYTHON_GATE=studio/gates/tests/code_quality_test.py
PYTHON_LOCK=studio/gates/machine_lock.py
GATE_COPY_SUFFIX=.python-gate

here=${0:A:h}
real=${here:h:h:h:h}
source $here/python_gate.zsh
(( $# == 2 )) || { print -u2 "fixture: usage: fixture.sh <ref> <dir>"; exit 2 }
ref=$1
dir=${2:A}
copy=$dir$GATE_COPY_SUFFIX
[[ -e $dir ]] && { print -u2 "fixture: $dir exists"; exit 2 }
[[ -e $copy ]] && { print -u2 "fixture: $copy exists"; exit 2 }
for f in $PYTHON_GATE $PYTHON_LOCK; do
  git -C $real cat-file -e $ref:$f 2>/dev/null || { print -u2 "fixture: $ref has no $f"; exit 2 }
  mkdir -p $copy/${f:h}
  git -C $real show $ref:$f > $copy/$f
done
mkdir -p $dir/studio/src/tests $dir/studio/mirror $dir/studio/gates/tests $dir/tools/luau
for f in selene.toml moonlight.yml roblox.yml stylua.toml tools/luau/globalTypes.None.d.luau; do
  cp $real/$f $dir/$f
done
cd $dir
print -r -- '{"name": "Fixture", "tree": {"$className": "DataModel", "ReplicatedStorage": {"$className": "ReplicatedStorage", "Src": {"$path": "studio/src"}, "Mirror": {"$path": "studio/mirror"}}}}' > default.project.json
print -r -- '/cache/' > .gitignore
print -n -- $'--!strict\nreturn { x = 1 }\n' > studio/src/Types.luau
print -n -- $'--!strict\nlocal T = require(script.Parent.Types)\nlocal v: number = T.x\nreturn v\n' > studio/src/User.luau
print -n -- $'--!strict\nlocal U = require(script.Parent.User)\nreturn U\n' > studio/src/Chain.luau
print -n -- $'--!strict\nlocal T = require("./Types")\nlocal v: number = T.x\nreturn v\n' > studio/src/Str.luau
print -n -- $'local skipped = 1\n' > studio/src/tests/Skip.luau
ln -s ../src/Types.luau studio/mirror/Types.luau
print -r -- "keep" > studio/gates/tests/.keep
git init -q
gitc() { git -c user.name=gate-fixture -c user.email=gate-fixture@invalid -c commit.gpgsign=false "$@" }
gitc add -A
gitc commit -qm "fixture: a clean tree"
python_gate_run $copy/$PYTHON_GATE --rebaseline > rebaseline.log 2>&1
gitc add studio/gates
gitc commit -qm "fixture: its baseline, by the gate's --rebaseline"
rm rebaseline.log
prev=$(git rev-parse HEAD)
print -n -- $'--!strict\nreturn { x = "text" }\n' > studio/src/Types.luau
print -n -- $'local x=1\nlocal y = x:GetAttribute("A")\nreturn y\n' > studio/src/Lone.luau
print -n -- $'local = \n' > studio/src/Bad.luau
print -n -- $'--!strict\nlocal N = { T = "Types" }\nlocal T = require(script.Parent:WaitForChild(N.T))\nreturn T\n' > studio/src/Dyn.luau
gitc rm -q studio/src/Chain.luau
gitc add -A
gitc commit -qm "fixture: a dependency's type changes, new files, a parse error, a deletion"
sha=$(git rev-parse HEAD)
print -n -- $'local unused = 1\nwait(1)\n' > studio/src/Old.luau
gitc add -A
gitc commit -qm "fixture: selene warnings (an unused local, a deprecated global)"
lint=$(git rev-parse HEAD)
git checkout -q -b down $prev
print -n -- $'--!strict\nreturn 2\n' > studio/src/Fresh.luau
gitc rm -q studio/src/Chain.luau
gitc add -A
gitc commit -qm "fixture: a clean new file and a deletion (a rebaseline writes)"
print -r -- "prev $prev"
print -r -- "sha $sha"
print -r -- "lint $lint"
print -r -- "down $(git rev-parse HEAD)"
print -r -- "python-gate $copy/$PYTHON_GATE"
