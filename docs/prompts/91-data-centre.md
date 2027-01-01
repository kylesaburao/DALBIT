# Brief 91 — GUST data centre construction and lift access

```text
The owner said “Begin phase 1”. For delivery the owner said “I want to
start MOONLIGHT build sooner rather than later”. Apply the tested outlooks
first, then the Building addition and sky mask. Verify the route in Play.
The owner retains saving and publication.
Read docs/BUILDER.md and docs/ops/rules.md. Follow docs/ops/codex.md.
The owner said “All of your implementors must be astra 6.3 medium”.
Launch every implementer with model gpt-6.3-astra, reasoning_effort medium
and fork_turns none, including those delegated by a builder.

1. Physical construction and essential scripts

The owner said “Focus on physical construction first and mandatory scripting
such as elevators, for the first phase.”

The destination occupies the first full GUST volume above the BBQ. Include
the structure, façade outlooks, machine floor and equipment, engineering
tables, suspended operations room, bridges, stairs, five furnished lounges
and physical self-service machines. Align the interior to GUST and retain
the actual lift core bearing. Use native Parts, unions and stock materials.
Keep Palette, Finish and Lighting unchanged.

Include working passenger lift access both ways and the controls, doors and
other behaviour required to use the space. Preserve existing destinations.
Keep the route usable without NARAE. The director interprets the machines
and terminals as physical fixtures here. New drink ordering and dispensing
gameplay is outside this construction brief.

The completed design handoff is pinned with this brief. Read
docs/detail-notes/narae-data-centre-design.md (owner answers 1–50) and its
seven drawings. Use docs/narae-captures/hall/GUST-layout.json for the floor study.
Coordinates are upper tower U,V in metres. Only the lift core rotates +30°.
Use corePolygon for the walls. Open docs/narae-captures/index.html in a checkout
for the gallery and its six editable Blender studies.

The study has 16 piers, 1,694 cabinets in 123 runs, 21 suspended deck
rectangles and 113 planned seats across five lounges. These are design
figures. Resolve transfer bearings, façade openings, the playable stair and
lift stops before relying on the study for construction. Bring conflicts
with the owner's choices to the director.

2. Later phase — in-game AI

The owner said “Defer the feature work regarding the in-game AI to a later
phase.” The director owns the later NARAE brief. Leave assistant dialogue,
requests, confirmations, operational reporting, simulated demand and
AI-driven displays out of phase one. No AI dependency for lift service.

Verification
Follow the plan checks, existing build gates and place-wide part cap.
In Play, ride to the floor, use the public routes to reach the lounges and
machine floor, and return by lift. Check existing lift service still works.
Never change HttpEnabled. Never load code over HTTP.
Report per docs/ops/merge-and-record.md, including revision, checks, counts,
Play evidence, deviations and unresolved items.
```

## Phase one answers

3. Passenger lift label above 151 MOONLIGHT (against recommendation).
   The owner chose “152 NARAE”. Use 나래 NARAE on bilingual displays.
4. Studio assignment. The owner chose “TestPlace only (Recommended)”.
5. Access to both levels (against recommendation). The owner chose
   “152 NARAE on the suspended walk, with a separate local lift down to the racks”.
   The six passenger lifts serve the upper landing. The local lift connects
   the two levels alongside the public stair route. Keep kitchen service unchanged.
   This replaces the study suggestion of two new house lift stops.

6. Additional test place. The owner said “I mean TestPlace2” after opening
   the second test place. Use TestPlace2 for full tower checks alongside
   TestPlace for the Building and lifts. The director coordinates both.
7. Offline test support. The owner chose “Approve the test-only update (Recommended)”
   for detached unions and nested part movement in
   studio/gates/tests/build_mock_test.luau only. Keep the code-quality gate,
   thresholds and exceptions unchanged. Verify actual geometry in Studio.

8. Full-width open grating. The owner said “I'm looking right now - the suspended walkways look incorrect they should be pure grates, no physical block in the walk”.
   This supersedes the study's solid walking strip and solid walk sections.
   Carry open grating across the whole suspended walking surface, including
   short segments, turns, bridge links, crossings and the lift approach.
   Keep clear views through the bars. No solid infill, centre plate or full
   slab beneath. Preserve continuous avatar footing with invisible collision
   only where needed. Retain narrow structural supports, guards and the
   separate room and lounge floors. Verify from above and below in Studio.

9. Local illumination. The owner said “Also it's really dark inside - Verify no other unexpected or unapproved changes were made from the blender”.
   Asked whether to add working lights inside the data centre to match the
   Blender studies, with the rest of MOONLIGHT's lighting untouched, the owner
   chose “Yes, light the data centre locally (Recommended)”. This permits
   local fixtures in the data centre only. Preserve the global Lighting
   service, shared lighting presets, Palette, Finish and the sky cycle.
   Check the actual light on faces, treads, desks and equipment at night.

10. Comparison with the pinned Blender sources. The owner said “I suspect the implementors may have been lazy or taken significant shortcuts”.
    Compare the physical work with the six scenes. Record verified differences
    separately from approved changes. Restore missing physical details within
    item 1, retaining the floor study for spatial layout and the close-ups for
    equipment detail. Items 5 and 8 govern the lift and walk surfaces. Item 2
    stays deferred.

11. Further physical detail, after the original builders finish.
    The owner said “Once the original builders are done, use a new wave of astra 6.3 high agents to add FURTHER detail to what was described in the blender.”
    The original implementers finish the reference corrections at medium.
    For the subsequent detail work, launch fresh implementers with model
    gpt-6.3-astra, reasoning_effort high and fork_turns none. This supersedes
    the medium setting for the new wave only. The director releases that
    work separately. Record additions beyond the six studies apart from
    repairs. Preserve the route, floor plan, lift decisions and open grating.
    Keep in-game AI and drink gameplay deferred.

## Reference checks

The first TestPlace2 interior used revision 9bc283351. The comparison with
the pinned scenes covers [the hall](../reviews/91-blender-hall.md),
[racks and plant](../reviews/91-blender-racks.md),
[rooms](../reviews/91-blender-rooms.md) and
[lighting](../reviews/91-blender-light.md). These reports describe the
initial trial and do not certify subsequent corrections.

## Further detail across the floor

12. Asked which details should get the most attention with layout and routes
    fixed, the owner answered “Everything”. Cover the whole physical build.
    Include architectural joints, columns, trusses, hangers and glazing,
    grated walks, stairs, landings and both lift types, racks, cabling, power,
    cooling and plant, both engineering tables, the operations room, all
    five lounges, their furniture and individual machines, local fixtures,
    signs and surface detail. Preserve the house materials and the open
    sightlines. Add detail to the objects themselves without introducing
    new gameplay or changing the rest of MOONLIGHT.

13. Screenshot feedback. The owner said “Use gpt 6.3 medium agents to grade the screenshots after each implementation round and provide feedback”.
    For each visible revision, assign fresh reviewers with model gpt-6.3-astra,
    reasoning_effort medium and fork_turns none. Compare representative
    player views with the corresponding Blender studies and the later owner
    decisions. Give a grade per view, visual evidence, specific feedback and
    anything unseen. Keep original screenshots in local captures. Report
    findings to the director and the builder. The High setting in item 11
    applies to the new implementers.

14. Round two. The owner said “It looks too bright” and “Its also really laggy now”.
    Asked where the lag occurs, the owner answered “Moving the camera in Studio Edit”.
    Reduce local illumination, checking surface contrast in the lounges and
    hall and visibility at night. Keep global Lighting unchanged. Check the
    camera cost in Edit at comparable views before and after reducing the
    cost of repeated geometry and local lights. Preserve the grating, views,
    routes and equipment count. Report Play performance separately.

15. The owner said “Investigate smart part count reduction like part unions”.
    Compare the current cloned union batches with alternatives for repeated
    cabinet, utility and walkway details. Check actual geometry cost alongside
    instance counts. Retain openings, material distinctions, accessible
    rack aisles and safe footing. Record measured savings and any compromises.

16. The owner said “Ideally detail is not reduced - simply their representation is made smarter through techniques like union”.
    Preserve visible detail, individual cable paths and fittings. Compare
    close views as well as wide views when judging optimized representations.

17. The owner asked “Also the suspension of the ops centre doesn't seem to match with the blender from my memory - it should be steel cross beams?”
    Check the suspended cradle against collection 03 in GUST.blend. Restore
    the paired steel cross members, four substantial hangers, eight forked
    braces, collars and bolted joints. Tie them into the roof framing. Check
    the underside and the bridge sightline, preserving the clear equipment
    space below and open glazing.

18. The owner said “Please get another persistent astra agent to look for other omitted details - You claimed to find multiple but missed out on this”.
    Assign a separate Astra 6.3 reviewer at Persistent effort to check all
    six Blender scenes against the implementation, tracking individual
    components through the follow-up revision. Keep the Medium screenshot
    review separate. Record uncertain and unexamined details explicitly.
    The owner added “Make sure it also looks at the roblox screenshots”.
    Compare actual Edit and Play captures with the corresponding studies.

19. The owner supplied a side elevation and said “The ops centre has rounded corners”.
    Follow the reference through the curved corner glazing, layered steel
    base and roof, oak edging and narrow light ribbons. Verify from the same
    side and an oblique view. Preserve doorways and usable floor clearance.

20. The owner said “Please have the persistent agent also have the ability to actually get new point of view in blender”.
    The reviewer may move temporary Blender cameras and render new angles
    in memory for comparison. Leave the pinned source scenes unchanged.

21. The owner asked “Is this intended? elevator blockout” about the blind
    GUST / LIFTS frontage at rack level. Item 5 puts the passenger landing
    upstairs. The owner clarified “Don't put any unneeded signs at the lower floor, just keep it a finished wall”.
    Close the lower core with a continuous finished wall. Omit the lower
    lift legend, door trim and wayfinding plate. Retain the actual local
    lift controls, passenger landing above and kitchen service.

22. After the first High trial at 28f706cdd the owner said “It's still too bright”.
    Reduce the broad local illumination further. Preserve the task lighting
    on equipment and desks and safe visibility at the stairs. Compare the
    same daylight and night views. Global Lighting remains unchanged.

23. After a622930c7 the owner said “Opt for a more dimly lit data centre with spotlights, instead of broad global illumination”.
    Use local spotlights to pick out equipment, controls, seating and routes.
    Reduce the general wash and leave darker areas between pools of light.
    Retain legibility at thresholds and stairs. Check daylight and night.
    Preserve global Lighting and all areas outside the data centre.

24. The owner supplied a view at the curved operations room and said “Close this railing gap”.
    Close the exposed guard opening beside the suspension post. Join the
    ends with the matching top rail, horizontal bars and supports. Check
    equivalent corners, retain the entrance clearance and open grating,
    and verify the guard from the walkway.

25. The owner said “Also ops room sliding glass doors are too simple. They shouldn't just be floating glass panes put to the side” and “They should be actual physical engineered devices”.
    Build both entrances as working centre-opening sliding glass doors.
    Show how the leaves are carried, driven, guided and stopped. Connect
    the track to the structure, the carriages to the leaves and the
    drive to the carriages. Include edge framing, glass markings, seals,
    guides and sensors. Keep the threshold flush and the enlarged passages
    clear when open. Use automatic approach from both sides, hold the doors
    open while occupied and reopen on re-entry. Include only the essential
    door behavior. Check both directions and the hardware in Play.

26. The owner said “Add bus bar connections/data-centre wide interconnect as a layer on top of the racks. The racks currently sit in isolation, but I want them to all be interconnected.”

    1. Asked which services to connect overhead, the owner chose “Power, fibre and paired cooling pipes”. This changes the earlier provision for recessed cooling routes where necessary for the overhead connections.
    2. Asked how prominent the layer should be, the owner chose “Main routes with visible branches (recommended)”.
    3. Asked to confirm “Two distinct power routes from A and B, a separate open fibre tray, and paired supply and return pipes from the cooling plant. Supported branches connect every run to all five paths. I’d use the existing finishes, restrained identification bands, visible elbows and joints, and keep rack numbers, walkways and maintenance aisles clear. Physical construction only.” The owner said “Yes, build that design”.

    Verify continuous connections for all 123 runs and their 1,694 racks.
    Check both ends, junctions, support points and clearances against the
    tower, plant, lift, stairs, grating, suspension and overhead equipment.
    Keep identification visible and verify the resulting rendering cost.

27. The owner said “I'm fine with segmenting the data centre into zones”,
    “Do a test with occlusion walls directly forced into position” and,
    after the Blender studies, “Start ROBLOX build implementation”.

    Use the four-zone proposal in docs/narae-captures/partitions at
    7bc05592e. Build the proposed screens and transfer steel, six upper
    and two lower automatic crossings, and physical sleeves for the actual
    services at each crossing. Hall.blend sets the placement, Portal.blend
    and Services.blend set the detail. The forced blocks only measure
    occlusion. Preserve the open roof view, all rack runs, both levels of
    access, guards, deck openings, the lift approaches and the full network.
    Resolve actual clearances against the installed model. Make door
    destinations legible from the approach. Preserve global lighting.
    Reuse the operations door behaviour where applicable.

    In TestPlace2 compare the open hall and installed partitions with the
    same Edit camera sweep and views, rejecting focus changes. Check
    routes and automatic door behaviour in Play, and grade the views.
    No performance number was promised. Keep publishing with the owner.

28. Asked how to keep the south door pocket out of the stair, the owner
    chose “Slide one full-width leaf into the south wall (recommended)”.
    Keep the 3.6 m opening and the full stair. The other seven crossings
    retain paired leaves.

29. The owner said “Please extend the walls to the ground - I don't walls suspended in the air”.
    Continue all partition sections to the finished machine floor except
    at the actual doorways and protected services. Replace the open space
    below the side screens with solid wall and continuous skirting.
    Keep the existing rack layout, crossing access and overhead sightlines.

30. The owner said “And extend them to the natural terminal point to the building structure that the wall projects into” and “The zones are contained regions”.
    Continue each arm to actual building structure at both ends. Return
    around obstructions where necessary. Close walk-around gaps at both
    levels. Use working crossings on established routes. Preserve the
    operations room, stair, lifts, cabinets, 8 m tops and exposed roof.

31. The owner said “Add door at the ground level of data centre too”.
    Provide functioning automatic crossings on the rack floor, including
    access through the new continuations. Keep the lower passenger lift
    blockout a finished, sign-free wall. Do not add a passenger stop there.

32. Per the 29 December handoff, shorten automatic opening distances at
    Operations and the zone crossings. Keep the threshold clear while occupied.
    Check passing nearby, walking, sprinting and the stair landing. The owner
    chose “Both — compare lighting in TestPlace2 and test doors in TestPlace3”
    and “Build NARAE in TestPlace3 for a separate door test”.

33. The owner said “Ensure testplaces have realistic lighting, from now on”
    and “They must match with the actual game”. Use MOONLIGHT as the read-only
    lighting reference for all test places per docs/ops/place.md. Compare
    NARAE at the same hour, weather and viewpoint. Preserve the dim spotlight
    design. The lighting builder holds each test place for lighting only,
    handing TestPlace3 to the door builder for the separate build and Play.
    Never change HttpEnabled or load code over HTTP.

34. The owner said “The testing is fine, focus on moonlight” and chose
    “Add targeted local lighting at racks and dark crossings”. In MOONLIGHT
    use narrow local light to reveal cabinet edges, cable connections and
    dark crossing thresholds. Preserve dim gaps, global Lighting, Palette,
    Finish, the sky cycle and the existing door assemblies. The lighting
    builder holds the released MOONLIGHT turn for DataCentre.Lights only.
    Never change HttpEnabled or load code over HTTP.

35. The owner said “Also create data centre staff who do various roles - you determine jobs, clothing, behaviour.
    It doesn't actually do anything in game and is purely for atmosphere. No user interaction.”
    The owner also said “Do remaining dev work in MOONLIGHT for this session”.
    Use MOONLIGHT only for Studio work. The NPC builder owns runtime staff,
    using existing NPC rigs, clothing and animation playback. The director
    chose an operations supervisor in a smart dark jacket checking displays,
    a rack technician in dark workwear inspecting cabinets, and a facilities
    inspector in lighter workwear making short rounds near the plant.
    Vary pauses and facing. Keep routes, consoles, seats and doors available.
    No prompts, dialogue, job simulation, player reactions or gameplay effects.
    The lighting builder owns Building construction. Coordinate one MOONLIGHT
    check with the director. Never change HttpEnabled or load code over HTTP.

36. The owner said “Also create a robotic staff type (still roblox NPC) but in the form of a robotic AI in the style of the data centre. Blender usage for meshes and textures is authorized. Designer/implementor for the robot staff should be on astra 6.3 high. Do a continuous review loop with Sol reviewer”.
    For this item use gpt-6.3-astra high for design and implementation,
    overriding the general medium setting above. Use Sol for repeated
    review through the live look. Add a distinct robotic inspection worker
    with articulated motion, a readable sensor head and equipment details
    drawn from GUST. Keep item 35's ambient-only contract. No player
    interaction or real AI service. Use MOONLIGHT only. The NPC builder
    coordinates integration with the robot designer. Never change
    HttpEnabled or load code over HTTP.
    The owner added “Take inspiration from Boston Dynamic's most recent humanoid robots”
    and “Namely, the electric atlas”. Use the electric Atlas as the
    reference for industrial proportions, sensors and articulated movement.
    Keep the actual design original to GUST.
    The owner clarified “It should not be a direct copy, but take on the general visual feeling but projected into the appropriate futuristic year”.
    Design for Seoul in 2100. Give the worker its own silhouette, sensor
    housing and service details within MOONLIGHT's quiet future style.
    The owner highlighted “seemingly infinite swivel/rotation along certain axes allowing for beyond-human motion. For example, torso can rotate 180 degrees and the rest of the body can follow along.”
    For the aisle scan the director chose a sensor-led half turn with the
    torso leading the feet and the gaze staying on target during the steps.
    After the first two renders the owner said “Add more detail to the robot - it still looks too simple”.
    Develop the casing and joints at both player and close viewing distances.
    Use layered bearings, cover seams and vents, recessed fasteners, protected
    wiring, service markings, optical elements and articulated hand details.
    Preserve the overall industrial character. Review the revised model with
    Sol and show the owner matching views.
    The owner added “Furthermore, ensure proper cutout and avoidance of intra-model clipping”.
    Shape actual openings around joints and recessed fittings. Verify the
    moving shells, leads, hands and limbs throughout the inspection and
    turning cycle, including transitions. Correct visible intersections
    and coplanar faces while retaining intentional mechanical connections.
    The owner said ‘Rename "GUST" on the robot to "NARAE"’. Label the
    robot NARAE. The tower retains its name.

37. The owner said “Modify the default idle pose of the staff away from the roblox default. The roblox default currently has idle as staring continously across an arc and holding arms wide apart.”
    Give the human NARAE staff a relaxed work posture with elbows close,
    attention on their station or tablet, and subtle movement. Preserve
    walks and specific work gestures. Keep the workers nonblocking. Leave
    other venues and players unchanged. MOONLIGHT only. Never change
    HttpEnabled or load code over HTTP.

38. The owner asked “Also have a builder look at "electronic digtal sand tables" for command and operations usage”,
    “Add in operations centre and in ground floor where there is wide clearing of space”,
    chose “NARAE’s lower rack floor, in a wide clearing” and added
    “add multiple in narae lower rack floor”. Build one digital sand table
    in Operations and at least two in separate wide clearings among the
    lower racks. Use actual NARAE layout data. Show a command overview
    above and distinct locally useful views below, readable from standing
    height. Integrate electronic relief displays into detailed physical
    furniture. Preserve existing equipment, seats, routes and staff access.
    No global lighting or finish changes, new gameplay or screen HUD.
    The table builder holds only the director-released MOONLIGHT Building
    turn. Never change HttpEnabled or load code over HTTP.

39. The owner said “I want the majority of staff to be robots. Human:Robot split of 4:1”
    and clarified “4 robots per human (80% robots)”. Retain the three human
    workers and place twelve robot inspectors around the four halls with
    staggered activity. Keep crossings, tables, staff paths and players clear.
    Preserve the purely atmospheric role. MOONLIGHT only. Never change
    HttpEnabled or load code over HTTP.

40. The owner said “Have another astra agent elaborate further actions and work done by the staff. I essentially want a deep pool of actions such that the staff do not appear to repeat actions in a decently long viewing period.”
    Use another Astra agent for both human and robotic roles. Vary visible
    work, attention, gesture order and route or target choice. Remember
    recent work and offset individuals. Preserve purposeful posture,
    mechanical clearance and atmospheric-only behaviour. MOONLIGHT only.
    Never change HttpEnabled or load code over HTTP.

41. The owner said “The robot animation takes way too long to turn around - it doesn't need to move one limb at a time”.
    Make both half turns brisk and continuous. Overlap head, waist,
    pelvis and footwork. Preserve contact with the floor, clearance
    and variation in the inspection routines. MOONLIGHT only.

42. The owner asked “Look at creating some physical presence of NARAE.”
    They clarified “I want some sort of physical "human-like" or AI existence in the real world - similar to VIKI or JARVIS in recent MCU visualizations”
    and “I want a larger figure suspended in the air”. Research and
    suggest a design for Seoul in 2100. Construction is unassigned.

43. “Spawn another codex thread to investigate further NARAE data centre optimizations. I had the idea of distance LoD to help reduce performance load for things that don't necessarily need to be rendered or attempt to be rendered at maximum quality.” / “Get the data centre optimizations underway”
    Implement and evaluate distance-based detail for the racks. Start with
    the small fibre fittings. Preserve the near view, silhouettes, labels,
    raised services, lighting and inspection targets. Compare the cost of
    updating visibility with the rendering work saved. Treat Edit and Play
    separately and distinguish offline counts from measured frame times.
    Coordinate with the director for MOONLIGHT. Keep HttpEnabled unchanged
    and never load code over HTTP.

44. “Make the path finding and walking of all the robots more efficient. They should not be walking to waypoints, stopping, rotating in place, then resuming.” Carry movement through intermediate points and blend heading along the route. Keep genuine inspection stops, target alignment, clearances and work variation. See also Brief 93 item 124. MOONLIGHT only. Never change HttpEnabled or load code over HTTP.
    “Use more natural roblox pathfinding if not already.” Use the same approach as Brief 93 item 124 for the robot walks.
