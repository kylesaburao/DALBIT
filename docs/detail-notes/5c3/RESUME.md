# b2 resume note (2026-10-30)

b2 has HANDED THE PLACE TO b3 (5d). b2 gets a slot back for the joints and item 26 swap.

## Done
- **5j live**, rows 46f6ec9.
- **5c3 live**, built from main 2286ee3: 50,279 parts, swapped in.
  - Rows on main at 0fc6008: building.sums 50774 / 911578918, vertical-slice.sums 538 / 371746808.
  - Backups deleted.
  - Locks PASS: 5,741/5,741; context 8,794/8,794.
- **Clearances** on the main floor read as designed:
  - core to void reads 19.5, where the vase plinth and the vitrine meet the probe;
  - the water probe hits the SeokDeck in the channel, by design;
  - the terrace vents clear the full spread by 0.40;
  - the kitchen leaf touches the pass at x 34.8 without overlapping.
- **Walk gate** (Play, HoldOpen on all 7 doors): the MenuBox fix (231113e) is applied in the place. 20 of 317 targets still fail:
  - 19 pass at radius minus 0.5 (G1-class).
  - The 20th is the east-wing table pair at (223.5, 82.5), a chair aisle built 6.43 wide. It passes at radius 2.
  - 9 failed on the old Building too: DJ front, the standing-table lanes, the lower west rooms and the club stool.
  - The new ones are the restroom aisles, the lounge lane (12.45 built) and that east-wing aisle.
  - **Record them as G1-class in DECISIONS.**
- **Joints**, refined gate (5c3-gate, merged): 444 in Studio, equal to the offline mock.
- **Brief 08 item 26** (on 5c3 at fe1bc59, NOT on main): the restroom blade and the MenuBox are removed. The z-fighting fix and the coplanar check are with the gate agent.
- **Captures** are in the session tool-results:
  - stair guard joint: blob-1793381644260;
  - VIP strip corner: blob-1793381548267;
  - hall and moon: blob-1793381666949;
  - north dining: blob-1793381668772;
  - terrace: blob-1793381670440;
  - the user's view: blob-1793381675798.
  - All are under /Users/kyle/.claude/projects/-Users-kyle-Desktop-k-bbq-roblox-5c2/3429d6c0-d70e-4251-a8ca-49ce7756dbf8/tool-results/.

## Next
1. The gate agent (ab78bac7607d761c1) is on branch 5c3-joints:
   - drive the 444 to 0, or to classes each with an EXEMPT entry or a DECISIONS row (5j-17 onward);
   - add the coplanar (z-fighting) check with a Kit tolerance;
   - fix the core-door reveal and lobby z-fighting.
   Merge it into 5c3 and run the mock and the tests.
2. Add DECISIONS rows: the walk gate's G1-class list and the MenuBox finding. Update the README and DECISIONS counts (the mock gives 50,271 parts and 385 lights after item 26; recheck after the joints work).
3. Merge 5c3 into main. Ask b3 [fdc998] for a slot. Rebuild from main (it carries 5d if merged), then:
   - diff;
   - swap (back up to Building_Pre5c3b);
   - re-gate: joints with the coplanar check, locks, and the walk gate;
   - capture the fixed core-door reveal from the hall;
   - rows;
   - delete the backup;
   - hand the place back to b3;
   - report 5j plus 5c3 to the director (uds:/tmp/cc-socks/94026.sock).
4. End-review notes: north room 4's east bay has no room light; the fin overhang; the exit-sign styles; I10 is built twice.
