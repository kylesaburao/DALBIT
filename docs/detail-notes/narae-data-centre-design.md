# 나래 NARAE and the GUST data centre

**MOONLIGHT design record, 28 December 2026.** A future destination in Seoul, 2100.
The [decision record](#decision-record) identifies the owner's choices. The rest of this
note develops those choices into a proposed design. Details beyond the recorded answers
are autonomous design recommendations. This note assigns no phase, place, build or release.

Imagine waiting in a sky car at SKY GATE. A friend in GUST can see why the car is
still on the pad. They watch the reservation change, read the departure confirmation
and see the car lift away. Looking down through the steel walkway, they can see the
scale of the machine that runs the district. Nobody can point to a drawer and say
that it handled this particular flight.

Three rules hold the design together.

1. **One intelligence, one shared compute pool.** The fictional frontier model serves
   the entire development. Services have distinct responsibilities. Compute is interchangeable.
2. **The world supplies the evidence.** Luau runs the game. Real events drive the
   operational story. Power, cooling and compute demand are explicitly simulated.
3. **Visitors can inspect the facility. NARAE declines to discuss herself.**
   Engineering panels, service records and the assistant have different jobs.

**Contents** — [Floor survey](#the-floor-above-the-bbq) /
[Café walk](#five-café-lounges-on-the-suspended-walk) / [Drink machines](#one-machine-one-drink) / [Roblox trial](#roblox-construction-study) / [Visit](#the-visit) / [Architecture](#physical-language) /
[Assistant](#narae-at-a-terminal) / [Operations room](#the-operations-room) /
[Events](#reporting-contract) / [Demand](#how-the-hall-responds) /
[Study limits](#boundaries-of-the-study) / [Decisions](#decision-record)

## The floor above the BBQ

**Location chosen.** Occupy the first full GUST volume directly over MOONLIGHT.
The data centre takes the entire plate, including plant, circulation, structure,
the suspended room and five café lounges at the façade. Looking between
rows should usually reveal more machinery. Give the city to a few deliberate pauses
in the walk. The lift column and massive supporting columns take precedence over
the rack grid.

![Proposed GUST plate with lift core, sixteen upper columns, five windows and engineering tables](narae-structure.svg)

The [structural study](narae-structure.svg) shows both levels together.
Orange is the suspended room, bridge and public stair. Red is the occupied
footprint of the two engineering tables on the machine floor below. The [upper walk](narae-promenade.svg) connects all five lounges.
The floor study accommodates **1,694 cabinet positions in 123 runs**. This is a concept
capacity before Roblox part, streaming and performance measurements.

### Measured envelope

The source survey and a separate MOONLIGHT Studio MCP inspection in Edit mode
identified the upper block (`Gust.slice-3-0-0`) and the cap of the junction
(`Gust.junction-3-0-0`). Values here are a record of the survey in studs.
Read the owning plans again for construction. Heights in this table are world Y.

| Feature | Survey | Design implication |
|---|---|---|
| BBQ | Main floor Y 32. Its plate is 240 by 240. Column heads meet the soffit at Y 80. The upper mega-deck runs from Y 80 to 92 | The restaurant is one room inside a larger junction |
| Junction cap | The 495 by 385 roof slab in the lower orientation reaches Y 100 | Keep clear of the cap, its rim and raised corners |
| First upper block | 445 by 340 with 51 cut off both edges at each corner. Base slab Y 92 to 98 | The gross octagonal outline covers 146,098 square studs before recesses and structure |
| Upper glass | Main inner faces about 212.25 and 159.75 from the axis | The span between opposite main faces is about 424.5 by 319.5. Chamfers and scenery further reduce the space |
| Opaque scenery | The main backing faces lie about 207.35 and 154.85 from the axis. The diagonal limit is approximately `abs(u) + abs(v) = 320.14` | Treat the backing as occupied until specific bays are redesigned |
| First façade tier | Glass spans Y 98 to about 210.55. The next eave begins around Y 200.57. The window rhythm is 14 studs | No ordinary interior slab was found dividing this tier. The 100.57 studs from cap to eave are a gross height interval, not guaranteed headroom |
| Rotation | Common axis at world X 1460.116, Z −231.491. BBQ yaw −30.928°, upper yaw −60.928° | Keep the lift core on its measured bearing. Align the rest of the floor to the upper block |

Sources include the [GUST blocks](../../tools/rs/seoul-facades/src/study/gust/blocks.rs),
[upper slab](../../tools/rs/seoul-facades/src/study/gust/block.rs),
[junction roof](../../tools/rs/seoul-facades/src/study/gust/junction.rs),
[generated upper slice](../../studio/context/SeoulPlanTowers10.luau#L4068-L4082),
[building transform](../../studio/build/BuildingFrame.luau) and
[BBQ structure](../../studio/build/Build/Systems.luau). World street level is
Y −2,000. The tower study's elevation 2,092 therefore means Y 92, not Y 2,092.

### Reserve the lift and structure first

Use [the BBQ plan](../../plans/render_plan.py) for the source axes. For a point
`(x, y)` on that plate, subtract `(68, 134)`, then rotate by +30° for the
coordinates `(u, v)` below. The upper origin is GUST's axis and v increases
toward the upper plan's north. The resulting coordinates are rounded for reading.

| BBQ plan key | Lower plate coordinates | Projection in upper studs |
|---|---|---|
| CORE | x 44–92, y 116–164 | 48 by 48, centred at (−3.00, 5.20), rotated with the old grid |
| LOBBY and CORE_DOOR | x 58–78, y 118–150. Door x 62–74 on y 116 | Keep the two banks of three, south opening and a clear approach to the bridge |
| SVC_LIFT and FIRE_STAIR | x 46–62, y 151–162 and x 64–90, y 151–162 | Preserve both inside the core and keep access separate from the passenger banks |
| A1, B1, C1 | x 20, 120, 220 on y 20 | (15.43, −122.73), (102.03, −72.73), (188.64, −22.73) |
| A2, B2, C2 | Same x on y 120 | (−34.57, −36.12), (52.03, 13.88), (138.64, 63.88) |
| A3, B3, C3 | Same x on y 220 | (−84.57, 50.48), (2.03, 100.48), (88.64, 150.48) |

**The core really is turned.** In MOONLIGHT Edit, the four core walls and all
six lift seams on both levels agree. In world X,Z the upper glass gives axes
u = (0.485908, 0.874010) and v = (0.874010, −0.485908). The core axes are
(0.857814, 0.513961) and (0.513961, −0.857814). Taking their dot products
gives +30° counterclockwise on the upper plan. The measured wall centre
(1463.200, −236.638) maps to (−3, 5.196). The passenger door faces
(0.5, −0.866) with its centre at (9, −15.588). Preserve that offset at both
new landings. A shaped apron turns the route onto the tower axis.

The nine points A1–C3 describe the structure **below** the transfer zone.
Eight are round and B2 is cruciform. Projecting C3 straight through would
penetrate the opaque backing by about 3.63 studs before trim. End the lower
grid in the junction. No C3 pocket or isolated extra prop is needed upstairs.

The observed deck is solid. The [lift description](../../studio/Workspace.README.lua)
in section 22 uses a stationary ride and a transfer to the destination. Reserve
the architectural shaft volume and landing above the existing system. No cut
through the current deck, physical moving car, new floor number or active stop
is implied by the survey.

### Window rhythm

The existing `rooms-3-1-0` through `rooms-3-8-0` use opaque scenery behind
the glazing. The visible rooms, luminous inserts and blinds block an interior view.
Use selected façade bays as deep, framed overlooks. Remove only the corresponding
scenery in the hypothetical design. Carry the reveal to the glass and keep the
external fins. Keep the remaining perimeter available for services, acoustic
linings and access. The first luminous inserts measure roughly 27.9 by 10.5 studs
at Y 101.75–112.25, repeated on the 14-stud pitch. A view still needs clearance
past mullions, screens and any projecting edge. No live façade was opened.

### Section through the tower

![Architectural section showing the upper landing, truss suspension and open machine floor](narae-section.svg)

A level service deck must bridge two different underlying surfaces. The cap at
Y 100 covers only part of the turned plate. Elsewhere the upper slab ends at Y 98.
The live survey found edge wedges near Y 100.53 and decorative strips reaching
Y 102.6. **Propose a finished machine floor at world Y 104.** Keep the existing
shell intact underneath. Reserve the edge pockets for the existing trim. The
4–6 studs below the finish over the main surfaces include the deck structure,
supports and service space. Do not assume that full depth is available for pipes.

| World Y | Relative to the proposed floor | Use |
|---|---|---|
| 104 | 0 | Machine hall, passenger landing, maintenance and service approach |
| 122 | +18 studs | Bridge, upper passenger landing, operations room, suspended promenade and five café lounges |
| 134 | +30 studs | Approximate upper edge of the room before its roof build-up |
| 160.67 | +56.67 studs | Top of the 17 m architectural study at 0.30 m per stud. Allow for roof framing below this line |
| 200.57 | +96.57 studs | First upper eave, leaving about 39.9 studs above the study envelope for separation and further coordination |

The upper glazing is a façade tier covering multiple nominal storeys. Its 14-stud
pattern does not force an interior slab through the suspended room. The proposal
groups several façade bands into one destination. Use the house bank for both
levels so visitors can reach the desks and machine hall on solid flooring. Keep
the current G, 150 and 151 stops. Proposed landing names are DATA CENTRE
and OPERATIONS. Floor numbers, stops and final bilingual copy need coordination
with the existing house lift system.

Two live spatial samples centred on the upper axes, 398 by 216 and 318 by 294
studs, returned no queryable geometry in Y 103–209. This is evidence about
the middle of the volume only. The omitted corners, nonqueryable decoration,
glass, eaves and show elements still matter. It does not establish a clear
rectangular building site.

### Movement and servicing

- Keep at least 12 studs clear on main routes and 6 in aisles. Keep furniture
  and room walls at least 6 from columns. Measure clear widths between finished
  faces, including guard posts, cabinet handles, brass collars and end panels.
- Provide an independent public stair between the two levels. The full-floor
  study uses paired descents to either side with an intermediate landing on
  each. Its 32 smaller rises over 5.4 m illustrate an industrial stair. The
  restaurant plan uses 1-stud rises and a 3-stud going. Using that precedent,
  18 rises over two flights of nine need about 27 studs per flight plus a landing.
  Resolve that difference before treating the Blender stair as playable.
- The 26 by 11 fire-stair reservation cannot contain two side-by-side 6-stud
  public flights. Its existing door is closed architecture. Keep the enclosure
  distinct from the visitor route. Do not count it as a working public exit.
- Keep the service approach on the rear of the core. Give the proposed 8-stud
  service opening a clear turning apron. Move removable drawers on a low cart
  from that apron to the recessed maintenance bay without crossing the room's
  landing. The existing kitchen service lift carries its own equipment. Its
  conversion to freight operation is outside this design.
- Step-free service remains independent of the stair. Keep a solid bridge
  lane or equivalent solid access alongside the grate experience. Allow a group
  at the rail and a second group passing behind. Desk, equipment and direction
  information must remain available from the solid route.

### Structural logic for the full-floor study

Align the rows, tables, suspended room, stair, bridge, distribution rooms and
roof framing with the long and short faces of upper GUST. Only the lift and
its threshold inherit the lower bearing. Keep the structural rhythm legible
from either end of a row.

**Upper frame.** Four lines at u = −140, −46⅔, 46⅔ and 140 studs cross four
at v = −120, −40, 40 and 120. Use the same 16-stud diameter round pier at
every intersection. The nine internal bays are each 28 by 24 m. The edge
strips to the working rectangle are 18 and 8.4 m. Support them with perimeter
framing, including collectors across the chamfers. The core's northernmost
corner reaches v = 37.98 studs. A girder centred on v = 40 has only 2.02
studs to that corner before allowing for its half-width and connections.

![Transfer study with measured lower heads in orange and the proposed upper frame in green](narae-transfer.svg)

Read the dark pier tags on the [transfer drawing](narae-transfer.svg) as upper
addresses, the orange tags as BBQ addresses. The short brown lines indicate
possible ties between the lower column heads and the frame. For example,
lower C3 sits outside the proposed ring. Its tie returns to the northern
girder through the junction, below the occupied floor. The western bays
depend on a supporting frame below the outer ring.

**Change of grid.** The lower nine supports cannot alone account for the
much wider plate. Reserve a two-way transfer frame within the junction depth
below Y 100. Carry the upper pier bases into deep intersecting girders,
with cross members bearing on the measured lower heads and a continuous
tower perimeter frame. Frame around the shaft on all sides. Use the junction
as the place to change direction, with no diagonal column offsets in the hall.
Show lateral ties at the deck and roof, with braced panels behind solid wall
bays away from the openings. The glazed skin carries no proposed pier load.

The 12-stud BBQ mega-deck at Y 80–92 covers only its own footprint. The
larger junction cap and upper slab overlap parts of this zone. These solids
do not prove that transfer members, perimeter bearings or shaft penetrations
exist. A future section must locate those bearings down the tower, resolve
intersections and size the spans for equipment, water, suspended room and
lateral loads. This is architectural load-path intent for the game. It does
not certify capacity or permit cutting the existing deck.

**Below the tiles.** Give equipment separate bearing strips and columns their
own plinths. Use a provisional bearing datum at Y 102 and an access floor to
Y 104. Bridge higher rim details with shallow pockets. Keep pipes clear there.
Columns and equipment bases bypass removable tiles.

**Overhead.** Run trusses in both directions between regular column heads.
Pick up the front and rear hanger pairs on dedicated cross members tied into
the primary framing. The four rods carry the room's cradle. The bridge has
separate end bearings. Show the seats, diagonal webs and collars from below
so visitors can trace the support path.

In the Blender study, trusses occupy about 14–16.9 m above the finish. **17 m is
the total height.** The floor to the general truss underside is about 14 m.
Local clearances are different. The underframe starts about 4.25 m up, the low
hanger fittings at 4.18 m and the bridge soffit around 5 m. Keep the 3.21 m
equipment envelope clear of all three. Carry occasional overhead crossings
between 3.30 and 3.65 m in free aisle space, bypassing full-height supports,
the core and the stair slopes. That leaves 0.53 m below the lowest hanger
fitting at a crossing. These are geometric allowances only.

### Perimeter and plant

A working octagon bounded by `abs(u) ≤ 200`, `abs(v) ≤ 148` and
`abs(u) + abs(v) ≤ 308` reserves 115,200 square studs before internal exclusions.
The approximate inside of the backing is 124,895 square studs. Neither number
is rentable floor area. The edge zone contains wall depth, service recesses,
interruptions and local views. Route feeds above or around openings. Keep water
and electrical distribution separate at crossings.

| Reservation | Upper u range | Upper v range | Visitor experience |
|---|---|---|---|
| HX | −196 to −168 | −80 to −28 | Walk up to the exchanger and follow both loops |
| A | −196 to −168 | 40 to 80 | Inspect the first distribution feed from the main floor |
| B | 168 to 196 | 40 to 80 | Find the independent second feed across the hall |

Put the pull-out example at the maintenance recess. A cabinet-depth drawer
projecting roughly 4.17 studs into a 6⅓-stud aisle would leave only 2.16.
Allow a 3 by 5 stud cart to turn in an 8-stud pocket at the service apron.
Keep the 6-stud route clear while the cart and drawer are present.

### Five café lounges on the suspended walk

![Suspended walk with two interior spines, transverse walks and five café bays](narae-promenade.svg)

At Y 122, leave operations through the south doors and continue level across
the stair landing. Turn west for coffee or east for cold brew. The promenade
runs at u ±47.4 and v ±28.6 m. A short detour to v −32.75 at the stair keeps
the stair flights free. Each deck is 4 m wide with a design target of 3.82 m
between rails. Use a continuous solid walking strip and open steel grating
at the viewing edge. Stop the rails at each junction.

**Over the machines.** Two north–south walks at u ±20.25 m cross the rows.
A full-width walk at v +16.575 m connects both ends of the hall above the
north side of the lift core. The east and west wings at v −4 m meet the
inner walks. Leave the central hall open above the engineering desks.
The outer circuit is 312.3 m by centreline. The five interior spans add
263.5 m, excluding lounge approaches and the bridge back to operations.
The 21 deck rectangles including approaches cover 2,242.32 m². They
pass over at least part of 591 cabinets in 62 runs. Of those cabinets, 458
have their centre directly underneath a deck. This counts projected coverage.
Actual visibility depends on the grating, cable trays and viewing angle.

Tie transverse beams to the overhead frame at changes of direction and
support the long spans at intervals. Do not hang a 95 m walk from its ends.
Keep rods outside the clear width and continue the edge rail past every
post. At v +16.575 the edge passes just 0.13 m beyond the collars at v +12.
Keep brackets, rails and bolts inside the deck outline there. Check headroom
where the walk passes over the descending stairs before construction.

**Five proposed windows.** Coordinates below are upper-frame centres on the
backing. W1 and W2 look out from the south side, W3 from the east, W4 from
the north and W5 from the west. Keep the stretches between them opaque. Set sills at Y 123.5 and heads
at Y 130.25, measured from the Y 122 lounge floor. Each bay needs its own opening
through the scenery behind the glass. Extending a low window upward would
leave a horizontal band in front of visitors' eyes. Retain the exterior fins.

| View | u, v | Opening width in studs | Intent |
|---|---|---|---|
| W1 | −100, −154.85 | 28 | Frame the distant [Jade Pagoda](../../studio/context/ContextPlan.luau#L581-L587) from the café window seats |
| W2 | 90, −154.85 | 28 | Face paired stool counters toward the skyline |
| W3 | 207.35, −60 | 28 | Reading desks, shelves and task lights |
| W4 | −100, 154.85 | 28 | Low tables between facing upholstered benches |
| W5 | −207.35, 29 | 17 | Make the narrower opening a group of compact tea nooks |

The pagoda's projected centre is approximately (−141, −688) in the upper frame.
Its bearing is about 4.4° off the W1 outward normal. A simplified exterior study
establishes that direction. In the revised Blender study, the window-facing
seat nearest the positive u end of the W1 sofa clears the fins and mullions
on a ray toward the pagoda centre. The eye point is (−28.979, −41.82, 6.65)
in upper metres, 1.25 m above the lounge. The other three seats on that side
have partial views. The actual Roblox glass, weather, exterior and streaming
still need a sightline check.

**A social circuit.** Approach on the same level as the operations room.
At every stop, give someone walking past a glimpse of the skyline between
seated guests. Keep the through route on the hall side, outside pulled-out
chairs and the queue. W1 and W4 each use a 15.5 by 10 m deck,
W2 and W3 use 16 by 10 m, and the west nooks fit a 9 by 10 m deck. Each
has its own drink machine, cup return and seating away from the guard. Leave the long intervals
between these rooms open to views of the racks.

Carry the warm oak edge from the operations room around the window counters.
Use the same brushed uprights and dark metal base as the engineering desks.
Soften the sound and light over the seats with an inset ceiling and upholstered
backs. Concentrate task light on the counter. Keep the window free of signs,
bright screens and reflected pendant lamps. The social rooms should still
feel like part of a working machine hall.

### Seating in the five lounges

![Five same-scale seating plans with separate drink machines and window seats](narae-seating.svg)

Put a low, double-sided sofa in the open space near each window. Guests on
one side see the skyline. Their friends on the other side can watch the
walk and the racks. The central approach ends at the sofa. Leave a route
around both ends and keep the machine queue to one side of the entrance.
The window bar also gains two stools on each rail.

| Stop | First study | Revised | Seating arrangement |
|---|---:|---:|---|
| W1 South café | 15 | 23 | Three five-cushion crescents and an eight-place sofa |
| W2 Window bar | 12 | 20 | Six stools per rail, a four-place bench and a four-place sofa |
| W3 Reading room | 16 | 22 | Four benches of four readers and six additional seats near the glass |
| W4 North lounge | 24 | 32 | Three groups of eight at low tables and another eight on the central sofa |
| W5 West nooks | 12 | 16 | Three four-person tea nooks and a four-place sofa |
| **Total** | **79** | **113** | **34 additional places** |

Count individual cushions and stools. Allow at least 0.65 m per person
on a continuous bench and 0.84 m at the reading desks. The new sofas
are about 1.52 m deep with centres 2.99 m inside the façade. Their widths
are 2.76, 1.36, 2.04, 2.76 and 1.36 m in order. Keep the backs low enough
to see over them on approach. The 4 m entrance opens into a turning area
before the sofas. The tightest local furniture gap is about 1.86 m in W5,
with over 2.2 m in front of the machines. Keep waiting guests out of the
passing lane. These are furnishing capacities. Check each
avatar's seated pose, adjacent shoulders, stand-up position and route to
the cup return before assigning Roblox seats.

**Keep liquids at the edge.** Set machines on solid service plinths facing the approach.
Use contained supplies, drip trays and a return cabinet. Carry each lounge
on a solid pan with upturned edges, with an accessible service chase on the
wall side. Keep supply and waste away from the racks. The open grating ends
at a flush solid threshold. Give seated guests and groups stopping for
pictures a guarded edge. Run the suspended walk back to the roof framing
through paired rods and transverse seats. Glazing and external fins carry
none of the walk or counter weight.

### One machine, one drink

![Self-service coffee appliance with cup guides, brew head, pull lever and return hatch](narae-machine.svg)

**Entirely self-service.** Choose by walking up to the appliance. The object
itself is the control. There is no café clerk, order tablet, drink list to
navigate, basket, ticket queue or conversation with NARAE. Each machine
serves one fixed drink in one cup size. Repeat the drink name in Korean and
English on the fascia. Make the profile and movement legible from a distance.
The following labels and mechanisms are proposed for the Roblox version.

| Stop | Appliance | What a visitor sees and does |
|---|---|---|
| W1 South café | 커피 / COFFEE | A bean hopper feeds a brew head. Pull the oak lever and watch the short pour into a ceramic cup |
| W2 Window bar | 콜드 브루 / COLD BREW | Pull the lever beneath the copper cooling coil. The lever returns after a measured pour |
| W3 Reading room | 따뜻한 차 / HOT TEA | Pull once to start a steeping cycle. The kettle spout feeds the outlet when the tea is ready |
| W4 North lounge | 코코아 / COCOA | Pull the lever beside the copper churn. The paddle turns before the wide spout opens |
| W5 West nooks | 보리차 / BARLEY TEA | Use the urn's dispensing lever for a single portion. The sight glass falls with the pour |

**Roblox construction.** Model the 1.88 × 0.88 m cabinet in three zones.
Use timber slats, metal edging and a hollow return opening in the plinth.
Frame the working recess with separate jambs. Place cups in a rack, put
the handle on a local pivot and keep the upper vessel visible against a
contrasting back. Use cylinders and small native unions for the kettle,
hopper, coil, paddle housing and urn. Reuse one tested drip grate.
The nameplate and the labels CUPS, PULL and CUP RETURN are fixed legends.
Give the lever a generous selectable region and the same verb on touch,
pointer and controller. Only a status indicator needs to change. A flat
screen showing a picture of the appliance would lose the interaction.

**One cycle.** Every station faces the arriving visitor. Take a clean cup
from the left rack and seat it in the round dock above the drip grate.
The right-hand lever unlocks only with a cup in place. One click, tap or
controller activation pulls it and starts a single cycle. A mechanical indicator or small illuminated word changes from
READY to PREPARING to TAKE CUP. The outlet stops before pickup. Taking the
cup releases the station. A separate marked return accepts used cups without
opening an order screen. Use a recessed drip grate, a removable return bin
and visible service hatches. Keep the return path separate from clean cups.

**Busy and unavailable.** A second visitor sees the current cycle and can
wait at the side or walk to a different drink. Repeated presses do nothing. Hold the finished drink
for the initiating visitor. If they leave, reclaim the cup after a short
grace period. No cup, empty supply, full return or a cleaning cycle inhibits
the actuator and lights the appropriate maintenance label. Recover on the
next valid supply or cleaning state. Never spawn a second drink on a retry.

**Reporting.** A deterministic server service owns each appliance, validates
proximity and claims the idle machine before starting. Key transitions by
station and cycle. The physical control always denotes the same action.
Report confirmed availability changes and completed servings using the
[reporting contract](#reporting-contract). Count each serving once. Do not
publish a guest's name, correlate a drink to a rack or treat hovering over
the control as demand. NARAE may coordinate replenishment in the fiction.
The machine works without an assistant session. Prices and payment are
outside this concept.

### Engineering tables on the machine floor

Place two freestanding command and control tables below the operations room,
flanking the approach from the lift. Face instruments into the space occupied by
the operators. Leave the central sightline open. Each island has a **3.4 by 4.7 m**
reservation including pulled-out seats, a task light, work surfaces, displays,
control hardware and a service pedestal. Bring power and data up inside the base.
No trailing lead, chair or queue reaches into the 4.2 m central lane.

Repeat the same two-seat module on both sides. The pair provides four operator
places. Give each position task-specific keys, tactile selectors and a smaller
tilted display below the shared engineering screen.

| Position at either table | Instrument readout | Private interaction |
|---|---|---|
| Left, POWER | A/B feed health, facility draw and pooled compute demand | Compare the two feeds and locate their distribution cabinets |
| Right, COOLING | Loop schematic, supply and return, pump count and heat removal | Follow the flow through the exchanger and locate the physical isolation points |

Use the same metalwork and lettering as the cabinets. A durable wrist edge,
recessed keys, selector knobs and an angled instrument rail give the desks a
working character. Selection, comparison and local acknowledgement affect only
that visitor's view. The tables grant no right to cut power, operate valves,
disable a service or read guest messages. MY LAST REQUEST stays upstairs.

### Geometric checks on the concept

Use upper tower coordinates in metres about the GUST axis. The room centre
is (0, −17.46). Hanger axes are at u ±4.32 and v −25.79 or −9.13. The two
tables centre on u ±3.8, v −13.01. Their entire footprints count as obstacles.
The stair landing centres on (0, −28.6). The section turns at the apron to
show the lift bank. Read horizontal dimensions from the plan.

![Plan of the turn between the lift lobby and the tower-aligned operations room](narae-landing.svg)

On the upper approach, leave the door at (2.70, −4.677), continue to
(3.75, −6.495), turn to (0, −8.64), then follow the straight room axis.
The apron widens east and steps around the hanger. Keep the approach open
through the turn. A rail across the diagonal would cut off the usable width.

The cabinet pitch across each aisle is 3.15 m. Two cross aisles centred at
u ±26.55 m leave 4.16 m clear between the end panels of uninterrupted rows.
Break the pair of shorter runs at the stair feet so each stair connects to a
full-width route. Keep the rack fronts flush within the 1.25 m depth.

The offline check used the exported proposed geometry in
`docs/narae-captures/hall/GUST-layout.json`. A 0.15 m grid corresponds to
the project's half-stud grid. Use a swept disc with radius half the required
width, starting at the passenger approach. Include the chamfered boundary,
piers with rings, rotated core polygon, stair footprint, plant rooms, occupied
islands and complete rack runs including end cheeks.

| Question | Geometry result |
|---|---|
| Can a visitor reach both sides of every run? | At 6 studs, all 246 long faces were reachable. The minimum rack gap is 1.90 m and the minimum rack-to-column distance is 1.98 m |
| Can groups reach the major approaches? | At 12 studs, both stair feet, both rear core approaches, and all three plant fronts connected to the passenger approach. The café windows belong to the upper level |
| Can people pass occupied tables? | At both widths, three points down the inside of each occupied island connected to the passenger approach. All four chair approaches also connected at 6 studs. Keep the west bypass clear around the lift block |
| Where does the structure come closest? | The stair footprint clears the nearest collar by 3.15 m. The room edge clears a pier by 4.68 m. Treat the 1.01 m gap at the nearest rotated core corner as closed at gallery level |
| Does the upper room narrow the bridge? | The enlarged shell allows about 3.79 m over the bridge, 4.20 m at the north portal, 3.69 m at the south portal and 3.71 m along the main desk aisle, by dimensional review |

**Upper room.** In the saved scene, with doors and projecting handles removed
to represent clear openings, the tightest measured half-width is 1.8432 m
at the south jamb. The closest seating leaves 1.8545 m and the angled approach
clears the fins by 1.8638 m from the walking line. Keep the door hardware out
of the opening when retracted. The narrow margin warrants an avatar test.

**Suspended walk check.** Combine the 21 exported rectangles with the
stair landing and a 4 m wide strip through each café entrance. Stop the
strip 4 m inside the lounge before the new sofas. Remove shared edges and
allow 90 mm along each outer edge for the guards. A 3.6 m diameter disc on
the same 0.15 m grid reached all five entries and the centre of every deck
from the upper stair landing. A separate check of the Blender geometry along
19 centreline segments between 5.49 and 7.65 m above the hall found the
closest obstruction 1.908 m away at the hanger collars. This leaves about
3.82 m clear across the walk. The model shows grating over a clear catch
plate. Check reflections, foot collision, the solid route, seating and the
vertical clearance over the two flights separately in Roblox.

The floor check treats the whole stair footprint as blocked, including the
potential underpass. These are layout studies. They do not prove door operation,
individual seat access, overhead clearance during movement, structural capacity,
collision behaviour or Roblox pathfinding. The project's construction and Play
checks are still required for an actual game layout.

## Roblox construction study

**Use native Parts and unions for the entire building.** Keep the cut corners,
slabs, lift walls, piers, room, trusses, bridge, stairs, tables, cabinet bodies
and cable trays editable in Studio. Build openings from separate jambs, heads
and sills. Use cylinders for piers and collars, wedges at corners, repeated
straight members for bracing and separate rails over a continuous walk surface.
Use built-in materials. Only consider a custom mesh or texture if a small detail
such as a connector or tiny embossed legend demonstrably needs it. Record that
specific exception under the [asset rules](../ops/rules.md) before use.
No import was needed for the samples. Blender files remain visual references.

**Detached TestPlace trial.** In Edit mode, GeometryService produced a ten-drawer
cabinet measuring 3 × 8⅓ × 4⅙ studs (width, height, depth). Three Parts and
13 UnionOperations gave 16 BaseParts with zero MeshParts. The twelve openings
in one face cut to a measured remaining volume of 0.159965 cubic studs. Clone
the face for the other drawers. Forty slats, sixty latch elements and four
cable strands of eleven cylinder segments each made three separate unions.
The loom inherited an oblique reference frame on the first attempt. Making
the horizontal centre segment the first operand corrected the reported
cabinet height from 8.620 to 8.333 studs. Sixteen clones at 3-stud pitch
retained material, colour and size across a 48-stud run of 256 BaseParts.
A separate grate of 32 bars and six ties became one 6 × 0.2 × 4 union.
All trial geometry was destroyed. No game geometry was replaced or saved.

**Cost check.** The Edit survey counted 220,978 BaseParts in DalbitSeoul
(including 45,315 in GUST), 107,248 in DalbitDistrict, 57,890 in Dalbit and
22,356 in DalbitContext. Of the 408,472 built parts, 577 were unions and
none were MeshParts. Count Terrain separately for a conservative 408,473.
The [whole-place guideline](../ops/rules.md) of about 750,000 leaves 341,527
before other work. That balance belongs to the whole project.

At the sample count per cabinet, 1,694 × 16 gives **27,104 cabinet BaseParts**, of
which 22,022 would be unions. As a design allowance, reserve 40 more parts
per run for end caps, distribution and trays (4,920), 12,000 for structure
and circulation, 8,000 for plant and room fittings, 4,000 for detailed
visitor stations and 16,000 for the overhead circuit and five furnished cafés.
That makes 72,024 additional parts, or 480,497 including
Terrain. Only the sample cabinet count was measured. Check this estimate
against an assembled bay before committing to repetition. Expanding even
the 157 additive primitives per cabinet would take 265,958 parts before
cutters or infrastructure.

Keep static unions small and reusable by colour and material. Retain movable
drawers, instrument faces and status lights as separate elements where needed.
Use simple collision surfaces for the deck, steps and cabinets. Keep grille
holes, wires and bolt heads out of the walking collision geometry. Avoid one
script or dynamic light per cabinet. Update visible panels from shared state.

A union lowers instance count without proving a reduction in render cost.
Compare plain Parts, cloned unions and a simplified distant row in the same
sightlines before selecting a repeat unit. Inspect seams, grating, lighting
and silhouettes at eye level and from above. Check streaming re-entry,
collision, frame time, memory and build cost at row and floor scale. The
detached trial tested geometry and properties only.

## The visit

**At street level or in a venue.** A public terminal identifies itself as 나래 NARAE.
The nearby service determines the questions. A guest can get an answer and carry
on with their evening without visiting the data centre. The [boutique clerk](../../studio/streets/StreetLookData.luau)
is Jiwon (지원), a separate character.

**At the destination.** Give arrivals on solid ground one long view past friends
leaning on an oak rail to the suspended room, the faces of the racks and a second
layer of machinery below the walk. A plain bilingual directory offers the operations
centre, café walk, machine hall and return route. No tour, badge check, technician job or reward
loop. The view works equally well for someone staying at the rail.

**With friends.** One person can sit at a desk while another watches the shared
camera wall. Someone at the departure bay can tell them a route, start time and
short public flight reference. Both visitors can open the same operation independently.
They can follow events without searching for people or changing anyone else's screen.
During a lull the last confirmed action and its age give a solo visitor a starting point.

**Above the hall.** A broad resting rail carries the inset 바람 GUST mark. Keep
a through route behind pairs stopping to talk or take pictures. The open grate walk
is optional. A solid approach and a proposed internal lift connect the levels.
Offer the same information from seated desks on solid flooring, with room to pass
behind chairs. No anti-climb mechanics. Provide physical guards around the drop.

**On the floor.** Walk the clean equipment fronts, turn at a numbered row end, then
inspect the dressed rear connections. Follow a bundle to a patch frame or the two
water lines to the plant. A recessed maintenance position holds a spare drawer,
a stowed service cart, capped leads and organised bins. No loose equipment in the route.
Return from either end of the rows. The upper rail remains a visible meeting point.

## Physical language

The five supplied Roblox screenshots show a workbench facing populated racks, an
open service aisle with loose leads, two views from a glazed control room and a
wall panel with power and cooling by row. Keep the legibility at different distances.
Replace hanging loops with dressed runs and give the overhead view the same attention
as a cabinet face. The steel structure, cabinetry, interfaces and marks are original
to GUST. The source screenshots and other game's branding are outside this repository.

### What carries over from the BBQ

Four MOONLIGHT Studio Edit views informed the interior study. Coordinates are
camera and target in plate space. The local files under
`docs/narae-captures/moonlight/` are optional reference captures.

| View | Camera toward target | Detail to carry across |
|---|---|---|
| `dining.jpg` | (87, 171, 27) toward (64, 200, 29) | Dark hoods hang beneath parallel strips of illuminated oak. Repeat the ceiling rhythm above workstations and put a dark rim around task lights |
| `hall.jpg` | (99, 68, 27) toward (68, 114, 40) | The full-height luminous panels around the moon give the hall a landmark. Use a single composed wall of information and leave the glass clear |
| `stair.jpg` | (51, 98, 27) toward (57, 73, 18) | Slim handrail, clear guard and bright nosings let a visitor see the lower floor. Frame the view through the steel walks with the same restraint |
| `desk.jpg` | (74, 106, 25) toward (80, 114, 23) | A dark stone desk has a fine brass line and a pool of light below. Repeat that join at the console edge and recess the base |

### The suspended room

The signature detail is a set of parallel elements meeting a carefully finished end.
Repeat it in the fibre combs, steel grating, cabinet louvres and the termination of
the oak rail. Preserve GUST's quiet-future character through precise joints and scale.
The machine hall is the rare place where a visitor sees how much infrastructure the
rest of the development conceals.

- **From below**, reveal suspension connections, bolted plates, hangers and supporting
  steel with a clear load path to the tower structure. Carry the bridges on visible
  seats. Frame the underside with a narrow oak lip and recess the service paths.
  Leave the room visibly suspended above usable equipment space.
- **From a bridge**, see people through the room and out the opposite side. Keep
  principal glazing free of stacked panes, giant lettering and display backs. Put the
  camera group and master boards on opposing side returns. Keep an unobstructed
  route from the entry to the far glass.
- **Underfoot**, use deep parallel bearing bars with sparse cross ties, perimeter
  bands, flush clips, closed edge plates and bolted brackets. Terminate the grating
  at a solid threshold. Keep the view down open. Running ducts across that view
  would defeat the height of the walk.
- **At the desk**, use a soft oak wrist edge, a recessed cable exit, a dark inset
  display and a service panel on the operator side. Group freestanding desks away
  from walls. A person reading a panel must leave the shared view clear.

### What each cabinet does

| Family | Read from the bridge | Read at arm's length |
|---|---|---|
| Compute | Repeated broad tops and deep drawer bands | Flush latches, machined handles, optical ports, replaceable fan and power packs, paired hose couplings |
| Network | Narrow patch fields and ordered fans of fibre | Port identifiers, protected bends, switch faces, combs, spare capacity and dust caps |
| Storage and services | Dense banks of smaller caddies beside slim hosts | Release tabs, status windows, removable carriers, blanking plates and access labels |
| Cooling | Paired pipe runs terminating at accessible cabinets | Isolation handles, pump housings, strainers, gauges, drip trays and plate exchanger |

All compute cabinets are peers. Specialist names describe responsibilities across
the four sites. There are no hospitality racks, privileged master cabinet, personal
assignment receipts or single glowing brain. Physical identifiers locate equipment
for inspection only. They are identical on the roof, aisle end, directory and plant
board. The network has distinct service and high-speed interconnect runs. Storage
holds reference material and retained operational records. Local working memory
belongs with the accelerator drawers. These are fictional equipment roles.

### Walk the connections

The following routing develops the **proposed** answers to 21–24.

- **Fibre.** Leads leave real sockets through strain relief, turn in even radii
  through horizontal combs and gather along the cabinet edge. Captive bundles rise
  into a supported open tray, take a broad sweep through each junction and break
  out only where needed. Repeat a bundle tag at both exits of a comb and around a
  turn. Put port codes at the ends. Secure spare length inside a manager. A drawer
  can be serviced without disturbing its neighbour. No lead crosses the walking space.
- **Power.** Trace feed A and feed B from distinct distribution cabinets along
  opposite shoulders of the row. Each tap box has a restrained drop to its own
  vertical distribution strip and power supply. Separate the electrical feed, fibre
  and fluid routes. Leave the centre of the rack roof and its large number visible.
- **Water.** Recess paired stainless mains beside the return walk. At the pump
  bay the elbows turn visibly toward isolation valves, filters, pumps and exchanger.
  Vertical manifolds stay inside the rack footprint. Short paired hoses connect
  quick disconnects to cold plates. Warm fluid returns to the exchanger. A separate
  building loop takes useful heat into GUST and rejects excess heat through the
  building plant. Keep both circuits visually distinct at the exchanger.
- **Air.** Give switches and power supplies a clear intake and return path to a
  cooling coil. A low air wash at the switch rows gives way to a local pump tone
  near the exchanger. At the glass threshold, attenuate the hall to a residual
  low hum with occasional console sounds. Preserve conversation and normal footsteps.

### Material and light study

Use existing [Kit](../../studio/build/Kit.luau) finishes as the starting palette.
The proposed combination is dark Grate metal for cases, matte Hood for sheaths,
Stainless for mains, pale Stone for access panels, titanium fittings and oak where
hands rest. Use broader plain surfaces between dense grille fields. Keep the row
references legible in ordinary light. Conceal task lighting at desks, under walk
edges and at service faces. Reserve small luminous points for actual indicators.
No new palette, finish, Lighting setting, audio asset or mesh exception is assumed.
The Blender drafts illustrate the look independently of Roblox construction limits.

## NARAE at a terminal

### Voice and authority

One intelligence speaks to guests. NARAE is calm and concise, usually in first
person. Give a useful answer first, a verified reason if one is available and a
next choice. Never imply knowledge of an unreported event. Say when information
is old. Correct an estimate plainly while both observations are available.
No avatar, distress, artificial typing, hidden reasoning transcript or simulated
delay for effect. The intelligence is most convincing when it knows the limits
of its evidence.

| Sender | Responsibility throughout the development |
|---|---|
| NARAE | Master coordination, conflicting demands and interventions |
| TRANSPORT | Routes, boarding and service availability. Its FLEET desk reports vehicle movements |
| ARRIVALS | The transport specialist's pad reservations and releases |
| LIFTS | Bank calls, assignment and door status |
| SITE SYSTEMS | Automated doors, environmental services, wayfinding and building infrastructure |
| HOSPITALITY | Dining, bookings and automated guest services |
| EVENTS | Stadium operations, show state and coordinated venue cues |
| CONCIERGE | Context at public terminals and preparation of supported guest actions |
| SYSTEMS | Monitoring and reporting health, including the simulated plant |

These are functional responsibilities, shared across the sites. The roster is
proposed. Specialists can have narrower desks where a distinct controller already
exists. Guest-facing replies carry NARAE's signature. A human pilot, DJ or member
of staff keeps credit and control for their decisions. Automation follows the same
service rules during a show as it does on a quiet night. Never delay an actual
departure to create a better camera sequence.

### Where to ask

Suggested touchpoints below are design locations, **to be checked** against their
own plans and controls. They do not assert that a terminal already exists there.

| World location | Opening choices | What a selection can do |
|---|---|---|
| 바람 GUST directory | FIND A VENUE, CHECK SERVICES, DATA CENTRE | Give directions and name the applicable existing service |
| 바늘 NEEDLE passenger landing | CHECK LIFT, CALL LIFT UP or CALL LIFT DOWN | Offer only directions supported at that landing |
| 하늘문 SKY GATE park directory near the lifts | SKY CAR STATUS, FIND THE BAY, PARK GUIDE | Report the route and latest public state. Preserve the existing sign-only bay |
| 한마당 CONVERGENCE public show screen | NOW SHOWING, NEXT EVENT, DEPARTURES | Distinguish the scheduled time from a confirmed start. Connect the sign to HANMADANG in the HUD |
| GUST operations desks | SITES, TRIPS, PLANT, MY LAST REQUEST, ASK NARAE | Inspect public events, retrieve one's own receipt or start a private exchange |

Clicking a world control begins a private session for that visitor. Others can use
the same screen independently. Show a small set of complete choices, then offer
relevant follow-ups, BACK and an exit. No free text or remote control of unrelated
facilities. Opening a detail or reading information never commits an action.
Keep the common face neutral while someone reads. Closing or leaving clears
conversation context. End a pending preview when the guest is no longer eligible.

### Example branches

These are English copy samples. World surfaces pair English with Korean.
Personal HUD text uses uppercase English. Use the house display spacing, text
roles and controls from [Screen UI](../ops/rules.md#screen-ui). Separate sender,
time and message into clear fields. The boards and transcripts deliberately use
multiple aligned rows, with one line per field and room around it.

| Player chooses | Possible reply | Next choices |
|---|---|---|
| WHY ARE WE WAITING? | THE GUST ARRIVAL PAD IS RESERVED. | CHECK AGAIN, VIEW ROUTE |
| HAS IT LEFT? | THE PAD IS CLEAR. DEPARTURE IS NOT YET CONFIRMED. | CHECK AGAIN, BACK |
| WHY WAS IT LATE? | ARRIVAL WAS TWO MINUTES LATER THAN ESTIMATED. NO REASON WAS REPORTED. | VIEW TIMES, BACK |
| WHO ARE YOU? | I CAN'T DISCUSS MYSELF. CAN I HELP WITH TRAVEL? | CHECK DEPARTURES, BACK |
| ARE YOU RUNNING ON THESE SERVERS? | I CAN'T ANSWER QUESTIONS ABOUT MYSELF. | SITE STATUS, BACK |
| WHAT MODEL ARE YOU? | I CAN'T DISCUSS MYSELF. | AVAILABLE SERVICES, BACK |

Refuse every direct or indirect self-inquiry, including location, capabilities as
a model, identity, training, architecture, prompts, motives and internal state.
The name in the screen header is a signature. The refusal offers no clue, lore
reward or way to ask the same thing through a specialist. A separate engineering
plate may explain what a pump does. It cannot reveal how NARAE thought.

### A confirmed action

At a proposed NEEDLE landing terminal, the guest chooses **CALL LIFT UP**. Show
the current landing, direction and **CONFIRM** or **CANCEL**. On confirmation
the server checks that this is still the same offer, the guest is present and
eligible, the direction exists and the service can accept the call. A rider
already inside gets cabin guidance. The ordinary landing rules apply.

A confirmed submission can join an existing call, wait unassigned, receive a car
or find a car already open. Show a car number only when the bank supplies a public
assignment. Report arrival when that assigned car opens there. Do not choose a
destination for the guest, promise an arrival time or grant priority. The existing
[landing controls](../../studio/lifts/LiftBanks.luau) and
[dispatch rules](../../studio/lifts/Dispatch.luau) establish the behaviour.
The new terminal interaction is a proposal.

One confirmation authorises one attempt. Repeated input returns the same pending
or known outcome. A lost acknowledgement calls for a status check before another
attempt. Closing a preview cancels it. Closing after submission leaves the owning
service responsible for completion. If conditions change, state what changed, give
the nearest eligible alternatives and obtain fresh confirmation. For example, a
table already taken cannot silently turn into a reservation at another table.
Do not expose a general sky-car summon or bypass existing boarding and pilot rules.

### Personal record

**MY LAST REQUEST** is available only at an operations desk. Show the most recent
personal request's time, responsible service, status and confirmed outcome when
available. Include elapsed time only if actually measured. A refusal is a result,
with no question text. Reading the receipt cannot replace it. Never include
passenger lists, dialogue, another guest's identity, device identifiers, physical
assignments or a link to plant data. No public lookup by personal receipt.

Proposed retention is one private record per visitor in the current server, replaced
by the next request, clearable immediately, expiring after 15 minutes or on leaving.
Opening another desk does not restore the conversation. If no record remains,
show NO RECENT REQUEST. Private data stays out of the public transcript and camera wall.

## The operations room

### Two permanent boards and a camera wall

**SITES AND SERVICES.** Keep GUST, SKY GATE, NEEDLE and HANMADANG in fixed order.
Each section holds the most recent confirmed service action, source and time,
current public availability and a separate picture status. Use an adjacent
detail strip for a meaningful delay or coordination event. A scheduled show
stays SCHEDULED until the show controller reports a start. A healthy, quiet
site reads LAST ACTION with its time, then NO RECENT ACTIVITY after expiry.
An unavailable source reads NO CURRENT REPORT. Missing data never means a
clear route or an empty venue.

**PLANT SIMULATION.** Lead with the estimated facility draw against simulated
capacity, pooled compute demand, cooling circulation and heat removal. Below,
fixed strips for physical rows match the roof and end plates. Show row ID,
family, estimated draw relative to normal, heat-removal trend and reading state.
Include cooling loop availability and simulated supply and return temperatures
where relevant. Put fine measurements and component diagrams at the equipment.
Avoid scrolling, reordering by load or tying a row to any service. A missing reading
shows a dash and NO RECENT READING. With no usable readings withhold the total.
High demand is ordinary operation. Reserve fault language for a known fault.

**SITE VIEWS.** Four stable, labelled views show public infrastructure. Frame
a GUST arrival approach, the SKY GATE departure bay, NEEDLE's lift doors and
the HANMADANG stage or roof. A fifth, larger shot follows one visible action.
These subjects are proposals. Camera positions and available views remain to be
checked. Keep players, identifying overlays, chat, voice indicators, private
screens and venue interiors with guest activity out of the feeds. Focus on
equipment, doors, vehicles and cues. No person tracking.

- Hold the event shot until an observed outcome or abort. A meaningful intervention
  may interrupt routine coverage. Within a priority, choose earliest visible start,
  then the fixed site order. Do not cut back to an action that has already ended.
- Between events use a live wide shot. Mark a failed view PICTURE UNAVAILABLE
  or use an explicitly labelled SCHEMATIC driven by current facts. Never replay
  a feed as live or animate motion the service did not report.
- If simultaneous live rendering is impractical, the preferred fallback is one
  event view with four live diagrams. The owner selected five views. A fallback
  is a proposal pending a rendering study, not an approved substitution.
- Use the same editorial selection for everyone present. Each desk can independently
  inspect text without taking over the shared camera. Sound stays local to the room.

### Dispatch and history

Dedicated terminals show live public messages from the master and specialist
agents. A routine departure belongs to its specialist. NARAE signs only real
coordination or intervention. Derive the language from the event and its reason.
A report can stand alone. Never invent an order or acknowledgement to complete
a conversation.

A possible sequence for a SKY GATE to GUST departure is shown below. Times are
illustrative. Each line requires its own evidence. The master line applies only
when the coordination rule actually issued that direction.

| Time | Sender | English message |
|---|---|---|
| 21:04:07 | ARRIVALS | THE GUST ARRIVAL PAD IS RESERVED. |
| 21:04:08 | FLEET | WAITING AT SKY GATE. |
| 21:04:09 | NARAE | HOLD THIS DEPARTURE UNTIL THE PAD IS RELEASED. |
| 21:04:19 | ARRIVALS | PREVIOUS RESERVATION RELEASED. |
| 21:04:20 | ARRIVALS | PAD RESERVED FOR THIS FLIGHT. |
| 21:04:21 | FLEET | DEPARTURE CONFIRMED. |
| 21:04:24 | FLEET | IN FLIGHT. |
| 21:05:02 | FLEET | LANDED AT GUST. |

The hold occurs **before takeoff**. A freed pad can go to a different flight.
Only the winner reports the new reservation. The others keep waiting. A departure
decision and actual movement are different events. A lost picture changes only
the picture status.

The desk lets a visitor choose site, service and public operation, then inspect
its milestones, changed instructions, refusals and reasons. Keep the original
operation reference stable as new reports arrive. Respect a reader reviewing
an older line. LATEST returns to the present. Display event times on a common
venue clock. Expire each observation at its own age of 15 minutes of elapsed
server time. Do not extend old evidence by copying it into newer entries.

If the estimate has expired but the landing remains, report the landing without
a comparison. When the last fact expires, clear the selection. A still-active
operation can show its current confirmed state. No other server, video archive,
private message or passenger lookup is part of this history.

## Reporting contract

This is a design for the requested common Luau pattern. The example names are
illustrative. No telemetry API or assistant is installed by this note.

1. **Service owner.** Decide and apply the normal game action first. At the
   authoritative transition, submit a typed, immutable copy of the allowed facts.
   Keep the physical game working if the reporting layer is absent.
2. **Server event stream.** A single server-local owner provides typed publish
   and subscribe operations. It preserves occurrence time and service revision,
   stamps a stable event identity and receipt order, and rejects duplicate or
   stale updates. A public operation can have many events. A private receipt
   belongs to a different channel.
3. **Independent listeners.** Public operations, transcripts and camera selection
   use the sanitised public facts. The plant receives an aggregate only. No listener
   waits in the gameplay callback. Bound pending work, isolate failures, report
   gaps and refresh current state from its owner after a gap. A snapshot establishes
   current state without manufacturing history.
4. **Control path.** An intentional request goes through a service's typed command
   interface and its normal checks. A transcript, screen, simulated fault or replay
   cannot issue commands. Neither a subscriber nor a client can declare success.

Illustrative use at an owner boundary, after a flight has actually landed:

```luau
telemetry.publish({
    kind = TransportEvents.Landed,
    operation = flight.publicRef,
    site = flight.destination,
    occurredAt = landedAt,
    revision = flight.revision,
})

scope:add(telemetry.subscribe(TransportEvents.Landed, function(event)
    departures.recordLanding(event)
end))
```

Use each system's own event definitions, source identifiers and allowed reason codes.
Keep long-lived state under an explicit owner and release subscriptions with their
[Scope](../ops/architecture.md). A boarding attempt, success, cancellation and refusal
have distinct meanings. Avoid frame-by-frame movement logs. Never send raw mutable
cars, private dialogue, player objects or arbitrary debug strings to a public listener.

| Source | Useful confirmed facts | Boundary |
|---|---|---|
| Sky cars | Boarding, hold, reservation, release, departure, movement and touchdown | Fleet state alone misses refusals and some transitions. Pilot operation has a separate owner |
| Lifts | Hall call, assignment, door opening and cleared call | No passenger identities or individual itinerary |
| Hospitality | Changes in aggregate service demand and availability | No dining party, private booking, bill or guest text |
| Events | Published schedule, confirmed start, cue changes and completion | Distinguish planned, automatic and human-controlled activity |
| Guest assistance | Real completed interactions and accepted requests | Only pooled usage can affect plant activity. Receipts stay private |

[SkyCarFleet](../../studio/services/ServerScriptService/DalbitSkyCar/SkyCarFleet.luau)
already offers `fleet.watch` to listeners such as
[SkyCarTrips](../../studio/services/ServerScriptService/DalbitSkyCar/SkyCarTrips.luau).
The callback receives a mutable car after state changes. Copy the permitted fields
at observation time. [SkyCarMachine](../../studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarMachine.luau)
separates refusals and effects from state changes. A same-state refusal, a pad
operation, physical motion and [pilot activity](../../studio/services/ServerScriptService/DalbitSkyCar/SkyCarPilotServer.luau)
need evidence from their own boundaries. The table describes intended coverage,
not a claim that all sources currently publish these facts.

## How the hall responds

The physical simulation consumes a broad demand level for the entire server.
It has no field for trip, site, service, guest, request or targeted hardware.
Keep the detailed public operation stream separate from this input.

- Count genuine autonomous work and meaningful guest use once. Avoid double counting
  an assistant action and its resulting service request. Exclude previews, repeated
  confirmations, retries, subscription refreshes and polling.
- Combine bounded contributions in non-overlapping periods. Discard sparse or
  unclassifiable guest contributions without carrying them into the next period.
  Wait through a complete intervening period and blend the resulting demand into
  the ongoing background. No public counts, collection boundaries or indication of
  suppression. These are proposed safeguards against attribution.
- Physical rows vary with equipment family, baseline and independent local cycles.
  No event causes a synchronised blink. A single guest cannot follow an illuminated
  path, even in a quiet server. Draw rises before return temperature. Pump and fan
  response follows. On the way down draw falls first and circulation coasts.
- At idle, keep pumps circulating, steady link indicators and ordinary background
  movement. A busy show can sustain increased demand. A scheduled finale alone
  generates no claimed operational result. No fictional users, synthetic flights
  or fabricated demand spikes populate the live log.
- Maintenance can change simulated available capacity. It cannot strand a player,
  cancel a booking or manufacture a real fault. Loss of a service report affects
  that service's evidence. Loss of the assistant leaves ordinary controls available.

## Blender concept studies

The local gallery is `docs/narae-captures/index.html`. The six editable studies
use metres. Their dimensions illustrate the idea at human scale and confer no
approval on a Roblox floor plan. The figures on the screens are sample artwork.
The five working ends of the dispensers differ. The lever positions and
cups show still poses. The dispensing cycle is specified for a future build.
The design record stands independently of these local files.

| File under `docs/narae-captures/` | View and question it answers |
|---|---|
| `hall/GUST.blend` | Full floor directly above the BBQ. Use this for the footprint, core, structure, engineering tables and sightlines. The roof is hidden in the cutaway scene |
| `hall/NARAE.blend` | Across the rows from above, then looking along the grated bridge and up from a cross aisle. Can the suspension, glazed room and regular cabinet field read together? |
| `room/Operations.blend` | From the bridge entry along the desk line, close to the dispatch screens, straight across to the master displays and down through the glazing. Can visitors still see the hall from an occupied room? |
| `room/Cafe.blend` | Five furnishing collections with one dedicated drink machine each. Inspect the cup rack, lever, delivery head and return. The full hall places them at W1–W5 |
| `room/Engineering.blend` | A two-seat island seen from behind the operators with an additional camera at the rear cable entry. Can the controls, loop display and status lamps be distinguished? |
| `rack/NARAE-service-aisle.blend` | Looking down the service aisle between C03 and C04, then at the optical comb and obliquely across the distribution feeds. Can one follow each connection without a loose loop obscuring the drawer? |

**Initial scale experiment, superseded for the footprint.** The first hall studies
a 72 m square volume. Its starting grid of four banks of 18 runs with 16 cabinets
each gives 1,152 positions before the engineering recesses. Use the engineering
gallery scene for the revised cross aisle. The representative envelope
is 0.90 m wide, 1.25 m deep and 2.50 m high, with a 2.10 m aisle. The operations
floor sits 5.40 m above the machine floor. Its outer rim is about 16.3 by 9.5 m.
These are visual assumptions only. The repeated cabinet in the hall establishes
density. The aisle study carries the service-face detail. The eventual mix of
equipment, structural bays, protected routes and plant would change the count.

**Which model governs.** The full-floor study uses a 13.752 m wide room. The
earlier interior study shows furniture and materials in a narrower room. Its
2.56 m portals cannot carry the main 3.6 m route. Keep the enlarged portals and
desk spacing of the floor study. In the rack close-up fittings project about
0.204 m beyond a 1.25 m chassis. Recess the hardware into the finished envelope
in the repeated floor version or allow more space between rows. The detail
model cannot be dropped into the measured pitch without losing clearance.

**Interior alternative.** The interior artist grouped both boards and the views
on one oak-lined wall, opposite the glazed desk line. This keeps views through
three sides and gives seated visitors a single place to turn for the overview.
Compare it with the opposing side returns described above. The drawings use
schematics in the camera positions. They demonstrate framing and hierarchy only.
Use the interior study as the preferred arrangement for the next comparison.
The amber plant panel samples three physical rows beside four site reports in
jade. Their order and alignment are deliberately independent. The display copy
in Blender is an English layout study. In production the world and HUD rules apply.

**Viewing order.** Start with 08 Axis for the relationship between the support
frame, desks and elevated room. Then use 04 GUST upper plate to locate the
two levels, 09 Core for the four seat approaches, 06 Transfer hall for the view
down the rows and 16 Rack crossing for the view through the grate. Compare
05 Original outlook with 05 South outlook for the change in elevation at
the Jade Pagoda view. Follow 12–15 for the four other café rooms.
In the room folder, 09 Self service puts the five machines side by side
for comparison. They occupy separate lounges in the actual layout.
Compare 03 Cross aisle in the original hall with 06 Engineering in the room
folder to see the same table at aisle and operator distances. In the full-floor
file, switch from the cutaway to the player perspective scene for the roof and
outside context. Use 11 Approach to see the turn from the lift threshold.
The exterior is a simplified sightline study.

## Boundaries of the study

The location above the BBQ is settled. The lift connection, final plan coordinates,
suspension anchors, structural clearances and fit-out dimensions remain open. The vertical reference
is the existing [Floor 151 stair void](../../plans/render_plan.py) at plan
`VOID = (48, 52, 88, 92)`. It illustrates a sightline across levels and supplies
no coordinates for the new floor. GUST has house lift service. Do not assume
an unused landing, extend a shaft by eye or reopen a retired sky storey.

The [massing procedure](../ops/massing.md), [plan rules](../ops/plan.md),
[construction limits](../ops/rules.md) and [display rules](../ops/rules.md#screen-ui)
still govern any future build. This concept commits no part count or performance
claim. The complete room, repeated rack hardware, high-detail cable bends, grating,
legibility on small screens, shared cameras, streaming and available sound assets
all need validation in their target environment. Existing
[portrait rendering](../../studio/services/ReplicatedStorage/DalbitCeleb/LivingView.luau)
illustrates a controlled 3D scene inside a UI. It does not establish live remote views.

## Decision record

The owner asked for “a huge data centre full of server racks and clusters” with wiring
“profesionally pulled and managed”. They later described the design exercise as
“an actual LLM itself is designing a hypothetical LLM in a game”. The interview used
Moonlight designer and Grilling, followed by cross-interviews among five Astra 6.3
specialists and a final design round coordinated by a separate Astra 6.3 lead.
Quoted fragments below are the owner's words. The surrounding text records their meaning.

### Purpose and presence

1. **Visit.** “take point 1 and 3.” A visual and social destination with free aisle
   exploration, equipment inspection and insight into actual usage. The place runs itself.
2. **Reach.** “It runs the 3 detailed towers, GUST, SKY GATE, NEEDLE, and the HANMADANG stadium.”
3. **Presence.** “Take recommended option.” Distributed intelligence felt throughout
   the hall. The later correction at 34 removes individual hardware attribution everywhere.
4. **Character.** “Take design language and apply it to data centre constraints to give it
   a distinct feeling and zone.” Hospitality at human touchpoints, industrial precision in the hall.
5. **Authority.** “Anything that appears automated or not in human control is managed by it.”
   This includes individual operations and coordination between services. See 13.
6. **Observation.** “I also want master control displays as seen in the example screenshots.”
   See all sites, follow one event, watch rendered zone views and inspect live transcripts.
7. **Evidence.** “Take recommended option.” Real service and assistant usage drives
   clearly distinguished simulated infrastructure figures.
8. **Verticality.** “a grand suspended operations centre in the middle of the data centre floor”
   and “steel grate walkways”. The upper room looks over exposed infrastructure.

### Operations

The owner accepted the recommendations for 9–12 and asked to “define a code
pattern that allows submitting runtime information to some event listener etc.”

9. **Organisation.** One master coordinates functional specialists across all sites.
10. **Communication.** Plain-language requests, refusals, changes and results.
    Private player conversations stay private.
11. **Boards.** Two permanent overviews cover sites and services, then hardware by row.
12. **Views.** Four fixed site views plus one larger view following an event, subject to a rendering test.
13. **Reality.** “In actuality, the deterministic game runtime scripts are running everything.”
    The model, its conversations and cross-service coordination are portrayed in Luau.
    No external inference, real language model or model credentials.
14. **Attention.** “take recommended.” Specialists report routine work. The master appears
    for coordination, meaningful delays and interventions.
15. **Scope.** “the recommended”. Only the current server's world contributes.
16. **History.** “take recommended”. A rolling 15 minutes of text history. Cameras stay live.

### Equipment and environment

“q17 - q20: take recommended”

17. **Hardware.** Familiar server ancestry in 2100. Dense liquid-cooled drawers, optical
    ports, flush latches, machined handles and replaceable power modules.
18. **Families.** Compute, network, storage and cooling have distinct appearances.
19. **Cabling.** Exposed leads, combs, parallel bundles, smooth turns, collars and end tags.
20. **Sound.** A pronounced drop in machinery noise behind operations glass.

**21–24 remain proposals.** The design fleet recommends the following coordinated set.

21. **Cooling.** Low paired mains in a recess with a walk-up pump bay.
22. **Power.** Separate overhead A/B rails, tap boxes and short feeds alongside orderly fibre.
23. **Materials.** Pale access floor, numbered graphite roofs, mostly steel underside,
    fine oak edge, clear glass and side displays.
24. **Load.** Small aggregate status cues and gradual fan response. The later
    homogeneous-pool decision rules out a per-request lamp or trace.

### Identity and agency

25. **Individual identity.** “a distinct personal name”. See 29.
26. **Input.** “clicking on a world GUI, there are preset options for convseration to click”.
    No typed questions or always-present chatbot.
27. **Assistance.** “Just advisory or perform actions in the game”. See 30.
28. **Boundary.** “Have it refuse all inquries about itself, just like frontier LLMs”.
29. **Name.** “Name is \"나래\"”. Use NARAE in English.

“Q30 to Q32: recommended”

30. **Action.** Present the exact action for confirmation. Submit through the normal service
    if eligible. The service decides the outcome.
31. **Availability.** Selected public world screens across all four sites offer local choices.
32. **Refusals.** Include deliberate self-directed choices, refuse briefly and offer useful alternatives.

“Q33-Q36: take recommended.” The same reply adds “I don't want specific hardware to be
indicated for a given request - the architecture is homogenous”.

33. **Signature.** NARAE signs the master messages beside named specialists.
34. **My last request.** Private metadata at an operations desk. No conversation content.
    The correction forbids mapping any request to a row, cabinet, compute group or device,
    even privately. It also supersedes that part of 3.
35. **Engineering.** Independent equipment panels explain components, connections and
    simulated workload. The model's internals remain undisclosed.
36. **Changed conditions.** Explain the change, offer current alternatives and obtain
    a fresh confirmation before acting.

37. **Extent and outlook.** “span the entire floor with occasional window views to outside.”
38. **Vertical location.** “Pick the area directly above (i.e. hypothetical floor above the bbq area)”
39. **Structure.** “It needs a space for elevator column and appropriate structure massive columns”
40. **Machine floor.** “Add command and control engineering tables on the data centre floor as well - 03 cross aisle has quite a bit of space”

41. **Roblox construction.** “Verify construction practicality in roblox, including part union and other techniques. No meshes.”
42. **Detail exception.** “If meshes and textures are required, they should be reserved for small details, not for entire structural components.”
43. **Alignment.** “The interior should not be rotated with respect to the tower - it should follow the tower. These structural columns are not consistent and do not make sense with actual engineering”
44. **Core exception.** “It's fine if the centre structure for elevator is rotated - just make sure that it is ACTUALLY rotated. Everything else should be with respect to the tower”

45. **Density.** “The racks still feel too far apart - this seems like a lot of empty space”

46. **South outlook.** “I like south outlook - convert it to a facade side cafe/lounge area connected by the suspended walkways”
47. **All five.** “convert all the outlook to cafe/lounge areas”

48. **Walkways.** “I also want more coverage of the suspended walkway across the racks”
49. **Self-service.** “the data centre cafe/lounge are entirely self serve - ensure they are designed and documented as machines with single purpose rather than generic ordering tablet”

50. **Seating.** “Add more seating to lounges”

**Related naming decision.** “Rename the boutique clerk to something else - you decide”.
The chosen name is Jiwon (지원). Her wardrobe, role and appearance stay the same.
