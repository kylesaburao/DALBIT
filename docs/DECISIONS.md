# Decision log

Every design decision made on 2026-10-27, in the order it was made. The
interview used `AskUserQuestion`; "(rec)" marks the option I recommended.
**Status** shows whether a later decision superseded it. The current,
consolidated result is `studio/Workspace.README.lua`.

## Interview rounds

### Round 1: root decisions
| # | Question | Options offered | Answer | Status |
|---|---|---|---|---|
| Q1 | Core experience | Hangout + light RP (rec) / Restaurant roleplay / Tycoon / Showcase | **"Hangout + light RP + functional k-bbq tables with ordering"** (user's own answer) | Current |
| Q2 | Target devices | PC-first, mobile OK (rec) / Mobile-first / PC-only fidelity | **"PC fidelity, no custom meshes"** (user's own answer) | Current |
| Q3 | Overall mood | Zoned bright→dark (rec) / Bright / Dark / Day–night shift | **Zoned bright → dark.** User: "There are sections in the restaurant which carry open modern concept with clear light, and there are more dimly lit sections in basement (accessed by modern staircase feature) for a more intimate feel" | Current (the "basement" became the lower floor of the junction) |
| Q4 | How Korean is the architecture | Subtle, abstracted (rec) / Hanok reinterpreted / Neutral | **Subtle, abstracted** | Current |

### Round 2: building, site, materials, scale
| # | Question | Answer | Status |
|---|---|---|---|
| Q5 | What is above ground besides the bright floor | User: "The place is in a section of a modern Seoul super tall highrise. The spawn area is in a elevator corridor. The entrance leads into a grand entrance hall that has direct view of the outside through the exterior facade wall. The restaurant is partitioned with an interior section, and an exterior section similar to this Singapore hotel (Pan Pacific Orchard)" + photo | Current |
| Q6 | Site / exterior | **Inside a larger tower** | Current |
| Q7 | Custom textures / MaterialVariants allowed? | **Built-in materials only** (rec was MaterialVariants allowed) | Current |
| Q8 | Scale convention | **Avatar-adjusted** (rec) | Current |

### Round 3
| # | Question | Answer | Status |
|---|---|---|---|
| Q9 | How the dim section relates to the bright floor | **Floor below, via feature stair** (rec) | Current |
| Q10 | What happens on the sky terrace | **Mixed**: grill tables near the interior, garden lounge further out | Current |
| Q11 | Time of day | **Fixed golden hour / dusk** (rec) | Current |
| Q12 | Skyline representation | **Modelled block towers** (rec) | Current |

### Round 4
| # | Question | Answer | Status |
|---|---|---|---|
| Q13 | Entrance hall centrepiece | **Water channel axis** (rec) | Current, modified: channels now split around the stair and end at its top edge |
| Q14 | Feature staircase form | **Monolithic concrete** (rec) | Current |
| Q15 | Main-floor material family | **Warm stone + oak** (rec) | Current |
| Q16 | Grill table design | **Stone top + black cylindrical hood**, hood doubles as pendant light (rec) | Current; main-floor tables later enlarged to seat 6 |

### Round 5
| # | Question | Answer | Status |
|---|---|---|---|
| Q17 | Lower floor character | **Dark stone + walnut** (rec) | Current |
| Q18 | Greenery | **Lush outside, sparse inside** (rec) | Current |
| Q19 | Terrace grill tables | User's own design: **"Freestanding horizontal vent along table axis. It animates to raise up by a tiny bit when someone sits at the table"** | Current |
| Q20 | Accent colour | **Brass / copper metal accent** (rec was "only fire, food and green") | Current: brass/copper accent; otherwise colour only from fire, food, plants |

### Round 6
| # | Question | Answer | Status |
|---|---|---|---|
| Q21 | Indoor hood vs terrace vent | **Two variants with shared details** (black finish, brass trim, both respond to seating: indoor hood lowers slightly and warms) (rec) | Current |
| Q22 | Terrace soffit (no real mirrors possible) | **Oak slats + linear lights** (rec) | Current |
| Q23 | Façade language | **Glass + vertical fins** (rec) | Current (fins became kinetic in Q43) |
| Q24 | UI style | **Minimal editorial** (rec) | Current |

### Round 7
| # | Question | Answer | Status |
|---|---|---|---|
| Q25 | Which spaces exist (multi-select) | **All four**: open kitchen + butcher counter, bar, private rooms (lower floor), lounge waiting area | Current |
| Q26 | Form language | **Orthogonal + rare curves** (rec) | Current |
| Q27 | Visible light sources | **Hidden + hood pendants**, one warm colour temperature (rec) | Current |
| Q28 | Elevator corridor (spawn) character | **Tower lobby, dark + brass** (rec) | Current |

### Round 8 (user interrupted to ask for plan options)
| # | Question | Answer | Status |
|---|---|---|---|
| Q29 | Main floor plan arrangement | Not answered; user asked for multiple floor plans rendered in chat (see PLAN-EVOLUTION.md) → chose option **C, ring around the core**, then reworked it | Superseded by C2 → C3 |
| Q30 | Where the bar lives | **Lower floor** (rec) | Current (glass-enclosed bar) |
| Q31 | Lower floor composition | **Open communal grill** + private rooms | Current |
| Q32 | Key heights | **Taller: hall 48 / main 24 / lower 16** | Modified by Q38: whole main floor is one 48 volume; lower floor 16 kept |

### Structural reframe (user, between rounds)
- "Expand on option C, but make the core smaller. … imagine that the tower was
  designed to have a vast BBQ section … Instead of many smaller columns,
  imagine that the restaurant base and ceiling are vast transfer slabs with
  the columns massively sized" + construction photo.
- "This is one of Seoul's largest towers. Place it more in future engineering
  assuming the year is 2100."

### Round 9
| # | Question | Answer | Status |
|---|---|---|---|
| Q33 | How 2100 shows | **Quiet future** (rec) | Current |
| Q34 | Altitude | **~600 m, peers at eye level** (rec) | Current |
| Q35 | Primary structure | **8 ring mega-columns** (rec was 4 corner super-columns) | Current, plus a cruciform centre column added later |
| Q36 | Terrace concept | **Wind portal** (rec) | Current |

### Round 10
| # | Question | Answer | Status |
|---|---|---|---|
| Q37 | East wing beyond the portal | **Glass dining pavilion** (rec) | Current |
| Q38 | Main floor ceiling | **Full 48 + floating oak rafts at 24 above the floor** (rec) | Current (rafts at +44 on the single datum) |
| Q39 | Mega-column finish | **Raw board-formed** (rec was seamless pale monolith) | Current |
| Q40 | Visible tuned mass damper | Answered "Yes, in the stair void", then user: **"No dampener"** | Removed |

### Round 11
| # | Question | Answer | Status |
|---|---|---|---|
| Q41 | Dimension standard | **Set B: 240 plate** (rec): core 48, columns Ø16 inset 20, portal 56, east wing 40, mega-decks 12, doors 10 × 6, 4-stud grid | Current (door widths later refined) |
| Q42 | Mega-deck edge | **Board-formed band** with recessed brass line (rec) | Current |
| Q43 | Kinetic fins | **Slow living motion** (rec) | Current |
| Q44 | Skyline life | **Sparse, slow air traffic** (rec) | Current |

### Round 12
| # | Question | Answer | Status |
|---|---|---|---|
| Q45 | What anchors the stair void (no damper) | **Light shaft** (rec was water cascade) | Current |
| Q46 | Lower floor footprint | **Under the interior only** (rec) | Superseded: the area under portal + wing became the night club + speakeasy |
| Q47 | Brand expression | **Discreet brass mark** (rec) | Current |
| Q48 | Sound | **Zoned soundscape** (rec) | Current, extended with the hall DJ and the club |

### Round 13 (final)
| # | Question | Answer | Status |
|---|---|---|---|
| Q49 | Furniture vocabulary per zone | **As proposed** (rec) | Current |
| Q50 | Portal cabanas | **Oak frame + fabric** that sways (rec) | Current |
| Q51 | First construction milestone | **Vertical slice** (rec) | Current: the next step |
| Q52 | Where the design language is recorded | **Workspace.README only** | Extended: on 2026-10-27 the user asked for everything to be documented in this git repo too |

## Corrections after the interview (in order)

1. **Staircase closer to the centre** ("it is a major piece"): stair moved onto
   the entry axis directly in front of the core door; water channel split
   around it.
2. Asked for a **high-fidelity structural plan image** → `plans/render_plan.py`
   + sheet. While drawing, I (Claude) made two geometry calls the user was
   told about: the entry axis sits between grid A and B rather than on the
   plate centre (so the grid-B column doesn't block the view), and the east
   ring columns fall inside the east wing.
3. **Cruciform centre column**, "+ shape, similarly thick" → arms 16 thick at
   grid B2. Span first 40, reduced to 32 in correction 10.
4. **DJ in the entrance hall**, between the water channels, back against the
   façade.
5. **Main-floor BBQ tables seat 6** (12 × 6 top, one grill + hood).
6. **Lower-floor bar lounge has seats on all sides** of each table.
7. **Fix collision** between the communal counter and a west private room.
8. **Replace the mechanical zone** (under portal + east wing) with a **dimly
   lit night club**; then "It is behind a wall".
9. **Glass-enclose the lower-floor bar.**
10. Lower private rooms **stay at 4 seats**; columns A3/B3 **stay as features
    inside rooms with sufficient margin**; **review the plan for
    margin/spacing issues** (the centre column was blocking the core-side
    walkway). Result: a clearance standard (12 / 6 / 6), cross span 40 → 32,
    core/stair/axis group shifted 4 studs west (axis x = 68), water channels
    moved out to give 12-wide lanes beside the stair, kitchen pulled clear of
    core and column A2, north private rooms re-divided around A3/B3.
11. **Club partition**: top ⅔ night club ("fill the space more"), bottom ⅓
    speakeasy.
12. **Water feature pulled back** to end at the stair's top edge.
    **Speakeasy only accessible from the club.** **Club behind a 2-stage
    door** (flush door, then inner door, like an entry zone). **Dance floor and
    DJ toward the façade wall.** Club organised like the concentric club
    reference but with square geometry.
13. **Dance floor steps down, not up.** "The club is not much of a club: focus
    more on the dance space. This is not a bar, it is a club." → a large
    sunken pit is the room; bar reduced to a small service bar.
14. **Glass bar had no space to walk** → bar glass pulled back to leave 12
    between the stair and the bar; 12.9 clear inside.
15. **Fable review** requested → verdict NOT READY; user: "Fix the issues" →
    all 12 findings fixed (see the review file), plus a walkability
    flood-fill check added to the script.
16. **Write the complete design language to the Roblox workspace** →
    `Workspace.README` created (disabled Script).
17. **Initialise git and document everything** → this repo's docs.

## Decisions made by Claude while drawing (shown to the user, not objected to)

- Entry axis on the core centreline at x = 68, between grid A and B.
- Core at x 44–92, y 116–164; stair void x 48–88, y 52–92; light shaft x 62–74.
- Wind portal x 144–200 through the east third; east wing x 200–240.
- Kitchen west of the core; service lift opens west (main) / north (lower).
- Host desk against the core, east of the lift-lobby door; wordmark west of it.
- Night club entry axis y = 170; vestibule with coat check + security;
  12-wide lane to the pit; DJ platform against the east façade wall.
- Sliding openings: 14 wide, interior → portal at y 90–104, portal → wing at
  y 104–118.
- Single height datum = lower finished floor ±0.
