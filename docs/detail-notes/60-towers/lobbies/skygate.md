# 하늘문 SKY GATE: the grand lobby

The lobby planner for SKY GATE, for director-1. This is a design proposal, not a brief. It is the final revision, after three Sonnet judges; the last fixes follow the third judge and were not re-judged. "Judge notes" at the end says what changed and where the judge was wrong.

## The frame, and where the numbers come from

All numbers are studs, in the tower's own frame:

- **u** runs along the tower's broad (W) axis. +u points to the **arrival end**, the end face toward the boulevard and the plaza, which is the leg that carries the seal. −u points to the **far end**.
- **v** runs along the D axis. −v points to the **drum side**, the broad face against the stadium. +v points to the **street side**.
- **z** is height above the street.
- The origin is the tower's centre, the placed centre in `seoul_tower_skygate.centre` on `origin/b2-60-skygate` (bce39c84). Plan = (1470.43, −616.36) + u (−0.8757, 0.4828) + v (−0.4828, −0.8757).
- The tower turns 28.87 degrees off the plan axes.

**The module's form.** These are measured from `seoul_tower_skygate.form` on the branch:

- **Block 0:** 565 by 395 from 0 to 1,000, chamfered 59.25 at each corner (0.15 of 395). Its faces are at u ±282.5 and v ±197.5. The street face's flat part runs u ±223.25, and each end face's flat part runs v ±138.25. The interior's area is 216,150.
- **Block 1 (the slab):** 540 by 375 to 1,700.
- **The legs:** above 1,700, two legs of 107.5 by 375. Their inner faces are at u ±162.5, and they rise to the lintel's foot at 2,560.
- **The lintel:** to the top at 2,666.67.
- **The opening:** 325 wide (u ±162.5) through the slab's whole depth. The planted ledge sits on its sill at 1,700.
- **The seal:** on the arrival leg's end face (normal +u), centred at v 0 and z 2,400.
- **Below 1,700** the tower is one block. The legs exist only in the sky.

**The collar and the joint.** These are measured from `seoul_stadium_joint_block` on `origin/b3-60-collar` (369059e9), on this placement:

- **The collar:** 25 proud, so its outer faces are at u ±307.5 and v ±222.5. It runs from 0 to 67.
- **The joint's end rays:** ±17.15 degrees about the tower's bearing.
- **The passage through the collar,** 0 to 26.67, spans u ±85.78 at the base line (v −197.5), u ±78.06 at the collar face and about u ±74.8 at the joint line (about v −233).
- **The joint block** closes the crescent from 27.67 to 67 as the passage's lintel.

**The rig's portal columns** are each 12.07 square, with feet 15.47 square by 5.1 tall, rising to about 131.5. Each is turned about 10 degrees to the tower.

- **003** stands at (u +55.77, v −204.47). Its plan bearing about the drum is 229.5, which is brief 59's 319.5 in the roof's convention, so it carries the roof return's shoe above the collar.
- **004** stands at (u −45.05, v −202.48). Brief 60 houses it in a stone pilaster above 67.
- Both feet reach about 4 inside the base line (to about v −193.6).

**Brief 60's later decisions this design follows:**

- **The palette, as "Future Korean first" (the user's latest):** pale stone, dark giwa overhead, hanji light, with cyan and red as bold accents. TowerStone is warm grey-white granite, TowerPlinth (0 to 67) is pale marble, TowerFin (SKY GATE's legs) is lighter limestone, TowerBand is dark giwa gunmetal, plus TowerBronze, TowerGlass (smoked charcoal), TowerSoffit, TowerJoint and SKY GATE's brass accent. This replaces the near-black palette.
- **The open stair** as its own piece: two equal flights of 34 risers of 67/68 (0.985) with a mid landing.
- **5층 테라스 TERRACE** at 67.

**House values used:**

- Moonlight's lift: door 5 by 8.5, shaft 10 at pitch 10.5, depth 11, FRONT_CLEAR 7.5. There are two cars (answer 52), 1호기 and 2호기.
- Tread 3.
- The house guard: 3.5 tall, its stone shoe, glass and brass rail.
- CLEAR_PRIMARY 12, CLEAR_AISLE 6, DOOR_H 10, FLOAT_GAP 3, ENTRANCE_W 14.
- Below's heads (answer 100): stair cut 31 by 22, service shaft 20 by 15 with its walls, landing 12.
- The kit: LATTICE_CELL 12, LATTICE_BAR 1.2, SLOT_W 14, piers 28 (pitch 42). SKY GATE's pattern is tteulsal, the open square.

## 1. Concept: the gate within the gate (문 안의 문)

SKY GATE is two stone posts and a lintel with sky between them. The lobby brings that opening down to the street.

The opening is 325 wide between the legs' inner faces at u ±162.5. The lobby puts its two cores exactly there, as two pale limestone **posts** standing in the legs' lines from the street up. They are clad in TowerFin, the legs' own finish:

- the **lift post** in the arrival leg, which carries the seal;
- the **stair post** in the far leg.

Between the posts lies the hall, a cross:

- **The transept** runs post to post. It is the opening's width laid on the ground, 325 long.
- **The nave** runs the base's depth on the opening's axis, the line that runs from the drum's centre out through the sky opening. It is the opening's depth laid on the ground.
- **Where they cross**, under the opening's centre, a lantern rises out of the ceiling. It is the one place the hall reaches up toward the sky 1,700 studs above.

Every way into the crossing passes under a lintel: a gallery bridge at 31.5 between two great piers. Every door in the collar is a portal in the opening's own proportion, 20 by 53 (0.377 against the opening's 325 by 860, 0.378, a 1:16 copy), cut through 25 of stone.

So the visitor passes through gate after gate:

1. the small gate in the collar;
2. the bridge-gates round the crossing;
3. the three-bay inner gate between the rig's two great columns into the stadium.

All of them stand under the great gate in the sky.

**The open stair** is the transept's second half. It rises straight on the axis from the crossing, through the stair post, to a glass door in the far end face at 67. It ends on the terrace ledge in open air, so the climb is a gate you pass through upward.

**How it differs from its siblings.** It is about thresholds and the framed void between two masses. A wind tower's lobby would be about turning and movement, and a needle's about one vertical buttressed shaft. SKY GATE's is symmetric, axial and still.

**From the ground.**

- On the street axis, the small street portal stands directly under the great opening on one line, so the gate reads twice, small and great.
- Sky shows through the great opening only from at least about 741 out on the axis (1,700 × 375 / 860). Closer, you see its stone sides.

**From inside.** The lobby can't see the sky. It answers it instead:

- a long warm hanji lattice ceiling, the "sky", down the nave;
- the lantern at the crossing, whose top glows cool white;
- a still dark water table under the lantern, the 하늘 거울 SKY MIRROR, with a 1:100 stone model of the tower standing in it;
- a floor plate saying how far above the gate opens.

## 2. Envelope and section

**What the lobby is.** The lobby is the cross, the posts and the inner court, inside block 0 from 0 to 67.

- **Public ground floor:** about 82,000 square studs, 38% of the base.
- **Mezzanine:** about 26,000.
- **The rest** (about 134,000) is four closed back-of-house blocks: security, plant, storage and the staff route to Below. Their only faces toward the public are the lit slot walls and the posts' flanks, so the lobby has no blank perimeter. Their insides are not built now. Item 17's follow-on may open them. Their walls toward the public carry no doors, false or real: only slot walls, ledges and vitrines.

**Levels and heights:**

| z | What |
|---|---|
| 0 | Ground floor, the street's level. The lobby's floor runs out through the passage to the joint line (answer 113 item 4). |
| 20 | Heads of the post portals and of every door screen. |
| 26.67 | The passage's head, the drum opening's. |
| 30.5 to 33.5 | The mezzanine's fascia band (TowerBand with a brass line at 32). |
| 31.5 | The mezzanine's soffit; the ceilings of the aisles and the post halls. |
| 33.5 | The mezzanine floor: galleries, bridges, walkways, and the open stair's mid landing. It is half the collar's 67, set where the stair's mid landing falls (34 risers of 0.985). Not a lift stop. |
| 53 | Heads of the three collar portals. |
| 55 to 61 | Edge beams. |
| 61 | Main ceiling: the nave's lattice sky, the arms' and galleries' ceilings, the court's. |
| 61 to 67 | The terrace level's structure. |
| 67 | The terrace level: 5층 테라스 TERRACE, the arrival terrace hall, the open stair's top landing, the two doors onto the ledge. |
| 67 to 81 | The arrival terrace hall (LOBBY_H 14). |
| 61 to 100 | The crossing's lantern, rising inside the tower's empty body above the collar line. The skin stays on the facade. |

**The section, by part:**

- **The nave:** u ±36 (72 clear), from the inner court's edge at v −150 to the street end wall at v +197.5. It rises 0 to 61.
- **The street end:** the nave's floor runs to the base line at v +197.5, and its end wall stands there. A glass wind lobby (u ±24, v +181.5 to +197.5, 20 tall) stands against the wall round the portal. Beside it (u ±24 to ±36) the floor runs to the wall.
- **Galleries:** at 33.5 on both sides, u ±36 to ±66, from v −150 to +197.5. They cross the arms as bridges (the arm bridges, u ±36 to ±66 by v ±36).
- **Two cross bridges** over the nave join the galleries. They are 12 wide (v +36 to +48 and −48 to −36) and frame the crossing with the arm bridges on all four sides.
- **The arms:** v ±36 (72 clear), from u ±66 to the posts at u ±162.5, 0 to 61.
- **Back walls:** the galleries' and aisles' back walls stand at u ±66 in two tiers. They are open across the arms (v ±36) on both tiers. At the mezzanine the arm bridge's outer edge (u ±66) carries the guard there.
- **The crossing:** u ±36 by v ±36, under the lantern to 100.
- **The inner court:** v −150 to −189, u ±92, 0 to 61. It is wider than the nave so it takes in the whole passage.
- **The posts:** u ±162.5 to ±250, v ±54, TowerFin from 0 up into the legs. Each holds a ground hall (v ±36, 0 to 31.5), entered by a portal 56 wide by 20.
  - The lift post holds the lift stone and the terrace hall at 67.
  - The stair post holds Below's heads at ground and, from 33.5, the open stair's second flight in a slot through its middle.

**The collar's holes.** The collar is the lobby's outer wall: 25 of stone, TowerPlinth. Four openings go through it:

1. the street portal, a kit collar `Hole` 20 by 53;
2. the plaza portal, likewise;
3. the east portal, likewise;
4. b3's passage opening, the joint block's `Cut`, 0 to 67 in plan width and open to 26.67 under the block.

The two terrace doors at 67 are skin cuts above the collar, not collar holes. No public room touches the perimeter anywhere else, so the design holds whether the collar's X accents are solid or screened.

**Daylight** comes in only at the portals and through the passage from the concourse. The hall is a lantern inside a stone monolith, lit by its own hanji light. That is the intent.

**The terrace at 67.** The ledge sits on the collar's top. The lobby reaches it at both ends:

- the arrival terrace door, from the lift stop;
- the far terrace door, at the top of the open stair.

Each door's bearing from the tower centre is more than 80 degrees from the drum side, far outside the ledge's skipped ±28.4.

## 3. Arrival and procession

### The entrances

1. **The street portal (거리 STREET):**
   - On the street face on the axis: u ±10, through the collar from v +197.5 to +222.5, from 0 to 53.
   - TowerBand jamb liners with cyan lines from 0 to 53.
   - Its door screen sits 2 inside the outer face: one ENTRANCE_W door, 14 clear, of two leaves of 7 that park inward, between two 3-wide bronze side frames. Above it a bronze tteulsal transom glows from 20 to 53.
   - Inside, the wind lobby (u ±24, v +181.5 to +197.5) closes with a glass screen at v +181.5 holding two doors of 14 (four leaves).
2. **The plaza portal (광장 PLAZA):**
   - On the arrival end face, on the transept axis: v ±10, through the collar from u +282.5 to +307.5, 0 to 53. It has the same door screen as the street portal.
   - It stands under the seal at 2,400, on the same centre line.
   - Behind it is a vestibule (u +250 to +282.5, v ±12, 0 to 53, lit from the transom), then a door screen at u +250 (one 14 door with side lights) into the lift post's hall.
3. **The east portal (산책로 PROMENADE):**
   - On the far end face, on the axis: v ±10, u −282.5 to −307.5, 0 to 53.
   - It has the same vestibule (u −250 to −282.5, v ±12) into the stair post's hall.
   - It serves the walk round the drum's south side.
4. **The inner gate (to 한마당 CONVERGENCE), answer 89's shared lobby:**
   - The passage spans u ±85.78 at the base line. There are no doors.
   - The rig's columns split it into three bays. Clear widths at their line (v about −204):
     - far bay: about 29.6 at the feet;
     - centre bay: about 82.8, between 004's foot face (u −36.2) and 003's (u +46.6);
     - arrival bay: about 18.7.
   - The side bays are answer 91's exits, so the concourse's exits open straight into the lobby.
   - The columns stay where the rig puts them. From the lobby they show in the passage from 0 to 26.67, framing the way into the stadium as answer 90 asks. Above that they are inside b3's joint block and the court's lining, which is intended: the court's lining is the gate's lintel.
5. **The terrace at 67:** sections 4 and 6.

### The sequence from each door to the lifts

**From the street.** Through the small gate and the wind lobby (20 high). Then the release into the outer nave, 72 wide and 61 high under the long glowing lattice sky.

The axis lane is 32 wide:

- two pines flank it at v +170;
- two floating lounge platforms on each side;
- arcades of pale granite piers with the galleries behind and above, under dark giwa-metal ribs;
- the name beam 하늘문 SKY GATE hanging across at the galleries' band height.

Ahead, the crossing's lantern stands out bright, with the model of the gate standing in its water table, framed by the cross bridge.

At the crossing, turn right (+u) into the arrival arm, past the concierge desk and the tea counter. The arm ends on the lift post's pale limestone face: a 56 by 20 portal with cyan jambs and 엘리베이터 LIFTS on its lintel.

Through the portal, its alcove's mouth about 41 behind it, stands the lift stone. Its two cars face back toward the crossing, turned 29 degrees to the hall, so you see the bank's face at an angle as you come through.

The walk is about 190 to the crossing, then 160 to the cars.

**From the plaza.** Through the small gate under the seal and the vestibule, into the lift post's hall. The lift stone is directly ahead with its back to you. Walk round either side (16.7 clear) and turn to the doors. The walk is about 130.

**From the stadium.** Out of the concourse (26.67 high) through the three-bay gate, between the steel columns, into the inner court, which opens to 61.

The court's lining crosses over the passage. It is TowerPlinth with a gunmetal band, a cyan head line and a red seal 하늘문 on the axis. Two pines flank the centre bay.

Up the inner nave to the crossing, then right. The walk is about 200, then 160.

**From the east walk.** Through the east portal into the stair post's hall, along the axis under the stair's mid landing, then up the far arm's lanes beside the stair's first flight to the crossing.

### Thresholds and sightlines

- **The gate axis** (u 0) runs from the street portal to the inner gate, 420 long, marked by a single brass line 1 wide in the floor. It stops at the water table's border.
- **The transept axis** (v 0) runs from the plaza portal to the east portal, 615 long, with the same brass line, to the stair's foot.
- **The model** at the crossing is both axes' focus. From the street door, you see the stadium's light either side of it, through the inner gate.
- **Every threshold is a change of height:**
  - a door screen at 20, then a hall at 61;
  - a bridge at 31.5, then the lantern at 100;
  - the passage at 26.67, then the court at 61;
  - the stair's slot through the post, then the open ledge.

### The concierge (안내 CONCIERGE)

- **Size and place:** a floating dark TowerBand (giwa metal) monolith, 30 long (u +96 to +126) by 6 deep (v +24 to +30), 3.6 high, on a recessed plinth 0.6 tall set in 0.5.
- **Detail:** a brass top edge, a cyan line along its front's top, and its plate on the front face.
- **Clearances:** staff stand behind it, with 6 clear to the arm's wall (CLEAR_AISLE). The lane beside it is 60.
- The routes from the street, the stadium, the stair and the east walk to the lifts all pass it. The plaza route doesn't: it meets the lift stone first. The stone's directory and the plaza vestibule's plate serve that route.

## 4. Lift hall

**The bank.** One bank of two cars (answer 52), in the arrival leg. Landings stack, and the sky floor's level (750 m, about 2,500) falls between 1,700 and 2,560, where only the legs exist.

**The lift stone.**

- **Why it is turned.** Today's lift rows (`LiftTowerRows`) refuse a bank whose lift wall isn't a plan-x wall, and the tower is turned 28.87 degrees. So the core is a plan-aligned granite block, the lift stone, standing free in the lift post's pale limestone hall and turned to the city's grid: an object set in a square room, not a skewed wall.
- **It is `seoul_towers_lift.lift_layout`'s and `lift_lobby`'s own core and hall, unchanged in size.**
  - Along plan x, from the back (ub, −11.75 in the layout's frame) to the hall's mouth (um, +11.75), with 2 of back cladding behind: 25.5 deep.
  - Across plan y, the core's 30 (vb0 to vb1: the bank 20.5 and the directory bay 5.5, between two CORE_WALLs).
  - The lift wall's face is at uf (+2.25). The layout's 9.5 hall in front of it is enclosed at its ends by `lift_lobby`'s two return walls and roofed by its LobbyCeiling at 14.
  - So the stone holds a 26-wide, 9.5-deep alcove, the lift niche, open on its front.
- **Position:**
  - the whole stone (25.5 by 30, alcove included) is centred at (u +215, v 0), plan (1282.15, −512.55);
  - corners at about (u 211.1, v −19.3), (233.4, −7.0), (218.9, +19.3) and (196.6, +7.0);
  - it spans u 196.6 to 233.4 and v −19.3 to +19.3.
- **The layout's numbers:**
  - its centre is (1283.15, −512.55), 1 along plan +x from the stone's centre;
  - s = +1, so the hall is on the plan +x side, facing back toward the crossing;
  - faceX = 1283.15 + 2.25 = 1285.40, inward +1; the alcove's mouth at plan x 1294.90;
  - along plan y from that centre, door 1's middle is at −8, door 2's at +2.5, the call panel between them, and the directory bay's middle at +9. In the tower's frame, door 1's middle is at about (u 208.3, v +5.4) and door 2's at (213.4, −3.8).
- **API change** (b2's lift module):
  - `lift_layout` derives s from the centre's side of the drum. At this centre that gives −1, the hall toward the plaza.
  - It gains the hall's side as an argument, and SKY GATE passes +1.
  - `DESIGN_CORE_OFFSET['SkyGate']` becomes this centre's offset (−187.28, +103.81 from the tower centre), replacing the crown's `pod_core_offset`.
- **The stone itself:**
  - TowerStone on its four faces, with a TowerJoint panel joint at 20 and a TowerBronze base strip 2 high;
  - a brass band where it meets the hall's ceiling at 31.5;
  - cyan lines on its two front corners from 0 to 31.5;
  - the doors in plain reveals (FRAMED false), the leaves Kit.Finish.LiftDoorDark;
  - b3's call panel, floor displays, held strips and directory plate on the face, as today.

**The post hall (the call area):**

- u +162.5 to +250 by v ±36, 0 to 31.5.
- TowerFin limestone walls with TowerJoint joints at 20. A dark TowerBand (giwa) ceiling in ribs at a pitch of 6, with two hanji glow slots running along u. The bank's face is a dark TowerBand panel round the doors, so the cars read against the pale stone.
- The alcove (`lift_lobby`'s hall) has its LobbyCeiling at 14 and its two return walls, faced in TowerStone like the stone. Its walnut panelling and walnut ceiling are replaced by TowerStone and a bronze reveal, with a hanji slot each side. No wood.
- Inside the alcove, FRONT_CLEAR 7.5 is kept clear before the doors. Beyond the alcove's mouth, about 34 to 41 of open floor to the portal is the queue.
- The routes round the stone are 16.7 clear on each side.
- A brass ring is inlaid in the floor 3 out from the stone's base, so the stone stands on its own square of the city's grid.
- On the hall's north and south walls, one dark TowerBand ledge each (14 by 3 at 4 high) carries a moon jar under a downlight.
- Two floating benches wait in the arrival arm, facing the portal. They are 10 long by 3 deep at u +140 to +143, one at v −30 to −20 and one at v +12 to +22, with at least 6 to the side walls and open floor behind.

**The stop labels.** One set of strings, brief 60's and `LiftTowerRows`'.

- The car buttons show the figures L, 5 and the sky floor's.
- The floors read:
  - L 로비 LOBBY;
  - 5층 테라스 TERRACE;
  - `<storey>`층 전망대 SKY DECK, its figure from `seoul_towers_lift.storey` at the sky floor's built level (not restated here).
- The directory plate is titled 하늘문 SKY GATE and lists the same three lines.

**The route to the terrace stop.**

1. The stone rises through the post. At 67 the bank face opens into the arrival terrace hall: u +162.5 to +282.5, v ±36 less the stone, floor 67, ceiling 81. TowerFin walls, a dark TowerBand ribbed ceiling with a hanji cove round it.
2. Past the stone (beyond u +233.4) the hall is 72 clear. The ways round the stone are 16.7 each side. They lead to a glass door in the arrival end face on the axis at v 0, on the plaza portal's and the seal's centre line: 12 wide (v ±6), sill at 67, leaves 10 tall under a glazed transom to 81, opening onto the ledge.
   - The hall is furnished: two floating TowerStone benches (10 by 3) facing the door at u +250 to +253, v −30 to −20 and v +22 to +32;
   - two pines of the recipe in section 6, flanking the door's approach at (u +270, v ±30), 20 clear of the door's sides;
   - the 5층 테라스 TERRACE plate on the stone's face.
3. The skin cut for the door is one pier pitch (42), snapped to whole piers, as the spine shoes' cuts are.

## 5. Structure as architecture

**The posts are the legs' feet.**

- TowerFin limestone, the legs' finish, the lightest stone in the hall, from 0 up through the ceiling into the legs, the same finish as the legs above, so the posts and the legs are one material.
- Their faces are deliberately plain:
  - TowerJoint panel joints every 20 (half the facade's 40, for the room's scale);
  - a gunmetal TowerBand with a brass line at 30.5 to 33.5, level with the galleries' band;
  - cyan lines on their two front corners (u ±162.5, v ±36) from 0 to 61;
  - the 56 by 20 portal with cyan jambs.
- Mass against the latticed walls round them.

**The great piers.**

- **Sixteen piers in TowerStone granite, 0 to 61.**
  - The **four crossing corners** are 12 by 12, at u ±36 to ±48 by v ±36 to ±48. They stand outside both the nave's 72 and the arms' 72, so both mouths into the crossing stay 72 clear. They carry the cross bridges and the arm bridges' ends.
  - **Twelve others** are 10 (v) by 8 (u) at u ±36 to ±44:
    - outer nave, centred at v +82, +122 and +162;
    - inner nave, at v −80, −118 and −155. The last is the court's entry pier, where the galleries end.
- **Each pier:**
  - a fluted base 0 to 10 (three flutes on its nave face, the stadium plinth's flute);
  - a TowerJoint joint at 20 and 40;
  - the gunmetal band where the gallery threads through (30.5 to 33.5);
  - a TowerBronze bracket set (the kit's gongpo, in its bronze finish only) under the edge beam at 55 to 61.
- The four corner piers carry cyan lines on their crossing-side corners from 0 into the lantern and up to its top at 100. These are the gate's edges.
- **Edge beams:** TowerBand, 6 by 8, with a brass line. They carry the ceilings.
- It is the tower's pier-and-band skin turned inward.

**The rig's columns are the inner gate's posts.**

- 003 and 004 stand where they are, steel, in the passage.
- The floor is cut round each foot with the column gap (`column_holes`' rule). Nothing of the lobby touches them.
- The court's lining, 2 thick, stands at v −189 to −191 from 26.67 to 61, at least 2 clear of their feet's inner reach.
- Through the arrival side bay you see 003 rising past the collar to the roof return's shoe.

**The joint block** is b3's lintel. The lobby lines its soffit over the passage in dark TowerBand ribs, with three hanji glow strips in bronze frames, one per bay, running the passage's depth.

**The opening above.** The crossing stands under its centre. The lantern is the hall's only vertical move.

## 6. Zones and furniture

Everything floats. Only ledges, cabinets and vitrines are on walls. Sizes are length by depth by height. Each recipe is what the builder makes, so nothing becomes a single block.

### The crossing (u ±36, v ±36)

- **The water table (하늘 거울 SKY MIRROR):**
  - a 24 by 24 TowerStone basin (u ±12, v ±12) with a rim 2.5 high and 1.5 wide, its cap brass (sit and stand on it);
  - a P:Glass sheet at 2.2 over a dark TowerBand basin floor, reading as still dark water against the pale stone;
  - a warm under-glow strip inside each rim side;
  - 24 clear all round.
  - Parts: four rims, four caps, floor, glass and four glows, 13.
- **The 1:100 model** on a TowerPlinth plinth 8 by 6 by 1 standing in the water:
  - block 0, 5.65 by 3.95 to 10;
  - the slab, 5.4 by 3.75 to 17;
  - two legs of 1.075 by 3.75 to 25.6;
  - the lintel to 26.67;
  - a TowerWhite panel in the opening;
  - the collar ring at its foot, in TowerPlinth.
  - Its plate reads 하늘문 1:100 above SKY GATE 1:100. Ten parts.
- **The floor plate** at the table's street-side rim reads 하늘은 510 m 위에서 열립니다 above THE GATE OPENS TO THE SKY 510 M ABOVE. The 510 is the module's 1,700 sill at the house's 0.3 m per stud, derived, not typed in.

### The outer nave (u ±36, v +48 to +197.5)

- **Two pines,** at (u ±26, v +170), flanking the wind lobby. Recipe, 20 parts each:
  - a TowerPlinth planter 8 by 8 by 3 with a brass rim (four strips) and a soil top;
  - a sculpted trunk of three leaning TowerBronze cylinders tapering 1.4 to 0.8, rising to 16 (a bronze pine, so there is no wood);
  - four bronze branch arms;
  - six P:Foliage canopy pads (flattened, 6 to 9 wide, 2 tall) in three tiers.
- **Four lounge groups** on maru platforms, at (u ±23, v +102) and (u ±23, v +142). Recipe, 31 parts each:
  - a TowerStone platform 14 (u) by 22 (v) by 0.6, with a brass inset edge (four strips);
  - two three-seat sofas facing each other across v. Each sofa is a CharcoalWool base 12 by 3.5 by 1.2, a seat cushion, a back 2.2 high, two arms and a bronze foot strip: six parts.
  - a dark TowerBand low table 6 by 4 on a bronze base;
  - two hanji lantern lamps (a bronze rod, a base disc, a TowerGlow box 1.5 square), 6 tall, at the platform's far corners;
  - six Seats.
  - Clearances: 6 clear behind each platform to the piers' faces; the axis lane is 32.
- **Two wayfinding pylons,** at (u ±30, v +56), facing the street door. Dark TowerBand 6 by 2 by 14 with a TowerGlow face and four bilingual plates, six parts each:
  - 엘리베이터 LIFTS →
  - 테라스 TERRACE ←
  - 한마당 CONVERGENCE ↑
- **The name beam:** dark TowerBand 48 by 3 by 3, at v +150, u ±24, z 30.5 to 33.5, level with the galleries' band. It hangs on two bronze rods from the edge beams and carries 하늘문 over SKY GATE in TowerWhite on its street face.

### The inner nave and court (v −48 to −189)

- Two lounge groups at (u ±23, v −99).
- Two pylons at (u ±30, v −56), facing the court:
  - 엘리베이터 LIFTS →
  - 테라스 TERRACE ←
  - 거리 STREET ↑
- Two pines at (u ±26, v −170), flanking the centre bay, 44 between them.
- **The court is kept clear** between the pines and the passage on purpose: the stadium's crowd lands there.
- **The court's lining** (u ±92, v −189 to −191, 26.67 to 61):
  - TowerPlinth with TowerJoint joints at 40;
  - a TowerBand band at 26.67 to 29.67 with a brass line;
  - a cyan line along the passage's head;
  - the interior seal: 24 square, its red block in a brass frame, the white strokes of 하늘문 (하늘 above 문, centred, as brief 60's redrawn glyph), centred on the axis at z 47 (35 to 59), facing down the nave to the street door;
  - under it, on the axis, the plate 한마당 over CONVERGENCE at z 30.5 to 33.5, above the band and clear of the seal.
- **The court's side walls** (u ±92, v −150 to −189) are slot walls (below).

### The arms

**The arrival arm (u +66 to +162.5):**

- The concierge (section 3).
- **The tea counter (하늘 찻집 SKY TEA):**
  - a floating dark TowerBand counter 24 long (u +102.25 to +126.25) by 5 deep (v −30 to −25), 3.6 high, with a brass top edge;
  - six stools (a bronze base and a granite seat with a Seat) on its south side;
  - behind it, at the arm's north wall (v −36), a bronze back cabinet 20 long (u +104.25 to +124.25, standing on the wall's 28 centre pier, clear of both slots) by 1.5 deep by 8 tall, with three hanji-lit shelves holding celadon cups (simple cylinders) and a 찻집 TEA plate;
  - the staff lane between counter and cabinet is 4.5, staff only;
  - 27 parts.
- The two waiting benches (section 4).
- Its side walls (v ±36) are slot walls.

**The far arm (u −66 to −162.5) holds the open stair, brief 60's piece: two equal flights of 34 risers of 67/68, with a mid landing.**

1. **Flight one,** 24 wide, on the axis (v ±12).
   - It rises from u −48 to u −147: 33 treads of 3 and the 34th riser onto the landing, 0 to 33.5.
   - Treads TowerStone with brass nosings.
   - A solid TowerStone mass under its lower half; two TowerStone stringers under its upper half.
   - A glass house guard each side with a warm line under the brass rail.
2. **The mid landing** at 33.5, u −147 to −162.5 by v ±36: the mezzanine.
   - Walkways at 33.5, 12 wide, along the arm's sides (v ±24 to ±36), join it to the arm bridge (u −36 to −66), and through it to the galleries.
   - Between the walkways the stair well (v ±24) is open to the ceiling.
3. **Flight two,** 24 wide on the axis, continues straight.
   - It runs through a slot in the stair post: v ±12, open from 33.5 to 81, TowerFin walls with brass wall rails and a hanji lattice strip along each wall at handrail height.
   - It rises from u −162.5 to u −261.5 to 67, passing over the post hall (ceiling 31.5) and the east vestibule (head 53). Its underside is about 60 over the vestibule's wall at u −250.
4. **The top landing** at 67 runs from u −261.5 to the far end face at u −282.5, v ±12.
5. **The far terrace door:** glass, 12 wide, leaves 10 tall under a glazed transom to 14 above the sill, at v 0, z 67, in a skin cut of one pier pitch, onto the ledge.
6. **Headroom along the stair:**
   - over flight one: 25.6 under the arm bridge (where it has risen 6), then open to 61;
   - over flight two: from 47.5 at its foot to 14 at the top, under the slot's 81 ceiling.
7. **Two planter beds** flank flight one's foot in the lanes: 12 by 6 by 2.5 at u −50 to −62, v ±14 to ±20. Each is a TowerPlinth box with a brass rim, P:Foliage shrubs and two small bronze pines of the recipe above at half size: 18 parts each.
8. **The ground lanes** beside flight one are 24 wide (v ±12 to ±36). Where a bed stands, 16 is left beside it. The lanes run under the walkways (31.5) to the stair post's portal under the mid landing.

**The stair post's hall** (u −162.5 to −250, v ±36, 0 to 31.5) holds:

- **Below's stair head:** the cut 31 (u −200 to −231) by 22 (v −36 to −14), against the north wall.
  - The top flight walks off toward +u, onto a 12 landing (u −188 to −200).
  - The house guard runs on the other three sides.
- **Below's service lift,** turned to the grid like the lift stone (b3's plan-x rule):
  - its shaft and walls 20 by 15, centred at (u −215, v +20), spanning about u −227.4 to −202.6 and v +8.6 to +31.4;
  - its door on its plan −x face, facing the hall about 29 degrees off the axis;
  - a 12 landing kept clear before it;
  - a 직원 전용 STAFF ONLY plate.
- **The way through on the axis** to the east vestibule is about 22.6 clear, between the cut and the service lift.

Below's corridors follow these heads, moved about 215 along the transept from today's (b2's Below).

### Aisles and galleries

- **Aisles:** u ±44 to ±66 at ground, 22 clear, 31.5 high.
- **Galleries:** u ±44 to ±66 at 33.5, with the 8-deep balconies between piers out to the guard at u ±36.5. They are reached by the open stair, on the transept axis: its foot is 12 from the crossing's edge, and its mid landing (u −147 to −162.5) joins the galleries by the walkways and the arm bridge.
- **Slot walls** (the aisles' and galleries' back walls at u ±66, the arms' side walls, the court's side walls). The tower's skin turned inward, built with the kit's slot logic:
  - TowerStone piers 28 wide and slots 14 wide, at the facade's pitch of 42;
  - in each slot, from the front: a TowerBronze frame (1.5), a tteulsal lattice at a 7 cell (the 14 slot halved: one upright and a rail every 7), then a TowerGlow hanji panel 0.4 behind it, lit steady, then the back-of-house wall.
  - The back walls have two tiers (0 to 31.5 and 33.5 to 61). The arms' and court's walls have slots running full height (0 to 61).
  - **The arms' walls** (96.5 long) take two slots in the rhythm end pier 20.25, slot 14, pier 28, slot 14, end pier 20.25. That is an exception to the kit's 42 pitch, needed because 96.5 holds neither one nor two whole pitches.
  - **The court's walls** (39 long) take one slot centred between end piers of 12.5.
  - **The glow panel is part of the slot.** A slot without it is not built.
- **Moon jars (달항아리):** under each ground-tier slot of the back walls, a dark TowerBand ledge 14 by 3 at 4 high carries one jar. 14 jars, one per slot.
  - Recipe, 5 parts with the ledge and a spot: a lower body (Ball 3.2), an upper body (Ball 2.8, set 1.6 higher and overlapping, the jar's seam), a neck (a cylinder 1.2 by 0.4), all Kit.Palette.Ceramic, plus the ledge and the spot.
  - Celadon vases in the vitrines are Ceramic with a TowerGlass green-grey sleeve: two parts.
  - Six more jars stand on the gallery tier's ledges.
- **Gallery vitrines:** on the gallery tier, against the back wall's piers (cabinets on walls), 12 TowerBronze-framed glass cases 14 by 3 by 8. Each holds a celadon vase and a moon jar on a hanji-lit shelf: 8 parts each. They leave 19 of walk to the balconies.
- **Gallery benches:** twelve floating TowerStone benches facing the nave, 10 by 3, at u ±50 to ±53: eight at the outer galleries' bay middles and four at the inner galleries' (v −99 and −136.5). A slab, two plinths, a brass edge and three Seats: 7 parts. They leave 10 behind them to the vitrines' faces and 13.5 to the guard.

## 7. Materials, colour and light, by surface

Brief 60's layered palette: built-in materials only, no wood, no five colours. The lobby is inside the plinth zone (0 to 67).

| Surface | Finish |
|---|---|
| Floors | TowerPlinth (pale Marble 196,190,178, reflectance 0.05), in slabs 12 by 24 on the ceiling's 12 grid, with a 0.2 recessed joint over a TowerJoint sub-slab |
| Inlaid lines | Brass, SKY GATE's accent metal (Metal 176,140,72), 1 wide: on u 0 and v 0; the water table's border |
| Plain walls, the court's lining, the planters' and plinths' faces | TowerPlinth |
| Great piers, slot-wall piers, the lift stone, the platforms and benches | TowerStone (Granite, warm grey-white 214,208,196), the piers' finish |
| Posts (the legs' feet), post halls, the stair slot's walls | TowerFin (Limestone 226,220,208), the legs' finish, lighter and smoother |
| Bands, fascias, edge beams, portal jamb liners, the name beam's band | TowerBand (gunmetal Metal) with a recessed brass line |
| Lattices, frames, bracket sets, rods, lamp stands, vitrine frames | TowerBronze |
| Hanji (lattice backs, lamps, glow slots, the lantern's walls) | TowerGlow, steady |
| The lantern's top, the model's opening | TowerWhite: the one cool white, the sky in the gate |
| Everything overhead except the lattice sky and the lantern: mezzanine soffits, gallery ceilings, the arms' coffers, the post halls' ceilings, the passage soffit | Dark giwa: TowerBand (gunmetal Metal 46,48,54). Ribs 1.2 wide at a pitch of 6, running like rows of roof tiles, with a TowerGlow strip in every fourth gap. The arms' coffers are TowerBand beams on a 12 grid with hanji in the coffers. A Korean hall's pale stone platform under a dark tiled roof. |
| Back-of-house faces only | TowerSoffit (Concrete 170,168,162) |
| Panel joints | TowerJoint, 0.4 tall and 0.3 deep: every 20 on the posts and the lift stone; every 40 elsewhere |
| Cyan (TowerAccent), steady | The four crossing corners (0 to 100); the posts' front corners (0 to 61); every portal's jambs; the inner gate's head line (26.67); the sky ceiling's two long edges (61); the concierge's top front edge; the lift stone's front corners. Not show runs, so no movement-data change. |
| Red (TowerSeal) | The one interior seal, in a brass frame |
| Warm lines (the band's steady Glow line) | Under every mezzanine fascia; under the stair rails |
| Glass | TowerGlass in the stair-slot and vitrine fronts; P:Glass (house clear) in the door screens, the wind lobby, the guards and the water sheet |
| Lift doors | Kit.Finish.LiftDoorDark (`K:SeoulTowers.LiftDoor`) |
| Soft and natural | Sofas Kit.Palette.CharcoalWool on bronze; jars and vases Kit.Palette.Ceramic; planting P:Foliage on bronze trunks (no Wood material anywhere) |
| Signs, pylons, the name beam, the concierge and tea counters, the low tables, the jar ledges, the water table's floor | Dark TowerBand (giwa metal), so they stand out on the pale stone. Signs are the house's bilingual plates (Korean part above English) in TowerBand with TowerWhite letters, spaced by Kit.Display. |

**Lighting.**

- By day the halls read pale and calm under dark ceilings. By night the stone goes dim, and the hanji, the cyan edges and the one red seal carry the bold look, as brief 60's Future Korean palette asks.

- The light is the architecture's own: the sky ceiling, the lantern, the slot walls, the soffit strips and the coves.
- Downlights (Kit.Light's): two per aisle bay, one over each lounge group, the concierge and the tea counter, and a spot on each jar and vitrine.
- At night the portals glow out through their transoms, so the collar shows its doors as warm slots.

## 8. Signage and wayfinding

Korean above English, no middle dot.

| Where | Text |
|---|---|
| Name beam, outer nave | 하늘문 / SKY GATE |
| Lift post lintel (arm side) | 엘리베이터 / LIFTS |
| Directory on the lift stone (b3's) | 하늘문 SKY GATE; L 로비 LOBBY; 5층 테라스 TERRACE; `<storey>`층 전망대 SKY DECK |
| At the terrace stop | 5층 테라스 / TERRACE |
| Concierge | 안내 / CONCIERGE |
| Tea counter | 하늘 찻집 / SKY TEA |
| Court, under the seal | 한마당 / CONVERGENCE |
| Stair foot | 테라스 / TERRACE, and 갤러리 / GALLERY (the mid landing) |
| Both terrace doors, inside | 테라스 / TERRACE |
| Street portal, inside | 거리 / STREET |
| Plaza portal, inside | 광장 / PLAZA |
| East portal, inside | 산책로 / PROMENADE |
| Four pylons | as section 6 |
| Water table | 하늘 거울 / SKY MIRROR, and the floor plate's line (section 6) |
| Model | 하늘문 1:100 / SKY GATE 1:100 |
| Service lift | 직원 전용 / STAFF ONLY |
| Below stair | s5's existing words |

## 9. Walkability

| Route | Narrowest clear width | Headroom |
|---|---|---|
| Street portal; wind lobby | 14 (the door); two doors of 14 | 20 at the doors, 53 in the portal, 20 in the wind lobby |
| Outer nave axis lane | 32 between platforms; 44 between the pines | 61 |
| Aisles | 22; 18 beside a corner pier | 31.5 |
| Nave and arm mouths into the crossing | 72 each, between corner piers | 31.5 under the bridges |
| Round the water table | 24 | 100 |
| Arrival arm | 60 beside the concierge; about 45 between the tea counter's stools and the concierge | 61 |
| Lift post portal | 56 | 20 |
| Round the lift stone | 16.7 each side; FRONT_CLEAR 7.5 in the alcove | 31.5; 14 under the bank's canopy |
| Plaza portal and vestibule | 14 (the doors) | 20 at the doors, 53 |
| Inner nave | 32 | 61 |
| Inner gate bays | about 18.7, 82.8 and 29.6 at the columns' feet | 26.67 |
| Court | 44 between the pines | 61 |
| Far arm lanes | 24; 16 beside a planter bed | 31.5 under the walkways; 61 elsewhere |
| Stair post: portal; through the hall | 56; 22.6 | 20; 31.5 |
| Open stair | 24 | at least 25.6 over flight one; 47.5 to 14 over flight two |
| Galleries | 19 between the vitrines and the balconies; 10 behind the benches | 27.5 |
| Bridges, walkways | 12 | 27.5 |
| Terrace hall round the stone; past it; top landing | 16.7; 72; 24 | 14 |

- No furniture stands on a route. Every platform, bench, pylon, planter and counter floats with at least CLEAR_AISLE behind it, or FLOAT_GAP (3) where no one passes.
- Every open edge at 33.5 has the house guard: the gallery balconies, both edges of the four bridges, the walkways' inner edges, the mid landing's stair-well edge, and the galleries' ends at the court.
- The water table's rim, the platforms, the benches and the model are climbable on purpose.

## 10. Part estimate, and what to cut first

Units times parts per unit, so the count can be checked.

| Element | Arithmetic | Parts |
|---|---|---|
| Ground floor slabs | 82,000 / (12 × 24) | 285 |
| Sub-slabs, inlays | 10 + 8 | 18 |
| Mezzanine slabs | one per bay | 40 |
| Fascias, brass lines, warm lines | 25 runs × 3 | 75 |
| Soffit ribs at 6 | galleries 2 × 347.5 / 6, plus bridges, walkways and landing | 203 |
| Soffit fields and glow strips | 10 + 50 | 60 |
| Guards | about 1,430 of edge: 120 glass, 24 shoes, 24 rails | 168 |
| Great piers | 12 × 15 (shaft, plinth, three flutes, band, seven-part bracket set, cap, joint) + 4 × 17 (with cyan) | 248 |
| Edge beams | 10 + 10 brass | 20 |
| Lattice sky | outer 25, inner 20, court 27 | 72 |
| Other ceilings | gallery ceilings 20, the bridges' strip 2, arm coffers 2 × 62 (48 hanji coffers and 14 beams on the 12 grid) | 146 |
| Post hall ceilings, the 61 to 67 slab | 2 × 15 ribbed ceilings; the terrace level's structure slab over the whole lobby in 8 pieces | 38 |
| Lantern at a 6 cell | four walls × 17, frames 12, top 23, ring 4, cyan 4 | 111 |
| Slot walls: back walls | four runs per side (161.5 and 114) round up to 4 and 3 bays: 14 per tier, × 2 tiers = 28 slot-tiers × 12, plus 4 | 340 |
| Slot walls: arms and court | 4 walls × 2 slots × 16, + 8 end piers (each arm wall: end pier 20.25, slot, pier 28, slot, end pier 20.25 = 96.5); 2 × 16 | 168 |
| Portals, wind lobby, vestibules | street 59, plaza and east 2 × 16, vestibules 2 × 13 | 117 |
| Inner gate | lining, band, cyan, seal 25, sign, soffit 9 | 40 |
| Posts | 2 × 22, plus the stair slot 3 | 47 |
| Lift stone and lift lobby at 0 and 67, terrace hall | 41 + 45, the terrace hall's ribbed ceiling and cove 17, its two benches and two pines 54 | 157 |
| Post halls and vestibules | the stone's brass ring 4; four hall ledges with jars 4 × 5; four vestibule ledges with celadon vases 4 × 4 | 40 |
| Below heads and service lift | 11 + 9 | 20 |
| Open stair | 68 treads, 68 nosings, the top landing 2, masses and stringers 4, rails 2, warm lines 2, door 5, sign 2 | 153 |
| Lounge groups | 6 × 31 | 186 |
| Benches | gallery 12 × 7, waiting 2 × 7 | 98 |
| Concierge, tea counter, name beam | 10 + 27 + 5 | 42 |
| Water table and model, plates | 13 + 10 + 2 | 25 |
| Pines and beds | 4 × 20 + 2 × 18 | 116 |
| Moon jars | 20 × 5 (14 at ground, 6 on the gallery) | 100 |
| Vitrines | 12 × 8 | 96 |
| Pylons | 4 × 6 | 24 |
| Downlights and spots | | 50 |
| Signs | 18 × 2 | 36 |
| **Total** | | **about 3,340**; allow 3,800 with contingency |

Against brief 60's headroom of about 100,000, of which the skins take about 43,000, that is about 3.3% (3.8% with contingency) for the room every visitor walks through.

**What to cut first** (about 600 saved, to about 2,700):

1. Floor slabs to one per bay (−225).
2. Soffit ribs at a pitch of 12 (−100).
3. Stair nosings (−68).
4. The lantern at a 12 cell (−55).
5. Moon jars to 8 (−50).
6. Vitrines to 6 (−48).
7. Pier flutes (−48).

**What is never cut**, the empty-floor guard. The build is not done until all of these are present, checked against the Sink's per-element counts and this table:

- Every slot wall lit, with its lattice (at least the 14 slot's one upright and its rails) and its glow panel.
- The lattice sky and the lantern lit.
- Soffit ribs at a pitch of 12 at least.
- The cross, the posts, the lift stone, the water table and model, and the open stair.
- Six lounge groups, twelve gallery benches, two waiting benches, the concierge and the tea counter.
- Four pines in the halls, two beds, 14 jars at ground, 12 vitrines, four pylons.
- The arrival terrace hall's two benches and two pines; the post halls' ledges and jars; the vestibules' ledges and vases.
- The terrace level's slab over the whole lobby (61 to 67), so no ceiling has open air over it.
- Every sign in section 8.
- Each furniture piece built to its recipe, not as a block.

**Changes outside the lobby** (prerequisites, each with its owner; none is part of the count above):

- **The palette's keys.** Kit.SeoulTowers.Finish on b2's branch has only TowerStone, TowerBand, TowerGlow, TowerSeal, TowerAccent and TowerWhite, as placeholders. Brief 60's palette prep adds TowerPlinth, TowerFin, TowerBronze, TowerGlass, TowerSoffit, TowerJoint and the per-tower accent metal (b2's kit).
- **`seoul_towers_lift.lift_layout`** takes the hall's side as an argument, and `DESIGN_CORE_OFFSET['SkyGate']` becomes (−187.28, +103.81) in place of `pod_core_offset`. The sky floor's landing stacks on the new core (b2, s4's lift module).
- **`lift_lobby`'s cladding** gains a finish option, so its walnut panels and ceiling become stone and bronze. GUST and NEEDLE share it.
- **The kit's seal** takes a size, so the interior seal can be 24 (b2's kit; only if question 2 is yes).
- **The kit's collar** takes the three portals as `Hole`s, and the passage as b3's `Cut`. `collar()`'s body is still a stub on the branch, so the portals land when it does (b2's kit, b3's joint).
- **Two skin cuts** of one pier pitch at 67 on the two end faces, for the terrace doors (b2's SKY GATE module).
- **Below's corridors** move about 215 along the transept to the stair post's heads (b2's Below, answer 100).

## 11. Questions for the user

1. **The lift stone's turn.**
   - **Recommended:** keep the lift core turned 29 degrees to the city's grid, as a freestanding granite "lift stone" in the post's square limestone hall. It works with today's lift system and reads as a deliberate object.
   - Or square the bank to the tower. The lift system's rows would then need a turn, a lifts change GUST and NEEDLE would share.
2. **One small seal inside.**
   - **Recommended:** yes. One red seal, 24 square, 하늘문 in white strokes in a brass frame, on the inner gate's lintel facing down the nave to the street door. It is the only red inside, and the axis ends on it. It needs the kit's seal to take a size.
   - Or keep red outside only.
3. **The lantern above the collar line.**
   - **Recommended:** let the crossing's lantern rise to 100, above the collar's 67, inside the tower's empty body. It is the hall's single reach toward the sky.
   - Or keep every ceiling at 61.
4. **A sky viewpoint outside.**
   - **Recommended:** if the site has a walkable spot on the tower's axis at least about 741 out from the street face, set a brass disc there reading 하늘문을 보세요 above LOOK UP AT THE SKY GATE. That is where sky first shows through the opening.
   - Or no marker.

## Judge notes

**The first judge** (Sonnet) scored detail 8, architectural sense 8, fit 7, language and palette 7, walkability 7, buildable 7, and returned REVISE.

**What changed:**

- **Palette (section 7).** The judge was right. Brief 60 gained its layered palette after the draft was written. Then, during this revision, the user's "Future Korean first" change replaced the near-black values with pale granite, marble and limestone under dark giwa metal (relayed by the director). Every surface now names its finish under that palette: pale stone halls, dark giwa ceilings and furniture accents, hanji light, cyan and red as bold accents.
- **The open stair** follows brief 60's new piece: two flights of 34 risers of 67/68 with a mid landing. So the mezzanine moves from 28.67 to 33.5, the stair's mid landing. The stair is now one straight rise on the transept axis through the stair post to the far terrace door. This removes the gap the judge found between the old top landing and the terrace hall.
- **Collar holes.** The count is four, listed.
- **The street end** is defined: the wind lobby inside the nave, with the end wall at v +197.5.
- **Corner piers** are 12 by 12, outside both mouths, so the crossing keeps 72 each way.
- **The portal doors** are one 14 door in the 20 portal. The proportion is corrected to 1:16.
- **Slot walls** are open across the arms on both tiers.
- **The lift stone's sightline** is rewritten: seen at an angle, 37 behind the portal.
- **Strings** are one set: 5층 테라스 TERRACE and `<storey>`층 전망대 SKY DECK.
- **Furniture recipes** are added. The program grows: a tea counter in the arrival arm, vitrines in the galleries, planter beds at the stair's foot.
- **Columns:** their concealment above 26.67 is said to be intended.
- **The concierge claim** is corrected.
- **The arm bench** has moved off the wall.

**Where the judge was wrong:**

- **Slot-wall count.** The judge counted 33 slot bays per tier per side and estimated about 850 parts. The back walls run 275.5 per side (v +36 to +197.5 and −36 to −150), which is 551 for both sides. At the facade's 42 pitch that is 13 bays per tier for both sides, not 33 per side. With the arms' and the court's walls, it came to about 484 parts. After the second judge's round-up to 14 bays per tier, it is 508 (340 + 168, table above).
- **The total.** The judge's 3,500 to 4,000 is close to this table's 3,300 plus contingency, and the table now shows the arithmetic.

**The second judge** (Sonnet), told of the "Future Korean first" palette, scored detail 8, architectural sense 8, fit 7, language and palette 7, walkability 8, buildable 7, and returned REVISE.

**It was right on every must-fix, and they are fixed:**

- **The lift stone** now is `lift_layout`'s own core: 16 by 30, its face 2.25 from the layout's centre. The doors are at −8 and +2.5 along plan y. The side argument is named as an API change, because the derived s here would be −1. The stone's corners and clears are recomputed: 19 each side.
- **The terrace way** round the stone is 19, not 24.
- **Finishes agree** between sections 6 and 7. Pylons, the name beam, the low tables and the jar ledges are dark TowerBand.
- **Palette names corrected:** Kit.Palette.Ceramic for the jars and vases, CharcoalWool for the sofas. Bronze trunks replace P:Bark, which is a Wood material.
- **The missing palette keys** are listed as a prerequisite.
- **The court's plate** moves under the seal (seal z 35 to 59, plate z 30.5 to 33.5).
- **The arms' slot walls** take a stated rhythm that fits 96.5.
- **The estimate** adds the arm coffers (62 each), the post-hall and terrace-hall ceilings, the 61 to 67 slab, and the round-up to 14 bays per tier. A "Changes outside the lobby" list is added.
- **The gallery distance** is corrected.
- **Its empty-floor points:**
  - the terrace hall now has benches and pines;
  - the post halls and vestibules have ledges with jars and vases;
  - the 61 to 67 slab is stated;
  - the terrace doors have heights;
  - all of these are on the never-cut list.
- **The bridges and the court** stay deliberately plain: the bridges are lintels to be seen from below, and the court is where the stadium's crowd lands.

**The third and final judge** (Sonnet) scored detail 8, architectural sense 8, fit 8, language and palette 8, walkability 7, buildable 8, and returned REVISE on three must-fixes. Each is fixed here, after the final judge, and not re-judged:

- **The lift stone now includes `lift_lobby`'s two return walls and its 9.5 hall** as a 26-wide alcove (the judge read the code correctly). The whole stone is 25.5 by 30, re-centred on (u +215, v 0). The layout's centre is 1 along plan +x from it (plan 1283.15, −512.55; faceX 1285.40). The lanes are 16.7 each side.
- **The arrival terrace door** moves to v 0, on the seal's line, so the pines at v ±30 flank its approach and stand 20 clear of it.
- **The tea counter's back cabinet** stands on the arm wall's centre pier (u +104.25 to +124.25), clear of both lit slots.
- **Its smaller points are taken too:**
  - no doors on the back-of-house walls;
  - four more benches on the inner galleries;
  - the stale numbers in these notes corrected;
  - the stool clearance restated as about 45.
