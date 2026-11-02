# Pass 13: Build and context (Edit time)

Reviewed by scope(s): 13a, 13b, 13c. Findings marked `Source: handoff` were added by the handoff triage, which re-checked defects one reviewer saw in another reviewer's files.
Findings: Medium 4, Low 26, Nit 4 (total 34).

## Summary

| ID | Severity | Angle | Confidence | Title |
|---|---|---|---|---|
| F13-01 | Medium | Efficiency | Confirmed | ClubRig runs the whole rig every frame on every client, wherever the player is |
| F13-02 | Medium | Efficiency | Confirmed | Ambient checks every tracked piece in the Building every frame, at about three bridge calls each |
| F13-03 | Medium | State lifetime and leaks | Likely | Ambient's weak tables keyed by Instance drop entries while the pieces are still in use: fans jump, seat lists reconnect and leak |
| F13-04 | Medium | Correctness | Likely | SkyCeilingGlow's recolour queue can drop pending tiles for good (length of a table whose front entries are nil) |
| F13-05 | Low | Design | Confirmed | The Snapshot sum can't see attributes, tags or most non-part instances, so changes the runtime templates depend on pass the gate as "identical" |
| F13-06 | Low | Spec | Confirmed | Lower-floor grill tables are built without `motion`, so brief 22 item 20's fire animation never runs on them (more than the known "private-room smoke" item) |
| F13-07 | Low | Brittleness | Confirmed | The same name is defined in both Kit and BuildNames: constructors write with one, the runtime reads the other, and nothing checks they match |
| F13-08 | Low | Brittleness | Confirmed | ClubRig and its constructor bypass the names tables: about 90 literal attribute names, literal child names, and no --!strict |
| F13-09 | Low | Brittleness | Confirmed | Stray numeric literals and a hard-coded slot layout in Build |
| F13-10 | Low | Efficiency | Confirmed | MusicRooms creates a new Tween for every zone and filter five times a second, even when nothing changed |
| F13-11 | Low | Error handling and observability | Confirmed | A module that fails to load makes District/SkyGarden build a degraded root that Build5o reports done and swaps in |
| F13-12 | Low | Error handling and observability | Confirmed | Build5o.swap's "new context already holds a garden" check runs after the destructive moves, orphaning the old live garden |
| F13-13 | Low | Correctness (determinism) | Confirmed | Shophouse keeps build state at module level; `serviceN` is never reset, so a second build in one module instance is identical only by coincidence |
| F13-14 | Low | Spec | Confirmed | BuildRoot keeps the ServerStorage fallback the user said goes; CityScreens resolves DalbitBuild by a different rule |
| F13-15 | Low | Efficiency | Confirmed | SkyCeilingGlow recomputes and allocates every role's colours each frame on every client, all day |
| F13-16 | Low | Brittleness | Confirmed | Runtime templates retype other systems' names and aren't strict |
| F13-17 | Low | Design | Confirmed | Display text retyped in district constructors |
| F13-18 | Low | Correctness | Confirmed | Taxi clearance check measures the straight waypoint polygon; the craft fly a Catmull-Rom spline that breaks both clearances |
| F13-19 | Low | Error handling and observability | Confirmed | render_plan.py's binding checks never fail the exit code, and export_luau.py exports Plan without running them |
| F13-20 | Low | Spec | Confirmed | build_anims writes upload names the "Asset names" rule forbids, including "TipsySway", which Roblox already rejected |
| F13-21 | Low | Spec | Confirmed | context_plan's "gap to the plate" check has no threshold: it prints a number and can never fail |
| F13-22 | Low | Error handling and observability | Confirmed | District traffic check prints a hard-coded PASS for "every loop closes…" while the real per-loop result goes silently into `ok` |
| F13-23 | Low | Correctness | Confirmed | Furniture registered as kind="solid" is exempt from the column-clearance rule |
| F13-24 | Low | Brittleness | Confirmed | The context-family Luau writer doesn't escape strings or check keys, and DistrictPlan exports 89 free-text strings through it |
| F13-25 | Low | Error handling and observability | Confirmed | moon_plan and skyceiling_plan always overwrite the committed module in place, even when their checks fail; build_anims writes every output regardless too |
| F13-26 | Low | Brittleness | Confirmed | Generators read Kit, Plan and Python source with unscoped first-match regexes, unlike the shared exactly-one reader |
| F13-27 | Low | Brittleness | Confirmed | Hard-coded coordinates in render_plan's checks and targets |
| F13-28 | Low | Design | Confirmed | Kit defines two values twice: a dead Food.Tipsy event-name block with a false comment, and the lift HUD's DisplayOrder typed as a copy of the house HUD order |
| F13-29 | Low | Efficiency | Likely | DistrictPlan is one 657 KB module, and every client gets the whole of it, though clients read one number of GROUND's 473 KB |
| F13-30 | Low | Brittleness | Speculative | "Byte-identical" regeneration depends on the platform's maths and image libraries |
| F13-31 | Nit | Design | Confirmed | Stray constants and small duplicated tables/helpers in the context modules |
| F13-32 | Nit | Error handling and observability | Confirmed | Build5o.spawn loses the traceback of a failed build; header omits SkyCeiling |
| F13-33 | Nit | Design | Confirmed | export_luau's name and type filter leaks a private helper and silently drops mixed-type constants |
| F13-34 | Nit | Correctness | Confirmed | Sky Garden "roof under the deck above" check leaves out the beam gap, the apex cap and the finial |

## Findings

### F13-01  ClubRig runs the whole rig every frame on every client, wherever the player is
- Severity: Medium
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/build/Build/ClubRig.client.luau:392-996 (the main RenderStepped handler, no early return), 1017-1061 (the VIP inlay's second RenderStepped). Per-frame allocations and lookups inside them: 419 (FindFirstChild of ClubLife, already held at 188), 434-448 and about 60 more GetAttribute calls a frame, 708-710 (`"RaveHaze_" .. name` about 25 times a frame), 715 (`h("Base")` once per haze emitter), 736/774/821 (three `table.concat({...})` a frame), 906-913 (Players:GetPlayers() and a FilterDescendantsInstances rebuild every frame, even while the fan is 0 and nothing is raycast), 1056 (`floor:GetChildren()` a frame).
- Scenario: The Rig is one Atomic model inside the Building. The client streaming radius is 1024 studs (Kit.Streets.StreamRadius mirrors StreamingTargetRadius, DECISIONS 5o-32) and the plate is 240 studs. So a player on the main floor, in a lift or in the Sky Garden has the rig streamed in, and their client still pays for all of it every frame:
  - BulkMoveTo of every head part;
  - Transparency writes on every LED panel (about 70 on the DJ wall plus the console face), every halo glow piece, the corona and the glass lines;
  - writes to about 20 haze emitters and the client-made field;
  - the pars;
  - about 80 attribute reads, the allocations listed above, and four rig SetAttribute calls.
  None of it can be seen outside the club. Ambient, the sister template, already limits its work to a Range around the camera; ClubRig has no such check.
- Evidence:
  studio/build/Build/ClubRig.client.luau:392 `RunService.RenderStepped:Connect(function(dt)`
  studio/build/Build/ClubRig.client.luau:908 `	for _, p in Players:GetPlayers() do`
  studio/build/Build/ClubRig.client.luau:913 `	rays.FilterDescendantsInstances = exclude`
- Fix direction:
  - While the camera is outside the club box, skip the lights and motion. ClubLife already publishes ClubMin and ClubMax. Keep only the club-signal block (Swell, Beat, Burst, Drop) if other scripts need it.
  - Cache the per-frame names and attribute values: read them on AttributeChanged, not every frame.
  - Rebuild the ray filter only when the fan is above 0 and the player list changes.
- Related: F13-02 (the same pattern in Ambient)

### F13-02  Ambient checks every tracked piece in the Building every frame, at about three bridge calls each
- Severity: Medium
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/build/Build/Ambient.client.luau:468-488 (Heartbeat loop over every tracked piece), 54-58 (`M.X` is a GetAttribute through a metatable on every read), 417-426 (`where()`: GetAttribute(Pivot) per piece, then FindFirstAncestorWhichIsA for each light and emitter), 106 (each fan's GetDescendants() every frame, then one CFrame write per part instead of BulkMoveTo), 323 and 126-129 (reduced(): two attribute reads per ember per frame)
- Scenario: Every streamed-in tagged piece is visited every Heartbeat on every client. With a 1024-stud radius that is the whole Building. The pieces are:
  - each canopy part of every swaying tree, fern and herb clump;
  - every flicker light and ember;
  - every smoke and steam emitter;
  - the ripple sheets.
  For each, the loop calls `where(piece)` (one or two bridge calls) and reads `M.Range` (another GetAttribute). It does this only to find out that most pieces are out of Range and need nothing, so the cost grows with how much is built, not with what is near. The pieces in range add more reads of `M.*` per step.
- Evidence (studio/build/Build/Ambient.client.luau:56, 477-479):
  ```
  		return script:GetAttribute(name)
  			for piece, rest in pieces do
  				local at = where(piece)
  				local near = at ~= nil and (at - eye).Magnitude <= M.Range
  ```
- Fix direction:
  - Read the Kit.Motion values once (and on AttributeChanged) into plain locals.
  - Cache each piece's position in its Rest record when it is added.
  - Re-test range on a coarse cadence (a few times a second, or by a spatial grid), and step only the near set each frame.
  - Collect a fan's parts once and move them with BulkMoveTo.
- Related: F13-01, F13-03

### F13-03  Ambient's weak tables keyed by Instance drop entries while the pieces are still in use: fans jump, seat lists reconnect and leak
- Severity: Medium
- Angle: State lifetime and leaks
- Confidence: Likely (assumes Roblox can collect an Instance's Lua handle while the Instance stays in the DataModel. That is the pitfall REVIEW_INSTRUCTIONS lists and peers have seen here.)
- Where: studio/build/Build/Ambient.client.luau:91-92 and 96-110 (offsetOf, turnAbout), 370-375 (Fan step and stop), 144-164 (seatsOf, seatsIn's DescendantAdded at 155, never stored or disconnected), 428-432 (restOf, and the claim "a piece's rest state outlives a stream-out")
- Scenario:
  - **Fans.** A Fan piece is the Blades Model. Only the Model's handle is held strongly (in `pieces`). Its blade parts are reached through a fresh `GetDescendants()` each frame, so nothing holds their handles between frames. When the GC clears the weak keys, offsetOf loses every blade's offset. The next frame retakes the offset from the part's current, already-turned CFrame. The fan then jumps by its whole accumulated angle, and from then on `stop()` (camera leaves Range) parks it at that angle, not at rest. UMBRA's wicker fans and the three cabana fans would skip each GC cycle.
  - **Seats.** seatsOf is weak too. Once an ember streams out, nothing holds its table model's handle. When the ember streams back in, seatsIn misses, rescans, and connects another DescendantAdded that is never disconnected. Each old connection keeps appending streamed-in Seats to its own list, which nothing prunes. This grows with stream cycles over a long session.
- Evidence (studio/build/Build/Ambient.client.luau:91-92, 98-100):
  ```
  local offsetOf: { [BasePart]: CFrame } = {}
  setmetatable(offsetOf, { __mode = "k" })
  		local known: CFrame? = offsetOf[part]
  		local offset = if known ~= nil then known else pivot:ToObjectSpace(part.CFrame)
  		offsetOf[part] = offset
  ```
- Fix direction:
  - Hold the offsets in each piece's Rest record. That record is strongly held while the piece is tracked; take it once per part from the server's rest pose, and clear it on InstanceRemoved.
  - Keep seat lists in the strongly held Rest record, and add the DescendantAdded connection to `connections`. Drop the weak metatables.
- Related: F13-02
- Verification: PLAUSIBLE (strong) by an independent re-read. The fan piece is the Blades Model of about 33 parts held only by each frame's GetDescendants; the seat leak also depends on the table Model container staying on the client while the ember streams out.

### F13-04  SkyCeilingGlow's recolour queue can drop pending tiles for good (length of a table whose front entries are nil)
- Severity: Medium
- Angle: Correctness
- Confidence: Likely (depends on Luau's length operator and table resizing; by the language spec `#t` may return any border, and 0 is valid once `t[1]` is nil)
- Where: studio/context/SkyCeilingGlow.client.luau:126-133 (enqueue), 208-224 (drain and reset)
- Scenario: The ceiling's ~7,757 tiles and seams stream in as Atomic chunks of up to SkyGardenPlan.CHUNK (1,000) parts. This happens at join, and during the lift ride to 181 when the ride's replication focus streams the garden in. Night-ramp recolours also queue whole roles of hundreds of tiles at once. The step drains Kit.SkyArt.Batch (300) a frame and sets each drained slot to nil. If a new burst pushes the queue past its array size while more than half the slots before it are already nil, Luau's resize moves the live entries out of the array part. `#queue` then reads 0, or a small border in the nil front. Two things follow:
  - `table.insert` puts new parts behind `head`, where they are never processed.
  - The `head > #queue` branch resets the queue with entries still pending.
  Every dropped part keeps `queued[part] = true`, and `enqueue` refuses it from then on. Those tiles never recolour again: whole regions stay matte in their day colours under a glowing ceiling at night, or stay Neon by day, until they stream out. In one Studio burst (or one burst that drains) this never shows, which fits it not being caught.
- Evidence: studio/context/SkyCeilingGlow.client.luau:209-211, 222-223
  ```
  		local part = queue[head]
  		queue[head] = nil
  		head += 1
  	if head > #queue then
  		queue, head = {}, 1
  ```
- Fix direction: Keep an explicit `tail` index (`queue[tail] = part`) and compare `head <= tail`, never `#queue`; or compact with `table.move`. Moving the queue and colour logic into a pure sibling module would let an offline test cover streaming bursts (the logic has no test seam today). A repo-wide grep found this pattern only here.
- Related: none
- Verification: CONFIRMED by an independent re-read. Luau's resize produces it: e.g. 1..600 drained, 601..1024 live, insert 1025 → computesizes finds no power of two more than half full, the array part shrinks to 0, #queue returns 0, the insert lands behind head and the reset drops pending entries that stay flagged queued.

### F13-05  The Snapshot sum can't see attributes, tags or most non-part instances, so changes the runtime templates depend on pass the gate as "identical"
- Severity: Low (reviewer said Medium; changed after verification)
- Angle: Design
- Confidence: Confirmed
- Where:
  - studio/build/Snapshot.luau:113-121 (lineOf: only BasePart, Light and five audio classes), 55-67 (lightLine has no Enabled; a light on a non-part is "at -"), 70-80 and 94 (a Wire end that is a fader or filter is written by class only), 31-53 (partLine has no CanQuery, Locked, Massless or AudioCanCollide);
  - studio/Workspace.README.lua:3869-3870 ("proves two builds identical");
  - docs/ops/gates.md:180-184 (its list of blind spots names only union geometry, names, hierarchy, scripts and Lighting);
  - values that live only in attributes: init.luau:3723-3754 (about 90 ClubRig values), init.luau:5424-5426 (every Kit.Motion value on Ambient), Walls.luau:210-216 (door timings), init.luau:806-826 (MusicRooms rooms and floors), init.luau:2236-2249 (grill Tag, Key and TabletAt).
- Scenario: A rebuild's live proof is Snapshot.rows/diff against building.sums. Its "trial diff matched the expected diff exactly" step (b6.md) is built on that proof. None of these shows up in that diff:
  - a Kit change such as D.FLASH_MAX_RATE (the user's 3-a-second strobe cap), DROP_TIME, HEAD_PAN_SPEED, Kit.Motion.Range or SWING_TIME / AUTO_CLOSE;
  - a lost CollectionService tag (motion, DalbitGrill, door plates, tablet places);
  - a lost Sizzle ObjectValue or a disabled light;
  - a changed ParticleEmitter, Beam, Attachment (laser targets, prompt and tablet attachments) or ProximityPrompt;
  - a sign's SurfaceGui text;
  - a grill part's CanQuery flipped.
  The build goes live, reported as identical. Only mock_snapshot.py's offline digest sees attributes and tags, and only when someone runs it with --ref.
- Evidence (studio/build/Snapshot.luau:113-117):
  ```
  local function lineOf(d)
  	if d:IsA("BasePart") then
  		return partLine(d)
  	elseif d:IsA("Light") then
  		return lightLine(d)
  ```
- Fix direction:
  - Add an "attr" line per instance that carries attributes or tags: sorted keys and values, the numbers through num(), the tags sorted.
  - Add lines for ParticleEmitter, Beam, Attachment, ProximityPrompt and TextLabel.Text, plus Light.Enabled and CanQuery.
  - Failing that, list every one of these blind spots in gates.md and the README, and make the mock digest a required step at the turn.
- Related: F13-07, F13-08 (names whose drift this gate can't see)
- Verification: OVERSTATED by an independent re-read. studio/gates/mock_snapshot.py exists for exactly this: its digest covers every descendant's properties, attributes and tags (mock_snapshot.py:12-16, 223-234), and b6.md:33-38 makes 'mock SAME' the documented offline proof. What remains is the README's 'proves two builds identical' wording and gates.md's incomplete blind-spot list.

### F13-06  Lower-floor grill tables are built without `motion`, so brief 22 item 20's fire animation never runs on them (more than the known "private-room smoke" item)
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: studio/build/Build/init.luau:2342-2347 (hwaGrillTable, used by Zones.Lower.Rooms at 2416-2420 and Zones.Lower.HwaOpen at 2503-2507), init.luau:2443 (the west room's soban: `{ grill = true }`, no motion); studio/build/Build/Furniture.luau:693-704 (the Flicker tag and smoke only `if motion`)
- Scenario: Brief 22 item 20 asks for a fire animation on every grill "while a grill is lit": the ember's colour drifts, sparks rise, the EmberLight flickers. Ambient's Ember effect finds embers only by the Flicker tag. The 10 private-room tables, the two HWA open-floor tables and the west platform soban (13 grills) are built without `motion`, so their embers carry no tag. Seated parties there get a static ember bed, no sparks and no flicker; the main floor, the terrace and the communal trench get the full effect. The known item (DIRECTOR-HANDOFF "Private-room grill smoke ... motion = true in hwaGrillTable") describes only missing smoke, and only in the private rooms.
- Evidence (studio/build/Build/init.luau:2343-2344; studio/build/Build/Furniture.luau:693-694):
  ```
  	Furniture.grillTable(f, "GrillTable_" .. t[1] .. "_" .. t[2], t[1], t[2], zL, {
  		rot = rot, seats = ROOM_SEATS, cover = "hood", zRaft = Plan.Z_LOWER_CEIL, seatResponse = true,
  	if motion then
  		ember:AddTag(Kit.Motion.FlickerTag)
  ```
- Fix direction:
  - Pass `motion = true` in hwaGrillTable, which also gives the smoke the user asked for.
  - Pass `motion = true` to the west soban's Fitout.soban.
  - Both take effect at the Lower/Rooms and Lower/HwaOpen rebuild.
- Related: docs/DIRECTOR-HANDOFF.md:47-48 (Private-room grill smoke)

### F13-07  The same name is defined in both Kit and BuildNames: constructors write with one, the runtime reads the other, and nothing checks they match
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where:
  - Tags: written as Kit.Motion.*Tag at Fitout.luau:538, 1199-1200, 2694-2695, 2836; Furniture.luau:694-702; Hall.luau:492, 890-891; Service.luau:50, 57-58, 1558; Props.luau:810. Ambient.client.luau:46-47 listens on BuildNames.Motion.Tags.
  - SizzleAt: written as BuildNames.GrillTables.SizzleAt at Furniture.luau:880; read as Kit.Motion.SeatedAttribute at studio/services/ServerScriptService/DalbitFood/Tables.luau:567.
  - Ember name: Kit.Motion.EmberName and BuildNames.Motion.Ember.
  - Grills: init.luau:2229 and 4464 use Kit.Grills.*, while BuildNames.Grills holds the same names.
- Scenario: The two copies agree today. A one-sided rename (Kit.Motion.SwayTag to a new string, or BuildNames' SizzleAt) leaves every gate green, because tags and attributes are not in the Snapshot (F13-05). After the next rebuild every sway, flicker, smoke or ripple stops on all clients, or the food server's grill-table discovery finds no tables.
- Evidence:
  studio/build/Build/Fitout.luau:538 `			p:AddTag(Kit.Motion.SwayTag)`
  studio/build/Build/Ambient.client.luau:47 `local TAGS = MOTION.Tags`
  studio/build/Build/Furniture.luau:880 `	m:SetAttribute(N.GrillTables.SizzleAt, Kit.world(g.cx, g.cy, g.zTop))`
  studio/services/ServerScriptService/DalbitFood/Tables.luau:567 `	if not m:IsA("Model") or typeof(m:GetAttribute(MOTION.SeatedAttribute)) ~= "Vector3" then`
- Fix direction:
  - Make one table the source: Kit.Motion's names set from BuildNames, or the reverse.
  - Until the BuildNames migration lands, assert equality where Kit is built, so a drift fails the build.
- Related: docs/builders/b6.md "Next steps" (moving the names constructors read into BuildNames: Motion tags, Grills); F13-05
- Triage: Also (triage): Kit.luau:5309 and 5318 build `key .. "Filter"` and `key .. "Fader"` as literals while Systems.Sound and Ambience (Ambience.luau:78, 105, 109) read the BuildNames.Sound suffixes.

### F13-08  ClubRig and its constructor bypass the names tables: about 90 literal attribute names, literal child names, and no --!strict
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where:
  - ClubRig.client.luau:
    - module and child-name literals: 105-107, 293 ("ClubCues", "ClubRave"); 152-153 ("Heads", "Pan", "Tilt"); 160-167 ("Lens", "Origin", "End", "Core", "Glow"); 221-222; 237; 264; 275; 289; 312; 1012 ("VipDance");
    - attribute-name literals: 119-148 (about 90 `a("...")` build attributes); 156 ("Pivot"); 434-458 ("Rave_Own", "Rave_Yield", "Rave_Flash", "Rave_AccentAttr", "RaveCone_CalmSpeed"); 461, 466, 471, 477 ("PausedAt", "Track", "CueMap_", "CuePeakWindow"); 877 ("CalmFlash"); 970-989 (Beat*); 1021-1054 (VipDance*);
    - no `--!strict` line, unlike the other four templates.
  - Literals in the constructors:
    - init.luau:3653 (`"Cue", "Music"` beside BuildNames.Rig.Cue and CueDefault);
    - init.luau:3691 (`script.ClubRig` beside BuildNames.Templates.ClubRig);
    - init.luau:3717-3721 ("Head_", "Pivot", "VipLo", "VipHi");
    - init.luau:3757-3760 ("DjPlatform", "DjFront", `"Sound_" ..` beside PlaceNames.SoundPrefix used at 760 and 819, and the ObjectValue names Music, Door, VipDance and DjLight as table keys);
    - Club.luau:869-874 ("Col", "Row", "Cols", "Rows").
- Scenario: BuildNames.Rig already defines Heads, Pan, Tilt, Lens, Origin, End, Core, Glow, Strobes, Lasers, VipLo, VipHi, Music, Door, VipDance and DjLight. Neither the writer nor the reader uses them. If someone renames PlaceNames.SoundPrefix, the build errors at init.luau:3759; renaming a BuildNames.Rig entry for RaveRig's sake leaves the build writing the old string. Without --!strict, the one template that is about 1,000 lines gets no type checking.
- Evidence:
  studio/build/Build/init.luau:3653 `	rig:SetAttribute("Cue", "Music")`
  studio/build/Build/init.luau:3759 `	for k, val in { Music = f.Parent.Parent.Sound["Sound_" .. CLUB_SOUND[1]][CLUB_SOUND[2]], Door = leak,`
  studio/build/Build/ClubRig.client.luau:153 `		local pan = h:FindFirstChild("Pan")`
  studio/build/Build/ClubRig.client.luau:434 `		local ownName, yieldName = life and life:GetAttribute("Rave_Own"), life and life:GetAttribute("Rave_Yield")`
- Fix direction:
  - Write and read every rig name through BuildNames.Rig, plus a Rig.Attr table for the build attributes, and use ClubNames for the Rave_* and Cue keys.
  - Use PlaceNames.SoundPrefix and BuildNames.Templates in init.luau.
  - Move ClubRig to --!strict when its owner takes the file.
- Related: docs/builders/b6.md:134 ("ClubRig.client's names belong to b4")
- Triage: Also (triage): ClubRig.client.luau is 1,063 lines, past the ~1,000-line split rule.

### F13-09  Stray numeric literals and a hard-coded slot layout in Build
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where:
  - init.luau:620 (HWA_COVER = 0.15, a tuning share kept in Build rather than Kit.Detail);
  - Ink.luau:258 (PAIR_GAP = 0.08) and the JAMO stroke tables at 262 onward (about 185 shape fractions; data inside a constructor);
  - quarter literals beyond the README's "0, ±1, halving and doubling": init.luau:2852 and 2858 (`D.PICTURE_PLATE / 4`), Club.luau:750-751 (`D.LAPTOP_D / 4`), Service.luau:1384 (`/ 4`), Props.luau:941 (`4 * D.BANCHAN_R`);
  - Dining.luau:702-721: the station's cells 1 to 7 are given fixed roles, while the count comes from D.STATION_ITEMS (Kit.luau:2492, 7).
- Scenario: README §17 item 4 and rules.md say Build holds no finish values and only those literals. Tuning HWA's sound-point spread or the hangul brush gap means editing Build code. Changing D.STATION_ITEMS in Kit, the only place the count is named, breaks the station. Fewer than 7 makes `cells[7]` nil and Kit.world errors. More leaves empty slots. Either way the count is defined twice.
- Evidence:
  studio/build/Build/init.luau:620 `local HWA_COVER = 0.15 -- a cell less open than this is a sliver beside a hole, which its neighbours cover`
  studio/build/Build/Ink.luau:258 `local PAIR_GAP = 0.08 -- the gap between a pair's halves, a share of the box's width`
  studio/build/Build/Dining.luau:710 `	for i = 5, 6 do`
  studio/build/Build/Dining.luau:718 `	x, y = at(cells[7], mid)`
- Fix direction:
  - Move HWA_COVER, PAIR_GAP and the quarter shares into Kit.Detail with their reasons, and move the jamo strokes to a data module.
  - Drive the station from an ordered list of piece kinds in Kit, so the count is derived from it.
- Related: none

### F13-10  MusicRooms creates a new Tween for every zone and filter five times a second, even when nothing changed
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/build/Build/MusicRooms.client.luau:139-143, 151-168, 170
- Scenario: Every Interval (0.2 s, Kit.Sound.Rooms) each client builds and plays a new Tween per music zone (5) and one for the club filter. That is about 30 Tween objects a second per client while the player stands still and every target is unchanged. Also, the filter's cut-off goal switches at once when the room changes (line 163), while the volume fades over Fade.
- Evidence (studio/build/Build/MusicRooms.client.luau:141, 164, 167):
  ```
  		TweenService:Create(instance, step, goal):Play()
  				ease(club.Value, { Frequency = script:GetAttribute(frequency) })
  			ease(z.ref.Value, { Volume = weight * volume })
  ```
- Fix direction: Keep each zone's last goal and tween only when it changes. Ease the frequency by the same level the volume uses.
- Related: none

### F13-11  A module that fails to load makes District/SkyGarden build a degraded root that Build5o reports done and swaps in
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/context/District.luau:1319-1331 (Shophouse, Traffic, DistrictSound); studio/context/SkyGarden.luau:663-683 (SkyGardenSound, SkyCeiling); studio/context/Shophouse.luau:962-986 (Shops); studio/context/Build5o.luau:155-160
- Scenario: An Edit-time break in a sibling's top level (a renamed Kit key, an assert in Shops' `fins(Q.goods)`, a typo) is treated the same as a module that isn't there. The build warns and carries on, for example with "the boutique's shell stands empty". Build5o.spawn records "done", and Build5o.swap moves the live root to backup and installs:
  - a district with no buildings, cars or street sound, or shops with empty shells (no boutique vitrines, display anchors or SHOP prompts);
  - or a garden with no ceiling art.
  Only the writer's trial diff stands between this and a publish.
- Evidence: studio/context/District.luau:1324-1327
  ```
  		local ok, mod = pcall(require, child)
  		if not ok then
  			warn("District.build: " .. name .. " did not load: " .. tostring(mod))
  			return nil
  ```
- Fix direction: Keep "absent" (FindFirstChild nil) as optional, but re-raise a load error so the job reads failed. At least record the warning in the job so Build5o.status/swap refuse it.
- Related: F13-12

### F13-12  Build5o.swap's "new context already holds a garden" check runs after the destructive moves, orphaning the old live garden
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/context/Build5o.luau:257-276
- Scenario: The builder builds the context and the garden into one folder (both build functions take a `folder`), then runs `Build5o.swap("context", folder)`. The swap does three things before it checks:
  - detaches the live SkyGarden (`move(keep, nil, cap)`);
  - moves the old context to ServerStorage as DalbitContext_Pre5o;
  - installs the new context.
  Only then does the assert fire. The old live garden is left parented to nil, in neither the place nor the backup, and is lost once the Lua reference dies. The backup's promise ("the backup holds the rest") breaks and the swap stops half done.
- Evidence: studio/context/Build5o.luau:264-265, 268, 273
  ```
  		if keep then
  			move(keep, nil, cap)
  		move(old, ServerStorage, cap)
  		assert(not built:FindFirstChild(gardenName), "Build5o.swap: the new context already holds a " .. gardenName)
  ```
- Fix direction: Check every precondition (new garden absent, backup absent, garden target present) before the first move. Park the kept garden inside the backup rather than at nil until it is re-parented.
- Related: F13-11

### F13-13  Shophouse keeps build state at module level; `serviceN` is never reset, so a second build in one module instance is identical only by coincidence
- Severity: Low
- Angle: Correctness (determinism)
- Confidence: Confirmed (the carry-over is latent today)
- Where: studio/context/Shophouse.luau:1269, 1285-1287 (coffer); 1666-1668 (Shophouse.build resets made, shopParts, pendingShops, allRects but not serviceN); module state at 59, 602, 976-977; studio/context/Build5o.luau:150-155 (spawn doesn't refuse a running job of the same kind)
- Scenario: The G hall's ceiling-service kind per coffer comes from a module-level counter. A second `Shophouse.build` or `Shophouse.hall` in the same required instance (same `_G.B5`, a retry, or the public `hall()` alone) starts where the last stopped. Today 4x5 coffers x 2 services = 40 ≡ 0 (mod 4 kinds), so the sequence happens to repeat. Changing `coffers`, `services` or the kinds list makes a rebuild non-identical, with an unexpected trial diff at a write turn. Two `Build5o.spawn("district", …)` jobs (spawn overwrites `_G.Build5oJobs.district` and doesn't stop the first) would also interleave `made`, `pendingShops` and `serviceN` at Kit.chunk's per-chunk `task.wait()`.
- Evidence: studio/context/Shophouse.luau:1269, 1285, 1287, 1666, 1668
  ```
  local serviceN = 0
  		serviceN += 1
  		Fitout.ceilingService(m, kinds[(serviceN - 1) % #kinds + 1], x, (b0 + b1) / 2, G + zc - DT, HALL_SERVICE)
  	made = 0
  	pendingShops = {}
  ```
- Fix direction: Pass a per-build state record (P6) through build, hall and coffer instead of module locals, or at least reset `serviceN` in build. Have Build5o.spawn refuse a kind whose job is still running.
- Related: none

### F13-14  BuildRoot keeps the ServerStorage fallback the user said goes; CityScreens resolves DalbitBuild by a different rule
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: studio/context/BuildRoot.luau:5-6; studio/context/CityScreens.luau:11-12; README §17 item 7 (Workspace.README.lua ~4119-4124); DECISIONS 5g-18
- Scenario: The user's answer (b6.md, "The user's answers on b6's design questions", 2): "fixed sibling path… BuildRoot's fallback to ServerStorage's copy goes". The code, README and DECISIONS 5g-18 (marked Current) still fall back to the live ServerStorage.DalbitBuild. CityScreens already uses the sibling path with no fallback. Two rules among the context modules: a tree without a sibling DalbitBuild makes BuildRoot's users silently use the live, require-cached kit while CityScreens errors. The fallback is effectively dead for any build through Context, yet it is documented as the behaviour.
- Evidence: studio/context/BuildRoot.luau:5-6; studio/context/CityScreens.luau:11
  ```
  local up = script.Parent.Parent
  return up and up:FindFirstChild("DalbitBuild") or game:GetService("ServerStorage").DalbitBuild
  local Kit = require(script.Parent.Parent.DalbitBuild.Kit)
  ```
- Fix direction: Make BuildRoot resolve only the sibling (error if absent), route CityScreens through it, and update README §17 item 7 and DECISIONS 5g-18.
- Related: docs/builders/b6.md user answer 2 (2026-10-31); migration plan C6

### F13-15  SkyCeilingGlow recomputes and allocates every role's colours each frame on every client, all day
- Severity: Low
- Angle: Efficiency
- Confidence: Confirmed
- Where: studio/context/SkyCeilingGlow.client.luau:172-205, 272
- Scenario: Every client, from join, every Heartbeat does all of the following, with no early exit when asleep and settled (wake == goal == 0, empty queue) or when no tile is streamed in:
  - computes the night paper;
  - builds a fresh `colours()` table;
  - runs scale and mix for 14 roles (about 70 Color3 allocations);
  - walks the spill and garden-light tables.
  That includes players at the street or in ECLIPSE. Small per frame, but it breaks "allocate nothing per frame in hot loops" for a script that does nothing useful about 12 game-hours a day.
- Evidence: studio/context/SkyCeilingGlow.client.luau:186-187, 272
  ```
  	local paper = nightPaper(t)
  	local night = colours(paper, A.MoonNight, A.SealNight)
  RunService.Heartbeat:Connect(step)
  ```
- Fix direction: Return early when the ramp is settled at 0, the queue is empty and the paper hasn't moved. Reuse one colour table instead of rebuilding it.
- Related: F13-04

### F13-16  Runtime templates retype other systems' names and aren't strict
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/context/SkyCeilingGlow.client.luau:37-41 (DalbitSky, SkyRead, SkyLit, RainLevel, SkySync are SkyNames' names: SkyNames.luau:56-58, 98); no `--!strict` in SkyCeilingGlow.client.luau, TaxiMotion.client.luau, CarMotion.client.luau
- Scenario: A rename in SkyNames (b5's) leaves the ceiling glow stuck on an infinite WaitForChild with no type error. P2 says "a name another system owns is read from that system's table". The traffic and taxi attribute names (Route, Slot, Loop, Hum*, Node, Phase) are the known "context names table" open item, so they are not re-reported here.
- Evidence: studio/context/SkyCeilingGlow.client.luau:37-41
  ```
  local sky = ReplicatedStorage:WaitForChild("DalbitSky")
  local read = require(sky:WaitForChild("SkyRead"))
  local SkyLit = require(sky:WaitForChild("SkyLit"))
  local rainLevel = require(sky:WaitForChild("RainLevel"))
  local sync = ReplicatedStorage:WaitForChild("SkySync")
  ```
- Fix direction: Require SkyNames (and the PlaceNames folder name) and use its Module and Inst keys, as StreetSound.client does with StreetSoundNames. Add `--!strict` with typed locals when the files are next touched.
- Related: docs/builders/b6.md open item "A context names table"

### F13-17  Display text retyped in district constructors
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/context/District.luau:789 (plaza inlay wordmark; the same text is Kit.Venues.Title, Kit.luau:6356, and a local in Build/Fitout.luau:28); studio/context/StreetKit.luau:432 (A-frame menu board lines)
- Scenario: The wordmark's spelling or the menu board's words change in one place and not the other ("values have one home"). The wordmark already exists in at least three spellings.
- Evidence: studio/context/District.luau:789; studio/context/StreetKit.luau:432
  ```
  	label.Text = "달빛 MOONLIGHT"
  			local lines = { "오늘의 메뉴", "TODAY'S MENU" }
  ```
- Fix direction: Read the wordmark from Kit (one exported constant used by Fitout and District too). Move the board's lines into DistrictPlan GROUND.street (board) or Kit.
- Related: DECISIONS da-2 (sign layout, Held) covers the spacing, not the text's home

### F13-18  Taxi clearance check measures the straight waypoint polygon; the craft fly a Catmull-Rom spline that breaks both clearances
- Severity: Low (reviewer said Medium; changed after verification)
- Angle: Correctness
- Confidence: Confirmed (the quoted code shows the mechanism; the distances are my arithmetic with the file's own `catmull()` and `extents()` on the committed waypoints)
- Where: studio/context/context_plan.py:695-705 (and `seg_rect_dist` 589-591); compare checks_5d 466-469, which samples the spline for the cloud deck; studio/context/TaxiMotion.client.luau:2, 22-24, 37-39 (the flown path); studio/build/Kit.luau:827 (Kit.Sound.TaxiHum.far is sized on the claim)
- Scenario: The rule (README §17 item 7, rules.md "Layout and clearance") is that each route keeps TAXI_CLEAR 300 from the plate and TAXI_TOWER_MARGIN 60 from every tower's extents. The check samples straight lines between waypoints. TaxiMotion flies a uniform Catmull-Rom loop through the same points, which bulges outward on convex corners. On the committed routes:
  - south route: 265 from the plate in plan (polyline 330), 45.5 from SE's extents (polyline 75.5), 57.6 from SW's (polyline 87.6);
  - east route: 276 from the plate (polyline 300.66, passing by 0.66), 44.7 from ESE-mid's extents (polyline 90.8).
  The run still prints `checks PASS`, and Kit's taxi-hum `far` comment repeats the 300 figure.
- Evidence: studio/context/context_plan.py:698-702
  ```
          segs = list(zip(pts, pts[1:] + pts[:1]))
          length = sum(math.dist(a, b) for a, b in segs)
          dplate = min(seg_rect_dist(a, b, PLATE_R) for a, b in segs)
          dtower = min(seg_rect_dist(a, b, r) for a, b in segs for t in TOWERS for r in extents(t))
          good = dplate >= TAXI_CLEAR and dtower >= TAXI_TOWER_MARGIN
  ```
- Fix direction: Measure both clearances on the sampled spline, as checks_5d already does with `catmull()` at TAXI_SAMPLES, less the body radius. Then move the waypoints until the checks pass again.
- Related: none known (b6.md does not list it)
- Verification: CONFIRMED by an independent re-read. Two figures re-derived by hand (east route spline ≈275.7 from the plate vs polyline 300.67; south 265 vs 330). Severity lowered: nothing collides or looks wrong; the cost is a false PASS on a layout rule.

### F13-19  render_plan.py's binding checks never fail the exit code, and export_luau.py exports Plan without running them
- Severity: Low (reviewer said Medium; changed after verification)
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: plans/render_plan.py:4257-4270 (`__main__` discards every return value); 3875-3888 (clearance_report only prints the violation count and the ok/LOW walkway lines, returns None); 4148-4155, 4180-4181, 4226-4227, 4252-4254 (restroom, vitrine, wraps and door-plate rows print LOW and are never counted); 3781, 3939, 3965 (walk_report, umbra_spine_report and overhead_report return counts nobody reads); plans/export_luau.py:34-35; studio/gates has no suite that runs any plan generator
- Scenario: rules.md makes "column clearance ≥ 6, exact walkability" binding before `export_luau.py`. A builder or agent can run `python3 render_plan.py x.svg && python3 export_luau.py ../studio/build/Plan.luau`. Both exit 0 with an unreachable target, a column violation or a LOW walkway, and Plan.luau is regenerated from the broken layout. The only safeguard is a person reading about 40 lines of output for "VIOLATION", "LOW" or a non-zero count. The district and Sky Garden generators already exit non-zero on FAIL. Nothing checks plan.md's "the export must equal the file byte for byte" either.
- Evidence: plans/render_plan.py:4266-4270
  ```
      umbra_spine_report()
      overhead_report()
      wraps_report()
      door_plates_report()
      walk_report()
  ```
  and plans/export_luau.py:35 `    rp.build()` (build only; no check is called).
- Fix direction: Have every report return its failure count, sum them in `__main__` and `sys.exit(1)` on any failure, as district_plan does. Have export_luau run the checks and refuse to write on a failure, or add a suite that regenerates each plan into a temp file and compares it with the committed one.
- Related: docs/ops/plan.md "A clean run prints…"; docs/ops/review.md checklist step 1 (checked by eye)
- Verification: CONFIRMED by an independent re-read. Severity lowered: the documented process is to read the printed checks by eye (rules.md, plan.md), and no automation claims to enforce them; the inconsistency with the context, district, skyceiling and skygarden generators (which exit non-zero) is real. The second clearance_report at :4127 is an intentional wrapper.

### F13-20  build_anims writes upload names the "Asset names" rule forbids, including "TipsySway", which Roblox already rejected
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: studio/anim/build_anims.py:62-81 (set_name_checks has no asset-name check); studio/anim/anims/emit.py:27, 111-125 (the file and KeyframeSequence name is `FILE_NAMES.get(name, name)`); studio/anim/anims/sets/dining.py:270-277; studio/anim/anims/sets/shop.py:287; USER_REQUIRED_ACTIONS.md (no Dining set entry)
- Scenario: Each animation's `out/<set>/<Name>.rbxmx` file and its KeyframeSequence `Name` (the name "Save to Roblox" offers) is its code name, unless FILE_NAMES maps it. FILE_NAMES holds only Liquid→Glowsticks. So out/Dining/TipsySway.rbxmx still carries "TipsySway", the name Roblox's filter rejected; the user uploaded it as "CannotWalk", recorded only in a Kit.luau comment (8781-8782). The same set emits drink and intoxication words the rule bans for uploads and their files: Swig/SwigL, ChaserRelief, HiccupHop, WobblyWalk, ToastRaise/ToastRaiseL; the shop set emits CheersToAll. The rule says "When the two differ, the upload item in USER_REQUIRED_ACTIONS.md lists both", but there is no Dining entry. The next re-upload after any change to these sets gets the same rejected names, and a new animation with a banned word passes every check.
- Evidence: studio/anim/anims/emit.py:27 `FILE_NAMES = {"Liquid": "Glowsticks"}`; studio/anim/anims/sets/dining.py:272 `    "TipsySway": (tipsy_sway, "seated", TORSO_HEAD),` and :276 `    "Swig": (swig, "seated", WAIST_NECK_RIGHT),`
- Fix direction: Keep a code-name→upload-name table (FILE_NAMES, or a separate UPLOAD_NAMES so existing files aren't renamed) covering every Dining and shop name the rule bans. Make set_name_checks fail on a denylist of rule words, and list the pairs in USER_REQUIRED_ACTIONS.md.
- Related: docs/ops/rules.md "Asset names" (the user, 2026-10-31); DECISIONS 16-16 (the FILE_NAMES mechanism)

### F13-21  context_plan's "gap to the plate" check has no threshold: it prints a number and can never fail
- Severity: Low
- Angle: Spec
- Confidence: Confirmed
- Where: studio/context/context_plan.py:674 and 692 (printed only); 686-687 and 702-703 (only the sun corridor and the taxi clearances reach `ok`)
- Scenario: README §17 item 7 and rules.md list "gap to the plate" among the checks to "keep passing". A tower slot or design edit whose extents overlap or touch the plate (gap 0) still prints `checks PASS`, and the district inherits it (ground_rect is built from these extents).
- Evidence: studio/context/context_plan.py:673-674
  ```
          ext = extents(t)
          gap = min(rect_rect_gap(PLATE_R, r) for r in ext)
  ```
- Fix direction: Add a named minimum (for example the haze or sightline distance the README intends) and fold `gap >= MIN` into `ok`, or remove the check from the rule's list.
- Related: F13-18

### F13-22  District traffic check prints a hard-coded PASS for "every loop closes…" while the real per-loop result goes silently into `ok`
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/context/district_plan.py:4216-4220
- Scenario: If a loop's lap is not a whole number of cycles or its path doesn't close, `ok` turns False and the run ends "checks FAIL". The only line for that check still reads `PASS  every loop closes and its lap is a whole number of cycles`, so nothing names the failing loop. ALLOWED_CYCLES is only an annotation and never fails.
- Evidence: studio/context/district_plan.py:4217-4220
  ```
          ok &= abs(prof["T"] - prof["cycles"] * CYCLE) < 1e-6
          closes = math.dist((L["path"]["xs"][0], L["path"]["ys"][0]), (L["path"]["xs"][-1], L["path"]["ys"][-1])) < 2
          ok &= closes
      ok &= report(True, "every loop closes and its lap is a whole number of cycles")
  ```
- Fix direction: Collect the failing loops and `report(not bad, ...)` with their ids; decide whether a cycles count outside ALLOWED_CYCLES should fail.
- Related: none

### F13-23  Furniture registered as kind="solid" is exempt from the column-clearance rule
- Severity: Low
- Angle: Correctness
- Confidence: Confirmed (no violation today; the check can't see a future one)
- Where: plans/render_plan.py:2531 (cabanas), 2538 (portal planters), 530 (channel lanterns), 3114 (door plates), 2677 and 3064 (parked door leaves); the exemption is at 3793-3794 and 3805-3807
- Scenario: plan.md defines "solid" as walls, glass, water, core and voids, exempt from the furniture rule. Cabanas, planters and lanterns are furniture, registered solid so they block walking. The column check therefore never measures them. Moving a cabana or planter bay next to a column passes with "0 below minimum", against the rule that furniture stays ≥ 6 from any column.
- Evidence: plans/render_plan.py:2531 `        reg("main", "cabana", CABANA_X - ch, cy - ch, CABANA_X + ch, cy + ch, kind="solid")` and 3793-3794
  ```
          if kind == "solid":
              continue                      # walls, glass and water are not subject to the furniture rule
  ```
- Fix direction: Register these as "item" (they still block walking), or add a separate kind for solid furniture that keeps the column rule.
- Related: none

### F13-24  The context-family Luau writer doesn't escape strings or check keys, and DistrictPlan exports 89 free-text strings through it
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed (latent: no exported string contains `"`, `\` or a newline today)
- Where: studio/context/context_plan.py:825-835 (the shared writer; dict keys written raw); studio/context/district_plan.py:6325-6334 and studio/context/skygarden_plan.py:1605-1619 (quote non-identifier keys without escaping, accept Luau reserved words such as `end`, `then`, `local`, which Python allows in `dict(...)`); plans/export_luau.py:30-31 (escapes `\` and `"` but not newlines or control characters)
- Scenario: DistrictPlan holds 89 `why = "…"` prose strings, along with shop texts and Korean names. One quote in a future `why` (for example `why='the "jip" …'`), a backslash or a newline makes DistrictPlan.luau (or SkyGardenPlan.luau) fail to compile. That takes the whole district or garden build, and the client traffic that requires it, down with it. A Python key that is a Luau reserved word gives the same failure.
- Evidence: studio/context/context_plan.py:830-831
  ```
      if isinstance(v, str):
          return '"' + v + '"'
  ```
  and studio/context/district_plan.py:6330 `            return k if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", k) else f'["{k}"]'`
- Fix direction: Use one shared writer that escapes `\`, `"`, newlines and control characters, quotes reserved-word keys, and fails on NaN or inf (moon_plan's `{x:g}` and skyceiling's `lnum` belong in it too).
- Related: F13-29

### F13-25  moon_plan and skyceiling_plan always overwrite the committed module in place, even when their checks fail; build_anims writes every output regardless too
- Severity: Low
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/build/moon_plan.py:60, 395-422, 539-545; studio/context/skyceiling_plan.py:1228, 1295-1327, 1410-1417 (writes before its own "cover every painted cell once" check); studio/anim/build_anims.py:89-105 (each set's `write_animation` runs before the failure test)
- Scenario: plan.md's way to prove an export unchanged is to write it to a temp file and compare it with the repo's. These two generators have no output argument, so a review run always rewrites studio/build/MoonPlan.luau or studio/context/SkyCeilingPlan.luau. A run that prints FAIL leaves a failing module on disk, and Rojo syncs it into the place from a served checkout. build_anims likewise rewrites out/*.rbxmx and DanceBeats.luau for animations that just failed their checks.
- Evidence: studio/build/moon_plan.py:539 `    ok = check(res)` then :545 `    write_plan(res)`; studio/context/skyceiling_plan.py:1411 `            rects, seams = write_plan(t, codes)`
- Fix direction: Take the output path as an argument, as the other generators do, and write only when the checks pass, or write to a temp file and move it into place on PASS.
- Related: F13-19

### F13-26  Generators read Kit, Plan and Python source with unscoped first-match regexes, unlike the shared exactly-one reader
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: studio/context/district_plan.py:683, 687, 1445-1447, 1800-1802; studio/context/skygarden_plan.py:44-45; studio/context/skyceiling_plan.py:47-68, 86, 88-90; plans/render_plan.py:4168; studio/build/moon_plan.py:73, 84, 92; compare studio/anim/anims/sources.py:17-22 (`one_match` raises unless there is exactly one hit)
- Scenario:
  - `^\tAgentRadius = n,` and `^\tStandRoom = n,` match any section of Kit. Today exactly one line matches (Kit.House; the Kit.ClubLife line is an expression). A future section with its own numeric `AgentRadius` earlier in Kit would silently change the district walkers' WALK_CLEAR and every check built on it.
  - skyceiling reads `ring_out` by regex from context_plan.py's source text, so reordering that dict's keys breaks it.
  - `plan_scalars` (context_plan.py:21) skips any Plan scalar printed in exponent form.
- Evidence: studio/context/district_plan.py:683 `WALK_CLEAR = float(re.search(r"^\tAgentRadius = (-?[\d.]+),", kit_text(), re.M).group(1))`; studio/context/skyceiling_plan.py:86 `RING_OUT = float(re.search(r"junction=dict\(ring_h=[0-9.]+, ring_out=([0-9.]+)", CP_TEXT).group(1))`
- Fix direction: Route these reads through one helper that is scoped to the section and requires exactly one match (sources.py's `one_match` pattern), and get context values through `runpy`, as district_plan and skygarden_plan already do.
- Related: b6.md (the shared Kit loader, step C0b)

### F13-27  Hard-coded coordinates in render_plan's checks and targets
- Severity: Low
- Angle: Brittleness
- Confidence: Confirmed
- Where: plans/render_plan.py:3849 (`27.1` is BAR_FRONT + BAR_STOOL_SET + STOOL_HALF, the registered stool edge at 3138-3146); targets at 2477 `(23.5, ty)`, 2557-2558 `(165, 22)` and `(165, 218)`, 3131-3133 `(84, 170)`, `(84, 197)`, `(74, 198)`, 2504 and 2506 `ky0 - 3` and `ky1 + 3`
- Scenario: plan.md says "Change geometry here, not in literals elsewhere". If the glass-bar stools move, the walkway row still measures the old edge. If the lounge sofas or communal counter move, the fixed target may land on open floor that is trivially reachable, so walkability passes without testing the furniture's real approach (a false negative). It may also land inside the furniture and report a spurious failure.
- Evidence: plans/render_plan.py:3849 `        ("bar door ↔ bar stools (inside)", BAR_GLASS[3] - 27.1, CLEAR_PRIMARY),` and :2477 `        target("main", "lounge group", [(23.5, ty)])`
- Fix direction: Derive each from its footprint, with `front_point(...)` or the constants above.
- Related: none

### F13-28  Kit defines two values twice: a dead Food.Tipsy event-name block with a false comment, and the lift HUD's DisplayOrder typed as a copy of the house HUD order
- Severity: Low
- Angle: Design
- Confidence: Confirmed
- Where: studio/build/Kit.luau:11133-11139 (DrinkEvent and ChaserEvent set into Kit.Food.Tipsy "without replacing it") against :11613 (`Kit.Food.Tipsy = {`, which replaces it) and :11726-11727 (the same two names again). Also studio/build/Kit.luau:7446 (`Kit.Lifts.Hud.DisplayOrder = 5`) against :5331 (`Kit.House.HudDisplayOrder = 5`), which every other house HUD reads (:5616, 5769, 6392, 7758, 8201, 9810, 9995, 10892, 11545).
- Scenario:
  - Tipsy: nothing between :11139 and :11613 reads Kit.Food.Tipsy, and :11613 assigns a fresh table. The first block's names are thrown away and its comment is false. Renaming DrinkEvent at :11138 changes nothing; the live value is at :11726. Both copies say "Drink" today.
  - DisplayOrder: the lift line's comment says "as the dance HUD", and the dance HUD reads Kit.House.HudDisplayOrder (:8201). Changing the house order moves every HUD except the lift panel. The loading screen already hedges with `math.max(Kit.House.HudDisplayOrder, Kit.Lifts.Hud.DisplayOrder) + 2` (:9852).
  - Both break CLAUDE.md's "Nothing hard-codes a value Kit names".
- Evidence: studio/build/Kit.luau:11134, 11135, 11138, 11613, 7446
  ```
  -- Set into Kit.Food.Tipsy (b1's table, its rules and names) without replacing it, whichever is defined first
  if Kit.Food.Tipsy == nil then
  Kit.Food.Tipsy.DrinkEvent = "Drink"
  Kit.Food.Tipsy = {
  		DisplayOrder = 5,       -- above the default GUIs, as the dance HUD
  ```
- Fix direction: delete the block at :11133-11139, and set Kit.Lifts.Hud.DisplayOrder = Kit.House.HudDisplayOrder (:9852 can then drop its max).
- Related: none
- Source: handoff from scopes 6d and 8b

### F13-29  DistrictPlan is one 657 KB module, and every client gets the whole of it, though clients read one number of GROUND's 473 KB
- Severity: Low
- Angle: Efficiency
- Confidence: Likely (assumes the cloned ModuleScript replicates to clients with its full source; the client scripts' reads are confirmed)
- Where: studio/context/district_plan.py:6345-6436 (export_luau writes every section, including 89 free-text `why` strings, into one table); studio/context/Traffic.luau:199 (clone into the Traffic model, 13b's line); studio/context/CarMotion.client.luau:14, 20; studio/context/CarModel.luau:147
- Scenario: Measured by top-level key in the committed file: GROUND 473 KB, BUILDINGS 50 KB, PLACES 32 KB, DETAIL_* about 24 KB, plus prose. CarMotion and CarModel read GROUND_Z, GROUND.road_z, LOOPS, CARS, CAR_TYPES, MOTION, NODES, SIGNALS and TRAFFIC; about 600 KB is build-only data. Every joining client downloads it and keeps it in memory, and it grows with each district pass.
- Evidence: studio/context/Traffic.luau:199 `	script.Parent.DistrictPlan:Clone().Parent = model`; studio/context/CarMotion.client.luau:20 `local ROAD_Y = DP.GROUND_Z + DP.GROUND.road_z`; studio/context/district_plan.py:6415 `        GROUND=g_export(bld),`
- Fix direction: Have the generator also write a small runtime module (traffic, signals, road_z) for the clients, keep DistrictPlan build-only, and leave the `why` prose out of the export.
- Related: handoff to 13b (Traffic.luau:199)

### F13-30  "Byte-identical" regeneration depends on the platform's maths and image libraries
- Severity: Low
- Angle: Brittleness
- Confidence: Speculative (depends on libm and libjpeg behaviour across machines; the code paths are confirmed)
- Where: plans/export_luau.py:27 (unrounded `repr` of computed floats, for example Plan.luau:775 `{ 172.41691186135827, 28.5 }` from `math.cos` and `math.sin` in club_parts); studio/context/context_plan.py:829 (same for computed values); studio/build/moon_plan.py:116-122 (the maria come from Pillow's JPEG decode; the SHA-256 pins the file, not the decoded pixels)
- Scenario: b6 records "every generator regenerates byte-identical", which holds on one machine. On another OS, or after a Python, Pillow or libjpeg update, a last-ulp difference in sin, cos or hypot, or a different IDCT, changes Plan.luau's TARGETS digits or MoonPlan's tones and rects. The compare-the-export review step then reports a diff with no source change.
- Evidence: plans/export_luau.py:27 `    return repr(v)`; studio/build/moon_plan.py:120-122
  ```
      img = Image.open(path)
      img.load()
      return np.asarray(img.convert("RGB"), np.float64) / 255
  ```
- Fix direction: Round exported computed floats to a fixed number of decimals, as district_plan's `r1` and `rr` and skygarden's `round(v, 4)` already do, and record the decoder version or commit the luminance array moon_plan uses.
- Related: none

### F13-31  Stray constants and small duplicated tables/helpers in the context modules
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where:
  - studio/context/TaxiMotion.client.luau:14-15: SAMPLES and LOOK, while the header says motion values come from ContextPlan.TAXI;
  - studio/context/Context.luau:63: MAX_PART 2048 duplicates DistrictPlan GROUND.D.max_part (DistrictPlan.luau:2601);
  - studio/context/SkyGarden.luau:47: FACING duplicates Fitout.FACING;
  - studio/context/SkyGarden.luau:646: `Kit.Lifts.Floors["181"]` instead of Kit.Lifts.GARDEN, and the assert is skipped when the entry is missing;
  - studio/context/Build5o.luau:184-195 vs Shophouse.luau:967-975: two partsIn;
  - Shops.luau:53-55, 73-91 vs Shophouse.luau:73-75, 84-110: pick and frame. These are the known C6 shared-helper plan.
- Scenario: Values and helpers drift independently. None has drifted yet.
- Evidence: studio/context/SkyGarden.luau:646; studio/context/Context.luau:63
  ```
  	local lift = Kit.Lifts.Floors["181"]
  local MAX_PART = 2048                       -- Roblox's largest part dimension
  ```
- Fix direction: Use Kit.Lifts.GARDEN and Fitout.FACING. Read MAX_PART from one plan value. Fold the frame, pick and partsIn helpers into the shared context helper module planned in C6.
- Related: docs/builders/b6.md migration plan C6

### F13-32  Build5o.spawn loses the traceback of a failed build; header omits SkyCeiling
- Severity: Nit
- Angle: Error handling and observability
- Confidence: Confirmed
- Where: studio/context/Build5o.luau:156; header 16
- Scenario: A constructor error inside a 100k-part district build reports only the error message through Build5o.status, with no stack, so the builder must rerun to find the caller. The header says the garden build is "with SkyGardenSound", but SkyGarden.build also builds SkyCeiling.
- Evidence: studio/context/Build5o.luau:156
  ```
  		local ok, res = pcall(Build5o[kind], folder)
  ```
- Fix direction: Use `xpcall(Build5o[kind], debug.traceback, folder)`, as tests/district_counts.luau does. Name SkyCeiling in the header.
- Related: F13-11

### F13-33  export_luau's name and type filter leaks a private helper and silently drops mixed-type constants
- Severity: Nit
- Angle: Design
- Confidence: Confirmed
- Where: plans/export_luau.py:15-20, 36; studio/build/Plan.luau:574
- Scenario: `str.isupper()` is true for `_RR_COL_N`, so render_plan's private helper ships in Plan as `_RR_COL_N = 106`. Any UPPER constant holding a string, bool or None (for example a future `(x, y, "N")` row) is skipped with no warning, so Build would read nil. Every `Plan.X` the Luau reads exists today (cross-checked).
- Evidence: plans/export_luau.py:36 `    names = sorted(n for n in dir(rp) if n.isupper() and numeric(getattr(rp, n)))` and studio/build/Plan.luau:574 `	_RR_COL_N = 106,`
- Fix direction: Skip names that start with `_`, and print or fail on an UPPER constant that is neither exported nor on an explicit skip list (palette, FONT).
- Related: none

### F13-34  Sky Garden "roof under the deck above" check leaves out the beam gap, the apex cap and the finial
- Severity: Nit
- Angle: Correctness
- Confidence: Confirmed
- Where: studio/context/skygarden_plan.py:1380-1381 (check) against 1455 (roof_rings adds BEAMS gap) and SkyGarden.luau:335-337 (RoofCap and finial above the last ring)
- Scenario: The checked roof top is about 3.7 lower than what SkyGarden builds (gap 0.3, cap 0.6, finial about 2.8). The margin under the soffit is now about 47, so it doesn't matter yet, but the check is not measuring what it names.
- Evidence: studio/context/skygarden_plan.py:1380 `    roof_top = MARU_Z + POST_H + BEAMS["h"] + BEAMS["h2"] + sum(ROOF_RUN[k] * PAV_EAVE_HALF * ROOF_PITCH[k]` against :1455 `    z = MARU_Z + POST_H + BEAMS["h"] + BEAMS["gap"] + BEAMS["h2"]`
- Fix direction: Measure from ROOF_RINGS[-1] plus ROOF cap_h plus the finial heights.
- Related: none

## Coverage

### Scope 13a


Sampled scope (prompt: "too large to read whole"). Priorities followed: (1) the five runtime templates in full, (2) the
shared helpers (init.luau's own helpers, plus Kit.luau's part makers / chunk / structural / light / audio helpers read
for context), (3) server-start exposure, (4) determinism and Snapshot, (5) a literal scan of every constructor and
targeted reads of 4 constructors.

| File | Lines | Read | Notes |
|---|---|---|---|
| studio/build/Build/ClubRig.client.luau | 1063 | full | runtime template (client) |
| studio/build/Build/Ambient.client.luau | 495 | full | runtime template (client) |
| studio/build/Build/MusicRooms.client.luau | 171 | full | runtime template (client) |
| studio/build/Build/DoorSwing.server.luau | 159 | full | runtime template (Legacy server, meta.json) |
| studio/build/Build/SeatResponse.server.luau | 104 | full | runtime template (Legacy server, meta.json) |
| studio/build/Snapshot.luau | 277 | full | the sum and its blind spots |
| studio/build/Build/Walls.luau | 240 | full | swing-door helper that clones DoorSwing |
| studio/build/Build/Raft.luau | 209 | full | sampled constructor |
| studio/build/Build/init.luau | 5518 | skimmed (about 1,500 lines read) | read 1-300, 437-598, 599-878 (Sound, Build.system), 1405-1575 (bars), 1636-1650, 2165-2514 (communal, rooms, hwaGrillTable), 3517-3776 (clubRig, ClubRig attributes), 4255-4298, 4319-4538 (ZONES, zone, placeSeats, numbers, settings), 5395-5518 (PROPS, props, motion, sizzle, building); whole file literal-scanned and grepped for pairs/random/time |
| studio/build/Build/Furniture.luau | 922 | skimmed | read 640-918 (grill, detailTable, grillTable, seatResponse, cabana); literal scan |
| studio/build/Build/Fitout.luau | 3238 | skimmed | read 480-600 (tree), 1660-1672, 2800-2850 (ceilingFan), 3105-3140 (platform), 3165-3205 (soban); literal scan; tag grep |
| studio/build/Build/Dining.luau | 753 | skimmed | read 320-395 (place grill tables, platform sobans), 680-730 (station ware); literal scan |
| studio/build/Build/Service.luau | 1563 | skimmed | read 1-70, 1040-1075, 1378-1388, 1540-1563; literal scan |
| studio/build/Build/Club.luau | 1710 | skimmed | read 725-775 (gear points), 845-881 (ledWall); literal scan |
| studio/build/Build/Props.luau | 1019 | skimmed | read 1-260, 804-844, 936-944 (runtime-required by FoodModelKit via the DalbitShared copy); literal scan |
| studio/build/Build/Hall.luau | 1273 | skimmed | read 70-85; literal scan; seeded-RNG grep |
| studio/build/Build/Moon.luau | 136 | skimmed | read 50-60, 105-120; literal scan |
| studio/build/Build/Ink.luau | 403 | skimmed | read 250-270 (jamo stroke data: data table, not reviewed line by line); literal scan |
| studio/build/Build/Core.luau | 560 | skimmed | read 288-300; literal scan |
| studio/build/Build/Architecture.luau | 994 | skipped (literal scan + grep only) | no stray literals found by the scan (array indices excluded) |
| studio/build/Build/Circulation.luau | 1439 | skipped (literal scan + grep only) | one TURN / 4 hit (a right angle, allowed) |
| studio/build/Build/Facade.luau | 553 | skipped (literal scan only) | 0 hits |
| studio/build/Build/Stair.luau | 228 | skipped (literal scan only) | 0 hits |
| studio/build/Build/Structure.luau | 221 | skipped (literal scan only) | 0 hits |
| studio/build/Build/Surfaces.luau | 176 | skipped (literal scan + RNG grep only) | 0 hits; seeded Random |

Literal scan method: a regex text scan written for this review (not project code; it only reads the files) strips strings and comments, ignores array indices
(`r[3]`, `q[i + 1]`) and the README's allowed literals (0, 1, 2, 1/2, right-angle yaws), and lists the rest.

Other files read for context: studio/build/Kit.luau (543-560 Kit.Motion; 3837-4021 part makers, finish, subtract;
5118-5320 run, structural, light, folder, chunk, tabletSeat, Audio helpers; 8140-8239 Settings / ReduceMotion;
2488-2500 STATION_ITEMS; 5540-5550, 5930-5950 ClubLife sticks), studio/build/BuildNames.luau (255-364),
studio/build/PlaceNames.luau (SoundPrefix), studio/build/Plan.luau (table rows), Build/*.meta.json (all six),
studio/club/ClubLifeSetup.luau (40-120), studio/club/client/RaveRig.client.luau (bus fields, grep),
studio/services/ReplicatedStorage/DalbitFood/FoodModelKit.luau (Props require), FoodPot.luau (grep),
studio/services/ServerScriptService/DalbitFood/Tables.luau (grep), studio/gates/mock_snapshot.py (header),
studio/gates/tests/prompt_text_test.py (header).

Known-items / spec docs read: CLAUDE.md "For everyone" + "Architecture map"; docs/ops/rules.md (all);
docs/DIRECTOR-HANDOFF.md (all); docs/builders/b6.md (all); README section 17 (3832-4220), section 13 Ambient and
ECLIPSE (1598-1726), section 29 Reduce motion (5730-5767); docs/ops/build.md (all); docs/ops/gates.md 82-216;
docs/prompts/22-6b1-food-loop.md item 20 (189-215); docs/reviews/2026-11-01-*.md and docs/builders/b4.md grepped
for these templates (nothing relevant).

### Scope 13b


| File | Lines | Read | Notes |
|---|---|---|---|
| studio/context/TaxiMotion.client.luau | 128 | full | runtime template; reviewed as runtime code (per frame, clock precision, streaming, hums/Mixer) (F13-16, -09) |
| studio/context/CarMotion.client.luau | 143 | full | runtime template; lamps add/remove, ranges, BulkMoveTo cost (F13-16) |
| studio/context/StreetSound.client.luau | 225 | full | runtime template (b3's file by ownership); hums, crossings, cleanup |
| studio/context/SkyCeilingGlow.client.luau | 272 | full | runtime template; recolour queue, garden lights, spill (F13-04, -06, -07) |
| studio/context/Build5o.luau | 297 | full | place build entry: spawn/status/swap/settings (F13-12, -10) |
| studio/context/BuildRoot.luau | 6 | full | (F13-14) |
| studio/context/CarModel.luau | 188 | full | pure; checked precision at GetServerTimeNow scale, wrap indices |
| studio/context/CityScreens.luau | 92 | full | contract with BuildNames.CityScreens checked |
| studio/context/JeongjaRoute.luau | 140 | full | pure; runs at runtime (Bars); legs in/out traced |
| studio/context/Traffic.luau | 206 | full | |
| studio/context/DistrictSound.luau | 168 | full | |
| studio/context/SkyGardenSound.luau | 71 | full | |
| studio/context/SkyCeiling.luau | 225 | full | |
| studio/context/SkyGarden.luau | 687 | full | (F13-11, -09) |
| studio/context/StreetKit.luau | 494 | full | shared street-piece helpers (F13-17) |
| studio/context/Context.luau | 2049 | partial: full 1-960 (Finish, every shared helper, segment, junction, crown, bridge, stack, baseCourse, maple, garden), 1853-2049 (tower, ownTower, skyline, taxi, taxis, build); designs sampled: hanji_lantern 961-1042 read, the other nine designs (1042-1852) skimmed via grep for open/flush pairing and literals | numeric-literal survey over the whole file (script) (F13-31) |
| studio/context/District.luau | 1349 | sampled: 1-200 (finishes, Build sinks, W helpers), 280-560 (lettering, regionAt/spanAt, ground, regions, lines, signals, dusk, LAYER), 748-860 (pavingLine, plaza, moonRing), 1225-1349 (furniture, build); deck/stairs/market/shelter/pool bodies not read | literal survey over the whole file (F13-11, -08) |
| studio/context/Shophouse.luau | 1769 | sampled: 1-230 (helpers, lettering, sign), 478-495, 598-606, 940-1075 (shell, callShops, marketFront), 1165-1240 (lobbies, podium), 1262-1296 (coffer), 1453-1580 (hall), 1660-1769 (build); facade/shophouse bodies (230-940 except noted) not read | literal survey over the whole file; module-state grep (F13-13, -02) |
| studio/context/Shops.luau | 1681 | sampled: 1-120 (helpers, frame), 180-282 (lettering, signLayout, signText), 1196-1320 (anchors, prompts, vitrine layout), 1429-1681 (boutique, fascia, polish, build); the six shop recipes (511-1196) not read | literal survey over the whole file |

Generated plans (out of scope, 13c): ContextPlan, DistrictPlan, SkyGardenPlan, SkyCeilingPlan only grepped for values the code depends on (TRAFFIC car_range 700 / signal_range 400 / chunk, SkyGardenPlan.CHUNK 1000, hall coffers {4,5}, services 2 and 4 kinds).

##### Other files read for context
- studio/context/*.meta.json (all four: RunContext Client, Disabled true); studio/context/tests/{carmodel,district,district_counts}.luau headers and build calls.
- studio/player/client/Mixer.client.luau (header), studio/player/client/MixerGraph.luau 1-120, 160-175 (weak tables; handoff).
- studio/sound/client/StreetSoundRules.luau (walkRel, crossingCue).
- studio/sky/client/{RainLevel,SkyRead,SkyLit,SkyNames(grep)}.luau; DayNight.client and SkyCycle.client (grep for Brightness/ClockTime writers).
- studio/sky/Sky.server.luau 165-200 (runtime require of Context); studio/services/ServerScriptService/DalbitBars/Bars.server.luau 380-400; DalbitProfile/Profile.server.luau 55-70, Displays.server.luau 128-140; DalbitFood/Tables.luau 636-660; streets/Streets.server.luau (grep).
- studio/build/Kit.luau: Kit.SkyArt (9593-9690), Kit.chunk (5202-5210), Kit.Atmosphere.Sun (1031), DayNight (8560-8582), Lifts keys (7163-7164), StreamRadius (9557); studio/build/BuildNames.luau CityScreens; Build/Fitout.luau FACING (grep).
- default.project.json (context mapping, globIgnorePaths).
- Repo-wide grep for the `queue[head] = nil` FIFO pattern (only SkyCeilingGlow).

##### Known items and spec read
- docs/DIRECTOR-HANDOFF.md (all), docs/builders/b6.md (all), docs/builders/b5.md (all), b3.md (grep StreetSound).
- docs/ops/rules.md: Values have one home, Code quality, Architecture patterns, Building in the place.
- studio/Workspace.README.lua: §13 Motion (1598-1672), §14 taxi hum/street sound (2240-2380), §16 (3722-3832), §17 item 4 (part) and items 7-10 (4098-4220), §20-§27 (4609-4735, 5078-5552), Reduce motion scope (5736-5748).
- docs/DECISIONS.md: grep for da-2 (Held), 5g-18 (BuildRoot), "fixed sibling path".

### Scope 13c


| File | Lines | Read | Notes |
|---|---|---|---|
| plans/export_luau.py | 52 | full | the Plan emitter |
| plans/npc_approaches.py | 373 | full | survey tool (no exit code by design) |
| plans/render_plan.py | 4270 | partly full, partly skimmed | full: 1-160 (constants), 440-1000 (extras, registries, sector maths, table/target helpers), 2335-2665 (dining_plan, main_plan), 3636-4270 (build, walk_report, clearance_report, corona/spine/overhead/wraps/door-plate reports, the 5c3 restroom monkey-patches, `__main__`). Skimmed by grep: 160-440 (constants), 1000-2335 and 2665-3636 (lower floor, ECLIPSE, UMBRA, section drawing): every `reg(..., kind=...)` call, every literal-coordinate `target(...)`, the speakeasy-cluster targets (2963-2992), CABANA/PLANTER registration (2520-2545), BAR_STOOLS (995-1010, 3125-3160), duplicate module-level assignments (only LOUNGE_Y, intended), `global` statements (none) |
| studio/build/moon_plan.py | 554 | full | |
| studio/context/context_plan.py | 868 | full | |
| studio/context/district_plan.py | 6503 | sampled | read: 1-112 (sources, towers, streets), 676-990 (walk clearances, walk_legs, centre_routes, check_walk_room, walk_solids), 1867-2130 (keepers, boutique fit/export/check), 2942-3022 (check_street), 3285-3300 (lot_rng), 4041-4556 (report, checks 1, 2, 3, 3b, 4 traffic, 5 clearance, ped routes), 5837-5876 (check_ground), 6055-6070 (estimate), 6322-6503 (Luau writer, export_luau, check_fall, main). Grepped: every `ok &=`/`return` in check functions, set iterations, `random`/`hash` use, Kit/Plan regex readers. Not read: the drawing (6090-6322), most geometry builders (step A ground 4551-5836, street plan 2199-2940, traffic path building 3441-4003) |
| studio/context/maple_plan.py | 121 | full | |
| studio/context/render_elevations.py | 405 | full | |
| studio/context/skyceiling_plan.py | 1435 | partly full | full: 1-135 (sources, palette), 1118-1435 (merge, checks, JSON, write_plan, PNG, views, main). Skimmed by structure only: 135-1117 (the procedural painting) |
| studio/context/skygarden_plan.py | 1721 | partly full | full: 1-240 (sources and values), 981-1468 (checks), 1603-1721 (writer, export, main). Skimmed: 240-980 (geometry builders, planting) by structure and grep |
| studio/anim/build_anims.py | 109 | full | |

##### Other files read for context
- studio/anim/anims/emit.py (full), studio/anim/anims/sources.py (full), studio/anim/anims/sets/dances.py 17-135, celeb.py 321-378, dining.py 269-318; grep of every set's animation table.
- studio/context/TaxiMotion.client.luau 1-60 (the flown spline); studio/context/Traffic.luau 170-202 (DistrictPlan clone); studio/context/SkyGarden.luau grep (roof cap, finial); studio/context/SkyCeiling.luau grep (CEIL assert); studio/build/Build/Moon.luau grep (HALVES assert); studio/context/CarMotion.client.luau, StreetSound.client.luau (DP keys read).
- Generated files (small slices only): studio/build/Plan.luau (head, tail, lines 387-388, 574-575, 775, key list), studio/build/MoonPlan.luau 1-30, studio/context/ContextPlan.luau 1-12 and 640-700, studio/context/DistrictPlan.luau (head, key list, string census), studio/context/SkyGardenPlan.luau (CEIL/Z/rise lines), studio/context/SkyCeilingPlan.luau 1-20.
- studio/build/Kit.luau: Kit.Moon (2573-2623), Kit.House (5329-5333), the Dining animation ids (8770-8800), grep for every regex-read key.
- USER_REQUIRED_ACTIONS.md (full), studio/gates/clearances.luau 1-40, studio/gates listing, studio/gates/run_suites.py grep.
- Cross-check done by script on my side (no repo code run): every `Plan.X` referenced by any studio/**/*.luau exists as a Plan.luau key (all resolve); every ContextPlan/DistrictPlan key read exists.
- Taxi spline vs polyline distances: computed with awk from the committed waypoints and the file's own catmull() formula and extents() formulas.

##### Known-items and spec docs read
- docs/DIRECTOR-HANDOFF.md (full), docs/builders/b6.md (full), docs/builders/b1.md (grep: anim, names).
- studio/Workspace.README.lua section 17 (3832-4220), items 2 and 7 in full.
- docs/ops/plan.md (full), docs/ops/rules.md "Layout and clearance", "Values have one home", "Code quality", "Asset names", docs/ops/build.md 1-60, docs/ops/review.md 5-30.
- docs/DECISIONS.md grep (16-16 the upload route, 16-9).
- studio/anim/README.md grep.
