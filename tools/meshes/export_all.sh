#!/bin/zsh
# Re-exports every cosmetics batch into a fresh out root, each upload folder listing what earlier folders already upload.
# usage: tools/meshes/export_all.sh <out root> <specs.json> [first batch]; run from the repo root
# (the upload folders go to $MOONLIGHT_UPLOADS/cosmetics-<batch>; $MOONLIGHT_UPLOADS defaults to $MOONLIGHT_ROOT/uploads, and
# $MOONLIGHT_ROOT, the folder holding the checkouts, defaults to the main checkout's parent; the Blender app is
# $TABLEMESHES_BLENDER, by default the macOS app)
O=$1
S=$2
: ${MOONLIGHT_ROOT:=$(cd "$(git rev-parse --path-format=absolute --git-common-dir)/../.." && pwd)}
U=${MOONLIGHT_UPLOADS:-$MOONLIGHT_ROOT/uploads}
B=${TABLEMESHES_BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}
done_dirs=()
START=${3:-vip}  # the first batch to export; earlier batches count as already uploaded
started=0
run() {
  local name=$1 items=$2
  if [[ $started == 0 && $name != $START ]]; then done_dirs+=($U/cosmetics-$name); return; fi
  started=1
  local up=()
  for d in $done_dirs; do up+=(--uploaded $d); done
  $B --background --factory-startup --python-exit-code 1 --python tools/meshes/build.py -- --items $items --specs $S --out $O/$name \
    --export --ids tools/meshes/ids.json --upload $U/cosmetics-$name $up > $O/$name.log 2>&1
  local rc=$?
  grep -E "Traceback|Error|reimport_ok False|AssertionError" $O/$name.log | head -5
  if (( rc != 0 )); then
    print -u2 -- "FAILED $name exit=$rc (see $O/$name.log)"
    exit $rc
  fi
  if ! grep -qx DONE "$O/$name.log" || grep -q 'reimport_ok False' "$O/$name.log" || [[ ! -s "$U/cosmetics-$name/upload_list.tsv" ]]; then
    print -u2 -- "FAILED $name incomplete export (see $O/$name.log)"
    exit 1
  fi
  echo "DONE $name exit=$rc"
  done_dirs+=($U/cosmetics-$name)
}
mkdir -p $O || exit $?
run vip gold_moon_chopsticks,gold_moon_cup,vip_crescent_pin,midnight_velvet_scarf
run premium gold_leaf_plate,obsidian_chopsticks,jade_tongs,moon_halo,starlight_shades,aurora_scarf,neon_fan,holo_lightstick,lantern_umbrella
run shop-chopsticks chopsticks_bangjja_brass,chopsticks_lacquer,chopsticks_red_lacquer,chopsticks_titanium_2100
run shop-cup cup_brass_soju,cup_onggi_shot,cup_smoke_glass_soju,cup_crystal_tumbler,cup_celadon_makgeolli,cup_gold_rim_coupe
run shop-tongs tongs_copper,tongs_gilt,tongs_moonstone,tongs_titanium
run shop-plate plate_bangjja_brass,plate_black_stoneware,plate_celadon
run shop-pin pin_brass_moon,pin_crescent_enamel,pin_hexa,pin_unbroken
run shop-neck neck_scarf_ivory,neck_scarf_oxblood,neck_scarf_royal_blue,neck_scarf_signal_red,neck_scarf_teal,neck_black_chain,neck_pearl_strand
run shop-head head_black_cap,head_charcoal_beret,head_chefs_toque,head_club_visor,head_dj_headset
run shop-face face_hexa_mask,face_round_tinted,face_shield_shades_2100
run shop-pocket pocket_umbra_square
run shop-hand hand_brass_fan,hand_terrace_umbrella,hand_unbroken_lightstick
run new head_gat_2100,chopsticks_najeon,pocket_norigae_charm,hand_mugunghwa_bouquet
if (( ! started )); then
  print -u2 -- "Unknown first batch: $START"
  exit 1
fi
echo ALLDONE
