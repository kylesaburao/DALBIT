--!strict
-- A venue rig with no ClubRig script, rendered from its venue's show session (brief 42 answers 143 and 144; the
-- stadium's, built by studio/context/SeoulProduction.luau from seoul_production_fixtures.py): RigStadium's rig.
-- It finds the rig's fixture models as they stream in (each model under the rig carrying StadiumRigNames.Attr.Family)
-- and drops them as they leave, and each frame poses and lights them from the session frame. A head is the model named
-- by a manifest fixture's bindingKey (StadiumHeads); a laser is any other fixture model with a lens and beam targets
-- (LaserFan, over LaserSystem), matched to the room's laser frame whose projectorId is its name. So the plan's family values (data
-- the client tables don't carry) are never compared.
--   StadiumRig.new(root, deps) -> Rig
--     the rig over root (the rig model), its fixture models present now bound at the first frame. deps.manifest is the
--     venue's manifest (its heads by bindingKey and fixture id), deps.heads and deps.lasers their values
--     (StadiumHeads.Values, LaserFan.Values; each head bound with deps.heads.angle), deps.cones the venue's cone
--     values (StadiumCones.Values; nil: no drawn cones, the heads' built beams as they are), deps.bodies the NPC body
--     folders' names, which no cone or laser ray stops on (with every character: BeamCast.characters), deps.warn Roblox's warn
--     (each reason warned once). With cones, StadiumCones.new makes their folder now; each head bound gets its cone
--     (StadiumCones.bind) and a head dropped loses it. deps.plan and deps.dryZone give the lasers' stops
--     (StadiumLaserStops.new, its extra folder the cones'), and deps.plan their scan and head clip (LaserFan.new).
--     deps.headCap (nil: none) the ring heads' cap's values (StadiumHeadCap); a manifest with no ring heads warns once and runs
--     none. deps.groupStep (nil, or no plan: warned once, no turns) the beats of each laser group's turn (LaserGroups.assign
--     over the plan's rows)
--   StadiumRig.watch(rig, scope)
--     the rig's DescendantAdded and DescendantRemoving connected into scope: a fixture model whose parts change is
--     bound again at the next frame (its pose and built looks kept), one that left the rig dropped, its look back as built; and the section's (the rig's
--     parent) ChildAdded and ChildRemoved, since a compound's streaming changes the lasers' stops; and Players'
--     PlayerAdded, each player's CharacterAdded and workspace's ChildAdded of a deps.bodies folder, which list the cones
--     (StadiumCones.relist) and the lasers' stops again, so a ray's lists cost nothing per frame
--   StadiumRig.carry(rig, carry)
--     the rings' ride (RingRipple.Carry, StadiumRings' record; nil, the default: no ride) on the rig: each frame every head
--     and laser on a ring takes its ring's drop first (StadiumHeads.ride, LaserFan.ride), whatever the frame's intents and
--     under every cue, and the ring's parts join the frame's one BulkMoveTo, so no head or laser parts from its ring
--   StadiumRig.render(rig, frame, colours, dt, over, boost, moment, base, beat, calm, look)
--     binds what changed, takes the ride, then the frame (VenueShow.Frame) in this frame's colours (VenueColours.Colours): each head
--     intent (frame.heads, frame.headCount) on the head whose manifest fixture id it names (StadiumHeads.step and light
--     in VenueColours.head's colour, then its cone: StadiumCones.update), every head and cone dark while the frame has
--     none. moment (nil: none; StadiumMoments.write) is a special moment's intents, in frame.heads' order, shown in place of
--     frame.heads' each turning the short way (StadiumHeads.shortWay); a staff cue (over) wins over it; the room's laser frames (VenueStep.lasers) on their lasers (LaserFan.write), every laser dark while the
--     frame has none; then one workspace:BulkMoveTo of every head part (and cone patch) that moved. An intent or laser frame naming no bound fixture is skipped,
--     warned once. over (nil: none) is a staff LIGHTS cue on top of the frame (StadiumLightsCues): over.dark holds every
--     head, cone and laser dark, each head still moving with its intent, so all come back where the show stands, and
--     over.lasers are written in place of the room's laser frames; over.hold (STROBE BURST) writes no head, cone or laser
--     at all but the ride, so each stays exactly as it stands on its ring, its level, pose and colour, and nothing there can pulse. boost (nil:
--     none) is this frame's head flash boost, on every head's light (StadiumHeads.light; VenueHeadLevels.flashBoost). With a
--     cap, the intents shown (the moment's while there is one) step it and each head's light takes the boost at its gain
--     (StadiumHeadCap.step and boost, at beat, the heads' whole beat, VenueHeadLevels.beat; nil holds the selection); a dark
--     or held cue moves no gain, and the rig going dark resets them. base (nil: none) is this frame's BASELINE laser frames
--     (StadiumBaseLasers), written in place of the room's; a cue's dark or sweep wins over them. The room's and base's
--     frames take turns (LaserGroups, by the laser's group and beat): only a third of the rig lit, each laser on the one
--     ray nearest the middle of those its frame lit. A frame with frame.allAccent is a burst: every laser, every valid ray at
--     the frame's brightest level (full with none lit). A cue's sweep and an exempt frame (LaserGroups.exempt) are written whole. calm (the
--     player's reduce motion) holds the group and takes no burst; with a nil beat the group holds too. look (nil: none) is how a
--     special moment shows its pools (ConeShape.PoolLook; StadiumMoments), read only with moment's intents, on each cone
--     (StadiumCones.update)
--   StadiumRig.look(rig, level)
--     the lasers' look for this frame's level (LaserFan.look: VenueHeadLevels.level's; nil: Club's)
--   StadiumRig.rest(rig)
--     every head dark (its cone dark) and at its rest, its lens and Display as built, every laser dark with its beams' ends
--     and its lens as built, every ring part at its built frame and size (the carry's rest): the rig as built
--   StadiumRig.close(rig)
--     the cones' instances destroyed (StadiumCones.close), each carrier taken off its head; nothing for a rig with no
--     cones. RigStadium's scope runs it at stop
--   StadiumRig.counts(rig) -> (heads, lasers)
--     the heads and lasers bound
-- Allocation per frame: none but the moved parts' frames (CFrames), a NumberSequence per new level step and full
-- transparency (ConeShape.transparency) and a ColorSequence per laser colour, each made once. State: each rig's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.StadiumRig. Mirror of studio/club/client/StadiumRig.luau.
local Players = game:GetService("Players")

local ConeShape = require("./ConeShape")
local FixturePose = require("./FixturePose")
local LaserFan = require("./LaserFan")
local LaserGroups = require("./LaserGroups")
local LaserScan = require("./LaserScan")
local RingRipple = require("./RingRipple")
local StadiumCones = require("./StadiumCones")
local StadiumHeadCap = require("./StadiumHeadCap")
local StadiumHeads = require("./StadiumHeads")
local StadiumLaserStops = require("./StadiumLaserStops")
local StadiumRigNames = require("./StadiumRigNames")
local VenueColours = require("./VenueColours")
local VenueShow = require("./VenueShow")
local VenueStep = require("./VenueStep")
local RoomTypes = require("./Show/RoomTypes")
local ShowTypes = require("./Show/ShowTypes")
local Scope = require("../DalbitShared/Scope")

type Head = StadiumHeads.Head
type Laser = LaserFan.Laser
-- a laser frame with the fields that exempt it from the turns
type GateFrame = RoomTypes.LaserFrame & LaserGroups.Exempting

local MODULE = "StadiumRig"
local FULL_LEVEL = 1 -- a ray's whole level
local A = StadiumRigNames.Attr

-- the plan fields the lasers' stops and their scan read
export type Plan = StadiumLaserStops.Plan & LaserScan.Plan & { Production: { Fixtures: { LaserGroups.Row } } }
export type Deps = {
	manifest: ShowTypes.Manifest,
	heads: StadiumHeads.Values,
	lasers: LaserFan.Values,
	cones: StadiumCones.Values?,
	headCap: StadiumHeadCap.Values?,
	groupStep: number?,
	plan: Plan?,
	dryZone: StadiumLaserStops.DryZone?,
	bodies: { string },
	warn: (message: string) -> (),
}
-- a staff LIGHTS cue on top of a frame (render's over)
export type Over = { dark: boolean, hold: boolean?, lasers: { RoomTypes.LaserFrame }? }
-- what the lasers' gate reads, set per laser per frame: its group lit, the burst's level (nil: none), its rays lit
type Turn = { lit: boolean, burstLevel: number?, mask: number }
export type Rig = {
	root: Model,
	deps: Deps,
	-- the manifest's heads: index by bindingKey and by fixture id
	byKey: { [string]: number },
	byId: { [string]: number },
	heads: { [number]: Head },
	lasers: { [string]: Laser },
	cones: StadiumCones.Cones?,
	cap: StadiumHeadCap.Cap?,
	stops: StadiumLaserStops.Stops,
	fan: LaserFan.Fan,
	-- the lasers' groups (nil: no turns), the beat that picks the group, and the gate over turn
	groups: LaserGroups.Assignment?,
	groupBeat: number?,
	turn: Turn,
	gate: LaserFan.Gate,
	headCount: number,
	laserCount: number,
	dirty: { [Model]: boolean },
	parts: { BasePart },
	frames: { CFrame },
	seqs: { [number]: { [number]: NumberSequence } },
	headsLit: boolean,
	lasersLit: boolean,
	warned: { [string]: boolean },
	seq: StadiumHeads.Seq,
	warnOnce: StadiumHeads.Warn,
	-- the rings' ride, nil with none
	carried: RingRipple.Carry?,
}

local StadiumRig = {}

-- the fixture model inst belongs to (the nearest model up to the rig carrying the family attribute), or nil
local function fixtureOf(root: Model, inst: Instance): Model?
	local x: Instance? = inst
	while x ~= nil and x ~= root do
		if x:IsA("Model") and x:GetAttribute(A.Family) ~= nil then
			return x
		end
		x = x.Parent
	end
	return nil
end

local function mark(rig: Rig, inst: Instance)
	local model = fixtureOf(rig.root, inst)
	if model ~= nil then
		rig.dirty[model] = true
	end
end

function StadiumRig.new(root: Model, deps: Deps): Rig
	local warned: { [string]: boolean } = {}
	local seqs: { [number]: { [number]: NumberSequence } } = {}
	local function warnOnce(key: string, message: string)
		if warned[key] == nil then
			warned[key] = true
			deps.warn(MODULE .. ": " .. message)
		end
	end
	local cones = if deps.cones ~= nil then StadiumCones.new(root, deps.cones, warnOnce, deps.bodies) else nil
	local stops = StadiumLaserStops.new({
		root = root,
		folder = if cones ~= nil then cones.folder else nil,
		plan = deps.plan,
		dryZone = deps.dryZone,
		bodies = deps.bodies,
		warn = warnOnce,
	})
	local function seq(t: number, level: number): NumberSequence
		local byLevel = seqs[t]
		if byLevel == nil then
			byLevel = {}
			seqs[t] = byLevel
		end
		local found: NumberSequence? = byLevel[level]
		if found ~= nil then
			return found
		end
		local made = NumberSequence.new(ConeShape.transparency(t, level))
		byLevel[level] = made
		return made
	end
	local turn: Turn = { lit = false, burstLevel = nil, mask = 0 }
	local rig: Rig = {
		root = root,
		deps = deps,
		byKey = {},
		byId = {},
		heads = {},
		lasers = {},
		cones = cones,
		cap = nil,
		stops = stops,
		fan = LaserFan.new({
			values = deps.lasers,
			seq = seq,
			paramsFor = function(name: string): RaycastParams
				return StadiumLaserStops.paramsFor(stops, name)
			end,
			limit = stops.limit,
			ringOf = function(name: string): number?
				return StadiumLaserStops.ringOf(stops, name)
			end,
			plan = deps.plan,
			warn = warnOnce,
		}),
		groups = nil,
		groupBeat = nil,
		turn = turn,
		gate = function(k: number, q: number, valid: boolean): number
			return LaserGroups.level(k, q, valid, turn.lit, turn.burstLevel, turn.mask)
		end,
		headCount = 0,
		laserCount = 0,
		dirty = {},
		parts = {},
		frames = {},
		seqs = seqs,
		headsLit = false,
		lasersLit = false,
		warned = warned,
		-- a beam's Transparency at a level step, made once per full transparency and step
		seq = seq,
		warnOnce = warnOnce,
		carried = nil,
	}
	for i, f in deps.manifest.fixtures do
		rig.byKey[f.bindingKey], rig.byId[f.id] = i, i
	end
	if deps.headCap ~= nil then
		rig.cap = StadiumHeadCap.new(deps.manifest.fixtures, deps.headCap, deps.heads.steps)
		if rig.cap == nil then
			warnOnce("cap", "the manifest has no ring heads for the venue's head cap; it runs no cap")
		end
	end
	local plan = deps.plan
	if plan ~= nil and deps.groupStep ~= nil then
		rig.groups = LaserGroups.assign(plan.Production.Fixtures)
	else
		warnOnce("groups", "the lasers have no group step or no plan; every laser fires, with no turns")
	end
	if deps.lasers.refresh == nil then
		warnOnce("refresh", "the lasers have no refresh seconds; a still beam casts only on a change")
	end
	for _, d in root:GetDescendants() do
		mark(rig, d)
	end
	return rig
end

-- the rays' lists kept current: a joining player, a new character or a body folder arriving lists them again
local function watchBodies(rig: Rig, scope: Scope.Scope)
	local function stale()
		StadiumLaserStops.invalidate(rig.stops)
		local cones = rig.cones
		if cones ~= nil then
			StadiumCones.relist(cones)
		end
	end
	local function watchPlayer(player: Player)
		scope:add(player.CharacterAdded:Connect(stale))
	end
	scope:add(Players.PlayerAdded:Connect(function(player: Player)
		watchPlayer(player)
		stale()
	end))
	for _, player in Players:GetPlayers() do
		watchPlayer(player)
	end
	scope:add(workspace.ChildAdded:Connect(function(child: Instance)
		if table.find(rig.deps.bodies, child.Name) ~= nil then
			stale()
		end
	end))
end

function StadiumRig.watch(rig: Rig, scope: Scope.Scope)
	watchBodies(rig, scope)
	scope:add(rig.root.DescendantAdded:Connect(function(d: Instance)
		mark(rig, d)
	end))
	scope:add(rig.root.DescendantRemoving:Connect(function(d: Instance)
		mark(rig, d)
	end))
	local section = rig.root.Parent
	if section ~= nil then
		local function stale()
			StadiumLaserStops.invalidate(rig.stops)
		end
		scope:add(section.ChildAdded:Connect(stale))
		scope:add(section.ChildRemoved:Connect(stale))
	end
end

-- one changed fixture model bound again, or dropped when it left the rig
local function bind(rig: Rig, model: Model)
	local inRig = model:IsDescendantOf(rig.root)
	local index = rig.byKey[model.Name]
	if index ~= nil then
		local fixture = rig.deps.manifest.fixtures[index]
		local old = rig.heads[index]
		local new = if inRig then StadiumHeads.bind(model, fixture, old, rig.warnOnce, rig.deps.heads.angle) else nil
		if inRig and model:GetAttribute(A.Id) ~= fixture.id then
			rig.warnOnce(model.Name .. ":id", "head " .. model.Name .. "'s " .. A.Id .. " isn't its manifest id")
		end
		rig.headCount += (if new ~= nil then 1 else 0) - (if old ~= nil then 1 else 0)
		if new ~= nil then
			rig.heads[index] = new
		else
			rig.heads[index] = nil
			if old ~= nil then
				StadiumHeads.built(old)
			end
		end
		local cones = rig.cones
		if cones ~= nil and new ~= nil then
			StadiumCones.bind(cones, index, new)
		elseif cones ~= nil then
			StadiumCones.drop(cones, index)
		end
		return
	end
	local old = rig.lasers[model.Name]
	local new = if inRig then LaserFan.bind(rig.fan, model, old) else nil
	rig.laserCount += (if new ~= nil then 1 else 0) - (if old ~= nil then 1 else 0)
	if new ~= nil then
		rig.lasers[model.Name] = new
	else
		rig.lasers[model.Name] = nil
		if old ~= nil then
			LaserFan.rest(rig.fan, old)
		end
	end
end

local function refresh(rig: Rig)
	if next(rig.dirty) == nil then
		return
	end
	local dirty = rig.dirty
	rig.dirty = {}
	StadiumLaserStops.invalidate(rig.stops)
	for model in dirty do
		bind(rig, model)
	end
end

-- every head dark, its cone too
local function darkHeads(rig: Rig)
	local values, cones = rig.deps.heads, rig.cones
	for index, h in rig.heads do
		StadiumHeads.dark(h, values, rig.seq)
		if cones ~= nil then
			StadiumCones.dark(cones, index)
		end
	end
	if rig.cap ~= nil then
		StadiumHeadCap.reset(rig.cap)
	end
end

-- a staff cue's dark: every head dark, moving on with its intent
local function headsDark(rig: Rig, frame: VenueShow.Frame, dt: number)
	if rig.headsLit then
		rig.headsLit = false
		darkHeads(rig)
	end
	for i = 1, frame.headCount do
		local intent = frame.heads[i]
		local index = rig.byId[intent.fixtureId]
		local h = if index ~= nil then rig.heads[index] else nil
		if h ~= nil then
			StadiumHeads.step(h, intent, dt, rig.parts, rig.frames)
		end
	end
end

local function heads(
	rig: Rig,
	frame: VenueShow.Frame,
	colours: VenueColours.Colours,
	dt: number,
	dark: boolean,
	boost: number?,
	moment: { ShowTypes.FixtureIntent }?,
	beat: number?,
	look: ConeShape.PoolLook?
)
	if dark then
		headsDark(rig, frame, dt)
		return
	end
	local values, cones = rig.deps.heads, rig.cones
	if frame.headCount == 0 then
		if rig.headsLit then
			rig.headsLit = false
			darkHeads(rig)
		end
		return
	end
	rig.headsLit = true
	local colour = VenueColours.head(colours)
	local intents = if moment ~= nil then moment else frame.heads
	local poolLook = if moment ~= nil then look else nil
	local cap = rig.cap
	if cap ~= nil then
		StadiumHeadCap.step(cap, intents, frame.headCount, beat, dt, boost)
	end
	for i = 1, frame.headCount do
		local intent = intents[i]
		local index = rig.byId[intent.fixtureId]
		local h = if index ~= nil then rig.heads[index] else nil
		if index ~= nil and h ~= nil then
			if moment ~= nil then
				StadiumHeads.shortWay(h, intent.pan)
			end
			local moved = StadiumHeads.step(h, intent, dt, rig.parts, rig.frames)
			local shown = if cap ~= nil then StadiumHeadCap.boost(cap, index, boost) else boost
			StadiumHeads.light(h, intent, colour, values, rig.seq, shown)
			if cones ~= nil then
				StadiumCones.update(cones, index, h, moved, dt, rig.parts, rig.frames, rig.seq, poolLook)
			end
		else
			rig.warnOnce(
				"head",
				"an intent names a head that isn't bound (not streamed in, or not built); it is skipped"
			)
		end
	end
end

-- a burst's level for every ray: the brightest of the frames the gate applies to, full when none is lit
local function burstLevelOf(list: { RoomTypes.LaserFrame }, steps: number): number
	local most = 0
	for _, f in list do
		if not LaserGroups.exempt(f :: GateFrame) then
			for _, ray in f.rays do
				most = math.max(most, FixturePose.rayLevel(ray, steps))
			end
		end
	end
	return if most > 0 then most else FULL_LEVEL
end

-- the gate for this laser's frame, its turn set; nil when the frame is written whole
local function gateFor(rig: Rig, f: RoomTypes.LaserFrame, burstLevel: number?): LaserFan.Gate?
	local groups, step = rig.groups, rig.deps.groupStep
	if groups == nil or step == nil or LaserGroups.exempt(f :: GateFrame) then
		return nil
	end
	local entry = groups[f.projectorId]
	if entry == nil then
		rig.warnOnce("group", "a laser frame names a laser with no group; it fires outside the turns")
		return nil
	end
	local steps = rig.deps.lasers.steps
	local mask = 0
	for k, ray in f.rays do
		if FixturePose.rayLevel(ray, steps) > 0 then
			mask = LaserGroups.with(mask, k)
		end
	end
	local turn = rig.turn
	turn.lit = LaserGroups.lit(entry.group, rig.groupBeat, step, burstLevel ~= nil)
	turn.burstLevel, turn.mask = burstLevel, mask
	return rig.gate
end

local function lasers(
	rig: Rig,
	list: { RoomTypes.LaserFrame }?,
	colours: VenueColours.Colours,
	dt: number,
	gated: boolean,
	burst: boolean
)
	if list == nil then
		if rig.lasersLit then
			rig.lasersLit = false
			for _, l in rig.lasers do
				LaserFan.dark(rig.fan, l)
			end
		end
		return
	end
	rig.lasersLit = true
	local burstLevel = if burst then burstLevelOf(list, rig.deps.lasers.steps) else nil
	for _, f in list do
		local l = rig.lasers[f.projectorId]
		if l ~= nil then
			LaserFan.write(rig.fan, l, f, colours, dt, if gated then gateFor(rig, f, burstLevel) else nil)
		else
			rig.warnOnce(
				"laser",
				"a laser frame names a laser that isn't bound (not streamed in, or not built); it is skipped"
			)
		end
	end
end

-- each head and laser on a ring takes its ring's drop
local function ride(rig: Rig)
	local carried = rig.carried
	if carried == nil then
		return
	end
	local ringOf, drops = carried.ringOf, carried.drops
	for _, h in rig.heads do
		local ring = ringOf[h.model.Name]
		if ring ~= nil then
			StadiumHeads.ride(h, drops[ring], carried.floorY)
		end
	end
	for name, l in rig.lasers do
		local ring = ringOf[name]
		if ring ~= nil then
			LaserFan.ride(rig.fan, l, drops[ring])
		end
	end
end

-- the ride's frames: each head no step placed, and the rings' own parts
local function land(rig: Rig)
	local carried = rig.carried
	if carried == nil then
		return
	end
	for _, h in rig.heads do
		StadiumHeads.settle(h, rig.parts, rig.frames)
	end
	carried.queue(rig.parts, rig.frames)
end

-- the frame's moved parts in one move
local function move(rig: Rig)
	if #rig.parts > 0 then
		workspace:BulkMoveTo(rig.parts, rig.frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	table.clear(rig.parts)
	table.clear(rig.frames)
end

-- the laser frames to write: none while dark, the cue's while it has them, else base's, else the room's; and whether
-- they take turns (all but the cue's)
local function laserFrames(
	frame: VenueShow.Frame,
	over: Over?,
	base: { RoomTypes.LaserFrame }?
): ({ RoomTypes.LaserFrame }?, boolean)
	if over ~= nil then
		if over.dark then
			return nil, false
		end
		local list = over.lasers
		if list ~= nil then
			return list, false
		end
	end
	return if base ~= nil then base else (VenueStep.lasers(frame)), true
end

function StadiumRig.render(
	rig: Rig,
	frame: VenueShow.Frame,
	colours: VenueColours.Colours,
	dt: number,
	over: Over?,
	boost: number?,
	moment: { ShowTypes.FixtureIntent }?,
	base: { RoomTypes.LaserFrame }?,
	beat: number?,
	calm: boolean?,
	look: ConeShape.PoolLook?
)
	refresh(rig)
	ride(rig)
	if over ~= nil and over.hold == true then
		land(rig)
		move(rig)
		return
	end
	heads(rig, frame, colours, dt, over ~= nil and over.dark, boost, if over == nil then moment else nil, beat, look)
	local still = calm == true
	if beat ~= nil and not still then
		rig.groupBeat = beat
	end
	local list, gated = laserFrames(frame, over, base)
	lasers(rig, list, colours, dt, gated, gated and frame.allAccent == true and not still)
	land(rig)
	move(rig)
end

function StadiumRig.carry(rig: Rig, carried: RingRipple.Carry)
	rig.carried = carried
	rig.fan.drops = carried.drops
end

function StadiumRig.look(rig: Rig, level: string?)
	LaserFan.look(rig.fan, level)
end

function StadiumRig.rest(rig: Rig)
	refresh(rig)
	darkHeads(rig)
	for _, h in rig.heads do
		StadiumHeads.rest(h, rig.parts, rig.frames)
	end
	for _, l in rig.lasers do
		LaserFan.rest(rig.fan, l)
	end
	rig.headsLit, rig.lasersLit, rig.groupBeat = false, false, nil
	local carried = rig.carried
	if carried ~= nil then
		carried.rest(rig.parts, rig.frames)
	end
	move(rig)
end

function StadiumRig.close(rig: Rig)
	local cones = rig.cones
	if cones ~= nil then
		rig.cones = nil
		StadiumCones.close(cones, rig.heads)
	end
end

function StadiumRig.counts(rig: Rig): (number, number)
	return rig.headCount, rig.laserCount
end

return table.freeze(StadiumRig)
