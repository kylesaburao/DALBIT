--!strict
-- The stadium's five rings on the ride (brief 46 item 77): RigStadium's parts, thin Roblox glue over RingRipple's maths. Each
-- frame it works out every ring's drop from the song position, and queues each ring part's frame into StadiumRig's one
-- BulkMoveTo (RingRipple.Carry; StadiumRig.carry hands the drops to its heads and lasers). Nothing replicates: the server's
-- parts stay at the built height.
-- What moves, each part picked as it streams in and out, through the session's RigWatch over the rig and a RigWatch of its own
-- over the rig's Frame (a model beside the rig, whose chunks stream on their own):
--   - riders, lowered with their ring. In the rig: every part of a fixture model whose plan row's Mount is a ring's Id (heads,
--     lasers, LED bars and LED strips; never by Group or folder, since the PA's speakers are in the ring group, mounted on
--     their hangers), but for a head's Pan and Tilt parts, which StadiumHeads moves. In the Frame: every part whose
--     StadiumRigNames.PartAttr.SourceObjectId is a ring's Id (ring steel and underside lines);
--   - hangers (ComponentType Component.PrimaryHanger or RingHanger): the lower end follows the ring whose band holds it, the
--     upper stays, so the part stretches. Saddles have their own ComponentType and stay still;
--   - cross members (Component.Cross): each end follows the ring whose band holds it, so it slants and stretches between them;
--   - PA carriers (Component.PaCarrier): the inner end rides the ring whose band holds it, the outer stays at the still PA
--     hanger, so the bar slants. A member's ends come from its built frame and Size.X, its long axis (SeoulShowPlan has no
--     such rows). A hanger, member or carrier with no ring at an end that needs one stays still, warned once;
--   PA rams (Component.PaRamRingBracket, PaRamSleeve, PaRamRod; a build without them runs the same, as the ride only picks what
--     stands): the ring bracket rides as a rider. Sleeve and rod lie on the line from the fixed pin to the ring pin, which
--     turns and lengthens as the ring falls, and keep their sizes: the sleeve, its -X end the fixed pin, turns about it; the
--     rod, its +X end the ring pin, falls with the ring and turns about that pin, so it slides. Each reads the pins' rest
--     distance from PartAttr.PaRamSpan and its ring from PartAttr.PaRamRing, so it needs no other part. One without them
--     stays still, warned once.
-- PA hangers and modules, the rams' fixed brackets, roof steel, columns and sensors stay still.
-- Streaming: each part's built frame and size are held per instance in weak-keyed tables and never read again while held, and
-- a part leaving goes back to them at once, so one that returns stands at its built frame, as StadiumHeads and LaserFan take a
-- new part to. A part's ring is marked to write again when one arrives, so it joins its ring on the next frame.
--   StadiumRings.new(deps) -> Rings
--     deps.venueId the venue, deps.rig the rig model, deps.plan the venue's plan (Production.Rings and .Fixtures), deps.values
--     Kit's Ripple (RingRipple.Values), deps.floorY the floor's world height, deps.source the venue's shared beat, which
--     may yield (ClubBeatPlace.source; called once on a spawned thread, the rings holding at the top until it answers, warned
--     once if it fails), deps.watch the session's RigWatch over the rig, deps.scope takes the waits and connections, deps.warn
--     Roblox's warn
--   StadiumRings.step(r, track, pos, calm, dt)
--     this frame's drops, in r.carry.drops by plan ring: RingRipple.drops at the music's position, each track's curve built
--     once in memory (one that can't be built warned once and held at the top); all 0 with calm (the player's reduce motion).
--     The shown drop eases toward that at values.SlewMax (RingRipple.slew), so only a seek or a skip ever meets the cap, and
--     lands at once on the first step after a start or a rest, so a late joiner stands where everyone does
--   r.carry: RingRipple.Carry
--     for StadiumRig.carry. queue appends the frames of each ring whose drop moved, and writes the Sizes of hangers and
--     members. rest takes every drop to 0, each part back at its built frame and size
--   StadiumRings.counts(r) -> Counts
--     the parts held now: riders, hangers, members, carriers and rams (each ram's sleeve and rod)
-- Allocation per frame: the moved parts' frames. State: each record's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.StadiumRings. Mirror of studio/club/client/StadiumRings.luau.
-- Test: studio/club/tests/stadium_render_rings.luau.
local ClubBeat = require("./ClubBeat")
local ClubWarn = require("./ClubWarn")
local RigWatch = require("./RigWatch")
local RingRipple = require("./RingRipple")
local RoomTypes = require("./Show/RoomTypes")
local StadiumRigNames = require("./StadiumRigNames")
local BuildNames = require("../DalbitShared/BuildNames")
local Scope = require("../DalbitShared/Scope")

local MODULE = "StadiumRings"
local PA = StadiumRigNames.PartAttr
local C = StadiumRigNames.Component
local R = BuildNames.Rig
local WORLD_UP = Vector3.new(0, 1, 0)
-- a drop no ring has, so a ring writes on the frame after a part arrives while it's lowered
local NO_DROP = -1

-- the plan fields this reads (the venue's SeoulShowPlan)
export type Plan = {
	Production: {
		Rings: { RingRipple.Ring & { Centre: { x: number, y: number } } },
		Fixtures: { { BindingKey: string, Mount: string } },
	},
}
export type Deps = {
	venueId: string,
	rig: Model,
	plan: Plan,
	values: RingRipple.Values,
	floorY: number,
	source: (venue: string) -> ClubBeat.Source,
	watch: RigWatch.Watch,
	scope: Scope.Scope,
	warn: (message: string) -> (),
}
export type Counts = { riders: number, hangers: number, members: number, carriers: number, rams: number }

-- a part lowered with its ring, its place in its ring's list
type Rider = { part: BasePart, rest: CFrame, ring: number, at: number }
-- a part stretched between its two ends' rings (nil: that end stays): ends A at its -X and B at its +X
type Member = {
	part: BasePart,
	rest: CFrame,
	size: Vector3,
	ringA: number?,
	ringB: number?,
	upX: number,
	upY: number,
	upZ: number,
	dropA: number,
	dropB: number,
}
-- a PA ram's sleeve or rod: pin its rest frame at its pin, arm the pin to its centre, rides whether the pin falls with the ring
-- (the rod), span the pins' rest distance, up the world's up in its own space, fall the drop it last took
type Ram = {
	part: BasePart,
	rest: CFrame,
	pin: CFrame,
	arm: CFrame,
	ring: number,
	rides: boolean,
	span: number,
	upX: number,
	upY: number,
	upZ: number,
	fall: number,
}
export type Rings = {
	deps: Deps,
	carry: RingRipple.Carry,
	source: ClubBeat.Source?,
	order: { number },
	targets: { number },
	-- each track's curve, and the tracks whose can't be built
	curves: { [string]: RingRipple.Curve },
	failed: { [string]: boolean },
	sample: RoomTypes.BeatSample,
	-- whether the next step lands at once
	fresh: boolean,
	-- each ring's riders and the drop they last took
	rows: { { Rider } },
	written: { number },
	riders: { [BasePart]: Rider },
	members: { [BasePart]: Member },
	rams: { [BasePart]: Ram },
	-- built frames and sizes per instance
	rests: { [BasePart]: CFrame },
	sizes: { [BasePart]: Vector3 },
	warnOnce: ClubWarn.Warner,
}

local StadiumRings = {}

-- the ring of the fixture model a part belongs to (nil: none), and whether it stands in the head's Pan
local function fixtureRing(r: Rings, part: BasePart): (number?, boolean)
	local rig = r.deps.rig
	local ringOf = r.carry.ringOf
	local x: Instance? = part.Parent
	local inPan = false
	while x ~= nil and x ~= rig do
		inPan = inPan or x.Name == R.Pan
		local ring = ringOf[x.Name]
		if ring ~= nil then
			return ring, inPan
		end
		x = x.Parent
	end
	return nil, inPan
end

local function addRider(r: Rings, part: BasePart, ring: number)
	if r.riders[part] ~= nil then
		return
	end
	local row = r.rows[ring]
	local rider: Rider = { part = part, rest = r.rests[part], ring = ring, at = #row + 1 }
	row[rider.at] = rider
	r.riders[part] = rider
	if r.carry.drops[ring] ~= 0 then
		r.written[ring] = NO_DROP
	end
end

local function dropRider(r: Rings, part: BasePart)
	local rider = r.riders[part]
	if rider == nil then
		return
	end
	r.riders[part] = nil
	local row = r.rows[rider.ring]
	local last = row[#row]
	row[rider.at], last.at = last, rider.at
	row[#row] = nil
end

-- a built part's frame and size, the first seen for this instance
local function held(r: Rings, part: BasePart)
	local found: CFrame? = r.rests[part]
	if found == nil then
		r.rests[part], r.sizes[part] = part.CFrame, part.Size
	end
end

-- the plan ring whose band holds the world point, or nil
local function ringOfPoint(r: Rings, point: Vector3): number?
	local rings = r.deps.plan.Production.Rings
	local centre = rings[1].Centre
	local dx, dy = point.X - centre.x, -point.Z - centre.y
	return RingRipple.ringAt(rings, math.sqrt(dx * dx + dy * dy))
end

-- a hanger, cross member or carrier on its rings; a hanger's upper end stays whatever band it stands over
local function addMember(r: Rings, part: BasePart, hanger: boolean)
	if r.members[part] ~= nil then
		return
	end
	local rest, size = r.rests[part], r.sizes[part]
	local half = rest.RightVector * (size.X / 2)
	local a, b = rest.Position - half, rest.Position + half
	local ringA, ringB = ringOfPoint(r, a), ringOfPoint(r, b)
	if hanger then
		if a.Y > b.Y then
			ringA = nil
		else
			ringB = nil
		end
	end
	if ringA == nil and ringB == nil then
		r.warnOnce("a ring member with no ring at either end stays still", part.Name)
		return
	end
	local up = rest:VectorToObjectSpace(WORLD_UP)
	r.members[part] = {
		part = part,
		rest = rest,
		size = size,
		ringA = ringA,
		ringB = ringB,
		upX = up.X,
		upY = up.Y,
		upZ = up.Z,
		dropA = 0,
		dropB = 0,
	}
end

-- a PA ram's sleeve or rod on its ring (see the header)
local function addRam(r: Rings, part: BasePart, ring: number, rides: boolean)
	if r.rams[part] ~= nil then
		return
	end
	local span = part:GetAttribute(PA.PaRamSpan)
	if type(span) ~= "number" then
		r.warnOnce("a PA ram part with no span stays still", part.Name)
		return
	end
	local rest = r.rests[part]
	local half = r.sizes[part].X / 2
	local reach = if rides then half else -half
	local up = rest:VectorToObjectSpace(WORLD_UP)
	r.rams[part] = {
		part = part,
		rest = rest,
		pin = rest * CFrame.new(reach, 0, 0),
		arm = CFrame.new(-reach, 0, 0),
		ring = ring,
		rides = rides,
		span = span,
		upX = up.X,
		upY = up.Y,
		upZ = up.Z,
		fall = 0,
	}
end

-- a PA ram's ring bracket, sleeve or rod, by its ring's id
local function takeRam(r: Rings, ringIds: { [string]: number }, part: BasePart, kind: unknown)
	local id = part:GetAttribute(PA.PaRamRing)
	local ring = if type(id) == "string" then ringIds[id] else nil
	if ring == nil then
		r.warnOnce("a PA ram part with no ring stays still", part.Name)
		return
	end
	held(r, part)
	if kind == C.PaRamRingBracket then
		addRider(r, part, ring)
	else
		addRam(r, part, ring, kind == C.PaRamRod)
	end
end

-- a part of the rig: a rider of its fixture's ring, or a head's moving part, its built frame held all the same
local function takeRig(r: Rings, inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local ring, inPan = fixtureRing(r, inst)
	if ring ~= nil then
		held(r, inst)
		if not inPan then
			addRider(r, inst, ring)
		end
	end
end

-- a part of the Frame, picked by its attributes
local function takeFrame(r: Rings, ringIds: { [string]: number }, inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local id, kind = inst:GetAttribute(PA.SourceObjectId), inst:GetAttribute(PA.ComponentType)
	local ring = if type(id) == "string" then ringIds[id] else nil
	if ring ~= nil then
		held(r, inst)
		addRider(r, inst, ring)
	elseif kind == C.PrimaryHanger or kind == C.RingHanger then
		held(r, inst)
		addMember(r, inst, true)
	elseif kind == C.Cross or kind == C.PaCarrier then
		held(r, inst)
		addMember(r, inst, false)
	elseif kind == C.PaRamRingBracket or kind == C.PaRamSleeve or kind == C.PaRamRod then
		takeRam(r, ringIds, inst, kind)
	end
end

-- a part leaving: off its lists and back at its built frame and size
local function drop(r: Rings, inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local rest: CFrame? = r.rests[inst]
	if rest == nil then
		return
	end
	dropRider(r, inst)
	if r.members[inst] ~= nil then
		r.members[inst] = nil
		inst.Size = r.sizes[inst]
	end
	r.rams[inst] = nil
	inst.CFrame = rest
end

-- the Frame's parts on the ride (StadiumStrips reads the same Frame for its lines, through its own watch)
local function watchFrame(r: Rings, ringIds: { [string]: number })
	local deps = r.deps
	local home = deps.rig.Parent
	if home == nil then
		r.warnOnce("the rig has no section, so no Frame; the ring steel, hangers and members stay still", deps.venueId)
		return
	end
	RigWatch.whenChild(deps.scope, home, StadiumRigNames.FrameModel, function(frame: Instance)
		RigWatch.add(RigWatch.new(frame, deps.scope), function(d: Instance)
			takeFrame(r, ringIds, d)
		end, function(d: Instance)
			drop(r, d)
		end)
	end)
end

-- the queue's frames for each ring whose drop moved
local function queueRiders(r: Rings, parts: { BasePart }, frames: { CFrame })
	local drops = r.carry.drops
	for ring, row in r.rows do
		local d = drops[ring]
		if d ~= r.written[ring] then
			r.written[ring] = d
			local shift = CFrame.new(0, -d, 0)
			for _, rider in row do
				table.insert(parts, rider.part)
				table.insert(frames, shift * rider.rest)
			end
		end
	end
end

-- the queue's frames and Sizes for each member whose ends moved
local function queueMembers(r: Rings, parts: { BasePart }, frames: { CFrame })
	local drops = r.carry.drops
	for part, m in r.members do
		local ringA, ringB = m.ringA, m.ringB
		local a = if ringA ~= nil then drops[ringA] else 0
		local b = if ringB ~= nil then drops[ringB] else 0
		if a ~= m.dropA or b ~= m.dropB then
			m.dropA, m.dropB = a, b
			local length, turnZ, turnY = RingRipple.member(m.size.X, m.upX, m.upY, m.upZ, a, b)
			part.Size = Vector3.new(length, m.size.Y, m.size.Z)
			table.insert(parts, part)
			table.insert(
				frames,
				CFrame.new(0, -(a + b) / 2, 0) * m.rest * CFrame.Angles(0, 0, turnZ) * CFrame.Angles(0, turnY, 0)
			)
		end
	end
end

-- the queue's frames for each ram part whose ring moved; at 0 its built frame, exactly
local function queueRams(r: Rings, parts: { BasePart }, frames: { CFrame })
	local drops = r.carry.drops
	for part, m in r.rams do
		local d = drops[m.ring]
		if d ~= m.fall then
			m.fall = d
			local frame = m.rest
			if d ~= 0 then
				local _, turnZ, turnY = RingRipple.member(m.span, m.upX, m.upY, m.upZ, 0, d)
				local turned = m.pin * CFrame.Angles(0, 0, turnZ) * CFrame.Angles(0, turnY, 0) * m.arm
				frame = if m.rides then CFrame.new(0, -d, 0) * turned else turned
			end
			table.insert(parts, part)
			table.insert(frames, frame)
		end
	end
end

-- the plan rings' Ids, and each fixture key's plan ring by its Mount
local function ringMaps(plan: Plan): ({ [string]: number }, { [string]: number })
	local ringIds: { [string]: number } = {}
	for p, ring in plan.Production.Rings do
		ringIds[ring.Id] = p
	end
	local ringOf: { [string]: number } = {}
	for _, row in plan.Production.Fixtures do
		local ring = ringIds[row.Mount]
		if ring ~= nil then
			ringOf[row.BindingKey] = ring
		end
	end
	return ringIds, ringOf
end

-- a table's keys no longer keep an instance alive
local function weaken<V>(t: { [BasePart]: V })
	setmetatable(t, { __mode = "k" })
end

function StadiumRings.new(deps: Deps): Rings
	local rings = deps.plan.Production.Rings
	local ringIds, ringOf = ringMaps(deps.plan)
	local drops: { number } = table.create(#rings, 0)
	local rows: { { Rider } } = table.create(#rings)
	local written: { number } = table.create(#rings, 0)
	for p in rings do
		rows[p] = {}
	end
	local rests: { [BasePart]: CFrame } = {}
	local sizes: { [BasePart]: Vector3 } = {}
	weaken(rests)
	weaken(sizes)
	local r: Rings
	local function queue(parts: { BasePart }, frames: { CFrame })
		queueRiders(r, parts, frames)
		queueMembers(r, parts, frames)
		queueRams(r, parts, frames)
	end
	r = {
		deps = deps,
		carry = {
			drops = drops,
			ringOf = ringOf,
			floorY = deps.floorY,
			queue = queue,
			rest = function(parts: { BasePart }, frames: { CFrame })
				for p in drops do
					drops[p] = 0
				end
				r.fresh = true
				queue(parts, frames)
			end,
		},
		source = nil,
		order = RingRipple.order(rings),
		targets = table.create(#rings, 0),
		curves = {},
		failed = {},
		sample = ClubBeat.newSample(),
		fresh = true,
		rows = rows,
		written = written,
		riders = {},
		members = {},
		rams = {},
		rests = rests,
		sizes = sizes,
		warnOnce = ClubWarn.new(MODULE, deps.warn),
	}
	RigWatch.add(deps.watch, function(d: Instance)
		takeRig(r, d)
	end, function(d: Instance)
		drop(r, d)
	end)
	watchFrame(r, ringIds)
	task.spawn(function()
		local ok, source = pcall(deps.source, deps.venueId)
		if ok then
			r.source = source
		else
			r.warnOnce("no shared beat, so the rings hold at the top", tostring(source))
		end
	end)
	return r
end

-- the track's curve, built once; nil, warned once, while it can't be
local function curveFor(r: Rings, key: string?): RingRipple.Curve?
	local source = r.source
	if key == nil or source == nil then
		return nil
	end
	local found: RingRipple.Curve? = r.curves[key]
	if found ~= nil or r.failed[key] ~= nil then
		return found
	end
	local track, why = source:track(key)
	local curve, reason = nil, why
	if track ~= nil then
		curve, reason = RingRipple.curveOf(track, r.deps.values)
	end
	if curve ~= nil then
		r.curves[key] = curve
	else
		r.failed[key] = true
		r.warnOnce("a track with no beat grid holds the rings at the top", key .. ": " .. tostring(reason))
	end
	return curve
end

function StadiumRings.step(r: Rings, track: string?, pos: number, calm: boolean, dt: number)
	local values = r.deps.values
	local drops = r.carry.drops
	local curve = if calm then nil else curveFor(r, track)
	RingRipple.drops(curve, pos, r.sample, r.order, values, r.targets)
	local most = if r.fresh then values.Travel else values.SlewMax * dt
	for p, target in r.targets do
		drops[p] = RingRipple.slew(drops[p], target, most, values.DropStep)
	end
	r.fresh = false
end

function StadiumRings.counts(r: Rings): Counts
	local riders, hangers, members, carriers = 0, 0, 0, 0
	for _ in r.riders do
		riders += 1
	end
	for part in r.members do
		local kind = part:GetAttribute(PA.ComponentType)
		hangers += if kind == C.PrimaryHanger or kind == C.RingHanger then 1 else 0
		members += if kind == C.Cross then 1 else 0
		carriers += if kind == C.PaCarrier then 1 else 0
	end
	local rams = 0
	for _ in r.rams do
		rams += 1
	end
	return { riders = riders, hangers = hangers, members = members, carriers = carriers, rams = rams }
end

return table.freeze(StadiumRings)
