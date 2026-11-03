# Seoul 2100 towers, iteration 2: what the answers still miss, and the first trial's checks

For d2. This is a read-only analysis: no repo file or place was changed. It is written against brief 42 answers 67 to
91 on main (41ff783d) and asks nothing that was already answered there. The reference is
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
  - *Rec:* the foot ring's roof is a planted ledge with low planters and shrubs, seen from outside and from the lowest
    floors, and not walkable. It costs about 150 parts per tower.
- **The rig's portals inside the towers.** Answer 90 settles this: the column pairs rise through the shared lobbies
  and the trusses leave each tower's drum-side face at about 120 studs. The image shows no portals, which fits columns
  hidden in the bases.
  - What's left to check: the raft is cut round the two 8.8 m footings, the facade gets a framed cut-out where the
    truss leaves, and the column pair keeps the lobby's walkway width (section 4).
  - Answer 91's exits open into the lobby beside the columns. The pair is about 101 studs apart and about 20 in from
    the drum-side face, so the widened lobby takes the exits outside the pair.
- **The entrance arch loses its springing points** (missed). Answer 55's lit band springs at GUST's and SKY GATE's
  galleries, and answer 88 removes those galleries.
  - *Rec:* the arch springs from the two framing towers' foot rings, where they meet the drum, and still crowns at about
    45 studs over the grand entrance.
- **Below the street** (missed). s5's back-of-house switchbacks and service lifts stand at the podiums (r 100 to 110 m,
  their heads inside the galleries). Answer 89 moves them into the lobbies. A tower's raft (z -53 to 0) now covers r 77
  to about 165 m, so the technical levels' corridors to the towers (about 20 and 40 studs down) run into the raft.
  - *Rec:* each raft is cut by a corridor-sized slot to its lobby's stair and service lift. s5 routes the corridors to
    end under the lobby. The raft's checks treat the slot as an intended opening.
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

## 2. What answers 81 to 87 leave out

- **GUST's lit lines all wind one way.** In the image every lit line rises the same way, and none cross. Answer 86's
  face diagonals are only safe if they wind **with** the twist (counter-clockwise from above, like the corners). A
  diagonal of the other hand would make X shapes, which belong to NEEDLE.
  - *Rec:* each diagonal runs from its face's left corner at the foot to its right corner at the roof, seen from
    outside, with the twist.
- **NEEDLE's lit V needs a lit node and a ring.** In the image the top crossing is a glaring point of light, and a lit
  ring circles the tower right there, where the shaft meets the point.
  - *Rec:* a bright Tower white node plate at each top crossing. The 800 m deck's clear glass band, which already lights
    the floor, reads as that ring.
- **The tip.** NEEDLE's tip glows in the image.
  - *Rec:* the house mast lamp if there is one (s4 checks), otherwise a small steady Tower white cap.
- **SKY GATE's second long curve.** Besides the post's leg (answer 74), the frame's diagonal far edge carries on down
  the face as the sail's boundary to the far side of the foot. It's the image's other long lit curve.
  - *Rec:* add it as one more show line. That makes three runs on SKY GATE.
- **SKY GATE's soffit.** The beam's underside is ribbed and glows warm.
  - *Rec:* ribs in the house's warm lit finish, steady and outside the show.
- **The foot rings' planted roofs** are in section 1.

## 3. Choices that look off against the image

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
- **Fine as chosen:**
  - GUST at 1.3:1 can't be checked, since the image shows no depth.
  - Twenty-four sides reads round enough for NEEDLE.
  - SKY GATE's level and opening (700 to 785 m) match the image's proportions.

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
12. **Counts.** Print parts per tower and per chunk against the chunk cap. The towers are Persistent, so all their
    parts stay loaded. The place's part cap is the limit that applies, and the totals below are well inside it.

## 5. Part counts at answers 81 to 89

Basis: the facade rule's terms. Each facet gets 4 glass wedges and an edge per section, plus 2 floor-line parts per
floor (20-stud floor step). Mullions go every 8 studs of chord. A quarter of floors are lit, with 2 people per lit
facet.

| | facets × sections × floors | facade | crown, lines, foot ring | lobby (shared with the concourse) + sky floor | total | today |
|---|---|---|---|---|---|---|
| NEEDLE | 24 × 22 × 131 (to 800 m) | about 12,900 | about 1,400 (point, tiers, 4 bands, nodes, ring) | about 2,000 | **about 16,000** | 12,501 |
| GUST | 32 × 30 × 148 | about 20,200 | about 900 | about 2,000 | **about 23,000** | 20,057 |
| SKY GATE | 24 × 23 × 115 (to 700 m) | about 12,500 | about 2,700 (crown module, pod, ledge, 3 lines) | about 1,500 | **about 16,500** | 6,602 |
| **All three** | | | | | **about 55,500** | 39,550 |

- The planted foot-ring roofs add about 450.
- Removing the galleries saves about 600.
- With section 3's narrower SKY GATE crown, it's about 1,000 less.
- That's in line with answer 69's "roughly 60,000", well inside the cap.
