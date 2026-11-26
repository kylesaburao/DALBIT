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
--     (StadiumCones.bind) and a head dropped loses it. deps.plan and deps.bowlRoof give the lasers' stops
--     (StadiumLaserStops.new, its extra folder the cones'), and deps.place the venue's frame (VenueFrame.Place: the
--     site's at its plan's Root.z, RigStadium's; nil with no plan) their plan's terms (LaserFan.new, EngineLaserPass.new).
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
--     LaserFan.castEngine, and its casts read the drops), whatever the frame's intents and
--     under every cue, and the ring's parts join the frame's one BulkMoveTo, so no head or laser parts from its ring
--   StadiumRig.render(rig, frame, colours, dt, over, boost, moment, engine, beat, look)
--     binds what changed, takes the ride, then the frame (VenueShow.Frame) in this frame's colours (VenueColours.Colours): each head
--     intent (frame.heads, frame.headCount) on the head whose manifest fixture id it names (StadiumHeads.step and light
--     in VenueColours.head's colour, or its intent's own under intentColours, then its cone: StadiumCones.update), every
--     head and cone dark while the frame has
--     none. moment (nil: none; StadiumMoments.write) is a special moment's intents, in frame.heads' order, shown in place of
--     frame.heads' each turning the short way (StadiumHeads.shortWay); a staff cue (over) wins over it. engine (nil: none)
--     is the laser engine's frame (brief 51; Lasers: its Out, its emitters' ids in its order, the track's colour pair and
--     the venue's layout data): emitter i's beams Out.beams[i] on the laser whose name is ids[i], every laser dark while
--     there is none and every bound laser no emitter names dark, drawn by EngineLaserPass (the pass ECLIPSE's lasers
--     share). The hit test (item 92, brief 55 item 8) runs before any beam shows: every laser not dark casts first (LaserFan.castEngine), each beam drawn to its first hit (the rig's
--     steel and a pylon included, lit there); a drawn beam, the lens to its end in plan space, that dips under the crowd
--     clearance (LaserHeadroom.dips by the frame's bounds and the emitter's stage flag) goes into the rig's LaserLatch,
--     which darkens that laser and its mirror partner (the frame's partner) until Out.epoch changes; then each laser
--     shows (LaserFan.showEngine) or is dark (LaserFan.dark). A layer every laser of which that lit it this epoch is
--     dark warns once (ClubWarn: the layer's shape, Out.hero or Out.accent, and the venue); with no plan the clearance
--     isn't read, warned once. Then one workspace:BulkMoveTo of every head part (and
--     cone patch) that moved. An intent naming no bound head is skipped, warned once. over (nil: none) is a staff LIGHTS
--     cue on top of the frame (StadiumLightsCues): over.dark holds every head, cone and laser dark, each head still moving
--     with its intent, so all come back where the show stands; over.hold (STROBE BURST) writes no head, cone or laser
--     at all but the ride, so each stays exactly as it stands on its ring, its level, pose and colour, and nothing there can pulse. boost (nil:
--     none) is this frame's head flash boost, on every head's light (StadiumHeads.light; VenueHeadLevels.flashBoost). With a
--     cap, the intents shown (the moment's while there is one) step it and each head's light takes the boost at its gain
--     (StadiumHeadCap.step and boost, at beat, the heads' whole beat, VenueHeadLevels.beat; nil holds the selection); a dark
--     or held cue moves no gain, and the rig going dark resets them. While the pattern slot holds the heads (slotHeads,
--     brief 85 item 27) the cap doesn't step and no boost lands: every head is lit as its intent draws it, and the cap
--     resets as the slot hands the heads back, so the next frame's lit heads take their places at once. look (nil: none) is how a
--     special moment shows its pools (ConeShape.PoolLook; StadiumMoments), read only with moment's intents, on each cone
--     (StadiumCones.update)
--   StadiumRig.look(rig, level)
--     the lasers' look for this frame's level (LaserFan.look: VenueHeadLevels.level's; nil: Club's)
--   StadiumRig.intentColours(rig, on)
--     whether render's heads take each intent's own colour (the pattern slot's heads, in their roles' colours; an intent
--     with none takes the one colour) or every head the one colour, VenueColours.head (the default, false); held until
--     set again
--   StadiumRig.slotHeads(rig, on)
--     whether the pattern slot holds the heads (the slot's intents shown, no staff cue over them): render then draws
--     every head as its intent has it, with no ring-head cap (Beams' HeadLitShare applies only outside patterns) and no
--     flash boost; held until set again, the cap reset as it turns off
--   StadiumRig.rest(rig)
--     every head dark (its cone dark) and at its rest, its lens and Display as built, every laser dark with its beams' ends
--     and its lens as built, every ring part at its built frame and size (the carry's rest): the rig as built
--   StadiumRig.close(rig)
--     the cones' instances destroyed (StadiumCones.close), each carrier taken off its head; nothing for a rig with no
--     cones. RigStadium's scope runs it at stop. The landing light's lights are destroyed too
-- The landing light (Kit.ShowCoord.Landing, brief 85 item 6; off while Enabled is false, then nothing here runs): after each
-- frame's heads (lit, dark or none) the cones feed their landed spots to LandingRig, which places a real light on each
-- of the budget's nearest, and a cone with a real light draws no pool while one without keeps a toned-down pool
--   StadiumRig.landingBase(rig, brightness)
--     the landing light's default brightness (LandingRig.setBase: a playing pattern's, nil the Kit default); nothing
--     with the landing light off
--   StadiumRig.counts(rig) -> (heads, lasers)
--     the heads and lasers bound
-- Allocation per frame: none but the moved parts' frames (CFrames), a NumberSequence per new level step and full
-- transparency (ConeShape.transparency) and a ColorSequence per laser colour, each made once. State: each rig's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.StadiumRig. Mirror of studio/club/client/StadiumRig.luau.
local Players = game:GetService("Players")

local ConeShape = require("./ConeShape")
local ClubWarn = require("./ClubWarn")
local EngineLaserPass = require("./EngineLaserPass")
local LaserFan = require("./LaserFan")
local LandingRig = require("./LandingRig")
local LaserScan = require("./LaserScan")
local RingRipple = require("./RingRipple")
local StadiumCones = require("./StadiumCones")
local StadiumHeadCap = require("./StadiumHeadCap")
local StadiumHeads = require("./StadiumHeads")
local StadiumLaserStops = require("./StadiumLaserStops")
local StadiumRigNames = require("./StadiumRigNames")
local VenueColours = require("./VenueColours")
local VenueFrame = require("./VenueFrame")
local VenueShow = require("./VenueShow")
local ShowTypes = require("./Show/ShowTypes")
local Scope = require("../DalbitShared/Scope")

type Head = StadiumHeads.Head
type Laser = LaserFan.Laser

local MODULE = "StadiumRig"
local A = StadiumRigNames.Attr

-- the plan fields the lasers' stops and their scan read
export type Plan = StadiumLaserStops.Plan & LaserScan.Plan
export type Deps = {
	manifest: ShowTypes.Manifest,
	heads: StadiumHeads.Values,
	lasers: LaserFan.Values,
	cones: StadiumCones.Values?,
	headCap: StadiumHeadCap.Values?,
	plan: Plan?,
	place: VenueFrame.Place?,
	bowlRoof: StadiumLaserStops.BowlRoof?,
	bodies: { string },
	warn: (message: string) -> (),
}
-- a staff LIGHTS cue on top of a frame (render's over)
export type Over = { dark: boolean, hold: boolean? }
-- the laser engine's frame for render (EngineLaserPass.Frame)
export type Lasers = EngineLaserPass.Frame
export type Rig = {
	root: Model,
	deps: Deps,
	-- the manifest's heads: index by bindingKey and by fixture id
	byKey: { [string]: number },
	byId: { [string]: number },
	heads: { [number]: Head },
	lasers: { [string]: Laser },
	cones: StadiumCones.Cones?,
	-- the landing light, nil while it is off
	landing: LandingRig.Rig?,
	cap: StadiumHeadCap.Cap?,
	stops: StadiumLaserStops.Stops,
	fan: LaserFan.Fan,
	-- the engine's frames on the lasers (the hit test, the latch and the show), and the fan's writers it draws with
	pass: EngineLaserPass.Pass,
	writers: EngineLaserPass.Writers<Laser, VenueColours.Colours>,
	headCount: number,
	laserCount: number,
	dirty: { [Model]: boolean },
	parts: { BasePart },
	frames: { CFrame },
	seqs: { [number]: { [number]: NumberSequence } },
	headsLit: boolean,
	-- whether each head takes its intent's own colour this frame (intentColours), else the one colour of all
	intentColours: boolean,
	-- whether the pattern slot holds the heads this frame (slotHeads): no cap and no boost on them
	slotHeads: boolean,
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
		bowlRoof = deps.bowlRoof,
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
	local pass = EngineLaserPass.new(deps.place, ClubWarn.new(MODULE, deps.warn))
	local function onHit(_: Laser, _: number, _: RaycastResult?, from: Vector3, dir: Vector3, length: number)
		EngineLaserPass.hit(pass, from, dir, length)
	end
	local fan = LaserFan.new({
		values = deps.lasers,
		seq = seq,
		paramsFor = function(name: string): RaycastParams
			return StadiumLaserStops.paramsFor(stops, name)
		end,
		limit = stops.limit,
		ringOf = function(name: string): number?
			return StadiumLaserStops.ringOf(stops, name)
		end,
		place = deps.place,
		warn = warnOnce,
		hit = onHit,
	})
	local rig: Rig = {
		root = root,
		deps = deps,
		byKey = {},
		byId = {},
		heads = {},
		lasers = {},
		cones = cones,
		landing = if cones ~= nil then LandingRig.new(root) else nil,
		cap = nil,
		stops = stops,
		fan = fan,
		pass = pass,
		writers = {
			cast = function(l: Laser, beams, pair, colours: VenueColours.Colours, dt: number)
				LaserFan.castEngine(fan, l, beams, pair, colours, dt)
			end,
			show = function(l: Laser, beams, pair, colours: VenueColours.Colours)
				LaserFan.showEngine(fan, l, beams, pair, colours)
			end,
			dark = function(l: Laser)
				LaserFan.dark(fan, l)
			end,
		},
		headCount = 0,
		laserCount = 0,
		dirty = {},
		parts = {},
		frames = {},
		seqs = seqs,
		headsLit = false,
		intentColours = false,
		slotHeads = false,
		warned = warned,
		-- a beam's Transparency at a level step, made once per full transparency and step
		seq = seq,
		warnOnce = warnOnce,
		carried = nil,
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

-- the frame's landing spots from the cones' casts: the real lights placed, the pools' drawn share set (none fed: every light
-- off and every pool as it is)
local function landing(rig: Rig)
	local light, cones = rig.landing, rig.cones
	if light == nil or cones == nil then
		return
	end
	LandingRig.begin(light)
	StadiumCones.feed(cones, light)
	LandingRig.commit(light)
	StadiumCones.landed(cones, light, rig.seq)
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
	landing(rig)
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
		landing(rig)
		return
	end
	rig.headsLit = true
	local colour = VenueColours.head(colours)
	local own = rig.intentColours
	local intents = if moment ~= nil then moment else frame.heads
	local poolLook = if moment ~= nil then look else nil
	-- the slot's heads lit as drawn: no cap, no boost (item 27)
	local cap = if rig.slotHeads then nil else rig.cap
	local headBoost = if rig.slotHeads then nil else boost
	if cap ~= nil then
		StadiumHeadCap.step(cap, intents, frame.headCount, beat, dt, headBoost)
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
			local shown = if cap ~= nil then StadiumHeadCap.boost(cap, index, headBoost) else headBoost
			local tint = if own and intent.color ~= nil then intent.color else colour
			StadiumHeads.light(h, intent, tint, values, rig.seq, shown)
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
	landing(rig)
end

-- the engine's frame on the lasers its emitters name, every cast before any beam shows; every other bound laser dark
local function lasers(rig: Rig, frame: Lasers?, colours: VenueColours.Colours, dt: number)
	EngineLaserPass.draw(rig.pass, rig.lasers, frame, rig.writers, colours, dt)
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

function StadiumRig.intentColours(rig: Rig, on: boolean)
	rig.intentColours = on
end

function StadiumRig.slotHeads(rig: Rig, on: boolean)
	local cap = rig.cap
	if rig.slotHeads and not on and cap ~= nil then
		StadiumHeadCap.reset(cap)
	end
	rig.slotHeads = on
end

function StadiumRig.rest(rig: Rig)
	refresh(rig)
	darkHeads(rig)
	landing(rig)
	for _, h in rig.heads do
		StadiumHeads.rest(h, rig.parts, rig.frames)
	end
	for _, l in rig.lasers do
		LaserFan.rest(rig.fan, l)
	end
	rig.headsLit = false
	EngineLaserPass.rested(rig.pass)
	local carried = rig.carried
	if carried ~= nil then
		carried.rest(rig.parts, rig.frames)
	end
	move(rig)
end

function StadiumRig.close(rig: Rig)
	local light = rig.landing
	if light ~= nil then
		rig.landing = nil
		LandingRig.destroy(light)
	end
	local cones = rig.cones
	if cones ~= nil then
		rig.cones = nil
		StadiumCones.close(cones, rig.heads)
	end
end

function StadiumRig.landingBase(rig: Rig, brightness: number?)
	local light = rig.landing
	if light ~= nil then
		LandingRig.setBase(light, brightness)
	end
end

function StadiumRig.counts(rig: Rig): (number, number)
	return rig.headCount, rig.laserCount
end

return table.freeze(StadiumRig)
