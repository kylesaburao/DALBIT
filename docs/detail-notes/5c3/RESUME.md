# b2 resume note (2026-10-30)

b2 has HANDED THE PLACE BACK TO b3 after the 5c3 place run.

## Done
- **Live Building** built from main e73f08f (5c3 with items 25 to 29, the joints and coplanar work, and 5d up to b3's 9af82d2): 50,415 parts.
  - Rows on main at d703864: building.sums 51347 / 904244168; vertical-slice.sums 538 / 371746808, unchanged.
  - Backup Building_Pre5c3b deleted. Building_Pre5d is b3's.
- **Gates in Studio:**
  - joints: 0 offenders, 68 accepted;
  - coplanar: 0 open, 241 accepted by row, 270 untextured;
  - locks: 5,745/5,745, context 8,794;
  - walk: 20 of 317 short, the same G1-class list as 5c3-26.
- **Studio found 61 coplanar overlaps that the mock missed** (float32 at the probe and plane boundaries).
  - Fixed in f0a911f and e73f08f: the 1.5 tol probe, THRESHOLD_T over the inlay field, the west waist inset, and the sofa arm and living-wall clump accepts.
  - DECISIONS 5j-48. The place run, not the mock, is the final word on coplanar.
- **Captures** are in this session's tool-results (/Users/kyle/.claude/projects/-Users-kyle-Desktop-k-bbq-roblox-5c2/3429d6c0-d70e-4251-a8ca-49ce7756dbf8/tool-results/):
  - main core-door reveal: blob-1793387572399;
  - UMBRA clusters: blob-1793387602640;
  - library: blob-1793387607697;
  - HWA door open and shut: blob-1793387616547, blob-1793387646083;
  - ECLIPSE door open and shut: blob-1793387624130, blob-1793387647634;
  - the earlier stair rail angle and VIP LED corner (first 5c3 swap): blob-1793381644260, blob-1793381548267.

## Open
- The lower core-door reveal is too dark in Edit (ClockTime 17.65, no lobby light). Retake it in Play in a later slot.
- The angled divider panels have no capture yet.
- The UMBRA door leaves are dim when shut: the BookcaseSpot barely lifts them. Raising it is the user's call (a light value).
- 5o side task (the director's ask): joints and coplanar on b1's constructors.
  - Worktree /Users/kyle/Desktop/k-bbq-roblox-5o-gate (local branch 5o-gate, never pushed).
  - Harness: scratchpad h/gate5o.py <repo> own|skyline|traffic|lifts.
  - Interim findings are sent to b1, and its 5o-joints agent is applying them.
  - Next: merge origin/5o again and gate District, Shophouse and SkyGarden.
  - Mine to do: a `%.Person$` EXEMPT with its DECISIONS row, and fix the Traffic mock's PivotTo.
- End-review notes: north room 4's east bay has no light; the fin overhang; the exit-sign styles; I10 is built twice.
