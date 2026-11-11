#!/bin/zsh
# The director's Rojo serves, the main auto-pull and served checkout moves (docs/ops/rojo.md explains the rules).
#   places.sh serve <port>...   start a serve per port (34872 also starts the main auto-pull), verify each answers
#                               200 and pins its own placeId; then the user presses Connect in each place
#   places.sh move <port> <sha> run the folder check and the project-file check; on a pass, detach the checkout
#                               at <sha> and verify the serve answers; on a fail, print why and move nothing
#   places.sh status            every serve and the auto-pull: pid, HTTP code, checkout HEAD
#   places.sh stop              stop every serve and the auto-pull (close-up only, docs/PAUSE.md)
# The PORTS table is the one source for port, checkout and placeId.
set -u
MAIN=${0:A:h:h:h}
ROOT=${MAIN:h}
LOGS=/private/tmp/moonlight-director
mkdir -p $LOGS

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
  local dels=$(git -C $d diff --name-only --diff-filter=D $old $new | wc -l | tr -d ' ')
  [[ $dels != 0 ]] && echo "deletes $dels: run the Source-size check (docs/ops/rojo.md 'Rojo quirks') and remove stale duplicates"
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
case $cmd in serve|move|status|stop) $cmd "$@";; *) sed -n 2,9p $0;; esac
