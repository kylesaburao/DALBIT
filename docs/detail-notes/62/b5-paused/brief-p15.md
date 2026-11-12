# Brief: Roof P15, the skin

Worktree `/Users/kyle/Documents/MOONLIGHT/k-bbq-roblox-b5r-p15`, branch `b5r-62-p15` (on the Roof train: P8 to P14 are
in). Common rules: `docs/detail-notes/62/b5-paused/pkg-common.md`. Spec: `docs/detail-notes/62/rust-roof.md`: P15's row in section 9 (files
`seoul-roof/src/skin/{domain,lay,lap,corner,caps}.rs`, interface `skin_domain`, `skin_bay`), the node rows
`roof.skin_domain.l<k>`, `roof.skin_low/high.l<k>.b<bay>`, `roof.skin_cap.<T>`, `roof.skin_crown.main` (section 5),
decisions 3, 4, 5, 12 (section 2), rows S1 to S5 and F1, F2, F5 to F8 (section 6), the skin check ids (section 7), and
ruling 2 and 11 (section 10). The Python it replaces: `studio/context/seoul_roof_skin*.py` in the pinned ref
`S/b5/ref-roof` (read only).

Rules that bind:
- **Crest seams (decision 4, the user):** S's crease lines are cell edges only on the beak-bridge rays, at every inward
  step of every tower's outline, found exactly from `ShellData` (the window's beak bridges); never at every inner chain
  vertex, never by a curvature or bend threshold; the return's J bridge, the K-table sectors and the edge eases add none.
  If `seoul-roofshell` already finds creases another way (from S's breakpoints), filter to the beak-bridge rays and say
  so. **Each seam is a joint strip** (the director's Q13 B, brief 62 "Rust Production and Stadium decisions"): a thin
  strip along the crease where the plates meet, in that tower's own finish `Kit.SeoulTowers.Finish.TowerAccentMetal<T>`
  (`TowerAccentMetalNeedle`, `...Gust`, `...SkyGate`, through seoul-core's `K:` finish keys), no new Finish. Strip
  section: the Roof's existing joint section (`Kit.Detail.JOINT_SECTION` and `SEAM_W` or the skin's own joint values;
  pick the one the skin's head joints use and name it). **The per-tower switch** is a new Kit value
  `Kit.SeoulTowerKit.CREST_SEAM = { Needle = true, Gust = true, SkyGate = true }` (add it in `studio/build/Kit.luau`'s
  `Kit.SeoulTowerKit` block with a one-line comment citing brief 62's Q13; no Luau constructor reads it), read through
  the `kit` crate. Off means the plates still split at the crease and meet with no strip.
- **The named case:** SKY GATE's seat-line corner (plan (1530.8, -410); the 0.608 joint at (1528.05, -418.09), course
  85). Measure the head joint there after the crease split. If it doesn't close (the skin-head-joints rule's limit), stop
  and report the measured figure: it goes to the director.
- Skin before deck: the skin reads `structure`, `lattice` (P14's tiles) and `hub`, never the deck; it reserves
  `skin-inner` for the deck. Lift = `rise` over structure tops (decision 5) and over lattice + LIFT_THIN_MIN t +
  COPLANAR_SET (row S5).
- Oracle: the committed Roof skin rows on the page (`SeoulPlanRoof*.luau`, through `seoul_core::peers` or luaupage):
  counts per course and per bay, and the decomposition kinds (square stop, right wedge, taper, corner fan) on cells the
  rules don't change; everything a decision changes is an invariant (closure: every interior cell edge shared by two
  cells or a cell and a keep-out; decisions 3, 5, 12; no plate in `structure` or `lattice` past its clearance).
Crates: seoul-roof (and seoul-roofshell only if a crease query is missing: say so). Report the skin's timing (release,
CPU user+sys) beside the Python's.
