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
3. **The `Junction` keep-out as coded is J's whole prism**, 2,000 to 2,092 (`keep/mod.rs`, `Junction::solid`). The
   court's ceiling, the kerb's court side, the inner posts and the doorways' court canopies all stand inside it.
   b6 either narrows the keep-out to the building's plate or admits the junction package's classes; this note does not
   assume which. Section 7.
4. **No wedges.** `game/layers.rs` (on branch b7-64-detail) rejects a detail part that is a wedge. Every piece here is
   a box, an upright cylinder or a cylinder along a face's normal.
5. **24 of the 32 roof posts stand in block 2's sloping band**, not on the slab: the study's band (html 825) lifts
   toward the corners and reaches 13 inside block 2's outline, and the posts stand 5 inside it. A corner post's foot
   is 12 to 14 under the band's top. The shoes follow the band (section 3, `rpshoe`).
6. **The part count came in under the estimate**: 1,395 built now and 144 more in the court's phase, 1,539 against
   about 2,400. Beams, rafters and trimmers are one long part each, so the ceiling is 155 parts, not 800. Open
   question 7 lists what the spare parts could buy.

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

**Tiers** (the same on every face): tier 1 from the kerb's top at 2,002.5 to the transom at 2,031.4; tier 2 from
2,032.6 to the mid ring at 2,045; tier 3 from 2,048 to the head at 2,090. The transom is centred on the main floor's
level, 2,032, so a guest standing on the main floor (eye about 2,037) looks out through tier 2, a clear band 12.4
tall with no frame across it.

## 3. Pieces built now: the bays and the nodes (1,240)

Finishes are `Kit.SeoulTowers.Finish` entries. Each piece takes the finish of the study piece it details (the study's
"bronze" lowers to `TowerSteel`, its posts to `TowerAccentMetalGust`, `lower/finish.rs`). Layers are proposed new
`DetailLayer` classes (section 6). "Touch" is the collide flag.

| Class | What and where (the rule by which it repeats) | Size and depth | Finish | Layer | Touch | A bay | Total |
|---|---|---|---|---|---|---|---|
| `pane` | Four columns by three tiers in every bay. A pane fits its opening exactly: flank to sub-mullion, sub-mullion to sub-mullion, kerb or transom to transom or head. None passes through a frame | 0.4 thick, -0.6 to -0.2. Main faces: 6.86 wide (N, S), 6.45 (E, W), 0.1 less in a bay at a corner; chamfers 4.81 (at the corner), 6.60, 6.60 and 5.20 | `TowerClear` (new) | `FacadePane` | yes | 12 | 552 |
| `sub` | Three sub-mullions a bay, 2,002.5 to 2,090, running behind the mid ring and through the transoms. Main faces: placed so the four panes are equal. Chamfer faces: at the bay's middle and 7.4 either side, leaving 14.0 clear either side of the middle one's line, so either chamfer bay takes a doorway without moving a frame | 0.8 wide, -1.6 to 0.0 | `TowerSteel` | `FacadeFrame` | no | 3 | 138 |
| `transom` | One a bay between the mullions' flanks, 2,031.4 to 2,032.6 | 1.2 high, -2.0 to 0.0 | `TowerSteel` | `FacadeFrame` | no | 1 | 46 |
| `ringtransom` | One a bay behind the mid ring, 2,045 to 2,048, against the ring's back face | 3 high, -2.0 to 0.0 | `TowerSteel` | `FacadeFrame` | no | 1 | 46 |
| `head` | One a bay under the roof slab, 2,090 to 2,092, between the mullions' flanks, the mullion's own depth | -1.1 to +2.3 | `TowerSteel` | `FacadeFrame` | no | 1 | 46 |
| `kerb` | One a bay on the slab, 2,001 to 2,002.5, between the mullions' flanks (at a corner it starts 0.6 past the flank, inside the drum) | 1.5 high, -4.6 to +0.1 | `TowerConcrete` | `FacadeKerb` | yes | 1 | 46 |
| `bead` | Two a bay, one against each mullion flank on the court side of the glass, 2,002.5 to 2,090 | 0.4 wide, -1.1 to -0.6 | `TowerSteel` | `FacadeFrame` | no | 2 | 92 |
| `closer` | Two at each corner, one on each face: a sub-mullion's section between the corner mullion's flank and the first pane. The first pane starts 0.4 past the flank, because the other face's corner mullion crosses that 0.4 | 0.4 wide, -1.6 to 0.0, 2,002.5 to 2,090 | `TowerSteel` | `FacadeFrame` | no | | 16 |
| `drum` | One at each of J's eight corners, centred on the corner: an upright stone cylinder that closes the kerb round the two crossing corner mullions | diameter 6.8, 2,001 to 2,002.5 | `TowerConcrete` | `FacadeKerb` | yes | | 8 |
| `shoe` | One behind each of the 38 mullions that is not at a corner, on the slab between the two kerbs' ends | 2.4 wide, -4.8 to -1.1, 2,001 to 2,003 | `TowerSteel` | `FacadeFrame` | yes | | 38 |
| `inpost` | One oak inner post on each shoe, against the mullion's court face, 2,003 to 2,087.4 | 1.6 wide, -4.1 to -1.1 | `TowerOak` | `FacadeTimber` | yes | | 38 |
| `cap` | One on each inner post, under its beam or stub, 2,087.4 to 2,088 | 2.4 wide, -4.8 to -1.1 | `TowerSteel` | `FacadeFrame` | no | | 38 |
| `gusset` | Main faces only. One at each bar end (8 a face): 5 wide, reaching 1.4 behind the bar's end and 3.6 along it, 5.5 high from the slab or down from the roof. One where each X crosses (2 a face): 12 wide by 8 high about 2,046.5, showing 2.5 above and below the mid ring. All in the bars' mid plane | 1.0 thick, +0.9 to +1.9 | `TowerSteel` | `FacadeNode` | yes | | 40 |
| `pin` | Main faces only. One through each bar end and its gusset (8 a face), 0.9 along the bar from its end: a cylinder along the face's normal | diameter 1.0, +0.2 to +2.9 | `TowerSteel` | `FacadeNode` | no | | 32 |
| `rpshoe` | One at the foot of each of the 32 roof posts, centred on the post. It stands on what its post stands in: from the lowest point under its footprint to 0.8 over the highest. 8 posts stand on the slab (the middle three of N and S, the middle one of E and W); 8 stand where block 2's band (html 825) has risen to about 2,003; the 16 at the corners stand 12 to 14 deep in it. Each shoe's levels are `DATA.shoeSeats` | 4.4 square; 0.8 high on the slab, 1.4 to 1.7 on the band at about 2,003, 2.2 to 2.4 at the corners | `TowerAccentMetalGust` | `FacadeNode` | yes | | 32 |
| `rpcap` | One at the head of each roof post. The study's post stops at 2,091, a stud under the roof slab; the cap closes it | 4.4 square, 2,090.6 to 2,092 | `TowerAccentMetalGust` | `FacadeNode` | no | | 32 |

Per face (element keys in section 5): N and S 264 each, E and W 192 each, each chamfer 48; the braces' nodes 18 a
main face; the roof posts' shoes and caps 14 (N, S), 10 (E, W) and 4 (each chamfer) by block 2's edges.

**What a player meets.** From the ring: a stone kerb line 0.3 proud of the glass, the study's mullions coming to the
ground in front of it, the braces landing on gusset plates with a pin, the roof posts on titanium shoes. From the
court: a kerb 1.5 high and 4 deep in front of the glass, a steel shoe at each mullion with an oak post rising from it
to a steel cap and an oak beam, and slim sub-mullions and transoms 1 to 1.4 proud of the glass. Kerb, drums, shoes,
inner posts, panes, bottom gussets and post shoes collide; nothing above reach does.

## 4. Pieces built now: the court's ceiling (155) and its lights (64)

The ceiling hangs from the roof slab's underside at 2,092 over the court only. Its grain follows the building: a
trimmer rings the plate, and every main-face mullion carries a beam from the facade to the trimmer.

| Class | What and where | Size | Finish | Layer | Total |
|---|---|---|---|---|---|
| `trimmer` | Four beams on lines 4 outside the plate's edges (near face 2 clear of the plate, which is the clearance from the upper deck's edge band). North at n 110 and south at n -138 run J's width, each end square and 5.2 clear of the nearest face; west at x -72 and east at x 176 run between them | 4 wide, 2,087 to 2,092; 424.6, 384.9, 248 and 248 long | `TowerOak` | `FacadeTimber` | 4 |
| `beam` | One on each mullion line of a main face, from the head's court face to the trimmer's centre line. N and S: all 12 lines. W and E: the 8 lines that fall between the north and south trimmers. A beam on a corner mullion's line starts 2.7 back, where it clears the chamfer by 1.6 | 3 wide, 2,088 to 2,092; N 51.4, S 23.4, W 144.4, E 40.4 long (corner lines 2.7 less) | `TowerOak` | `FacadeTimber` | 40 |
| `stub` | One on each chamfer's middle inner post, square to the chamfer, where no beam runs | 3 wide, 3.7 long, 2,088 to 2,092 | `TowerOak` | `FacadeTimber` | 4 |
| `rafter` | Every 4 from each main face to the trimmer, parallel to the face, the first 4 from J's face line. One part each, running across the beams, ends square and 1.6 clear of the faces. N 12, S 5, W 35, E 9 | 1.6 square, 2,090.4 to 2,092; 233 to 432 long | `TowerOak` | `FacadeTimber` | 61 |
| `cove` | One a bay on the head's court face, 2,090.3 to 2,090.7, between the beams: the warm line round the ceiling's edge | 0.4 high, -1.4 to -1.1 | `TowerHanji` | `FacadeCove` | 46 |

None collides. The roof slab's own underside (`TowerGiwa`) shows dark between the rafters.

**Hidden light.** `kit:Soffit` (`Kit.Light.Soffit`: a SurfaceLight on the Bottom face, brightness 0.6, range 52), on
the beams' undersides, one for about every 40 of a beam's length, evenly spaced: N 12, S 12, W 32, E 8, 64 in all.
Their places are `DATA.lights`. The kind exists in Kit and is used by the stadium, but no Rust tower package emits it
yet: `Soffit` names no light kind in `tools/rs/seoul-facades/src` on main or on b7-64-detail, where the kinds are the
four `Garden*` ones. Open question 4.

## 5. Element keys

Proposed names; b6 maps them onto its `ElementId` scheme. One element per face and per ceiling strip, so one face's
or strip's fingerprint changes alone.

| Key | Holds | Parts |
|---|---|---|
| `junction.bay.<E, NE, N, NW, W, SW, S, SE>` | A face's panes, sub-mullions, transoms, heads, kerbs, beads, closers, shoes, inner posts, caps and the drum at its first corner | 192, 48, 264, 48, 192, 48, 264, 48 |
| `junction.braces.<E, N, W, S>` | A main face's 10 gussets and 8 pins | 18 each |
| `junction.posts.<face>` | The shoes and caps of the roof posts on that edge of block 2 | 10, 4, 14, 4, 10, 4, 14, 4 |
| `junction.ceiling.<N, S, W, E>` | A strip's trimmer, beams, rafters and coves, and its lights | 36, 29, 52, 26 |
| `junction.ceiling.<NE, NW, SW, SE>` | A chamfer's 2 coves and its stub | 3 each |
| `junction.door.<NE, NW, SW, SE>` (court phase) | A doorway's pieces | 42 each |

**Counts by class in each key:**

| Key | Parts | By class |
|---|---|---|
| `junction.bay.N`, `.S` | 264 each | pane 132, sub 33, transom 11, ringtransom 11, head 11, kerb 11, bead 22, closer 2, shoe 10, inpost 10, cap 10, drum 1 |
| `junction.bay.E`, `.W` | 192 each | pane 96, sub 24, transom 8, ringtransom 8, head 8, kerb 8, bead 16, closer 2, shoe 7, inpost 7, cap 7, drum 1 |
| `junction.bay.NE`, `.NW`, `.SW`, `.SE` | 48 each | pane 24, sub 6, transom 2, ringtransom 2, head 2, kerb 2, bead 4, closer 2, shoe 1, inpost 1, cap 1, drum 1 |
| `junction.braces.N`, `.S`, `.E`, `.W` | 18 each | gusset 10, pin 8 |
| `junction.posts.N`, `.S` | 14 each | rpshoe 7, rpcap 7 |
| `junction.posts.E`, `.W` | 10 each | rpshoe 5, rpcap 5 |
| `junction.posts.NE`, `.NW`, `.SW`, `.SE` | 4 each | rpshoe 2, rpcap 2 |
| `junction.ceiling.N` | 36 | cove 11, trimmer 1, beam 12, rafter 12; 12 lights |
| `junction.ceiling.S` | 29 | cove 11, trimmer 1, beam 12, rafter 5; 12 lights |
| `junction.ceiling.W` | 52 | cove 8, trimmer 1, beam 8, rafter 35; 32 lights |
| `junction.ceiling.E` | 26 | cove 8, trimmer 1, beam 8, rafter 9; 8 lights |
| `junction.ceiling.NE`, `.NW`, `.SW`, `.SE` | 3 each | cove 2, stub 1 |
| `junction.door.NE`, `.NW`, `.SW`, `.SE` (court phase) | 42 each, in place of 6 | d-pane 4, d-sub 1, d-kerb 2, d-thresh 1, d-head 1, d-leaf 2, d-leafline 2, d-bar 24, d-post 2, d-canopy 2, d-canopyline 1 |

## 6. Layers, coplanar faces and contacts

- **Proposed `DetailLayer` classes, appended after `LintelStrip`** so no existing class's step changes:
  `FacadePane`, `FacadeFrame`, `FacadeKerb`, `FacadeTimber`, `FacadeNode`, `FacadeCove`. `layers.rs` and `played.rs`
  are on branch b7-64-detail, not on main; the junction package needs them landed first.
- **By construction no two new pieces of different finish overlap or share a plane.** Kerb ends meet shoes face to
  face; panes meet kerbs, frames and flanks face to face; shoes and caps stand 0.2 proud of the kerb's and inner
  post's court faces; the cove sits on the head's face. The generator's check (section 8) found no overlap between
  different finishes other than the drums below (the band is not in its fixed set; the shoes' seats were read from the
  band's surface instead). The layer step is then only needed where a new face meets a fixed row's
  plane, which the design avoids, and it stays as the guard.
- **Two declared contacts.** The 24 roof post shoes on the band sit in its slope as their posts do: the uphill part
  of each is under the band's surface (titanium in giwa), by 0.6 to 1.6. And **the eight corner drums bury the feet of the 16 corner mullions** (the study crosses two
  mullions at every corner). The drum is stone and the mullions are steel, to a depth of 1.5 from 2,001. The drum's
  and the mullions' undersides are both at 2,001 on the slab; the layer rule or `buried` handles that plane. The
  alternative, a kerb cut exactly round two crossing boxes, needs wedges.
- **Same-finish overlaps** (steel in steel, oak in oak, stone in stone) are used freely, as the study does: bar ends
  in gussets, sub-mullions through transoms, rafters through beams, kerb ends in drums, corner closers against the
  other face's corner mullion.

## 7. Keep-outs each class reads, show rows nearby, and what is replaced

| Classes | Keep-outs read | Show rows near |
|---|---|---|
| All bay classes, `gusset`, `pin` | `Junction` (J's own glazing and frame: section 0 item 3); the building's plate; the planting of the ring (b6's trees and b7's `garden_fit` soil rings and shrubs) on the ring side | None. The mid ring's line (html 847) and the brace lines (856, 857) are `TowerLine` but are not played (`show/play.rs` plays only the roof lip, html 841, on GUST's junction). No new piece covers either: the gussets stay behind +1.9 and the pins end 0.1 short of the brace lines |
| `rpshoe`, `rpcap` | The ring's planting; T6's rafter ends and their lane (`game/trim/rafters.rs`, under the eave from about +6 outward of block 2's line); the eave's inner end, 2 inside block 2's line from 2,090 | The roof lip (html 841), 11 or more outside block 2's line. The caps stop 2.8 inside the line: 0.8 clear of the eave's inner end and 13.8 from the lip, against `SHOW_CLEAR` 0.5 |
| Ceiling classes | `Junction` (section 0 item 3); the building's plate plus 2 | None |
| Doorway classes | As the bays; plus the ring's planting and walk in the lane, and the roof posts (15.1 clear of every opening) | None |

**Nothing of the lip ring or any show element changes.** b6 confirms from the built rows.

**Replaced:** only the study's warm prism (html 836), lowered today as eight hollow Neon panels
(`game/ground/stops.rs` `JUNCTION_WHY`, `is_junction_glow`; `game/ground/check.rs`). The 552 panes stand in their
place, 0.2 to 0.6 behind J's face. Every other study piece of J keeps its place and size. GUST's `SkyFloor` lobby
and shell retire separately (move plan F4).

## 8. Checks run on the table

Run by the generator over every piece (boxes by separating axes; cylinders as their boxes). The generator is a
scratch script, not in the repo; the artifact's embedded table is its output and the thing to check against:

- **Different finishes overlapping:** none, built now or with the doorways in, except the 16 declared drum and corner
  mullion pairs. The check's fixed set is J's own study pieces (mullions, ring, braces, their lines, posts).
- **The plate:** no new piece enters x -68 to 172, north -134 to 106. The nearest are the trimmers, 2 clear.
- **The ring's trees** (the study's 46 blobs, as ellipsoids): no bay or ceiling piece meets one. Six roof post
  shoes stand inside a blob, as their posts already do in the study.
- **Block 2's band** (the study's own triangles from the harness's run): read under every roof post's shoe; no other
  new piece stands within its 13 of block 2's outline. The NE doorway's screen and canopy meet one
  (section 9).
- **Counts:** the tables above are the table's own class counts.
- **Not checked here:** the built rows (b6's planting and b7's `garden_fit` parts as built, the slab's exact top on
  the 6% of the main faces where b6 measured it not flat), `towers.coplanar` itself, and the look in Roblox. The
  artifact was viewed rendered in a headless browser; it is a three.js drawing, not Roblox's renderer, so F8 and the
  clear finish are judged in the test place.

## 9. The doorways (the court's phase; 168 pieces in place of 24, 144 net)

One on each chamfer face, 14 wide by 12 high, level with the slab, at a quarter point of the face: the middle of one
of its two bays, clear of every mullion (no brace stands on a chamfer). The bay is the one whose lane the ring's
trees leave clearest:

| Chamfer | Bay | Centre along the face | Trees | Roof posts |
|---|---|---|---|---|
| NE | the north half (bay 1) | 42.61 | A blob of radius 10.5, centred 14.3 to one side and 17.2 out, overlaps the canopy's end by 5.7 and the lane's edge by 3.2. The other bay is worse (13.6) | 15.1 clear |
| NW | the north half (bay 0) | 14.20 | 7.9 clear | 15.1 clear |
| SW | the south half (bay 1) | 42.61 | 20.1 clear | 15.1 clear |
| SE | the east half (bay 1) | 42.61 | 1.6 clear | 15.1 clear |

The design is the portal accepted for SKY GATE's terrace stops (brief 64 item 23: portal, two lit leaves, tteulsal
side screens, oak canopy), fitted to a chamfer bay:

| Class | What | Size | Finish | A doorway |
|---|---|---|---|---|
| `d-head` | The door head across the bay, 2,013 to 2,014.2 | -2.0 to 0.0 | `TowerSteel` | 1 |
| `d-leaf` | A lit leaf in each outer column, in the glass's plane, 2,002.5 to 2,012.2: the door's two leaves, slid open | 4.8 and 5.2 wide, 0.4 thick | `TowerHanji` | 2 |
| `d-leafline` | A light line over each leaf, 2,012.2 to 2,013 | as its leaf | `TowerLine` | 2 |
| `d-bar`, `d-post` | Two tteulsal screens square to the face on the ring side, 8.4 either side of the centre: 6 uprights and 6 levels of 0.4 square bar from +0.4 to +8.8, and a 1.0 square end post to +9.8, slab to 2,014.2 | | `TowerSteel` | 24 and 2 |
| `d-canopy` | An oak canopy each side, 18.8 wide and 0.8 thick at 2,014.2: +0.4 to +9.8 over the ring, -8.0 to -2.2 over the court | | `TowerOak` | 2 |
| `d-canopyline` | A light line on the ring canopy's front edge | | `TowerLine` | 1 |
| `d-thresh` | A stone threshold 0.2 over the slab, the kerb's depth, across the opening | 14 wide | `TowerConcrete` | 1 |
| `d-pane`, `d-sub`, `d-kerb` | In place of the bay's four tier 1 panes, its middle sub-mullion and its kerb: four panes from the door head to the transom, the middle sub-mullion from the door head up, two kerb stubs | | as the bays | 4, 1 and 2 |

The two outer sub-mullions are the jambs and do not move. The leaves and lines stay in the glass's plane, so each
face's glass is still one plane. Leaves, screens, threshold and kerb stubs collide.

## 10. The new clear finish

One new entry in `Kit.SeoulTowers.Finish`, proposed name `TowerClear`. It must not be Glass material (F8). Three
candidates; the user decides from a test-place look both ways (the building seen through J from the ring, and J seen
from inside the restaurant through the building's own glass).

| | Material | Colour | Transparency | Reflectance | Why |
|---|---|---|---|---|---|
| A, smoked | SmoothPlastic | 23, 28, 35 (`TowerGlass`'s) | 0.75 | 0.12 | One family with the tower's own glass, and it hides the court's bare slab a little. It darkens the building from the ring and the city from the court |
| **B, clear (recommended)** | SmoothPlastic | 169, 196, 204 (`TowerGuardGlass`'s) | 0.85 | 0.1 | The towers' existing pale glass colour. The building reads plainly from the ring and the frames carry the facade. If F8 leaves the panes undrawn from inside the restaurant, the least changes between that view and the court's |
| C, warm | SmoothPlastic | 243, 194, 139 (`TowerWarm`'s) | 0.88 | 0.05 | A trace of the study's warm storey from far off. It tints the city amber from the court, and the tint vanishes wherever F8 leaves a pane undrawn |

**F8 and the frames.** From inside the restaurant J's panes may not draw at all. The design does not rely on them:
the artifact's "J's panes drawn" switch shows that view with every pane removed. What carries the facade there is
the 2.4 mullions with their 1.6 oak inner posts every 28 to 32, the 0.8 sub-mullions every 7 or so, the transom at
2,032, the mid ring with its inner transom, the oak beams and rafters overhead and the warm cove line at the head.

## 11. Open questions for the user

1. **Which pieces are "the posts".** Section 0 item 1. Options: (a) as drawn here: glaze the 46 mullion bays, beads
   and inner posts on the mullions, shoes and caps on the 32 ring posts; (b) the same without the ring posts' shoes
   and caps (64 parts fewer); (c) shoes only on the 8 posts that stand on the slab (24 fewer), since the other 24
   rise out of the sloping band. Recommended: (a).
2. **The clear finish**: A, B or C (section 10). Recommended: B, after the test-place look.
3. **Oak on the court side.** Each mullion gets an oak inner post carrying an oak beam, so the court reads as a
   timber hall inside a steel and glass wall, and from the restaurant the facade is warm. Options: (a) oak; (b) the
   same pieces in `TowerSteel`. Recommended: (a).
4. **The ceiling's hidden light.** `kit:Soffit`, 64 lights. It is new to the Rust towers, and with a range of 52 it
   lights the ceiling and the facade's upper half but not the court floor 91 below. Options: (a) use it as drawn and
   let the court's phase light the garden; (b) fewer lights (one a beam, 40); (c) no lights until the court's phase.
   Recommended: (a).
5. **The warm cove line** (46 `TowerHanji` strips at the head). It keeps a trace of the study's warm storey at night
   and can go without touching anything else. Recommended: keep.
6. **The NE doorway and its tree.** Options: (a) as drawn, walking under the crown; (b) move that one tree (a change
   to the study's planting, so it needs the user's word); (c) shorten that side's screen and canopy. Recommended:
   decide in the court's phase with b6's built tree in view.
7. **Part count.** 1,539 against about 2,400. The spare could buy, each on its own: a second transom across the
   44-tall upper tier (46 parts), rafters every 2 (61 more), inner posts and beams at the eight corners (16 to 24),
   or stone joint strips on the kerb (about 140 through `game::strips`). Recommended: build as drawn; none of these
   is missing detail at arm's length.
8. **The doorways' side screens stand 10 proud of the glass** on the ring side, across the rain's carriers there.
   Options: (a) as drawn; (b) screens on the court side only. Recommended: (a), with gust-sky's word on the rain.

## 12. For b6 and gust-sky

- **b6:** section 0 items 3 and 4; section 6 (the layers to append, the one declared contact); section 7 (confirm no
  show row changes; confirm the plate clearance of 2 against the upper deck's edge band as built; confirm the
  planting's built parts stay clear of the kerb, which reaches +0.1, and of the gussets at +1.9).
- **gust-sky:** section 2's table. The glass is one plane a face, 0.4 thick, outside face 0.2 behind J's face line.
  The new frame is 0.2 proud; the study's own mullions, braces and ring are 2.5 to 4.4 proud and do not move.
