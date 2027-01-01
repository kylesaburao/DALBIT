--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitShared/tests/residence_ambience.luau kit \
--     studio/services/ReplicatedStorage/DalbitShared/TowerSound.luau \
--     studio/services/ReplicatedStorage/DalbitShared/ResidencePrivacyAudio.luau \
--     studio/services/ReplicatedStorage/DalbitShared/ResidenceAmbience.luau \
--     studio/services/ReplicatedStorage/DalbitShared/ResidenceMediaClient.client.luau
-- Exercise the actual client tag scan, local sound graph, stream lifetime
-- and room rules. The fake service completes each tween in one step.
local kitSrc, towerSrc, privacySrc, ambienceSrc, clientSrc = ...
local Mock = require("../../../../context/tests/seoul_mock")
local Kit = Mock.kit(kitSrc)
local N = require("../Residence93Names")
local A, R = N.Attr, N.Room
local Plan = require("../Residence93Plan")
local Upper = require("../Residence93StructurePlan")
local Frame = require("../BuildingFrame")
local Scope = require("../Scope")
local Rules = require("../ResidenceAmbienceRules")
local Cleaner = require("../ResidenceVacuum")
local axis = Mock.load("return {cf=CFrame.new, turn=CFrame.Angles, v=Vector3.new}", "Axes", {})
local clock, step = 0, Kit.Sound.Rooms.interval
local origin, home, scale = Kit.GroundHall, Kit.Residence, Kit.DataCentre.MetresPerStud
local tower = Mock.load(towerSrc, "TowerSound", {
	Kit = Kit,
	BuildingFrame = Frame,
	ResidenceLayout = require("../ResidenceLayout"),
	ResidenceRooms = require("../ResidenceRooms"),
	DataCentreLayout = require("../DataCentreLayout"),
})
local function signal()
	local event: any = {}
	event.Connect = function(_, callback)
		assert(event.fire == nil, "duplicate connection")
		event.fire = callback
		return {
			Disconnect = function()
				event.fire = nil
			end,
		}
	end
	return event
end

local function instance(class: string, parent: any, name: string?)
	local p = Mock.new(class)
	p.Name = name or class
	p.Parent = parent
	return p
end

local function point(u: number, v: number, h: number)
	local x, _, z = Frame.plateVectorToWorld(origin, u / scale, v / scale, 0)
	return axis.v(origin.siteX + x, home.GroundY + h / scale, -origin.siteY + z)
end
local body = instance("Model", Mock.workspace)
local root = instance("Part", body)
local head = instance("Part", body, Kit.Food.Hand.Head)
body.PrimaryPart = root
local players = instance("Players", Mock.game)
players.LocalPlayer = { Character = body }
local world = instance("Folder", Mock.workspace, Kit.WorldRoots.Dalbit)
local flat = instance("Model", world, home.Root)
local tween = instance("TweenService", Mock.game)
tween.Create = function(_, player, duration, goal)
	assert(duration == step and goal.Volume >= 0, "room fade")
	return {
		Play = function()
			player.Volume = goal.Volume
		end,
	}
end
Mock.workspace.GetServerTimeNow = function()
	return clock
end
local privacy =
	Mock.load(privacySrc, "ResidencePrivacyAudio", { Kit = Kit, TowerSound = tower, Residence93StructurePlan = Upper })
local blocked = false
Mock.workspace.Raycast = function(_, _, _, params)
	assert(params.RespectCanCollide and params.FilterDescendantsInstances[1] == flat, "wrong apartment")
	return if blocked then { Instance = flat } else nil
end
local ambience = Mock.load(ambienceSrc, "ResidenceAmbience", {
	ResidencePrivacyAudio = privacy,
	ResidenceVacuum = Cleaner,
	Kit = Kit,
	Scope = Scope,
	SayOnce = require("../SayOnce"),
	Residence93Names = N,
	TowerSound = tower,
	ResidenceAmbienceRules = Rules,
	["../DalbitSound/RoomTween"] = require("../../../../sound/client/RoomTween"),
})
local function surface(room: string, cx: number, cy: number, w: number, d: number, h: number)
	local p = instance("Part", flat)
	p.Size = axis.v(w / scale, scale, d / scale)
	p.CFrame = axis.cf(point(cx, cy, h)) * axis.turn(0, Frame.yawRadians(origin), 0)
	p:SetAttribute(A.Room, room)
	p:SetAttribute(A.Volume, 1)
	return p
end
local function basin(b: Upper.Basin)
	return surface(R.Spa, (b.u0 + b.u1) / 2, (b.v0 + b.v1) / 2, b.u1 - b.u0, b.v1 - b.v0, b.water)
end
local rooms, pools = Plan.rooms, Upper.basins
local function centre(r: Plan.Room)
	return (r.u0 + r.u1) / 2, (r.v0 + r.v1) / 2
end
local gu, gv = centre(rooms.Garden)
local garden = surface(R.Garden, gu, gv, 2, 1, 0)
local lap, hot, plunge = basin(pools.lap), basin(pools.hot), basin(pools.plunge)
local westU = (rooms.Plant.u1 + Plan.westWalk) / 2
local rill = surface(R.West, westU, gv, 1, 2, 0)
local bath = surface(R.PrimaryBath, gu, gv, 1, 2, 0)
local surfaces = { lap, hot, plunge, garden, rill, bath }
local added: { [string]: any } = {}
local removed: { [string]: any } = {}
Mock.CollectionService.GetTagged = function(_, tag)
	return if tag == N.Tag.Water then surfaces else {}
end
Mock.CollectionService.GetInstanceAddedSignal = function(_, tag)
	added[tag] = signal()
	return added[tag]
end
Mock.CollectionService.GetInstanceRemovedSignal = function(_, tag)
	removed[tag] = signal()
	return removed[tag]
end
local dead = signal()
local pending: (() -> ())? = nil
local function defer(f: () -> ())
	assert(pending == nil, "multiple media scans")
	pending = f
	return f
end

local prelude = [[
local fixture = require("./Fixture")
local task, script = fixture.task, fixture.script
local TweenInfo = { new = function(duration) return duration end }
]]
local function idle()
	return {
		new = function()
			return { home = function() end, update = function() end }
		end,
	}
end
Mock.load(prelude .. clientSrc, "ResidenceMediaClient", {
	Kit = Kit,
	Scope = Scope,
	Residence93Names = N,
	ResidenceAmbience = ambience,
	ResidenceMediaDisplays = idle(),
	ResidenceMediaMirror = idle(),
	ResidenceMediaAudio = idle(),
	Fixture = {
		script = { Destroying = dead },
		task = {
			defer = defer,
			delay = function(time, f)
				assert(time == step, "unexpected media interval")
				return defer(f)
			end,
			cancel = function(f)
				assert(f == pending, "wrong scan")
				pending = nil
			end,
		},
	},
})

local PLAYER, EMITTER, DEVICE, WIRE = "AudioPlayer", "AudioEmitter", "AudioDeviceOutput", "Wire"
local function tick()
	local run = assert(pending, "no next scan")
	pending = nil
	clock += step
	run()
end
local function visit(u: number, v: number, h: number?)
	root.Position, head.Position = point(u, v, h or 1), point(u, v, h or 1) + axis.v(0, 1, 0)
	tick()
	for _, p in flat:GetChildren() do
		if p:IsA(PLAYER) and not p.IsReady then
			assert(p.Looping and p.Volume == 0, "audible before ready")
			p.IsReady = true
			p.Play = function()
				assert(not p.IsPlaying, "restarted active loop")
				p.IsPlaying = true
			end
		end
	end
	tick()
end
local function channel(key: string, output: string): (any, any)
	local p = assert(flat:FindFirstChild(key), "missing " .. key)
	local wire = assert(p:FindFirstChild(WIRE), "missing path to mixer")
	assert(p.Asset == "rbxassetid://" .. Kit.Sound.Assets[key].id and p.IsPlaying, "wrong take")
	for _, keys in Kit.Settings.Groups do
		assert(table.find(keys, key) == nil, "ambient player bypasses Ambience slider")
	end
	assert(wire.SourceInstance == p, "invalid route")
	if wire.TargetInstance:IsA("AudioFilter") then
		local filter = wire.TargetInstance
		wire = assert(filter:FindFirstChild(WIRE), "unwired filter")
		assert(wire.SourceInstance == filter, "filter bypass")
	end
	assert(wire.TargetInstance:IsA(output), "invalid output")
	assert(p.Volume > 0 and p.Volume < Kit.Sound.Assets[key].volume, "unattenuated or silent")
	return p, wire.TargetInstance.Parent
end
local function count(): number
	local n = 0
	for _, child in flat:GetChildren() do
		if child:IsA(PLAYER) then
			n += 1
		end
	end
	return n
end
local AIR, FAN, POOL, TRAY = "UmbraTone", "LobbyHum", "Water", "GardenWater"
visit(0, 0, home.Arrival)
local air = channel(AIR, DEVICE)
visit(centre(rooms.Laundry))
assert(count() == 1 and channel(AIR, DEVICE) == air, "laundry should wait for the appliance")
visit(centre(rooms.Plant))
assert(channel(FAN, DEVICE).Volume > air.Volume and count() == 2, "local plant ventilation")
visit(westU, gv)
local _, small = channel(TRAY, EMITTER)
assert(count() == 2 and small.Parent == rill and channel(AIR, DEVICE) == air, "rill and continuous tone")
visit(gu, gv)
local fountain, edge = channel(TRAY, EMITTER)
assert(edge.Parent == garden and count() == 2 and channel(AIR, DEVICE) == air, "garden alone")
local full = fountain.Volume
local filter = assert(fountain:FindFirstChild("AudioFilter"), "fountain filter")
local sensor = instance("Part", flat)
sensor.Size = axis.v(6, 9, 5)
sensor.CFrame = axis.cf(point(gu, gv + 2, 1)) * axis.turn(0, Frame.yawRadians(origin), 0)
privacy.portal(sensor, 0)
visit(gu, gv + 3)
local closed = fountain.Volume
assert(closed > 0 and closed < full and filter.Frequency == Kit.Sound.Muffle.Open.frequency, "shut pocket")
privacy.portal(sensor, 0.5)
tick()
assert(fountain.Volume > closed and fountain.Volume < full, "partial opening")
assert(
	filter.Frequency > Kit.Sound.Muffle.Open.frequency and filter.Frequency < Kit.Sound.Muffle.Inside.frequency,
	"partial tone"
)
privacy.portal(sensor, 1)
tick()
assert(fountain.Volume == full and filter.Frequency == Kit.Sound.Muffle.Inside.frequency, "open pocket")
privacy.portal(sensor, 0)
blocked = true
tick()
assert(fountain.Volume == closed, "static wall")
blocked = false
privacy.portal(sensor, nil)
tick()
assert(fountain.Volume == full and channel(TRAY, EMITTER) == fountain, "stale portal or restarted stream")
local study = point(0, (Upper.study[2] + Upper.study[4]) / 2, Upper.level + 1)
local landing = point(0, Upper.decks.library[2] + Upper.guard, Upper.level + 1)
assert(
	privacy.doorway(study, study, nil) < privacy.closed and privacy.doorway(landing, landing, nil) == 1,
	"reading hush"
)
garden:SetAttribute(A.Volume, 0.5)
tick()
assert(fountain.Volume == full / 2, "server volume lost")
garden:SetAttribute(A.Volume, 0)
visit(gu, gv)
assert(count() == 1 and fountain.Parent == nil and edge.Parent == nil, "muted water retained")
garden:SetAttribute(A.Volume, 1)
visit(gu, gv)
local _, arrived = channel(TRAY, EMITTER)
removed[N.Tag.Water].fire(garden)
assert(arrived.Parent == nil and count() == 1, "stream-out")
added[N.Tag.Water].fire(garden)
garden:SetAttribute(A.Volume, nil)
visit(gu, gv)
assert(count() == 1, "unpublished room gain")
garden:SetAttribute(A.Volume, 1)
visit(gu, gv)
assert(channel(TRAY, EMITTER) ~= fountain and count() == 2, "stream-in")
print("PASS continuous room tone, separate plant and rill, garden volume, streaming and Ambience grouping")

local b = pools.lap
local mid = (b.v0 + b.v1) / 2
visit(b.u0, mid)
local water, anchor = channel(POOL, EMITTER)
assert(anchor.Parent == lap and anchor.Position.X < 0, "lap pool start")
visit(b.u1, mid)
assert(channel(POOL, EMITTER) == water and anchor.Position.X > 0, "lost long pool end")
visit(pools.hot.u0, pools.hot.v0)
assert(anchor.Parent == hot and channel(POOL, EMITTER) == water and count() == 2, "hot pool handover")
visit(pools.plunge.u1, pools.plunge.v1)
assert(anchor.Parent == plunge and count() == 2, "stacked adjacent basins")
local bathLevel = water.Volume
blocked = true
visit(centre(rooms.Sauna))
assert(water.Volume < bathLevel, "unmuffled water beyond sauna wall")
blocked = false
print("PASS one spatial stream through both lap ends, hot tub and plunge, muffled beyond sauna wall")

local machine = instance("Model", Mock.workspace)
local chassis = instance("Part", machine)
chassis.CFrame = axis.cf(point(0, 0, 0))
chassis.Size = axis.v(1, 1, 1)
added[Cleaner.Tag].fire(machine)
visit(0, 0)
assert(count() == 1, "parked motor")
machine:SetAttribute(Cleaner.Running, true)
visit(0, 0)
local motor, mount = channel(FAN, EMITTER)
local active = motor.Volume
assert(mount.Parent == chassis, "detached motor")
blocked = true
tick()
assert(motor.Volume > 0 and motor.Volume < active, "unmuffled cleaner")
blocked = false
machine:SetAttribute(Cleaner.Running, false)
visit(0, 0)
assert(motor.Parent == nil and mount.Parent == nil, "docked motor continues")
machine:SetAttribute(Cleaner.Running, true)
visit(0, 0)
removed[Cleaner.Tag].fire(machine)
assert(count() == 1, "orphaned motor")
print("PASS progressive water spill, upper study hush, spatial cleaner, parking and removal")

for _, room in
	{
		rooms.Suite01,
		rooms.Suite02,
		rooms.Fern,
		rooms.Suite03,
		rooms.Suite04,
		rooms.Primary,
		rooms.Sitting,
		rooms.Library,
		rooms.Cinema,
		rooms.Karaoke,
		rooms.Listening,
		rooms.Vestibule,
	}
do
	visit(centre(room))
	assert(count() == 0, "automatic sound in quiet or acoustic room")
end
local deck = Upper.decks.library
visit(rooms.Fern.u1 - 1, rooms.Fern.v1 + 2)
assert(tower.at(root.Position).residence and count() == 0, "fern study chamfer")
visit((deck[1] + deck[3]) / 2, (deck[2] + deck[4]) / 2, Upper.level + 1)
assert(count() == 0, "upper library")
visit((rooms.Library.u0 + rooms.Library.u1) / 2, (rooms.Library.v1 + Plan.faceV) / 2)
assert(count() == 0, "library window")
visit(0, 0)
assert(count() == 1, "room tone on return")
root.Position = point(0, 0, (Kit.DataCentre.MachineY - home.GroundY) * scale)
tick()
assert(count() == 0 and tower.at(root.Position).noThunder, "leak into machine room")
visit(gu, gv)
root.Position = point(Plan.faceU * 2, gv, 1)
tick()
assert(count() == 0 and not tower.at(root.Position).residence, "leak outside")
visit(gu, gv)
players.LocalPlayer.Character = nil
tick()
assert(count() == 0, "stale listener")
players.LocalPlayer.Character = body
for _, source in surfaces do
	removed[N.Tag.Water].fire(source)
end
tick()
assert(count() == 0 and pending == nil, "no loaded fixtures")
added[N.Tag.Water].fire(garden)
root.Position = point(0, 0, 1)
head.Position = root.Position + axis.v(0, 1, 0)
tick()
assert(#Mock.warnings == 0, "unexpected warning")
clock += Kit.Sound.Sync.loadTimeout
tick()
tick()
assert(#Mock.warnings == 1 and string.find(Mock.warnings[1], AIR) ~= nil, "late asset warning")
Mock.clearWarnings()
visit(gu, gv)
assert(channel(AIR, DEVICE).IsPlaying, "late recording failed to join")
local _, last = channel(TRAY, EMITTER)
dead.fire()
assert(count() == 0 and last.Parent == nil and pending == nil and #Mock.warnings == 0, "teardown")
print("PASS hushed suites, library and sealed rooms, exterior and data centre cutoffs, respawn and teardown")
