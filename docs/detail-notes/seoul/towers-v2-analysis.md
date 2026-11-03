# Seoul 2100 towers, iteration 2: what the answers still miss, and the first trial's checks

For d2. This is a read-only analysis: no repo file or place was changed. It is written against brief 42 answers 67 to
104 on main (df9ebe57). Every question in it is now answered; section 6 lists what is still open. The reference is
`docs/detail-notes/seoul/towers-v2-reference.png`, the same image as `images/5.png`. My crops are local only, in
`scratchpad/crops/` (`m_left`, `m_right` and `m_back` are the tower feet).

Units: studs (0.3 m), z from the street. Radii are from the stadium's centre, archive geometry in metres.

## 1. How the buildings meet the stadium, the plaza and each other

What the image shows at the feet:
- **Tower against drum** (answers 88 and 89 have this). GUST's foot ring and the drum's front arc stand side by side
  with only a strip of plaza between them in front, and touch behind. SKY GATE's foot is half hidden behind the drum's
  right end. NEEDLE's podium rises straight out of the drum's back.
- **Each tower has its own podium drum** (missed). The lit finned ring of answer 87 is a podium about two thirds of the
  stadium drum's height (about 40 to 45 studs, which matches the lobby top). Its fins match the stadium's, and **its roof
  is planted**: shrubs and small trees line the ring's top round GUST and NEEDLE, and SKY GATE has a planted ledge at
  the same level.
  - **Settled by answer 96:** a walkable planted terrace, not the non-walkable ledge I recommended. What it needs is
    in section 3a.
- **The rig's portals inside the towers.** Answer 90 settles this: the column pairs rise through the shared lobbies
  and the trusses leave each tower's drum-side face at about 120 studs. The image shows no portals, which fits columns
  hidden in the bases.
  - What's left to check: the raft is cut round the two 8.8 m footings, the facade gets a framed cut-out where the
    truss leaves, and the column pair keeps the lobby's walkway width (section 4).
  - Answer 91's exits open into the lobby beside the columns. The pair is about 101 studs apart and about 20 in from
    the drum-side face, so the widened lobby takes the exits outside the pair.
- **The entrance arch loses its springing points** (missed). Answer 55's lit band springs at GUST's and SKY GATE's
  galleries, and answer 88 removes those galleries.
  - **Settled by answer 99:** the arch springs from the two framing towers' foot rings, where they meet the drum, and
    still peaks about 45 studs over the grand entrance.
- **Below the street** (missed). s5's back-of-house switchbacks and service lifts stand at the podiums (r 100 to 110 m,
  their heads inside the galleries). Answer 89 moves them into the lobbies. A tower's raft (z -53 to 0) now covers r 77
  to about 165 m, so the technical levels' corridors to the towers (about 20 and 40 studs down) run into the raft.
  - **Settled by answer 100:** each raft gets a corridor-sized slot to its lobby's stair and service lift. s5 routes
    the corridors to end under the lobby, and the raft's checks treat the slot as an intended opening.
- **Where the towers land and what that frees** (numbers for s1). A tower's centre sits about its half depth plus the
  fins' r 252 (s2 and s4) from the stadium's centre:
  - **GUST:** about (1504, -540), from (1458, -619). Its south reach (about 173 to 185) ends near y -715 to -725, about
    50 north of Hanmadang-gil's north edge (y -772). **The road no longer needs to move**, unless the raft reaches
    further. The west reach ends near x 1310, about 38 from the road's west leg (east edge x 1272).
  - **SKY GATE:** about (1504, 140).
  - **The gap between the framing pair's feet:** about y -355 to 0 in front, about 105 m, with the drum's front arc and
    the grand entrance between them, as in the image.
  - **NEEDLE:** about (2095, -200). Its foot spans about x 1952 to 2238 and y -363 to -37. **s5's truck ramp (x 1998 to
    2022, running north to about y -298) and its dock hall now fall inside NEEDLE's footprint.** At y -298, NEEDLE's
    round foot spans x 1986 to 2214. Answer 78 already moves them. The yard (y -580 to -490) stays about 127 clear, and
    the plate's east edge about 170.
- **Things the image has that I don't recommend adding.** I'm noting them so they're a choice, not an oversight:
  - **Curved roof decks:** planted decks at about the drum's roof height spread out behind the stadium on both sides of
    NEEDLE, and one leads off left past GUST. They read as landscaped podium roofs or raised walkways, but neither the
    archive nor the answers has them.
  - **A second curving road:** a road with car trails runs round SKY GATE's outer (north) side. The plan has
    Hanmadang-gil only on GUST's side, and the north promenade is enough.
  - **No visible rig:** the stadium shows an open court ringed by trees and no rig, production towers or megacolumns.
    The show depends on the rig, so it stays, but the user may notice the difference.
- **No sky bridges:** the towers don't link to each other above the ground, and nothing is needed.

## 2. What answers 81 to 87 left out (settled by answers 101 to 103)

- **GUST's lit lines all wind one way.** In the image every lit line rises the same way, and none cross. Answer 86's
  face diagonals are only safe if they wind **with** the twist (counter-clockwise from above, like the corners). A
  diagonal of the other hand would make X shapes, which belong to NEEDLE.
  - **Settled by answer 101:** each diagonal runs from its face's left corner at the foot to its right corner at the
    roof, seen from outside, with the twist.
- **NEEDLE's lit V needs a lit node and a ring.** In the image the top crossing is a glaring point of light, and a lit
  ring circles the tower right there, where the shaft meets the point.
  - **Settled by answer 102:** a bright Tower white node plate at each top crossing (one plate, not two coplanar
    bands). The 800 m deck's clear glass band reads as that ring.
- **The tip.** NEEDLE's tip glows in the image.
  - **Settled by answer 102:** the house mast lamp if there is one (s4 checks), otherwise a small steady Tower white cap.
- **SKY GATE's second long curve.** Besides the post's leg (answer 74), the frame's diagonal far edge carries on down
  the face as the sail's boundary to the far side of the foot. It's the image's other long lit curve.
  - **Settled by answer 103:** it becomes a third show line on SKY GATE.
- **SKY GATE's soffit.** The beam's underside is ribbed and glows warm.
  - **Settled by answer 103:** ribs in the house's warm lit finish, steady and outside the show.
- **The foot rings' planted roofs** are in section 1.

## 3. Choices that looked off against the image (all settled)

All three points below were taken as recommended:
- answer 93: GUST's step runs side by side, with the outer half taller;
- answer 94: SKY GATE narrows, 306 / 190 / 190;
- answer 95: NEEDLE's fuller shaft uses the width formula below.

The reasoning stays for the record.

- **GUST's stepped top: which half is taller.** In the image the step reads side by side from the boulevard, and the
  **outer** half (away from NEEDLE) is the taller one: y 262 against 289. Answer 81 makes "the half toward the
  boulevard" taller, which puts the step front to back. Seen from the boulevard the front half would then hide the
  lower back half, and the step would barely show.
  - *Rec:* run the step line west to east, with the outer (south) half taller, so the step shows in the boulevard
    silhouette as in the image.
  - My own earlier note that the axis-side half was taller was wrong. The image shows the outer half.
- **SKY GATE's flare is much smaller than the image's.**
  - Answer 83 has a 15% flare and "no other taper". In the image the foot is about 1.6 to 1.7 times the waist
    (270 px against 160 px), and the crown is only about 0.6 of the foot.
  - Measured from twice the archive's foot (306 across), 15% gives a body about 266 wide all the way up, about 2.8
    times the archive's crown. That is much bulkier at the top than the image's slim crown and frame.
  - *Rec:* foot 306, waist about 190 at two thirds of the height, crown about 190 (twice the archive's crown). The axis
    side hollows most, as the image's sail does.
  - The site is unchanged, because the foot is the same. It's about 1,000 fewer parts.
- **NEEDLE's taper is straighter than the image's.**
  - Answer 82 keeps the archive's straight taper (0.6 of the foot at half height). The image is fuller, at about 0.79.
  - At the point's foot the two nearly agree (0.42 against 0.49), so the difference is mid-height: a cone rather than a
    bullet.
  - *Rec:* ask d2 whether "the archive's taper" was meant literally. If not, use width = foot × (1 − 0.55 × (z / 800 m)^1.6)
    to the point's foot.
- **Already fine as chosen:**
  - GUST at 1.3:1 can't be checked, since the image shows no depth.
  - Twenty-four sides reads round enough for NEEDLE.
  - SKY GATE's level and opening (700 to 785 m) match the image's proportions.

## 3a. The walkable foot-ring terrace (answer 96)

Where each question stands:
- **Q-T2 (access):** settled by answers 97 and 104. Both access routes are built:
  - a wide open stair from the lobby (shared with the concourse) through a glass door;
  - a terrace-level lift stop reading "3층 테라스 TERRACE", with a button showing 3.
- **Q-T3 (edge):** settled by answer 98, which is my recommendation: a waist-high glass rail at the outer edge, a planter
  strip on its inner side, built through the Kit joint helper.
- **Q-T1, Q-T4 and Q-T5:** d2 reports my recommendations taken. They are not yet recorded as numbered answers in brief
  42 (section 6). Those recommendations are:
  - Q-T1: the ring 24 proud of the foot;
  - Q-T4: glazed end screens behind the drum's fins, and no link onto the drum;
  - Q-T5: shrub beds and trees, benches set away from the guard and the glass, bollards.

House values used below:
- the Sky Garden's guard: GUARD_H 3.5, glass on a stone shoe with a brass rail;
- the Sky Garden's stair: RISER 1, TREAD 3, STAIR_W 12;
- the primary walkway, CLEAR_PRIMARY 12;
- the lobby's top at 40 (two 20-stud floors), with its ceiling at 37.6.

That puts the terrace's finished floor at about 42, on the ring's roof.

**Q-T1. How deep the terrace is, and where it sits.**
1. *(Rec)* The ring stands **24 studs proud of the tower's foot** on every side except the drum side, so in plan it's a
   horseshoe, since the tower meets the drum directly there (answer 88). From the edge inward:
   - the guard, 1 stud;
   - a raised planter band, 4;
   - the walk, 12 (primary);
   - a 6-stud zone of planting bays and benches;
   - 1 stud clear of the tower's glass.

   This matches the image, where the ring is wider than the tower. It adds 24 to each footprint, but nothing on the
   drum side:
   - GUST's south reach comes to about y -740 to -750, about 22 to 32 north of Hanmadang-gil's north edge (y -772).
     s1 checks.
   - NEEDLE's foot grows to about x 1952 to 2262 and y -387 to -13; the ramp and dock are moving anyway (answer 78).
   - SKY GATE's north reach grows by 24.

   s1's footprints(ctx) takes the ring's outline.
2. Set the shaft back 24 above the lobby instead, so the terrace stays inside today's footprint. That needs no site
   change, but the shaft's foot is 48 narrower than answer 69's 2x.

**Q-T2. How players get up.** (Settled by 97 and 104, as option 1. d2's own recommendation had been the stair alone.)
1. *(Rec)* Both of these:
   - **An open feature stair** in each lobby: two flights of about 21 risers (1 riser, 3 tread, 12 wide), each about
     63 studs long, with a 12-stud landing. Its footprint is about 75 × 26, up to a mezzanine landing just inside the
     facade at the terrace's level, with one set of glass doors onto the terrace on the plaza side (the boulevard side
     for GUST and SKY GATE, east for NEEDLE).
   - **A third stop** on the tower's lift bank: 테라스 TERRACE, opening onto the same mezzanine. The storey figure is 3
     by answer 67's rule (12.6 m), and the directory plate lists three floors. Answer 104 sets the label as
     3층 테라스 TERRACE. That's b3's data on the lift runtime
     (answer 19).

   The lobby at 2x (about 280 × 320) has room for the stair beside the core, the desk, the portal column pair (90),
   the two exits (91) and s5's back-of-house stair and service lift (89).
2. The stair only. No lift change, but the terrace is a climb.
3. An outdoor stair from the plaza up the ring's face. It's a public route that doesn't pass through the lobby, but
   the image has no such stair.

**Q-T3. The edge.**
1. *(Rec)* The Sky Garden's guard (stone shoe, clear glass, brass rail, 3.5 tall) on the ring's lit cornice, all the way
   round the outer edge. The raised planters stand just inside it, so the shrubs show over the cornice from the plaza,
   as in the image, while the glass keeps them in view. At each door set the guard runs on unbroken; doors open only
   from the facade. This is a normal house guard with no anti-climb measures (the house rule: keep it fun). A player
   who jumps it lands on the plaza, about 42 studs down.
2. The guard set behind the planters, with the beds at the very edge. The planting reads better from below, but the
   beds become a ledge a player can jump into.

**Q-T4. Where the terrace meets the drum and its fins.**
1. *(Rec)* The horseshoe ends a planter's width short of the drum, at about 42.
   - **Above the terrace:** the drum's fins (answer 89) rise past it about 25 more studs, to 67. Behind them is open air
     over the concourse roof (about 27), a 15-stud drop.
   - **The end screen:** each end closes with a full-height glazed screen from the tower's glass to the guard, standing
     behind the fins, so no player can step between fins.
   - **The fins themselves** sweep up round the ring's outer face to the terrace's cornice and stop under the guard.
     Only the drum's fins carry on up.
   - **The entrance arch** (my rec in section 1) springs from the framing towers' ring faces below the terrace's
     cornice, clear of the walk.
   - The terrace has no link onto the drum's roof, which isn't a player area.
2. Carry the terrace on to a viewing balcony behind the drum's fins, looking into the stadium. That's a strong view of
   the show, but it is new walkable roof on s2's drum, a 15-stud drop needs guarding, and the drum crown has to be
   reworked.

**Q-T5. What's on it.**
1. *(Rec)*
   - **Planting:** raised beds of shrubs, with a small tree every 30 to 40 studs (the house's StreetKit planter and
     trees).
   - **Seating:** four to six benches facing out, floating in the planting bays (they don't stand against the glass or
     the guard).
   - **Light:** low bollard lights every 24 studs.

   The benches can only be sat on once DalbitSeoul is in Kit.Seats.Roots. That's s4's open ask to studio/npc, and it
   blocks the sky floors' seats too.
2. Planting and lights only, no benches.

**Part cost per tower (rec answers).**

| Item | Parts |
|---|---|
| Deck slabs (one per facet run, under Roblox's 2,048-stud limit) | about 30 |
| Ring roof and soffit | about 30 |
| Guard, 3 parts a straight run | about 100 |
| Planter beds | about 75 |
| Shrubs and 20-odd trees | about 250 |
| Benches | about 30 |
| Bollards | about 35 |
| Door set and the facade's door cut | about 20 |
| End screens | about 10 |
| Lobby stair and mezzanine with its guard | about 90 |
| Lift landing | about 80 |
| **Total** | **about 750** |

About **2,250 for the three towers**, against about 450 for the ledge I first recommended.

## 4. The first v2 trial: risks and checks

**Geometry and facade**
1. **GUST's twisted, chamfered facets.**
   - Keep each ring section's turn at 3 to 4 degrees, about 25 to 30 sections.
   - Run check_panels and check_people on the twisted faces. They were written for the old fixed ellipse, and a flat
     lit panel on a warped facet can poke through the glass.
   - The corner lines sit on a chamfer: put a vertex in the chamfer's middle, or set the line on one chamfer edge, so
     each member stays straight within a section.
2. **NEEDLE's 10-stud bands over a 24-sided body.** A flat band cut across a facet fold can dip into the glass.
   - Check the band's clearance at every fold.
   - Where two bands cross, give the node one plate and not two coplanar bands, to avoid surfaces fighting.
3. **NEEDLE's deck under the point.** The point's glass slopes inward above the 800 m floor.
   - Check the headroom at the deck's edge.
   - Check the guards' set-back from slanted glass (the Sky Garden's guard rule).
   - Check that the clear band doesn't cut across a band's line.
4. **SKY GATE's crown module.**
   - The joint with the shaft's last ring at 700 m: no gap, no coplanar faces.
   - The pod's floor against the ledge.
   - The opening's glazed inner faces.
   - **Guards round the open-air ledge**, which is open at both ends 700 m up. A walk along the edge in Play is the check.
   - From the boulevard's west end and from Moonlight's plaza, sky shows through the opening and the pod doesn't block
     it (one capture).
5. **The joint with the drum** (s2 and s4).
   - The drum's fins wrap round the foot ring with no fin meeting the tower's glass.
   - The concourse opening into the lobby is at least the walkway width.
   - s2's new walkability check (answer 80) covers the lobby side of the joint too.
   - The portal columns in the lobby keep that width clear.
6. **The truss out of the facade** (answer 90). A framed opening in the drum-side face at about 117 to 130 studs (35 to
   39 m) with no glass part through the truss chords. The facade rule needs a cut-out, as it has clear bands now.

**Site**

7. **footprints(ctx).**
   - It uses the real polygons: GUST's chamfered corners reach about 185, which an r 140 circle misses.
   - The rafts are cut round the portal footings and s5's corridor slots.
   - Re-run the clearances to the ramp, yard, road and plate edge after s5 moves the ramp and dock clear of NEEDLE.

**Lifts and sky floors**

8. **Cores.** Each 23.5 × 30 core stands at the same plan point in the lobby and the sky floor. Check that the hall's
   mouth has clear floor at both levels: GUST's sky floor has turned about 85 degrees from its lobby.
   - **SKY GATE:** at 700 m the post and opening sit on the axis side, and the opening's north edge comes within about
     13 to 26 of the tower's centre, depending on the crown's half-width there. Shift its core about 20 to 30 studs
     north at both landings, so the hall (facing west, answer 49) has a lobby strip of at least 18 to the pod.
9. **Sky floors.**
   - The telescopes' plates name the towers in view from the new centres.
   - The bars (6 to 8 stools) and sofa groups float off the glass (answer 79). On GUST the room is turned, so check the
     furniture against the rotated glass, not the plan axes.

**Show and lights**

10. **Show lines** (answer 63). Fewer and longer:
    - NEEDLE 4 bands plus the foot ring and crown;
    - GUST 4 corners, 4 diagonals, the roof outline and foot ring;
    - SKY GATE the frame, the leg and the sail curve.

    The ArchDomains are regenerated with samples numbered from the bottom up. Send s3 the new run list, since its Room
    module reads the domains.
11. **CityLights.** Panel and person names unchanged, a quarter of floors lit (answer 75). Check that no lit panel
    falls in the clear bands, in SKY GATE's crown module or in the point.
**The foot-ring terraces (answer 96)**

12. **Walkability.**
    - The 12-stud walk is clear all round the horseshoe: no planter, bench, bollard or door leaf pinches it.
    - A 12-stud ring is clear round the stair's head and the lift's mouth on the mezzanine (s2's answer-80 check, applied
      here).
13. **Guarding.**
    - The guard is continuous at every corner, facet turn and door set.
    - Each end screen closes the gap to the drum's fins with no opening a player fits through.
    - The mezzanine inside has its own guard on the stair well.
14. **The facade at the terrace.** The first floor band (40 to 60) on the door facets gets clear glass and a door
    opening. That's a facade-rule cut-out like the clear bands. Check that:
    - no lit panel or person falls on those facets (CityLights);
    - on GUST the shaft's twist starts above the terrace's band, so the doors' facets are square.
15. **One Play walk.** The route is:
    - plaza → lobby → stair → mezzanine → doors → once round the terrace to both ends at the drum;
    - then the terrace lift stop back down to the lobby (b3's stop);
    - then a jump off the guard, landing on the plaza.

16. **Counts.** Print parts per tower and per chunk against the chunk cap. The towers are Persistent, so all their
    parts stay loaded. The place's part cap is the limit that applies, and the totals below are well inside it.

## 5. Part counts at answers 81 to 96

Basis: the facade rule's terms. Each facet gets 4 glass wedges and an edge per section, plus 2 floor-line parts per
floor (20-stud floor step). Mullions go every 8 studs of chord. A quarter of floors are lit, with 2 people per lit
facet.

| | facets × sections × floors | facade | crown, lines, foot ring | lobby (shared with the concourse) + sky floor | total | today |
|---|---|---|---|---|---|---|
| NEEDLE | 24 × 22 × 131 (to 800 m) | about 12,900 | about 1,400 (point, tiers, 4 bands, nodes, ring) | about 2,000 | **about 16,000** | 12,501 |
| GUST | 32 × 30 × 148 | about 20,200 | about 900 | about 2,000 | **about 23,000** | 20,057 |
| SKY GATE | 24 × 23 × 115 (to 700 m) | about 11,500 (narrowed, answer 94) | about 2,700 (crown module, pod, ledge, 3 lines) | about 1,500 | **about 15,500** | 6,602 |
| Foot-ring terraces (answer 96) | | | | | **about 2,250** | none |
| Galleries removed (answer 88) | | | | | **about -600** | |
| **All three** | | | | | **about 56,000** | 39,550 |

That's in line with answer 69's "roughly 60,000", well inside the cap.

## 6. Still open

1. **Recording the terrace decisions.** Q-T1 (24 proud, horseshoe), Q-T4 (end screens, no drum link) and Q-T5
   (planting, benches, bollards) were taken according to d2, but brief 42 has no numbered answer for them yet.
2. **s1: GUST's clearance to Hanmadang-gil.** With the 24-stud ring, about 22 to 32 studs remain to the road's north
   edge. footprints(ctx) has to include the ring's outline and the raft's real extent.
3. **s1 and s5: the ramp and dock.** s5's truck ramp and dock hall fall inside NEEDLE's foot. Answer 78 moves them, but
   it isn't done yet.
4. **b3: the lift data.**
   - Each tower gets a third stop, 3층 테라스 TERRACE (answers 97, 104).
   - SKY GATE's sky floor moves to 700 m, storey 175 (answer 84).
   - Each tower's directory plate gets three floors.
5. **s4: SKY GATE's core.** It shifts 20 to 30 studs north at both landings (trial check 8). This is a build detail, not
   yet settled in writing.
6. **s4: the mast lamp.** Does the house have one (answer 102)?
7. **studio/npc: seats.** DalbitSeoul isn't in Kit.Seats.Roots, so the terrace benches and the sky floors' seats and
   stools can't be sat on yet. This is s4's open ask.
8. **s3: the show lines.** The new run list for the Room module:
   - NEEDLE: 4 bands, the foot ring and the crown;
   - GUST: 4 corners, 4 diagonals, the roof outline and the foot ring;
   - SKY GATE: the frame, the leg and the sail curve.
9. **The user's test-place message.** "Use the new testplace handed to you for expediting tower v2" reached me, but I
   have no place details and my brief is read-only. I took no action. It probably belongs to s4 or d2.
