--!strict
-- A venue rig with no ClubRig script, rendered from its venue's show session (brief 42 answers 143 and 144; the
-- stadium's, built by studio/context/SeoulProduction.luau from seoul_production_fixtures.py): RigStadium's rig.
-- It finds the rig's fixture models as they stream in (each model under the rig carrying StadiumRigNames.Attr.Family)
-- and drops them as they leave, and each frame poses and lights them from the session frame. A head is the model named
-- by a manifest fixture's bindingKey (StadiumHeads); a laser is any other fixture model with a lens and beam targets
-- (LaserFan, over LaserSystem), matched to the laser engine's emitter whose id is its name. So the plan's family values (data
-- the client tables don't carry) are never compared.
--   StadiumRig.new(root, deps) -> Rig
--     the rig over root (the rig model), its fixture models present now bound at the first frame. deps.manifest is the
--     venue's manifest (its heads by bindingKey and fixture id), deps.heads and deps.lasers their values
--     (StadiumHeads.Values, LaserFan.Values; each head bound with deps.heads.angle), deps.cones the venue's cone
--     values (StadiumCones.Values; nil: no drawn cones, the heads' built beams as they are), deps.bodies the NPC body
--     folders' names, which no cone or laser ray stops on (with every character: BeamCast.characters), deps.warn Roblox's warn
--     (each reason warned once). With cones, StadiumCones.new makes their folder now; each head bound gets its cone
--     (StadiumCones.bind) and a head dropped loses it. deps.plan and deps.dryZone give the lasers' stops
--     (StadiumLaserStops.new, its extra folder the cones'), and deps.plan their plan Root (LaserFan.new).
--     deps.headCap (nil: none) the ring heads' cap's values (StadiumHeadCap); a manifest with no ring heads warns once and runs
--     none
--   StadiumRig.watch(rig, scope)
--     the rig's DescendantAdded and DescendantRemoving connected into scope: a fixture model whose parts change is
--     bound again at the next frame (its pose and built looks kept), one that left the rig dropped, its look back as built; and the section's (the rig's
--     parent) ChildAdded and ChildRemoved, since a compound's streaming changes the lasers' stops; and Players'
--     PlayerAdded, each player's CharacterAdded and workspace's ChildAdded of a deps.bodies folder, which list the cones
--     (StadiumCones.relist) and the lasers' stops again, so a ray's lists cost nothing per frame
--   StadiumRig.carry(rig, carry)
--     the rings' ride (RingRipple.Carry, StadiumRings' record; nil, the default: no ride) on the rig: each frame every head
--     on a ring takes its ring's drop first (StadiumHeads.ride; a ring laser aims from its lens where the ring holds it,
--     LaserFan.writeEngine, and its casts read the drops), whatever the frame's intents and
--     under every cue, and the ring's parts join the frame's one BulkMoveTo, so no head or laser parts from its ring
--   StadiumRig.render(rig, frame, colours, dt, over, boost, moment, engine, beat, look)
--     binds what changed, takes the ride, then the frame (VenueShow.Frame) in this frame's colours (VenueColours.Colours): each head
--     intent (frame.heads, frame.headCount) on the head whose manifest fixture id it names (StadiumHeads.step and light
--     in VenueColours.head's colour, then its cone: StadiumCones.update), every head and cone dark while the frame has
--     none. moment (nil: none; StadiumMoments.write) is a special moment's intents, in frame.heads' order, shown in place of
--     frame.heads' each turning the short way (StadiumHeads.shortWay); a staff cue (over) wins over it. engine (nil: none)
--     is the laser engine's frame (brief 51; Lasers: its Out, its emitters' ids in its order, the track's colour pair and
--     the venue's layout data): emitter i's beams Out.beams[i] on the laser whose name is ids[i], every laser dark while
--     there is none and every bound laser no emitter names dark. The hit test (item 92) runs before any beam shows: every
--     laser not dark casts first (LaserFan.castEngine), each cast classed (StadiumLaserStops.classOf: the rig's steel or a
--     pylon; else LaserHeadroom.dips on the drawn beam, the lens to its end in plan space, by the frame's bounds and
--     the emitter's stage flag: under the crowd clearance) into the rig's LaserLatch, which darkens a laser and its
--     mirror partner (the frame's partner) until Out.epoch changes; then each laser shows (LaserFan.showEngine) or is
--     dark (LaserFan.dark). A layer every laser of which that lit it this epoch is dark warns once (ClubWarn: the
--     layer's shape, Out.hero or Out.accent, and the venue); with no plan the clearance isn't read, warned once. Then one workspace:BulkMoveTo of every head part (and
--     cone patch) that moved. An intent naming no bound head is skipped, warned once. over (nil: none) is a staff LIGHTS
--     cue on top of the frame (StadiumLightsCues): over.dark holds every head, cone and laser dark, each head still moving
--     with its intent, so all come back where the show stands; over.hold (STROBE BURST) writes no head, cone or laser
--     at all but the ride, so each stays exactly as it stands on its ring, its level, pose and colour, and nothing there can pulse. boost (nil:
--     none) is this frame's head flash boost, on every head's light (StadiumHeads.light; VenueHeadLevels.flashBoost). With a
--     cap, the intents shown (the moment's while there is one) step it and each head's light takes the boost at its gain
--     (StadiumHeadCap.step and boost, at beat, the heads' whole beat, VenueHeadLevels.beat; nil holds the selection); a dark
--     or held cue moves no gain, and the rig going dark resets them. look (nil: none) is how a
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
local ClubWarn = require("./ClubWarn")
local LaserFan = require("./LaserFan")
local LaserEngine = require("./Show/Laser/LaserEngine")
local LaserHeadroom = require("./Show/Laser/LaserHeadroom")
local LaserLatch = require("./LaserLatch")
local LaserNames = require("./Show/Laser/LaserNames")
local LaserScan = require("./LaserScan")
local RigTypes = require("./RigTypes")
local RingRipple = require("./RingRipple")
local StadiumCones = require("./StadiumCones")
local StadiumHeadCap = require("./StadiumHeadCap")
local StadiumHeads = require("./StadiumHeads")
local StadiumLaserStops = require("./StadiumLaserStops")
local StadiumRigNames = require("./StadiumRigNames")
local VenueColours = require("./VenueColours")
local VenueShow = require("./VenueShow")
local ShowTypes = require("./Show/ShowTypes")
local Scope = require("../DalbitShared/Scope")

type Head = StadiumHeads.Head
type Laser = LaserFan.Laser

local MODULE = "StadiumRig"
local A = StadiumRigNames.Attr
local LAYERS = LaserEngine.Layers
local HIT = LaserLatch.Hit
-- the layers whose all-dark state warns (BeamOut.layer's lit values)
local DARK_LAYERS = table.freeze({ LAYERS.Hero, LAYERS.Accent })

-- the plan fields the lasers' stops and their scan read
export type Plan = StadiumLaserStops.Plan & LaserScan.Plan
export type Deps = {
	manifest: ShowTypes.Manifest,
	heads: StadiumHeads.Values,
	lasers: LaserFan.Values,
	cones: StadiumCones.Values?,
	headCap: StadiumHeadCap.Values?,
	plan: Plan?,
	dryZone: StadiumLaserStops.DryZone?,
	bodies: { string },
	warn: (message: string) -> (),
}
-- a staff LIGHTS cue on top of a frame (render's over)
export type Over = { dark: boolean, hold: boolean? }
-- the laser engine's frame for render: its Out, emitter i's id ids[i] (its laser's model name), the track's colour pair,
-- and the venue's layout data the hit test reads (the engine's record's venue, and its layout's emitters, mirror partners
-- by index and clearance bounds)
export type Lasers = {
	out: LaserEngine.Out,
	ids: { string },
	pair: LaserNames.ColourPair,
	venue: string,
	emitters: { RigTypes.Emitter },
	partner: { [number]: number },
	bounds: LaserHeadroom.Bounds,
}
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
	-- the render count each laser was last written by the engine at
	written: { [string]: number },
	renders: number,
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
	-- the hit test: its latch, the frame and emitter index being cast, the lens in plan space (reused), the world
	-- height of plan z 0 (nil: no plan) and the ClubWarn its layer warnings go through
	latch: LaserLatch.Latch,
	casting: Lasers?,
	castIndex: number,
	lens: RigTypes.Point,
	rootZ: number?,
	warnLayer: ClubWarn.Warner,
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

-- one engine beam's cast heard (brief 51 item 92): the rig's steel or a pylon, else a drawn beam (the lens to its end)
-- dipping under the crowd clearance, darkens the laser being cast and its mirror partner in the latch
local function hitTest(rig: Rig, result: RaycastResult?, from: Vector3, dir: Vector3, length: number)
	local frame, i = rig.casting, rig.castIndex
	if frame == nil then
		return
	end
	local class = StadiumLaserStops.classOf(rig.stops, if result ~= nil then result.Instance else nil)
	local rootZ = rig.rootZ
	if class == HIT.Clear and rootZ ~= nil then
		local lens = rig.lens
		lens.x, lens.y, lens.z = from.X, -from.Z, from.Y - rootZ
		local tx, ty, tz = from.X + dir.X * length, -(from.Z + dir.Z * length), from.Y + dir.Y * length - rootZ
		if LaserHeadroom.dips(frame.bounds, lens, tx, ty, tz, frame.emitters[i].stage) then
			class = HIT.Dip
		end
	end
	LaserLatch.hit(rig.latch, i, class, frame.partner[i])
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
	local rig: Rig
	local function onHit(_: Laser, _: number, result: RaycastResult?, from: Vector3, dir: Vector3, length: number)
		hitTest(rig, result, from, dir, length)
	end
	rig = {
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
			hit = onHit,
		}),
		written = {},
		renders = 0,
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
		latch = LaserLatch.new(),
		casting = nil,
		castIndex = 0,
		lens = { x = 0, y = 0, z = 0 },
		rootZ = if deps.plan ~= nil then deps.plan.Root.z else nil,
		warnLayer = ClubWarn.new(MODULE, deps.warn),
	}
	if deps.plan == nil then
		warnOnce("clearance", "no plan: a laser's beams aren't held to the crowd clearance")
	end
	for i, f in deps.manifest.fixtures do
		rig.byKey[f.bindingKey], rig.byId[f.id] = i, i
	end
	if deps.headCap ~= nil then
		rig.cap = StadiumHeadCap.new(deps.manifest.fixtures, deps.headCap, deps.heads.steps)
		if rig.cap == nil then
			warnOnce("cap", "the manifest has no ring heads for the venue's head cap; it runs no cap")
		end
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

-- every laser not dark casts its lit beams, each cast heard by hitTest, with each lit beam's layer recorded first
local function castLasers(rig: Rig, frame: Lasers, colours: VenueColours.Colours, dt: number)
	local latch, beams = rig.latch, frame.out.beams
	LaserLatch.begin(latch, frame.out, frame.out.epoch)
	rig.casting = frame
	for i, id in frame.ids do
		for _, b in beams[i] do
			if b.lit and b.layer ~= LAYERS.None then
				LaserLatch.lights(latch, i, b.layer)
			end
		end
		local l = rig.lasers[id]
		if l ~= nil and not LaserLatch.isDark(latch, i) then
			rig.castIndex = i
			LaserFan.castEngine(rig.fan, l, beams[i], frame.pair, colours, dt)
		end
	end
	rig.casting = nil
end

-- a layer every laser of which that lit it this epoch is dark: warned once, with its shape and the venue
local function warnDarkLayers(rig: Rig, frame: Lasers)
	local latch, out = rig.latch, frame.out
	for _, layer in DARK_LAYERS do
		if LaserLatch.layerDark(latch, layer) then
			local shape = if layer == LAYERS.Hero then out.hero else out.accent
			rig.warnLayer(
				"every laser that lit a layer went dark on the rig's steel, a pylon or the crowd clearance; the layer "
					.. "stays dark until the next shape",
				if shape ~= nil then shape .. " at " .. frame.venue else frame.venue
			)
		end
	end
end

-- the engine's frame on the lasers its emitters name, every cast before any beam shows; every other bound laser dark
local function lasers(rig: Rig, frame: Lasers?, colours: VenueColours.Colours, dt: number)
	if frame == nil then
		if rig.lasersLit then
			rig.lasersLit = false
			for _, l in rig.lasers do
				LaserFan.dark(rig.fan, l)
			end
		end
		return
	end
	rig.lasersLit = true
	rig.renders += 1
	castLasers(rig, frame, colours, dt)
	local renders, written, beams, latch = rig.renders, rig.written, frame.out.beams, rig.latch
	for i, id in frame.ids do
		local l = rig.lasers[id]
		if l ~= nil then
			if LaserLatch.isDark(latch, i) then
				LaserFan.dark(rig.fan, l)
			else
				LaserFan.showEngine(rig.fan, l, beams[i], frame.pair, colours)
			end
			written[id] = renders
		end
	end
	for name, l in rig.lasers do
		if written[name] ~= renders then
			LaserFan.dark(rig.fan, l)
		end
	end
	warnDarkLayers(rig, frame)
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

function StadiumRig.render(
	rig: Rig,
	frame: VenueShow.Frame,
	colours: VenueColours.Colours,
	dt: number,
	over: Over?,
	boost: number?,
	moment: { ShowTypes.FixtureIntent }?,
	engine: Lasers?,
	beat: number?,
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
	lasers(rig, if over ~= nil and over.dark then nil else engine, colours, dt)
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
	rig.headsLit, rig.lasersLit = false, false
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
