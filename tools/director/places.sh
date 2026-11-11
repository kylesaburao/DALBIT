#!/bin/zsh
# The director's Rojo serves, the main auto-pull and served checkout moves (docs/ops/rojo.md explains the rules).
#   places.sh serve <port>...   start a serve per port (34872 also starts the main auto-pull), verify each answers
#                               200 and pins its own placeId; then the user presses Connect in each place
#   places.sh move <port> <sha> run the folder check and the project-file check; on a pass, detach the checkout
#                               at <sha>, verify the serve answers, then run the disk side of the Source-size check
#                               (msizes, docs/ops/rojo.md "Rojo quirks"), which prints its TSV and the compare
#                               command for the place side; on a fail, print why and move nothing
#   places.sh status            every serve and the auto-pull: pid, HTTP code, checkout HEAD; the hold's line, if any
#   places.sh stop              stop every serve and the auto-pull (close-up only, docs/PAUSE.md)
#   places.sh hold <suite>... [--reason <text>] [--regen <tag>]
#                               set the machine-wide hold (docs/BUILDER.md "Heavy runs" item 3), replacing any: each
#                               name must match a suite as run_suites.py's --only matches; --regen is the tag
#                               seoul_plan.py's full run needs in SEOUL_REGEN while the hold lasts
#   places.sh hold --clear      end the hold
#   places.sh hold              print the hold's line
# The PORTS table is the one source for port, checkout and placeId. The hold file's path, keys and format are
# studio/gates/hold.py's; its HOLD_FILE_ENV overrides the path here as in every tool that reads it.
set -u
MAIN=${0:A:h:h:h}
ROOT=${MAIN:h}
LOGS=/private/tmp/moonlight-director
mkdir -p $LOGS
SIZES=msizes  # the Source-size check, on PATH (tools/rs/README.md "msizes")
SIZES_TSV=sizes  # its disk TSV in $LOGS: <this>-<port>-<short sha>.tsv
USAGE_LINES=2,18  # the header's command lines, printed for an unknown command

# hold.py's HOLD_FILE, HOLD_FILE_ENV and KEY_* names
HOLD_FILE_DEFAULT=/private/tmp/moonlight-hold.json
HOLD_FILE_ENV=MOONLIGHT_HOLD_FILE
HOLD=${(P)HOLD_FILE_ENV:-$HOLD_FILE_DEFAULT}
KEY_SUITES=suites KEY_USER=user KEY_WHERE=where KEY_REASON=reason KEY_SINCE=since KEY_REGEN=regen
HOLD_READER=(python3 -I $MAIN/studio/gates/hold.py)
SUITE_LISTER=(python3 studio/gates/run_suites.py --list)  # run in $MAIN: one `<name>: <command>` line per suite
HOLD_USAGE="usage: places.sh hold <suite>... [--reason <text>] [--regen <tag>] | hold --clear | hold"
NO_HOLD="no hold"
# Writes argv's hold atomically, a temp file beside it renamed over it. argv: the path, the suites key, the regeneration
# key, the suites' count, the suites, then key and value pairs; an empty regeneration tag is null.
HOLD_WRITER='
import json, os, sys, tempfile
path, suites_key, regen_key, count = sys.argv[1:5]
suites = sys.argv[5:5 + int(count)]
pairs = sys.argv[5 + int(count):]
hold = dict(zip(pairs[0::2], pairs[1::2]))
hold[suites_key] = suites
hold[regen_key] = hold[regen_key] or None
fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=os.path.basename(path) + ".")
with os.fdopen(fd, "w", encoding="utf-8") as f:
    json.dump(hold, f, indent=2)
    f.write("\n")
os.chmod(tmp, 0o644)
os.replace(tmp, path)
'

typeset -A DIR PLACE
DIR=(34872 k-bbq-roblox 34873 k-bbq-roblox-testplace2 34874 k-bbq-roblox-testplace 34875 k-bbq-roblox-testplace3
     34876 k-bbq-roblox-testplace4 34877 k-bbq-roblox-testplace5 34878 k-bbq-roblox-testplace6
     34879 k-bbq-roblox-testplace7 34880 k-bbq-roblox-testplace8)
PLACE=(34872 104997607967276 34873 72231162201649 34874 135283198056591 34875 115358272845375
       34876 132261704591630 34877 87187194299516 34878 108603495422362 34879 111075347620240
       34880 101926913549033)

code() { curl -s -o /dev/null -w '%{http_code}' localhost:$1/api/rojo }
project() { [[ $1 == 34872 ]] && echo default.project.json || echo testplace.project.json }

pin() {  # write testplace.project.json from default.project.json with this port's placeId
  local d=$ROOT/${DIR[$1]}
  python3 -I -c 'import json,sys; p=json.load(open(sys.argv[1])); p["servePlaceIds"]=[int(sys.argv[3])]; json.dump(p,open(sys.argv[2],"w"),indent=2)' \
    $d/default.project.json $d/testplace.project.json ${PLACE[$1]}
}

serve() {
  local p d
  for p in "$@"; do
    [[ -n ${DIR[$p]-} ]] || { echo "$p: unknown port"; continue }
    d=$ROOT/${DIR[$p]}
    if [[ $(code $p) == 200 ]]; then echo "$p: already serving"; continue; fi
    [[ $p != 34872 ]] && pin $p
    (cd $d && nohup rojo serve $(project $p) --port $p > $LOGS/rojo-$p.log 2>&1 & echo $! > $LOGS/rojo-$p.pid)
    if [[ $p == 34872 ]] && ! { [[ -f $LOGS/autopull.pid ]] && kill -0 $(<$LOGS/autopull.pid) 2>/dev/null }; then
      (cd $MAIN && nohup zsh -c 'while true; do git fetch -q origin main && git merge -q --ff-only origin/main; sleep 15; done' \
        > $LOGS/autopull.log 2>&1 & echo $! > $LOGS/autopull.pid)
    fi
  done
  sleep 3
  for p in "$@"; do
    [[ -n ${DIR[$p]-} ]] && echo "$p ${DIR[$p]}: http $(code $p), placeId ${PLACE[$p]}"
  done
}

move() {
  local p=$1 new=$2 d=$ROOT/${DIR[$1]} old bad
  [[ $p == 34872 ]] && { echo "34872 is main: it moves only by the auto-pull"; return 1 }
  git -C $d fetch -q origin
  new=$(git -C $d rev-parse --verify "$new^{commit}") || return 1
  old=$(git -C $d rev-parse HEAD)
  bad=$(git -C $d diff --name-only --no-renames --diff-filter=D $old $new | while IFS= read -r f; do
    [[ $f == */* ]] || continue  # a top-level file: the repo root never vanishes
    git -C $d cat-file -e "$new:${f:h}" 2>/dev/null || echo "VANISHES ${f:h}"; done | sort -u)
  [[ -n $bad ]] && { echo "$bad"; echo "NOT MOVED: a folder vanishes; plan a serve stop, move, restart and reconnect"; return 1 }
  git -C $d diff --quiet $old $new -- default.project.json || { echo "NOT MOVED: default.project.json changes; needs a serve restart and the user's yes"; return 1 }
  [[ -n $(git -C $d status --porcelain --untracked-files=no) ]] && { echo "NOT MOVED: uncommitted changes in $d"; return 1 }
  git -C $d checkout -q --detach $new && sleep 3
  echo "$p ${DIR[$p]}: ${old:0:9} -> ${new:0:9}, http $(code $p)"
  if [[ $(git -C $d rev-parse HEAD) == $new ]]; then
    sizes $p $d ${new:0:9}
  else
    echo "sizes: NOT RUN: $d is not at ${new:0:9}"
  fi
  return 0
}

sizes() {  # the Source-size check's disk side for port $1's checkout $2 at short sha $3; never fails the move
  command -v $SIZES > /dev/null || { echo "sizes: NOT RUN: $SIZES is not on PATH (tools/rs/README.md \"msizes\")"; return 0 }
  $SIZES disk --project $(project $1) --out $LOGS/$SIZES_TSV-$1-$3.tsv $2 || echo "sizes: NOT RUN: $SIZES disk failed, exit $?"
  return 0
}

status() {
  local p
  for p in ${(ko)DIR}; do
    [[ -f $LOGS/rojo-$p.pid ]] || continue
    echo "$p ${DIR[$p]}: pid $(<$LOGS/rojo-$p.pid), http $(code $p), HEAD $(git -C $ROOT/${DIR[$p]} rev-parse --short HEAD)"
  done
  if [[ -f $LOGS/autopull.pid ]]; then
    echo "autopull: pid $(<$LOGS/autopull.pid) $(kill -0 $(<$LOGS/autopull.pid) 2>/dev/null && echo up || echo down)"
  else
    echo "autopull: none"
  fi
  [[ -f $HOLD ]] && ${HOLD_READER[@]}
  return 0
}

hold() {  # set, clear or print the hold (the header's usage)
  (( $# )) || { if [[ -f $HOLD ]]; then ${HOLD_READER[@]}; else echo $NO_HOLD; fi; return }
  local reason="" regen="" clear=0 name
  local -a suites names unknown
  while (( $# )); do
    case $1 in
      --clear) clear=1 ;;
      --reason) (( $# > 1 )) || { echo $HOLD_USAGE; return 2 }; shift; reason=$1 ;;
      --regen) (( $# > 1 )) || { echo $HOLD_USAGE; return 2 }; shift; regen=$1 ;;
      -*) echo $HOLD_USAGE; return 2 ;;
      *) suites+=($1) ;;
    esac
    shift
  done
  if (( clear )); then
    (( $#suites )) || [[ -n $reason$regen ]] && { echo $HOLD_USAGE; return 2 }
    if [[ -f $HOLD ]]; then rm -f -- $HOLD; echo "hold cleared"; else echo $NO_HOLD; fi
    return 0
  fi
  names=(${(f)"$(cd $MAIN && ${SUITE_LISTER[@]} | cut -d: -f1)"})
  (( $#names )) || { echo "NOT HELD: run_suites.py --list in $MAIN listed no suites"; return 1 }
  for name in $suites; do
    (( ${names[(I)*$name*]} )) || unknown+=($name)
  done
  (( $#unknown )) && { echo "NOT HELD: no suite matches ${(j:, :)unknown}"; return 1 }
  local where=$(git rev-parse --show-toplevel 2>/dev/null || print -r -- $PWD)
  python3 -I -c $HOLD_WRITER $HOLD $KEY_SUITES $KEY_REGEN $#suites "${suites[@]}" $KEY_USER "$USER" \
    $KEY_WHERE "$where" $KEY_REASON "$reason" $KEY_SINCE "$(date -u +%Y-%m-%dT%H:%M:%SZ)" $KEY_REGEN "$regen" \
    || { echo "NOT HELD: $HOLD could not be written"; return 1 }
  ${HOLD_READER[@]}
}

stop() {
  local f
  for f in $LOGS/rojo-*.pid(N) $LOGS/autopull.pid(N); do
    # kill only a live serve or auto-pull: a pid file from an old session may name a reused pid
    if ps -p $(<$f) -o command= 2>/dev/null | grep -qE 'rojo serve|git fetch -q origin main|autopull'; then
      kill $(<$f); echo "stopped ${f:t:r}"
    fi
    rm -f -- $f
  done
  sleep 1; pgrep -fl 'rojo serve' || echo "no rojo serve running"
}

cmd=${1-status}; shift 2>/dev/null
case $cmd in serve|move|status|stop|hold) $cmd "$@";; *) sed -n ${USAGE_LINES}p $0;; esac
