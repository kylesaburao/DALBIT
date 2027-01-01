--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence_door_client.luau kit studio/services/ReplicatedStorage/DalbitShared/ResidencePrivacyAudio.luau studio/services/ReplicatedStorage/DalbitShared/ResidenceDoorAudio.luau studio/services/ReplicatedStorage/DalbitShared/ResidenceDoorClient.client.luau
-- Run the client against fixed sensors and a manual clock. Count velocity
-- reads and root-to-sensor distances entirely in the fixture.
-- Real Kit graphs, with playback and asset readiness simulated locally.
local kitSource, privacySource, audioSource, source = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Kit = Mock.kit(kitSource)
local Door = require("../ResidenceDoor")
local Upper = require("../Residence93StructurePlan")
local Scope = require("../Scope")
local SayOnce = require("../SayOnce")
local axes = Mock.load("return {cf=CFrame.new, v=Vector3.new}", "Axes", {})
local cf, v = axes.cf, axes.v
local scale = Kit.DataCentre.MetresPerStud
local privacy = Mock.load(privacySource, "ResidencePrivacyAudio", {
	Kit = Kit,
	TowerSound = {
		-- The upper fixture is centred on the reading entrance.
		residence = function(point: Vector3)
			return point.X * scale, Upper.reading.v + point.Z * scale
		end,
	},
	Residence93StructurePlan = Upper,
})

local function signal()
	local listener: ((...unknown) -> ())? = nil
	return {
		Connect = function(_, f)
			assert(listener == nil, "duplicate connection")
			listener = f
			return {
				Disconnect = function()
					listener = nil
				end,
			}
		end,
		fire = function(...)
			assert(listener, "missing connection")(...)
		end,
		idle = function()
			return listener == nil
		end,
	}
end

local function portal(y: number, halfWidth: number, strokes: { number }?, parent: any?)
	local model, sensor = Mock.new("Model"), Mock.new("Part")
	model.PrimaryPart, model.Parent = sensor, if parent ~= nil then parent else Mock.workspace
	sensor.CFrame, sensor.Size, sensor.Parent = cf(0, y, 0), v(2 * halfWidth, 8, Door.Depth), model
	sensor.FindFirstAncestor = function(self, name)
		local node = self.Parent
		while node ~= nil and node.Name ~= name do
			node = node.Parent
		end
		return node
	end
	local first = nil
	local travels: { number } = if strokes ~= nil then strokes else { halfWidth }
	for _, travel in travels do
		local leaf = Mock.new("Model")
		leaf.PrimaryPart, leaf.Parent = Mock.new("Part"), model
		leaf:SetAttribute(Door.Closed, cf())
		leaf:SetAttribute(Door.Travel, travel)
		leaf.PivotTo = function(_, frame)
			leaf.WorldPivot = frame
		end
		if first == nil then
			first = leaf
		end
	end
	assert(first ~= nil, "portal fixture needs a leaf")
	return model, first
end

local reads, distances = 0, 0
local function player(y: number, z: number?, speed: number?)
	local position = setmetatable({ X = 0, Y = y, Z = z or 0 }, {
		__sub = function(a, b)
			distances += 1
			return v(a.X, a.Y, a.Z) - b
		end,
	})
	local root = setmetatable({ Position = position }, {
		__index = function(_, key)
			assert(key == "AssemblyLinearVelocity", `unexpected root property {key}`)
			reads += 1
			return v(0, 0, speed)
		end,
	})
	return { Character = { PrimaryPart = root } }
end

local halfWidth, wider = 2, 5 -- independent fixture apertures in studs
local upperY = 3 * Door.Wake
local lower, lowLeaf = portal(0, halfWidth)
local upper, highLeaf = portal(upperY, wider)
local added, removed, rendered, dead = signal(), signal(), signal(), signal()
local players, run = Mock.new("Players"), Mock.new("RunService")
local roster: { typeof(player(0)) } = {}
players.GetPlayers = function()
	return roster
end
run.RenderStepped, run.Parent, players.Parent = rendered, Mock.game, Mock.game
Mock.CollectionService.GetTagged = function(_, tag)
	assert(tag == Door.Tag, "only residence pocket doors participate")
	return { lower }
end
Mock.CollectionService.GetInstanceAddedSignal = function(_, tag)
	assert(tag == Door.Tag, "unexpected added tag")
	return added
end
Mock.CollectionService.GetInstanceRemovedSignal = function(_, tag)
	assert(tag == Door.Tag, "unexpected removed tag")
	return removed
end

local now, delayTime = 0, 0
local pending: (() -> ())? = nil
local function schedule(dt: number, f: () -> ())
	assert(pending == nil, "duplicate scan")
	pending, delayTime = f, dt
	return f
end
local prelude = [[
local fixture = require("./Fixture")
local task, os, script = fixture.task, fixture.os, fixture.script
-- The mock lacks translation by Vector3. Both test portals face along Z.
getmetatable(CFrame.new()).__add = function(c, d) return CFrame.new(c.Position + d) end
]]
Mock.load(prelude .. source, "ResidenceDoorClient", {
	ResidenceDoor = Door,
	Scope = Scope,
	SayOnce = SayOnce,
	ResidenceDoorAudio = Mock.load(audioSource, "ResidenceDoorAudio", {
		ResidencePrivacyAudio = privacy,
		ResidenceDoor = Door,
		Kit = Kit,
		Scope = Scope,
		SayOnce = SayOnce,
	}),
	Fixture = {
		script = { Destroying = dead },
		os = {
			clock = function()
				return now
			end,
		},
		task = {
			delay = schedule,
			defer = function(f)
				return schedule(0, f)
			end,
			cancel = function(f)
				assert(f == pending, "wrong scan cancelled")
				pending = nil
			end,
		},
	},
})

local function scan(interval: number, candidates: number, doors: number, ...: typeof(player(0)))
	local tick = assert(pending, "no scan scheduled")
	now += delayTime
	pending = nil
	roster = { ... }
	reads, distances = 0, 0
	tick()
	assert(delayTime == interval, `next scan after {delayTime}, expected {interval}`)
	assert(reads == candidates, `{reads} velocity reads for {candidates} candidates`)
	assert(distances == candidates * doors, `{distances} distance checks for {candidates} candidates and {doors} doors`)
end

local bottom, top = -Door.Wake - halfWidth, upperY + Door.Wake + wider
local below, above = player(bottom - 1), player(top + 1)
scan(Door.IdleScan, 0, 1, below, player(upperY))
scan(Door.Scan, 1, 1, player(bottom))
scan(Door.IdleScan, 1, 1, player(0, -bottom + 1))
added.fire(upper)
assert(delayTime == 0, "stream-in must wake immediately")
scan(Door.Scan, 1, 2, below, player(top), above)
scan(Door.Scan, 2, 2, player(bottom), above, player(top), below)
scan(Door.IdleScan, 0, 2, below, above)
assert(rendered.idle(), "wake range alone started motion")
print("PASS inclusive wake limits, mixed players and zero velocity or distance checks outside both doors")

-- A moving approach outside the throat starts opening. Filtering every
-- player on subsequent scans must still complete the stroke, hold and close.
scan(Door.Scan, 2, 2, player(0, Door.Depth), below, player(upperY, Door.Depth, -Door.Depth / Door.Open), above)
assert(not rendered.idle(), "missed approach")
for _ = 1, math.ceil(Door.Hold / Door.Scan) - 1 do
	scan(Door.Scan, 0, 2, below, above)
end
assert(highLeaf.WorldPivot.Position.X == wider and lowLeaf.WorldPivot.Position.X == 0, "incorrect hold")
scan(Door.IdleScan, 0, 2, below, above)
now += Door.Close
rendered.fire()
assert(highLeaf.WorldPivot.Position.X == 0 and rendered.idle(), "did not settle closed")
assert(#upper.PrimaryPart:GetChildren() == 0, "distant motion created local audio")
removed.fire(upper)
scan(Door.IdleScan, 0, 1, player(upperY))
removed.fire(lower)
assert(pending == nil, "scan after last stream-out")

-- All four assemblies are in one listener's range. A second avatar
-- crosses, turns back during closure, then leaves them to settle.
local lobby = Mock.new("Model")
lobby.Name, lobby.Parent = Kit.Residence.Lobby, Mock.workspace
local pair = portal(0, halfWidth, { -halfWidth, halfWidth })
local stack = portal(0, wider, { -wider, wider, -wider / 2, wider / 2 })
local heavy = portal(0, wider, { wider, -wider }, lobby)
local group = { lower, pair, stack, heavy }
local listener, walker = player(0, Door.Depth), player(0)
players.LocalPlayer = listener
for _, model in group do
	added.fire(model)
end
scan(Door.Scan, 1, #group, listener)
assert(rendered.idle(), "preparing audio started motion")

local function instrument(node: any)
	assert(not node.AutoPlay and not node.Looping, "no uncontrolled playback")
	assert(table.find(Kit.Settings.Groups.Effects, node.AssetKey), "outside the Effects slider")
	node.IsReady, node.IsPlaying, node.Plays, node.TimeLength = true, false, 0, 10
	node.Play = function()
		assert(node.IsReady and not node.IsPlaying, "late or duplicate start")
		node.IsPlaying = true
		node.Plays += 1
	end
	node.Stop = function()
		node.IsPlaying = false
	end
end
local function channel(model: any)
	local sensor = model.PrimaryPart
	local emitter = assert(sensor:FindFirstChild("AudioEmitter"))
	local filter = assert(emitter:FindFirstChild("AudioFilter"), "missing occlusion filter")
	local motor = assert(sensor:FindFirstChild("PocketMotor"))
	local catch = assert(sensor:FindFirstChild("PocketCatch"))
	assert(#sensor:GetChildren() == 3 and #emitter:GetChildren() == 2, "one spatial motor and catch per portal")
	assert(emitter.DistanceAttenuationBounds.Max == Kit.Sound.Doors.far, "lost door attenuation")
	assert(emitter.DistanceAttenuationBounds.Min > Kit.Seats.Distance, "no camera clearance at the prompt")
	assert(catch.PlaybackRegion.Max > 0, "missing catch transient")
	local connected = {}
	local output = assert(emitter:FindFirstChild("Wire"), "missing spatial path")
	assert(output.SourceInstance == filter and output.TargetInstance == emitter, "unfiltered door")
	for _, wire in filter:GetChildren() do
		assert(wire:IsA("Wire") and wire.TargetInstance == filter, "non-spatial output")
		connected[wire.SourceInstance] = true
	end
	for _, node in { motor, catch } do
		node.nominal = node.Volume
		assert(connected[node], "disconnected door effect")
		for key, asset in Kit.Sound.Assets do
			if node.Asset == "rbxassetid://" .. asset.id then
				node.AssetKey = key
			end
		end
		instrument(node)
	end
	return { motor = motor, catch = catch, emitter = emitter, filter = filter }
end
local light, paired, telescoping, corridor = channel(lower), channel(pair), channel(stack), channel(heavy)
local outputs = { light, paired, telescoping, corridor }
scan(Door.Scan, 2, #group, walker, listener)
now += Door.Open / 4
rendered.fire()
local stackPeak = telescoping.motor.Volume
local pairLevel = paired.motor.Volume
local openPitch = paired.motor.PlaybackSpeed
for _, out in outputs do
	assert(out.motor.Volume > out.motor.nominal, "foreground motor below the bare cabin recording")
end
assert(light.motor.PlaybackSpeed > openPitch and corridor.motor.PlaybackSpeed < openPitch, "mechanism pitch")
assert(light.motor.Volume < pairLevel and corridor.motor.Volume > pairLevel, "mechanism weight")
assert(corridor.catch.Asset ~= paired.catch.Asset, "heavy end stops")
now += Door.Open / 4
rendered.fire()
assert(telescoping.motor.Volume < stackPeak and paired.motor.Volume == pairLevel, "telescoping roller handoff")
for _, out in outputs do
	assert(out.motor.IsPlaying and out.motor.Plays == 1 and out.motor.Volume > 0 and out.catch.Plays == 0, "travel")
end
now += Door.Open
rendered.fire()
scan(Door.Scan, 1, #group, listener)
assert(rendered.idle(), "open hold")
local cushion = paired.catch.Volume
assert(light.catch.Volume < cushion and corridor.catch.Volume > cushion, "catch weight")
for _, out in outputs do
	assert(not out.motor.IsPlaying and out.catch.Plays == 1, "one open stop")
end
local world = Kit.folder(Mock.workspace, Kit.WorldRoots.Dalbit)
local wall = Kit.folder(world, Kit.Residence.Root)
local probes = 0
Mock.workspace.Raycast = function()
	probes += 1
	return { Instance = wall }
end
now += Door.Hold
scan(Door.Scan, 1, #group, listener)
local onScan = probes
now += Door.Close / 3
rendered.fire()
assert(onScan > 0 and onScan == probes, "door raycasts on render")
assert(
	paired.filter.Frequency == Kit.Sound.Muffle.Open.frequency and paired.motor.Volume < pairLevel * privacy.closed,
	"audible through wall"
)
world:Destroy()
assert(paired.motor.PlaybackSpeed < openPitch and not paired.catch.IsPlaying, "return drive")
scan(Door.Scan, 2, #group, listener, walker)
assert(paired.filter.Frequency == Kit.Sound.Muffle.Inside.frequency, "stale wall attenuation")
assert(paired.motor.PlaybackSpeed == openPitch, "reversed pitch")
for _, out in outputs do
	assert(out.motor.IsPlaying and out.motor.Plays == 2 and out.catch.Plays == 1, "reversal restarted or hit a stop")
end
now += Door.Open
rendered.fire()
now += Door.Hold
scan(Door.Scan, 1, #group, listener)
now += Door.Close
rendered.fire()
assert(rendered.idle() and paired.catch.Volume > cushion, "meeting stile impact")
for _, out in outputs do
	assert(not out.motor.IsPlaying and out.motor.Plays == 3 and out.catch.Plays == 3, "final stop")
end
print("PASS distinct light, paired, telescoping and corridor Effects, local travel, reversal and both stops")

-- Missed recordings cannot play on a later scan after the stroke ends.
light.motor.IsReady, light.catch.IsReady = false, false
scan(Door.Scan, 2, #group, listener, walker)
removed.fire(heavy)
assert(corridor.emitter.Parent == nil and corridor.motor.Parent == nil, "stream-out during travel")
now += Door.Open
rendered.fire()
light.motor.IsReady, light.catch.IsReady = true, true
scan(Door.Scan, 1, #group - 1, listener)
assert(light.motor.Plays == 3 and light.catch.Plays == 3, "stale sound after late load")
scan(Door.Scan, 1, #group - 1, walker)
for _, model in { lower, pair, stack } do
	assert(#model.PrimaryPart:GetChildren() == 0, "audible after listener exit")
	removed.fire(model)
end
print("PASS no stale door audio after late load, stream-out or local listener exit")

-- A private portal ignores even an occupant until the server command.
-- Live changes wake without a scan's delay. Streamed poses seek the clock.
local private, slab = portal(0, halfWidth)
private.Name = "UpperReading"
local changed = signal()
private.GetAttributeChangedSignal = function(_, key)
	assert(key == Door.Command, "wrong door signal")
	return changed
end
local epoch = 1000
Mock.workspace.GetServerTimeNow = function()
	return epoch + now
end
added.fire(private)
scan(Door.Scan, 1, 1, walker)
scan(Door.Scan, 1, 1, player(0, -Door.Depth, Door.Depth / Door.Open))
assert(rendered.idle() and slab.WorldPivot.Position.X == 0, "automatic private opening")
local server = Door.new()
local function command(requested: boolean, lag: number)
	Door.manual(server, epoch + now - lag, requested)
	private:SetAttribute(Door.Command, Door.command(server))
	changed.fire()
	assert(delayTime == 0, "waited for proximity to receive a private command")
	scan(Door.Scan, 1, 1, walker)
end
command(true, Door.Scan / 2)
assert(slab.WorldPivot.Position.X == 0, "late packet jumped the first frame")
now += Door.Scan / 2
rendered.fire()
assert(slab.WorldPivot.Position.X > 0 and slab.WorldPivot.Position.X < halfWidth * Door.Scan / (2 * Door.Open), "start")
now += Door.Hold
rendered.fire()
assert(slab.WorldPivot.Position.X == halfWidth and rendered.idle(), "private opening")
removed.fire(private)
assert(changed.idle(), "orphan command subscription")
added.fire(private)
scan(Door.Scan, 1, 1, walker)
assert(slab.WorldPivot.Position.X == halfWidth and rendered.idle(), "stream-in lost completed stroke")
command(false, 0)
removed.fire(private)
now += (server.finish - server.start) / 2
added.fire(private)
scan(Door.Scan, 1, 1, walker)
local midway = slab.WorldPivot.Position.X
assert(math.abs(midway - halfWidth / 2) <= Kit.Detail.JOINT_TOL, "late private closure")
command(true, 0)
assert(slab.WorldPivot.Position.X == midway, "jump at live reversal")
now += Door.Hold + Door.Scan
rendered.fire()
assert(slab.WorldPivot.Position.X == halfWidth and rendered.idle(), "reversal did not reopen")
command(false, 0)
now += Door.Hold
rendered.fire()
assert(slab.WorldPivot.Position.X == 0 and rendered.idle(), "held private door without server request")
removed.fire(private)
print("PASS manual private opening, obstruction reversal, seeking and no approach override")

-- A closed private leaf may be the first ray hit at the latch. Its own
-- sensor must remain audible on both sides, even in the upper study.
local floor = Kit.Residence.GroundY + Upper.level / scale
local y = floor + Upper.reading.height / (2 * scale)
local apartment = Kit.folder(Kit.folder(Mock.workspace, Kit.WorldRoots.Dalbit), Kit.Residence.Root)
local reading, leaf = portal(y, halfWidth, nil, apartment)
local sensor = reading.PrimaryPart
local core = leaf.PrimaryPart
core.Parent = leaf
local obstruction = core
Mock.workspace.Raycast = function()
	return { Instance = obstruction }
end
privacy.portal(sensor, 0)
local reach = Kit.Seats.Distance
local function hear(distance: number)
	return privacy.gain(v(0, y, distance), sensor.Position, sensor)
end
assert(hear(reach) == 1 and hear(-reach) == 1, "door muffled by own core or reading room")
local wallDistance = (Upper.decks.library[4] - Upper.reading.v) / scale
local atEdge = hear((reach + wallDistance) / 2)
assert(privacy.closed < atEdge and atEdge < 1, "abrupt gain drop after leaving prompt range")
local inside = v(0, y, reach)
assert(privacy.gain(inside, sensor.Position, nil) < privacy.closed, "study now hears other service sounds")
obstruction = apartment
assert(hear(reach) == privacy.closed and hear(-reach) == privacy.closed, "ignored separate partition")
obstruction = Mock.new("Part")
obstruction.Parent = reading
assert(hear(reach) == privacy.closed, "ignored fixed wall beside the door")
privacy.portal(sensor, nil)
apartment.Parent:Destroy()
print("PASS both approaches at the upper study, solid catch, study hush and separate wall isolation")

added.fire(upper)
players.LocalPlayer = player(upperY, Door.Depth)
scan(Door.Scan, 1, 1, player(0), players.LocalPlayer)
local final = channel(upper)
scan(Door.Scan, 2, 1, players.LocalPlayer, player(upperY))
dead.fire()
assert(final.motor.Parent == nil and final.catch.Parent == nil and final.emitter.Parent == nil, "orphan door sound")
assert(pending == nil and rendered.idle() and added.idle() and removed.idle(), "client cleanup")
print("PASS approach, hold and closure with no candidates, stream-out, re-entry and cleanup")
