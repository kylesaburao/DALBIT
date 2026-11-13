# Brief 66: the junction storey's facade at near view (b7's design, for b6's build)

**Status: a design for the user to accept.** Nothing here is built. The artifact the user judges is
`docs/detail-notes/66/facade-detail.html`; once accepted it is the spec and the build matches it piece for piece
(`docs/ops/rules.md` "Building in the place"). This note is what b6 builds from, in `tools/rs/seoul-facades` as one
package (`game/junction/`).

**One set of numbers.** Every piece is a row of the table embedded in the artifact (`DATA.pieces`; the page's Export
section prints it as JSON with each piece's class, element key, finish, shape, centre, size and turn, and the constants
`K` they were made from). The drawing, the counts in this note and the checks in section 8 all come from that table.
Where this note and the table disagree, the table governs.

## 0. Findings that change the brief's wording

1. **The glazing bays are the study's mullion bays, not post bays.** The oracle harness run over the accepted study
   (`tools/rs/seoul-facades/oracle/harness.js`) gives 54 bronze mullions on J's face (html 849 and 850, pitch 32) and
   32 posts on block 2's outline (html 843 and 844, pitch 60). The posts stand 25 outside J's face, free in the ring;
   nothing can be glazed to them. The move plan's "46 bays, about 32 apart" is right and its "posts" are the study's
   mullions. This design glazes the 46 mullion bays, puts the beads and inner posts on the mullions, and gives the 32
   ring posts a shoe and a cap. Open question 1.
2. **The mullions are fixed study pieces too.** The brief's fixed list names the posts, braces, ring, roof, eave and
   lip. The 54 mullions (2.4 wide, 3.4 deep, 2,001 to 2,092) are study pieces of J and stay at their places and
   sizes as well.
3. **The `Junction` keep-out is the building's plate, grown by 0 (b6's ruling).** As coded it was J's whole prism
   (`keep/mod.rs`, `Junction::solid`), which would hold every piece here. b6 narrows it to the plate on Kit's
   building frame, 2,000 to 2,092. The upper deck's edge band is flush with the plate's edge (b6's implementer
   confirmed it: `Structure.edgeBand` runs inward from the edge by `Kit.Detail.RECESS`), so nothing of the building
   stands outside the plate. **The 2.0 between the plate's edge and the trimmers' near faces is this design's own
   value**, a shadow gap round the building, not a keep-out clearance.
4. **No wedges.** `game/layers.rs` rejects a detail part that is a wedge. Every piece here is a box, an upright
   cylinder or a cylinder along a face's normal.
5. **24 of the 32 roof posts stand in block 2's sloping band**, not on the slab: the study's band (html 825) lifts
   toward the corners and reaches 13 inside block 2's outline, and the posts stand 5 inside it. A corner post's foot
   is 12 to 14 under the band's top. The shoes follow the band (section 3, `rpshoe`).
6. **The design leads with the detailed option: 2,336 parts built now and 139 net in the court's phase, 2,475
   against about 2,400.** The lean alternative, 1,608, is open question 10 with what it drops.

**Order of work.** (1) b7-64-detail lands on main: it carries `game/layers.rs`, `game/played.rs` and the detail
pass this package builds on. (2) b6 narrows the `Junction` keep-out (item 3) and appends the six `DetailLayer`
classes of section 6. (3) b6 builds `game/junction/` from the accepted artifact's table. (4) The doorways wait for the
court's phase.

**Not in this design.** Answer 7 also names a walk among the ring's planting and updraft edges on the band. Both
belong to the court's and ring's phase with the doorways; nothing here builds or blocks them.

## 1. Frame and faces

**The J frame** (the table's frame): x is the plate's east (the study's block 2 local +x), z is the plate's south
(block 2 local +z), y is studs above the street, and the origin is on GUST's axis. The study's frame is
`rot2([x, z], 60 degrees)` (html line 80); `lower/place.rs` takes it to the plan.

J's outline is `offset(chamferRect(495, 385, 0.15), -30)`. Its faces, in the study's edge order, with u measured
along the face from its first corner:

| Edge | Face | Kind | Length | Bays | Bay |
|---|---|---|---|---|---|
| 0 | E | main | 244.647 | 8 | 30.581 |
| 1 | NE | chamfer | 56.818 | 2 | 28.409 |
| 2 | N | main | 354.647 | 11 | 32.241 |
| 3 | NW | chamfer | 56.818 | 2 | 28.409 |
| 4 | W | main | 244.647 | 8 | 30.581 |
| 5 | SW | chamfer | 56.818 | 2 | 28.409 |
| 6 | S | main | 354.647 | 11 | 32.241 |
| 7 | SE | chamfer | 56.818 | 2 | 28.409 |

North, south, east and west are the plate's own sides (README section 2), as in the move plan. The plate in this
frame: x -68 to 172, north -134 to 106, 2,000 to 2,092.

**Depth** is measured from J's face (the study's line): plus is out toward the ring, minus is in toward the court.

## 2. The section through J's face

The study's fixed pieces set the section:

| Fixed piece | Depth | Levels |
|---|---|---|
| Mullion (html 850) | -1.1 to +2.3 | 2,001 to 2,092 |
| Mid ring (html 846) | 0 to +3.6 | 2,045 to 2,048 |
| Mid ring's light line (html 847) | +3.6 to +4.2 | 2,046.1 to 2,046.9 |
| X braces (html 854, 855), main faces | +0.2 to +2.6 | 2,003 to 2,090 on their centre lines |
| Brace light lines (html 856, 857) | +2.6 to +3.4 | 2 short of each bar end |
| Roof posts (html 844) | on block 2's line, 25 outside J's face | 2,001 to 2,091 |

**The glass: 0.4 thick, from -0.6 to -0.2, one flat plane on each face.** Its outside face is 0.4 behind the braces'
backs and clear of the face plane at 0, where the mid ring's back stands.

**For gust-sky's rain carriers: how far each piece stands proud of the glass's outside face (-0.2).**

| Piece | Outer face | Proud of the glass |
|---|---|---|
| Sub-mullions, transoms, corner closers (new) | 0.0 | 0.2 |
| Kerb (new) | +0.1 | 0.3 |
| Kerb joints (new) | +0.12 | 0.32 |
| Brace gusset plates (new, main faces) | +1.9 | 2.1 |
| Head (new) and mullions (study) | +2.3 | 2.5 |
| X braces (study, main faces) | +2.6 | 2.8 |
| Brace pins (new, main faces) | +2.9 | 3.1 |
| Brace light lines (study) | +3.4 | 3.6 |
| Mid ring (study) | +3.6 | 3.8 |
| Mid ring's light line (study) | +4.2 | 4.4 |
| Doorway screens and ring canopy (court phase) | +10.0 | 10.2 |

The study's own pieces are the proud ones. The new frame stands 0.2 outside the glass and carries its depth on the
court side. The beads stand only on the court side. The head and kerb are at the glass's top and bottom edges.

**Tiers** (the same on every face): tier 1 from the kerb's top at 2,002.5 to the transom at 2,031.4 (28.9 tall);
tier 2 from 2,032.6 to the mid ring at 2,045 (12.4); tier 3 from 2,048 to the upper transom at 2,068.4 (20.4); tier 4
from 2,069.6 to the head at 2,090 (20.4). The lower transom is centred on the main floor's level, 2,032, so a guest
standing on the main floor (eye about 2,037) looks out through tier 2, a clear band with no frame across it. The upper
transom halves the 42 between the mid ring and the head.

**Four tiers, where the move plan's section 5 said three** ("panes about 8 wide in three tiers", 30 parts a bay).
Between the study's mullions four equal panes come to 6.45 to 6.86 wide, and a pane from the mid ring to the head
would be 42 tall: a slot. The upper transom makes it two panes of 20.4. It is one of the drops in open question 10.

## 3. Pieces built now: the bays and the nodes (1,924)

Finishes are `Kit.SeoulTowers.Finish` entries. Each piece takes the finish of the study piece it details (the study's
"bronze" lowers to `TowerSteel`, its posts to `TowerAccentMetalGust`, `lower/finish.rs`). Layers are section 6's.
"Touch" is the collide flag; "Shadow" the cast-shadow flag.

| Class | What and where (the rule by which it repeats) | Size and depth | Finish | Layer | Touch | Shadow | A bay | Total |
|---|---|---|---|---|---|---|---|---|
| `pane` | Four columns by four tiers in every bay. A pane fits its opening exactly: flank to sub-mullion, sub-mullion to sub-mullion, kerb or transom to transom or head. None passes through a frame | 0.4 thick, -0.6 to -0.2. Main faces: 6.86 wide (N, S), 6.45 (E, W), 0.1 less in a bay at a corner; chamfers 4.81 (at the corner), 6.60, 6.60 and 5.20 | `TowerClearGlass` (new) | `FacadePane` | yes | no | 16 | 736 |
| `sub` | Three sub-mullions a bay, 2,002.5 to 2,090, running behind the mid ring and through the transoms. Main faces: placed so the four panes are equal. Chamfer faces: at the bay's middle and 7.4 either side, leaving 14.0 clear either side of the middle one's line, so either chamfer bay takes a doorway without moving a frame | 0.8 wide, -1.6 to 0.0 | `TowerSteel` | `FacadeFrame` | no | yes | 3 | 138 |
| `transom` | One a bay between the mullions' flanks, 2,031.4 to 2,032.6 | 1.2 high, -2.0 to 0.0 | `TowerSteel` | `FacadeFrame` | no | yes | 1 | 46 |
| `ringtransom` | One a bay behind the mid ring, 2,045 to 2,048, against the ring's back face | 3 high, -2.0 to 0.0 | `TowerSteel` | `FacadeFrame` | no | yes | 1 | 46 |
| `transom3` | One a bay between the mullions' flanks, 2,068.4 to 2,069.6 | 1.2 high, -2.0 to 0.0 | `TowerSteel` | `FacadeFrame` | no | yes | 1 | 46 |
| `head` | One a bay under the roof slab, 2,090 to 2,092, between the mullions' flanks, the mullion's own depth | -1.1 to +2.3 | `TowerSteel` | `FacadeFrame` | no | yes | 1 | 46 |
| `kerb` | One a bay on the slab, 2,001 to 2,002.5, between the mullions' flanks (at a corner it starts 0.6 past the flank, inside the drum) | 1.5 high, -4.6 to +0.1 | `TowerConcrete` | `FacadeKerb` | yes | yes | 1 | 46 |
| `kjoint` | Nine a bay: inset strips through `game::strips` on each sub-mullion's line, so the kerb reads as stones one pane long. One on the kerb's court face and one on its ring face, each the kerb's height less the set at each end; one on its top from the court edge to 0.1 short of the sub-mullion's foot | 0.2 wide, sunk 0.15, proud by `Kit.Detail.COPLANAR_SET` | `TowerJoint` | `JointStrip` (existing) | no | no | 9 | 414 |
| `kreturn` | Two at each corner, one on each face: the kerb's court side carried on past the corner mullion to 1.0 beyond the corner's line, behind both corner mullions. The two faces' returns lap, and with the drum they leave no open slab inside the corner and seat the corner post's collar | 2,001 to 2,002.5, -4.6 to -1.7, 2.8 long | `TowerConcrete` | `FacadeKerb` | yes | yes | | 16 |
| `bead` | Two a bay, one against each mullion flank on the court side of the glass, 2,002.5 to 2,090 | 0.4 wide, -1.1 to -0.6 | `TowerSteel` | `FacadeFrame` | no | no | 2 | 92 |
| `closer` | Two at each corner, one on each face: a sub-mullion's section between the corner mullion's flank and the first pane. The first pane starts 0.4 past the flank, because the other face's corner mullion crosses that 0.4 | 0.4 wide, -1.6 to 0.0, 2,002.5 to 2,090 | `TowerSteel` | `FacadeFrame` | no | yes | | 16 |
| `drum` | One at each of J's eight corners, centred on the corner: an upright stone cylinder that, with the two kerb returns, closes the kerb round the two crossing corner mullions | diameter 6.8, 2,001 to 2,002.5 | `TowerConcrete` | `FacadeKerb` | yes | yes | | 8 |
| `cshoe`, `cpost`, `ccap` | One of each at every corner, 3.6 in from the corner along its bisector: a steel collar seated on the drum, kerbs and returns (2,002.5 to 2,003), a round oak post (to 2,087.4) and a steel cap (to 2,088) under the corner line's beam or stub. Upright cylinders | collar and cap diameter 2.7, post 2.4 | `TowerSteel`, `TowerOak`, `TowerSteel` | `FacadeFrame`, `FacadeTimber`, `FacadeFrame` | yes, yes, no | yes | | 8, 8, 8 |
| `shoe` | One behind each of the 38 mullions that is not at a corner, on the slab between the two kerbs' ends | 2.4 wide, -4.8 to -1.1, 2,001 to 2,003 | `TowerSteel` | `FacadeFrame` | yes | yes | | 38 |
| `inpost` | One oak inner post on each shoe, against the mullion's court face, 2,003 to 2,087.4 | 1.6 wide, -4.1 to -1.1 | `TowerOak` | `FacadeTimber` | yes | yes | | 38 |
| `cap` | One on each inner post, under its beam or stub, 2,087.4 to 2,088 | 2.4 wide, -4.8 to -1.1 | `TowerSteel` | `FacadeFrame` | no | yes | | 38 |
| `gusset` | Main faces only. One at each bar end (8 a face): 5 wide, reaching 1.4 behind the bar's end and 3.6 along it, 5.5 high from the slab or down from the roof. One where each X crosses (2 a face): 12 wide by 8 high about 2,046.5, showing 2.5 above and below the mid ring. All in the bars' mid plane | 1.0 thick, +0.9 to +1.9 | `TowerSteel` | `FacadeNode` | yes | yes | | 40 |
| `pin` | Main faces only. One through each bar end and its gusset (8 a face), 0.9 along the bar from its end: a cylinder along the face's normal | diameter 1.0, +0.2 to +2.9 | `TowerSteel` | `FacadeNode` | no | no | | 32 |
| `rpshoe` | One at the foot of each of the 32 roof posts, centred on the post. It stands on what its post stands in: from the lowest point under its footprint to 0.8 over the highest. 8 posts stand on the slab (the middle three of N and S, the middle one of E and W); 8 stand where block 2's band (html 825) has risen to about 2,003; the 16 at the corners stand 12 to 14 deep in it. Each shoe's levels are `DATA.shoeSeats` | 4.4 square; high: 0.8 on the slab; 1.36, 1.52 or 1.66 on the band at about 2,003; 2.18, 2.25, 2.39 or 2.40 at the corners | `TowerAccentMetalGust` | `FacadeNode` | yes | yes | | 32 |
| `rpcap` | One at the head of each roof post. The study's post stops at 2,091, a stud under the roof slab; the cap closes it | 4.4 square, 2,090.6 to 2,092 | `TowerAccentMetalGust` | `FacadeNode` | no | yes | | 32 |

**What a player meets.** From the ring: a jointed stone kerb line 0.3 proud of the glass, the study's mullions coming
to the ground in front of it, the braces landing on gusset plates with a pin, the roof posts on titanium shoes. From
the court: a jointed stone kerb 1.5 high and 4.7 deep in front of the glass all round the court (a step up to the
glass; open question 5), a steel shoe at each mullion with an oak post rising from it to a steel cap, a stepped oak
bracket and an oak beam, a round oak post at each corner, and slim sub-mullions and transoms 1 to 1.4 proud of the
glass. Kerb, drums, shoes, collars, inner and corner posts, panes, bottom gussets and post shoes collide; nothing
above reach does.

## 4. Pieces built now: the court's ceiling (412) and its lights (64)

The ceiling hangs from the roof slab's underside at 2,092 over the court only. Its grain follows the building: a
trimmer rings the plate, and every main-face mullion carries a beam from the facade to the trimmer. It is built to the
restaurant soffit's kind of detail (`Raft.soffit` and `Raft.soffitLights`: oak members at a close pitch, glow strips
against the slab in the gaps, hidden carriers lighting down), at the court's scale: the ceiling is 86 above the
court's floor and 55 above a guest's eye on the main floor, so the members are 1.6 to 4 across, not the soffit's
slats.

| Class | What and where | Size | Finish | Layer | Shadow | Total |
|---|---|---|---|---|---|---|
| `trimmer` | Four beams on lines 4 outside the plate's edges (near face 2.0 clear of the plate). North at n 110 and south at n -138 run J's width, each end square and 5.2 clear of the nearest face; west at x -72 and east at x 176 run between them | 4 wide, 2,087 to 2,092; 424.6, 384.9, 248 and 248 long | `TowerOak` | `FacadeTimber` | yes | 4 |
| `beam` | One on each mullion line of a main face, from the head's court face to the trimmer's centre line. N and S: all 12 lines. W and E: the 8 lines that fall between the north and south trimmers. A beam on a corner mullion's line starts 2.7 back, where it clears the chamfer by 1.6, and bears on the corner post | 3 wide, 2,088 to 2,092; N 51.4, S 23.4, W 144.4, E 40.4 long (corner lines 2.7 less) | `TowerOak` | `FacadeTimber` | yes | 40 |
| `bracket` | Two under each beam where it leaves its inner post, on the 34 main-face posts: a stepped corbel, as the study's brackets step under GUST's eaves. The upper arm runs from the cap's court face, 2,086.8 to 2,088; the lower from the post's court face, 2,085.8 to 2,086.8 | upper 2.0 wide, -8.8 to -4.8; lower 1.6 wide, -6.3 to -4.1 | `TowerOak` | `FacadeTimber` | yes | 68 |
| `stub` | One on each chamfer's middle inner post, square to the chamfer (a box 3 wide, 3.7 long), and a round one (diameter 3) on the two corner posts no beam reaches, where the E and W faces meet the north chamfers. 2,088 to 2,092 | | `TowerOak` | `FacadeTimber` | yes | 6 |
| `rafter` | Every 4 from each main face to the trimmer, parallel to the face, the first 4 from J's face line. One part each, running across the beams, ends square and 1.6 clear of the faces. N 12, S 5, W 35, E 9 | 1.6 square, 2,090.4 to 2,092; 233 to 432 long | `TowerOak` | `FacadeTimber` | yes | 61 |
| `glow` | Recessed: against the slab, 1.4 up inside the gap between two rafters, in every fourth gap (the first, fifth, ninth gap from the face), one strip in each bay between beams, 0.1 clear of the beams' sides; in the W and E zones also between the outer beams and the trimmers. N 33, S 11, W 80, E 17 | 0.4 wide, 0.2 thick, 2,091.8 to 2,092; 12 to 29 long | `TowerGlow` | `FacadeCove` | no | 141 |
| `cove` | Recessed: one a bay on the head's court face, from the lip to the roof slab, 0.3 back from the lip's face, between the beams: the low warm line round the ceiling's edge, hidden from below by the lip | 2,090.4 to 2,092, -1.3 to -1.1 | `TowerGlow` | `FacadeCove` | no | 46 |
| `covelip` | One a bay on the head's court face at its foot, under the cove: the reveal's lower edge | 2,090 to 2,090.4, -1.6 to -1.1 | `TowerSteel` | `FacadeFrame` | no | 46 |

**The glow strips and the cove are `TowerGlow`** (`Kit.Palette.Glow`, the house's low-value Neon, 128 106 82), as
the restaurant's soffit lines are `P.Glow`. The palette keeps that finish for recessed diffusers, and both are
recessed: the strips sit 1.4 above the rafters' undersides inside their gaps, and the cove sits behind a steel lip.
They are lines of hidden light that never read as a light source. `TowerHanji`,
the study's full-value warm, is the option in open question 7.

None collides. The roof slab's own underside (`TowerGiwa`) shows dark between the rafters.

**Beams and rafters are one part each along their length**, as the restaurant's own soffit slats are (one part 240
long, `Raft.soffit`). Cutting the rafters at every beam would add about 480 parts and change nothing a player sees;
it is named in open question 10 and not drawn.

**Hidden light.** `kit:Soffit` (`Kit.Light.Soffit`: a SurfaceLight on the Bottom face, brightness 0.6, range 52), on
the beams' undersides, one for about every 40 of a beam's length, evenly spaced: N 12, S 12, W 32, E 8, 64 in all.
Their places are `DATA.lights`. The kind exists in Kit and is used by the stadium, but no Rust tower package emits it
yet: `Soffit` names no light kind in `tools/rs/seoul-facades/src` on main or on b7-64-detail, where the kinds are the
four `Garden*` ones. Open question 6.

## 5. Element keys

Proposed names; b6 maps them onto its `ElementId` scheme. One element per face and per ceiling strip, so one face's
or strip's fingerprint changes alone.

| Key | Parts | By class |
|---|---|---|
| `junction.bay.N`, `.S` | 423 each | pane 176, sub 33, transom 11, ringtransom 11, transom3 11, head 11, kerb 11, kjoint 99, bead 22, closer 2, kreturn 2, shoe 10, inpost 10, cap 10, drum 1, cshoe 1, cpost 1, ccap 1 |
| `junction.bay.E`, `.W` | 309 each | pane 128, sub 24, transom 8, ringtransom 8, transom3 8, head 8, kerb 8, kjoint 72, bead 16, closer 2, kreturn 2, shoe 7, inpost 7, cap 7, drum 1, cshoe 1, cpost 1, ccap 1 |
| `junction.bay.NE`, `.NW`, `.SW`, `.SE` | 81 each | pane 32, sub 6, transom 2, ringtransom 2, transom3 2, head 2, kerb 2, kjoint 18, bead 4, closer 2, kreturn 2, shoe 1, inpost 1, cap 1, drum 1, cshoe 1, cpost 1, ccap 1 |
| `junction.braces.N`, `.S`, `.E`, `.W` | 18 each | gusset 10, pin 8 |
| `junction.posts.N`, `.S` | 14 each | rpshoe 7, rpcap 7 |
| `junction.posts.E`, `.W` | 10 each | rpshoe 5, rpcap 5 |
| `junction.posts.NE`, `.NW`, `.SW`, `.SE` | 4 each | rpshoe 2, rpcap 2 |
| `junction.ceiling.N` | 100 | cove 11, covelip 11, trimmer 1, beam 12, bracket 20, rafter 12, glow 33; 12 lights |
| `junction.ceiling.S` | 71 | cove 11, covelip 11, trimmer 1, beam 12, bracket 20, rafter 5, glow 11; 12 lights |
| `junction.ceiling.W` | 155 | cove 8, covelip 8, trimmer 1, beam 8, bracket 14, rafter 35, glow 80, stub 1; 32 lights |
| `junction.ceiling.E` | 65 | cove 8, covelip 8, trimmer 1, beam 8, bracket 14, rafter 9, glow 17; 8 lights |
| `junction.ceiling.NE` | 6 | cove 2, covelip 2, stub 2 |
| `junction.ceiling.NW`, `.SW`, `.SE` | 5 each | cove 2, covelip 2, stub 1 |
| `junction.door.NW`, `.SW`, `.SE` (court phase) | 50 each, in place of 15 | section 9 |
| `junction.door.NE` (court phase) | 49, in place of 15 | section 9: d-bar 22 and d-canopy 3, where the others have 24 and 2 |

A face's key holds the drum and corner post at its first corner (the study's edge order). A stub is keyed to the face
whose post it stands on.

## 6. Layers, coplanar faces and contacts

- **Proposed `DetailLayer` classes, appended after `LintelStrip`** so no existing class's step changes:
  `FacadePane`, `FacadeFrame`, `FacadeKerb`, `FacadeTimber`, `FacadeNode`, `FacadeCove`. The kerb's joints use the
  existing `JointStrip`.
- **What counts as coplanar.** `towers.coplanar` and the layer rule pair only faces that face the same way in one
  plane (`checks/coplanar.rs`: "Back to back ... never counts"; `layers.rs` reads only faces with
  `fb.normal.dot(n) >= NORMAL_DOT`). The many face-to-face contacts here are back to back and never count: bead on
  pane, pane on kerb, transom or head, shoe between kerb ends, beam on the head's court face, cove on the head, cap
  under beam.
- **Same-way faces of different finishes, checked.** The generator tests every pair of pieces of different finish for
  faces within `Kit.Detail.COPLANAR_TOL` of one plane, facing the same way and overlapping by more than the sliver.
  The only hits are the 16 drum and corner mullion undersides at 2,001 on the slab (below). No other pair shares a
  plane: a shoe or cap stands 0.2 beyond the kerb's court face and 0.7 beyond the inner post's; a kerb joint stands
  the set proud of its kerb's face and the set inside each of its edges; pieces of different finish that end on one
  level (kerb and shoe on the slab, beam and head at the roof) stand side by side and do not overlap.
- **Solids of different finishes, checked.** None overlap except the accepted list.
- **The checks' accepted list (b6), each with its reason:**
  1. *The eight corner drums over the feet of the 16 corner mullions.* The study crosses two mullions at every
     corner; a kerb cut exactly round two crossing boxes needs wedges, which the layers reject. The drum (stone)
     holds the lowest 1.5 of each mullion (steel). Their undersides share the slab's plane at 2,001; the layer rule
     steps the drum's end (a cylinder's end steps along its axis). This hides part of a study piece: open question 2.
  2. *24 roof post shoes in block 2's band.* The study's posts stand in the sloping band; a square shoe on a slope has
     its uphill part under the band's surface (titanium in giwa), by 0.6 to 1.6.
  3. *Kerb joints in their kerbs.* An inset strip is sunk 0.15 into its host by `game::strips`' own contract.
- **Same-finish overlaps** (steel in steel, oak in oak, stone in stone) are used freely, as the study does: bar ends
  in gussets, sub-mullions through transoms, rafters through beams, kerb ends in drums, corner closers against the
  other face's corner mullion.

## 7. Keep-outs each class reads, show rows nearby, and what is replaced

| Classes | Keep-outs read | Show rows near |
|---|---|---|
| All bay classes, `gusset`, `pin` | `Junction` (the plate, grown by 0: section 0 item 3); the planting of the ring (b6's trees and b7's `garden_fit` soil rings and shrubs) on the ring side | None. The mid ring's line (html 847) and the brace lines (856, 857) are `TowerLine` but are not played (`show/play.rs` plays only the roof lip, html 841, on GUST's junction). No new piece covers either: the gussets stay behind +1.9 and the pins end 0.1 short of the brace lines |
| `rpshoe`, `rpcap` | The ring's planting; T6's rafter ends and their lane (`game/trim/rafters.rs`, under the eave from about +6 outward of block 2's line); the eave's inner end, 2 inside block 2's line from 2,090 | The roof lip (html 841), 11 or more outside block 2's line. The caps stop 2.8 inside the line: 0.8 clear of the eave's inner end and 13.8 from the lip, against `SHOW_CLEAR` 0.5 |
| Ceiling classes | `Junction` (the plate, grown by 0; the trimmers' near faces are 2.0 from its edge, the design's own gap) | None |
| Doorway classes | As the bays; plus the ring's planting and walk in the lane, and the roof posts (15.1 clear of every opening) | None |

**Nothing of the lip ring or any show element changes.** b6 confirms from the built rows.

**Replaced:** only the study's warm prism (html 836), lowered today as eight hollow Neon panels
(`game/ground/stops.rs` `JUNCTION_WHY`, `is_junction_glow`; `game/ground/check.rs`). The 736 panes stand in their
place, 0.2 to 0.6 behind J's face. Every other study piece of J keeps its place and size. GUST's `SkyFloor` lobby
and shell retire separately (move plan F4).

## 8. Checks run on the table

Run by the generator over every piece (boxes by separating axes; cylinders as their boxes). The generator is a
scratch script, not in the repo; the artifact's embedded table is its output and the thing to check against:

- **Solids of different finishes overlapping:** none, built now or with the doorways in, except section 6's accepted
  list. Upright cylinders are tested as cylinders. The check's fixed set is J's own study pieces (mullions, ring,
  braces, their lines, posts).
- **Same-way coplanar faces of different finishes:** only the 16 drum and corner mullion undersides (section 6).
- **The corners:** every sampled point of each collar's footprint stands on stone (drum, kerb or return), and no
  point inside a corner within both faces' kerb depth is open slab.
- **The plate:** no new piece enters x -68 to 172, north -134 to 106. The nearest are the trimmers, 2.0 clear.
- **The ring's trees** (the study's 46 blobs, as ellipsoids): no bay or ceiling piece meets one. Six roof post
  shoes stand inside a blob, as their posts already do in the study.
- **Block 2's band** (the study's own triangles from the harness's run): read under every roof post's shoe; no other
  new piece stands within its 13 of block 2's outline. The NE doorway's screen and canopy stop
  short of one and clear it by 0.72 (section 9).
- **Counts:** the tables above are the table's own class counts.
- **Not checked here:** the built rows (b6's planting and b7's `garden_fit` parts as built, the slab's exact top on
  the 6% of the main faces where b6 measured it not flat), `towers.coplanar` itself, and the look in Roblox. The
  artifact was viewed rendered in a headless browser, every view and at phone width; it is a three.js drawing, not Roblox's renderer, so F8 and the
  clear finish are judged in the test place.

## 9. The doorways (the court's phase; 199 pieces in place of 60, 139 net)

One on each chamfer face, 14 wide by 12 high, level with the slab, at a quarter point of the face: the middle of one
of its two bays, clear of every mullion (no brace stands on a chamfer). The bay is the one whose lane the ring's
trees leave clearest:

| Chamfer | Bay | Centre along the face | Trees | Roof posts |
|---|---|---|---|---|
| NE | the north half (bay 1) | 42.61 | A blob of radius 10.5, centred 14.3 to one side and 17.2 out, would overlap a full canopy's end by 5.7 (the other bay is worse, 13.6). Decided (c), brief 66 answer 20: that side's screen and canopy stop short, and nothing of the doorway is nearer the blob than 0.72. The blob still reaches 3.2 over the lane's edge, about 17 out | 15.1 clear |
| NW | the north half (bay 0) | 14.20 | 7.9 clear | 15.1 clear |
| SW | the south half (bay 1) | 42.61 | 20.1 clear | 15.1 clear |
| SE | the east half (bay 1) | 42.61 | 1.6 clear | 15.1 clear |

The design is the portal accepted for SKY GATE's terrace stops (brief 64 item 23: portal, two lit leaves, tteulsal
side screens, oak canopy), fitted to a chamfer bay. u is measured from the bay's middle, c:

| Class | What | Size and place | Finish | Layer | Touch | Shadow | A doorway |
|---|---|---|---|---|---|---|---|
| `d-head` | The door head across the bay | flank to flank, 2,013 to 2,014.2, -2.0 to 0.0 | `TowerSteel` | `FacadeFrame` | no | yes | 1 |
| `d-leaf` | A lit leaf in each outer column, in the glass's plane: the door's two leaves, slid open | 4.8 and 5.2 wide, 2,002.5 to 2,012.2, -0.6 to -0.2 | `TowerHanji` | `FacadePane` | yes | no | 2 |
| `d-leafline` | A light line over each leaf | as its leaf, 2,012.2 to 2,013 | `TowerLine` | `FacadePane` | no | no | 2 |
| `d-bar` | Two tteulsal screens square to the face on the ring side, at c -8.4 and c +8.4: six uprights 1.6 apart from +0.8, and six levels 2 apart from 2,003 | 0.4 square; uprights 2,001 to 2,014.2; levels +0.4 to +8.8 | `TowerSteel` | `FacadeNode` | yes | yes | 24 |
| `d-post` | Each screen's end post | 1.0 square, +8.8 to +9.8, 2,001 to 2,014.2 | `TowerSteel` | `FacadeNode` | yes | yes | 2 |
| `d-canopy` | An oak canopy each side at 2,014.2. The ring one sits on the two screens. The court one bears 0.4 on the door head's top, meets the sub-mullions' court faces and sits on two brackets | 18.8 wide, 0.8 thick; +0.4 to +9.8 over the ring, -8.0 to -1.6 over the court | `TowerOak` | `FacadeTimber` | no | yes | 2 |
| `d-bracket` | Two oak brackets under the court canopy on the jambs' lines (c -7.4 and c +7.4), against the door head's court face | 0.8 wide, 2,013 to 2,014.2, -5.0 to -2.0 | `TowerOak` | `FacadeTimber` | no | yes | 2 |
| `d-canopyline` | A light line on the ring canopy's front edge | 18.4 wide, 0.6 high, +9.8 to +10.0 | `TowerLine` | `FacadeCove` | no | no | 1 |
| `d-thresh` | A stone threshold across the opening | 14 wide, 2,001 to 2,001.2, -4.6 to +0.1 | `TowerConcrete` | `FacadeKerb` | yes | no | 1 |
| `d-pane` | In place of the bay's four tier 1 panes: four panes from the door head to the transom | 2,014.2 to 2,031.4 | `TowerClearGlass` | `FacadePane` | yes | no | 4 |
| `d-sub` | In place of the middle sub-mullion: the same from the door head up | 2,014.2 to 2,090 | `TowerSteel` | `FacadeFrame` | no | yes | 1 |
| `d-kerb`, `d-kjoint` | In place of the bay's kerb and its 9 joints: two kerb stubs either side of the opening, each with 3 joints on its jamb sub-mullion's line | as the kerb | `TowerConcrete`, `TowerJoint` | `FacadeKerb`, `JointStrip` | yes, no | yes, no | 2 and 6 |

**The NE doorway's short side (question 8, decided (c)).** A screen whose end post would come within 0.5 of a ring
tree's blob steps back by whole uprights (1.6 each) until it clears. Only the NE doorway's screen on its high-u side
(the tree's side, c +8.4) does: it stops two uprights short. Its rows against the other seven screens':

| Piece | A full screen | The NE doorway's short side |
|---|---|---|
| `d-bar` uprights | six, at +0.8 to +8.8 | four, at +0.8 to +5.6 |
| `d-bar` levels | six, +0.4 to +8.8 (8.4 long) | six, +0.4 to +5.6 (5.2 long) |
| `d-post` | +8.8 to +9.8 | +5.6 to +6.6 |
| `d-canopy`, ring side | one part, c -9.4 to c +9.4, +0.4 to +9.8 | two parts: c -9.4 to c +7.0 (the jamb's line), +0.4 to +9.8; and c +7.0 to c +9.4 over the short screen, +0.4 to +6.6 |
| `d-canopyline` | c -9.2 to c +9.2 (18.4 long) | c -9.2 to c +6.8 (16 long) |

So the NE doorway has 22 `d-bar` and 3 `d-canopy`: 49 pieces. The class totals are `d-bar` 94 and `d-canopy` 9.

A doorway is otherwise 50 pieces in place of 15 (4 panes, 1 sub-mullion, 1 kerb, 9 joints). The two outer sub-mullions are the
jambs and do not move. The leaves and lines stay in the glass's plane, so each face's glass is still one plane.
gust-sky's rain skips the doorway bays, so the screens and canopy standing 10 proud of the glass cross no carrier.

## 10. The new clear finish

One new entry in `Kit.SeoulTowers.Finish`, proposed name `TowerClearGlass`. It must not be Glass material (F8). Three
candidates; the user decides from a test-place look both ways (the building seen through J from the ring, and J seen
from inside the restaurant through the building's own glass).

| | Material | Colour | Transparency | Reflectance | Why |
|---|---|---|---|---|---|
| A, smoked | SmoothPlastic | 23, 28, 35 (`TowerGlass`'s) | 0.75 | 0.12 | One family with the tower's own glass, and it hides the court's bare slab a little. It darkens the building from the ring and the city from the court |
| **B, clear (recommended)** | SmoothPlastic | 169, 196, 204 (`TowerGuardGlass`'s) | 0.85 | 0.1 | The towers' existing pale glass colour. The building reads plainly from the ring and the frames carry the facade. If F8 leaves the panes undrawn from inside the restaurant, the least changes between that view and the court's. It is clearer than the guard glass it takes its colour from (0.68) |
| C, warm | SmoothPlastic | 243, 194, 139 (`TowerWarm`'s) | 0.88 | 0.05 | A trace of the study's warm storey from far off. It tints the city amber from the court, and the tint vanishes wherever F8 leaves a pane undrawn |

**F8 and the frames.** From inside the restaurant J's panes may not draw at all. The design does not rely on them:
the artifact's "J's panes drawn" switch shows that view with every pane removed. What carries the facade there is
the 2.4 mullions with their 1.6 oak inner posts every 28 to 32, the 0.8 sub-mullions every 7 or so, the transoms at
2,032 and 2,069, the mid ring with its inner transom, the oak beams, brackets and rafters overhead and the low warm
lines at the head and between the rafters.

## 11. Open questions for the user

These ten are the artifact's "What the user is asked", word for word (both are written from one list). Finish
names are `Kit.SeoulTowers.Finish` entries; the lean alternative is this branch's commit d2dd0fdfe plus the 16 kerb
returns, the 46 cove lips and the doorways' 8 court brackets, with the NE doorway's short side. Question 8 is decided.

1. **Which pieces are "the posts".** The study's 32 posts stand on block 2's outline, 25 outside J's face. J's face is divided by the study's 54 mullions into 46 bays of 28.4, 30.6 and 32.2. This design glazes the mullion bays, puts the beads and oak inner posts on the mullions, and gives the ring posts a shoe and a cap. 24 of the 32 ring posts stand in block 2's sloping band, up to 14 deep at the corners, so their shoes sit on the slope. Options: (a) as drawn; (b) no shoes or caps on the ring posts (64 fewer); (c) shoes only on the 8 posts that stand on the slab (24 fewer). Recommended: (a).
2. **The corner drums hide part of a study piece.** At each of J's eight corners the study crosses two mullions. A round stone drum, with a kerb return behind the mullions on each face, closes the kerb round them and leaves no open slab; the drum buries the lowest 1.5 of those 16 mullions' feet. Options: (a) as drawn; (b) no drum: the kerbs and returns stop at the mullions' flanks, the feet show to the slab, and small open notches stay between them on the ring side. Recommended: (a).
3. **The clear finish.** A smoked, B clear or C warm. Recommended: B, after the test-place look both ways.
4. **Oak on the court side.** Each mullion gets an oak inner post that carries an oak ceiling beam on a stepped bracket, so the court reads as a timber hall inside a steel and glass wall, and from the restaurant the facade is warm. Options: (a) oak; (b) the same pieces in TowerSteel. Recommended: (a).
5. **The kerb round the court.** It is a stone plinth 1.5 high and 4.7 deep in front of the glass all round the court, and it collides, so a player steps up onto it to reach the glass. The panes collide too. Options: (a) as drawn; (b) a low kerb 0.5 high, the same depth; (c) as drawn but only the panes collide. Recommended: (a); the court's phase lays its floor against it.
6. **The ceiling's hidden light.** Kit.Light.Soffit on the beams, 64 in all. That kind is not used in the Rust towers yet, and its range of 52 lights the ceiling and the facade's upper half but not the court floor 91 below. Options: (a) as drawn; (b) one a beam (40); (c) none until the court's phase. Recommended: (a); the court's phase lights the garden.
7. **The warm lines.** A cove line at the head (46 strips, set back behind a steel lip) and glow strips against the slab between the rafters (141, 1.4 up inside the rafters' gaps). They are recessed lines of hidden light, not lit rooms, so they are drawn in TowerGlow, the house's low-value glow that the restaurant's own soffit lines use, which never reads as a light source. Options: (a) both in TowerGlow, as drawn; (b) both in TowerHanji, the study's full-value warm, which keeps more of the study's warm storey at night but reads as a light source and may blow out to white (the test place judges it); (c) the cove only; (d) neither. Recommended: (a).
8. **The NE doorway and its tree.** Decided: (c) (brief 66 answer 20). Both NE bays have a study tree whose blob reaches the lane; in the better bay a full screen and canopy would overlap it by 5.66. So the screen on the tree's side stops 2 uprights short, its end post 6.6 out from the face where the other side's is 9.8, and the ring canopy over that side stops with it. Nothing of the doorway is nearer the blob than 0.72. The study's planting is as drawn. The options were: (a) build whole and walk under the crown; (b) move that one tree; (c) stop that side's screen and canopy short of the blob.
9. **The doorways' side screens stand on the ring side.** SKY GATE's accepted portal screens its approach the same way. The rain skips the doorway bays, so this is the look alone. Options: (a) as drawn; (b) screens on the court side instead. Recommended: (a).
10. **Detailed or lean.** As drawn the design is 2,475 parts against about 2,400 (2,336 now, 139 net for the doorways). The lean alternative is 1,608 (1,457 now, 151 net). It drops, each on its own: the upper transom and its panes (230), the kerb's joints (414), the corner posts, collars, caps and round stubs (26), the beam brackets (68) and the glow strips (141). With the upper transom the panes stand in four tiers, where the move plan said three: without it the upper panes are 42 tall and under 7 wide. The move plan estimated 800 parts for the ceiling; it is 412 as drawn and 201 lean, because a beam or rafter is one part its full length, as the restaurant's own soffit slats are. Cutting the rafters at every beam would add about 480 parts and change nothing seen. Recommended: detailed, as drawn.

## 12. For b6 and gust-sky

- **b6's package test redoes section 8's checks.** The generator that ran them is a scratch script, not in the repo,
  so they cannot be rerun from it: the test asserts, from the built rows, no overlap of different finishes outside
  section 6's accepted list (upright cylinders as cylinders), no same-way coplanar faces of different finishes
  outside it, nothing in the plate, each collar seated and each corner closed, and the class counts
  of section 5.
- **b6:** section 0 (the keep-out, the order of work); section 6 (the layers to append, the accepted list); section 7
  (confirm no show row changes; confirm the planting's built parts stay clear of the kerb, which reaches +0.12 with
  its joints, and of the gussets at +1.9).
- **gust-sky:** section 2's table. The glass is one plane a face, 0.4 thick, outside face 0.2 behind J's face line.
  The new frame is 0.2 proud; the study's own mullions, braces and ring are 2.5 to 4.4 proud and do not move. The
  doorway bays' screens are 10.2 proud, in bays the rain skips.
