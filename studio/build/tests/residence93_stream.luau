--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence93_stream.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Stream.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Rest.luau \
--     studio/services/ServerScriptService/Residence93Seats.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Sight.luau \
--     studio/services/ReplicatedStorage/DalbitShared/Residence93Client.client.luau kit
-- Drive tag admission, client prompt selection and a real occupied-seat
-- binding. The harness supplies heartbeat events, visibility and ray hits.
local streamSrc, restSrc, seatsSrc, sightSrc, clientSrc, kitSrc = ...
local Mock = require("../../context/tests/seoul_mock")
local N = require("../../services/ReplicatedStorage/DalbitShared/Residence93Names")
local shared = {
	Residence93Sight = Mock.load(sightSrc, "Residence93Sight", { Residence93Names = N }),
	Scope = require("../../services/ReplicatedStorage/DalbitShared/Scope"),
	Residence93Support = require("../../services/ReplicatedStorage/DalbitShared/Residence93Support"),
	Residence93Pose = require("../../services/ReplicatedStorage/DalbitShared/Residence93Pose"),
	Residence93Names = N,
	Residence93Rules = require("../../services/ReplicatedStorage/DalbitShared/Residence93Rules"),
	Kit = Mock.kit(kitSrc),
}
local Scope = shared.Scope
local count = 0
local function signal()
	local listener: ((Instance) -> ())? = nil
	return {
		Fire = function(item: Instance)
			assert(listener, "stream listener")(item)
		end,
		Connect = function(_, callback: (Instance) -> ())
			listener = callback
			count += 1
			return {
				Disconnect = function()
					listener = nil
					count -= 1
				end,
			}
		end,
	}
end
local function child(parent: Instance, class: string, name: string)
	local object = Mock.new(class)
	object.Name = name
	object.Parent = parent
	object.GetAttributeChangedSignal = signal
	object.GetPropertyChangedSignal = signal
	return object
end

local players = child(Mock.game, "Players", "Players")
local run = child(Mock.game, "RunService", "RunService")
run.PreSimulation = signal()
run.PreAnimation = signal()
local body = child(Mock.workspace, "Model", "Character")
body.DescendantAdded, body.DescendantRemoving = signal(), signal()
body.PrimaryPart = child(body, "Part", "Root")
local player = { UserId = 101, Character = body, CharacterAdded = signal(), CharacterRemoving = signal() }
players.LocalPlayer = player
players.GetPlayerByUserId = function(_, serial)
	return if serial == player.UserId then player else nil
end
local world = child(Mock.workspace, "Folder", shared.Kit.WorldRoots.Dalbit)
local home = child(world, "Model", shared.Kit.Residence.Root)
local staged = child(world, "Model", "Trial")
local function grip(parent: Instance, id: number)
	local item = child(parent, "Part", "ResidenceGrip")
	local p = child(item, "ProximityPrompt", N.Tag.Choice)
	p:SetAttribute(N.Attr.Occupant, id)
	return p
end
local mine = grip(body, player.UserId)
local other = grip(child(Mock.workspace, "Model", "Other"), -1)
local archived = grip(Mock.ServerStorage, player.UserId)
local installed = child(home, "Part", "Lamp")
local trial = child(staged, "Part", "OtherLamp")
Mock.CollectionService.GetInstanceAddedSignal = signal
Mock.CollectionService.GetInstanceRemovedSignal = signal
Mock.CollectionService.GetTagged = function(_, tag)
	return if tag == N.Tag.Choice then { mine, other, archived } else { installed, trial }
end
local stream = Mock.load(streamSrc, "Residence93Stream", shared)
local session = Scope.new()
stream.bind(session, N.Tag.Choice, function()
	error("a choice outside the home cannot bind")
end)
local bound = 0
stream.bind(session, N.Tag.Glow, function(_, item: Instance)
	assert(item == installed, "exclude the trial")
	bound += 1
end)
assert(bound == 1, "one installed lamp")
local fitting = child(home, "Model", "Fitting")
local button = child(fitting, "Part", "Button")
button:SetAttribute(N.Attr.Kind, N.Device.Shower)
local point = child(button, "Attachment", "Position")
local ref = child(button, "ObjectValue", N.Ref.Target)
local wall = child(home, "Part", "Lining")
local housing = child(fitting, "Part", "Frame")
local obstacle: Instance? = nil
local direction = Mock.load("return Vector3.new(1,0,0)", "Direction", {})
Mock.workspace.Raycast = function(_, _, _, ray)
	assert(
		ray.RespectCanCollide
			and table.find(ray.FilterDescendantsInstances, body)
			and table.find(ray.FilterDescendantsInstances, button),
		"exclude character and grip only"
	)
	if ref.Value == installed then
		assert(table.find(ray.FilterDescendantsInstances, installed), "target does not obscure its grip")
	end
	return if obstacle == nil then nil else { Instance = obstacle }
end
local function available(): boolean
	return stream.available(point, body, body.PrimaryPart.Position, direction)
end
assert(not available(), "target absent")
ref.Value = installed
assert(available(), "target streamed")
obstacle = wall
assert(not available(), "a hidden shower control cannot steal focus through the powder-room wall")
obstacle = housing
assert(available(), "fitting housing is part of the control")
obstacle = nil
ref.Value = trial
assert(not available(), "staged target rejected")
ref.Value = nil
button:SetAttribute(N.Attr.Kind, N.Control.Scene)
assert(available(), "a local control has no output reference")
obstacle = wall
assert(not available(), "wall blocks a local control too")
session:clean()
assert(count == 0, "stream disconnects all listeners")

local seat = child(home, "Seat", "Bed")
seat.CFrame = Mock.load("return CFrame.new(0,0,0)", "Frame", {})
seat:SetAttribute(N.Attr.Pose, N.Pose.Lie)
seat:SetAttribute(N.Attr.Occupant, player.UserId)
seat:SetAttribute(N.Attr.Side, -1)
local added, removed = signal(), signal()
seat.ChildAdded, seat.ChildRemoved = added, removed
local rest = Mock.load(restSrc, "Residence93Rest", shared)
local occupied = Scope.new()
rest.bind(occupied, seat)
assert(count > 1, "occupant rig installed")
local alone = count
local partner = child(home, "Seat", "Partner")
partner.CFrame = Mock.load("return CFrame.new(4,0,0)", "PairFrame", {})
for _ = 1, 2 do
	local link = child(seat, "ObjectValue", N.Ref.Partner)
	local value = signal()
	link.GetPropertyChangedSignal = function()
		return value
	end
	added.Fire(link)
	assert(count == alone + 1, "watch the late partner link")
	link.Value = partner
	value.Fire(link)
	assert(count == alone + 2, "watch the streamed partner occupant")
	link:Destroy()
	removed.Fire(link)
	assert(count == alone, "drop both listeners when the link leaves")
end
occupied:clean()
assert(count == 0, "vacating releases every character, joint and PreSimulation listener")
local seats = Mock.load(seatsSrc, "Residence93Seats", {
	Residence93Shared = {
		Names = N,
		Rules = shared.Residence93Rules,
		Kit = {
			Display = { ScreenPrompt = 10, ScreenPromptGap = 1 },
			Seats = { PointName = "Point", ActionText = "SIT" },
		},
	},
})
local art = child(home, "Folder", "Art")
local walk = child(art, "Folder", "Promenade")
for _ = 1, 4 do
	local bench = child(walk, "Model", "Bench")
	for _ = 1, 3 do
		child(bench, "Seat", "Seat")
	end
end
local retained = seats.retained(home)
assert(#retained == 12, "retained promenade seating")
retained[1]:AddTag(N.Tag.Seat)
child(retained[2], "Attachment", "Point")
assert(#seats.retained(home) == #retained - 2, "do not bind an existing seat twice")
print("PASS residence93 installed prompts, retained seats and occupied seat teardown")

-- Count even assignments of the value a prompt already holds. A changed
-- signal alone would miss those. Keep the mock's normal instance behavior.
local function prompt(parent: Instance, tag: string)
	local p = child(parent, "ProximityPrompt", tag)
	p.Enabled = true
	p.MaxActivationDistance = shared.Kit.Seats.Distance
	p.changed = signal()
	p.GetAttributeChangedSignal = function(_, attr: string)
		assert(attr == N.Attr.Occupant, "watch prompt owner")
		return p.changed
	end
	local calls = { reads = 0, writes = 0 }
	p.calls = calls
	local meta: { [string]: any } = table.clone(getmetatable(p))
	local read, write = meta.__index, meta.__newindex
	meta.__index = function(self, key)
		if key == "MaxActivationDistance" then
			calls.reads += 1
		end
		return read(self, key)
	end
	meta.__newindex = function(self, key, value)
		if key == "MaxActivationDistance" then
			calls.writes += 1
		end
		write(self, key, value)
	end
	return setmetatable(p, meta)
end

local Tag, S = N.Tag, shared.Kit.Seats
local function tagSignals()
	local signals: { [string]: typeof(signal()) } = {}
	return signals, function(_, tag: string)
		local event = signal()
		signals[tag] = event
		return event
	end
end
local arriving, onAdded = tagSignals()
local leaving, onRemoved = tagSignals()
Mock.CollectionService.GetInstanceAddedSignal = onAdded
Mock.CollectionService.GetInstanceRemovedSignal = onRemoved
local near = prompt(point, Tag.Prompt)
local farPoint = child(button, "Attachment", "Far")
local far = prompt(farPoint, Tag.Prompt)
point.WorldPosition = direction * S.Distance
farPoint.WorldPosition = direction * (S.Distance + S.Reach + 1)
button:SetAttribute(N.Attr.Kind, N.Device.Shower)
obstacle = nil
local bed = child(seat, "Attachment", S.PointName)
local adjacent = child(partner, "Attachment", S.PointName)
local offer, neighbor = prompt(bed, Tag.Offer), prompt(adjacent, Tag.Offer)
Mock.CollectionService.GetTagged = function(_, tag)
	if tag == Tag.Prompt then
		return { near, far }
	elseif tag == Tag.Offer then
		return { offer, neighbor }
	end
	return {}
end
local function humanoid(parent: Instance)
	local h = child(parent, "Humanoid", "Humanoid")
	h.Sit, h.Health, h.Died = false, 100, signal()
	h.sitting, h.seated = signal(), signal()
	h.GetPropertyChangedSignal = function(_, key: string)
		return if key == "Sit" then h.sitting else h.seated
	end
	return h
end
body.ChildAdded, body.ChildRemoved = signal(), signal()
local human = humanoid(body)
local sun = child(Mock.game, "Lighting", "Lighting")
local sky = shared.Kit.Atmosphere
sun.ClockTime = sky.Keys.Noon.ClockTime
sun.GetSunDirection = function()
	return direction
end
child(Mock.game, "UserInputService", "UserInputService")
local camera = child(Mock.workspace, "Camera", "Camera")
camera.ViewportSize = direction * 0
camera.WorldToViewportPoint = function(_, position)
	return position, true
end
Mock.workspace.CurrentCamera = camera
local now = 0
Mock.workspace.GetServerTimeNow = function()
	return now
end
local stop = signal()
run.Heartbeat = signal()
local function scan()
	now += shared.Kit.ClientGate.Ambient.ScanInterval
	run.Heartbeat.Fire(run)
end
local init = [[
local script = {Destroying = require("./Stopping")}
local os = {clock = function() return workspace:GetServerTimeNow() end}
local Vector2 = {new = function(x, y) return Vector3.new(x, y, 0) end}
]]
Mock.load(init .. clientSrc, "Residence93Client", {
	Stopping = stop,
	Scope = Scope,
	Kit = shared.Kit,
	Residence93Names = N,
	Residence93Rules = shared.Residence93Rules,
	Residence93Night = require("../../services/ReplicatedStorage/DalbitShared/Residence93Night"),
	Residence93Stream = stream,
	Residence93Effects = {},
	Residence93Swim = {},
	Residence93Fabric = {},
	Residence93Rest = rest,
	ProximityGate = require("../../services/ReplicatedStorage/DalbitShared/ProximityGate"),
})
assert(near.MaxActivationDistance == 0 and far.MaxActivationDistance == 0, "hidden before first scan")
local farWrites = far.calls.writes
scan()
assert(near.MaxActivationDistance == 0, "no target yet")
ref.Parent = nil
button:SetAttribute(N.Attr.Kind, N.RoomSheers)
button:SetAttribute(N.Attr.Room, N.Room.GardenUpper)
scan()
assert(near.MaxActivationDistance == S.Distance, "a room sheer rocker operates without a target")
obstacle = wall
run.Heartbeat.Fire(run)
assert(near.MaxActivationDistance == 0, "a wall still blocks the room rocker")
obstacle = nil
button:SetAttribute(N.Attr.Kind, N.Slide.Sheer)
scan()
assert(near.MaxActivationDistance == 0, "an individual sheer still needs its target")
button:SetAttribute(N.Attr.Kind, N.Device.Shower)
button:SetAttribute(N.Attr.Room, nil)
ref.Parent = button
ref.Value = installed
run.Heartbeat.Fire(run)
assert(near.MaxActivationDistance == S.Distance, "late target at exact reach")
obstacle = wall
run.Heartbeat.Fire(run)
assert(near.MaxActivationDistance == 0, "fresh line of sight between scans")
obstacle = nil
scan()
local writes = near.calls.writes
scan()
assert(near.MaxActivationDistance == S.Distance and near.calls.writes == writes, "stable focus")
body.PrimaryPart.Position = direction * -(S.Reach + 1)
scan()
assert(near.MaxActivationDistance == 0 and near.calls.writes == writes + 1, "last control leaves reach")
scan()
assert(near.calls.writes == writes + 1 and far.calls.writes == farWrites, "no repeated distant writes")
body.PrimaryPart.Position = direction * 0
scan()
assert(near.MaxActivationDistance == S.Distance, "re-enter reach")
farPoint.WorldPosition = point.WorldPosition / 2
scan()
assert(far.MaxActivationDistance == S.Distance and near.MaxActivationDistance == 0, "closer aim takes focus")
far.Enabled = false
run.Heartbeat.Fire(run)
assert(far.MaxActivationDistance == 0 and near.MaxActivationDistance == S.Distance, "disabled control yields focus")
leaving[Tag.Prompt].Fire(near)
scan()
assert(near.MaxActivationDistance == S.Distance, "stream-out restores native reach")
arriving[Tag.Prompt].Fire(near)
assert(near.MaxActivationDistance == 0, "rebind starts hidden")
scan()
local root = body.PrimaryPart
body.PrimaryPart = nil
run.Heartbeat.Fire(run)
assert(near.MaxActivationDistance == 0, "losing the character root clears focus")
body.PrimaryPart = root
print("PASS residence93 control focus, fresh sight, stream return and idle distance writes")

assert(offer.MaxActivationDistance == S.Distance and neighbor.MaxActivationDistance == S.Distance, "standing")
local function accesses(p: typeof(offer)): number
	return p.calls.reads + p.calls.writes
end
local before = accesses(offer) + accesses(neighbor)
local remote = prompt(adjacent, Tag.Choice)
remote:SetAttribute(N.Attr.Occupant, other:GetAttribute(N.Attr.Occupant))
arriving[Tag.Choice].Fire(remote)
assert(remote.MaxActivationDistance == 0, "remote choice hidden")
local remoteBefore = accesses(remote)
local lie = prompt(bed, Tag.Choice)
arriving[Tag.Choice].Fire(lie)
assert(accesses(offer) + accesses(neighbor) == before, "choice arrivals leave offers untouched")
human.Sit = true
human.sitting.Fire(human)
assert(offer.MaxActivationDistance == 0 and neighbor.MaxActivationDistance == 0, "touch seating")
-- From an occupied chair, aim at each distinct armrest key. A screen and
-- its power key can share the same output without competing for focus.
do
	local raycast = Mock.workspace.Raycast
	Mock.workspace.Raycast = function()
		return nil
	end
	local keys = {}
	local positions = {}
	local actions: { string } = { N.Device.Cinema, N.Slide.Screen, N.Slide.Blackout, N.Control.Volume }
	for i, kind in actions do
		local cap = child(home, "Part", kind)
		cap:SetAttribute(N.Attr.Kind, kind)
		if kind ~= N.Control.Volume then
			child(cap, "ObjectValue", N.Ref.Target).Value = if kind == N.Slide.Blackout then housing else installed
		end
		local at = child(cap, "Attachment", "Aim")
		positions[i] = direction * (i * S.Distance / 7)
		at.WorldPosition = positions[i]
		keys[i] = prompt(at, Tag.Prompt)
		arriving[Tag.Prompt].Fire(keys[i])
	end
	for selected, position in positions do
		camera.ViewportSize = position * 2
		scan()
		for i, key in keys do
			assert(key.MaxActivationDistance == (if i == selected then S.Distance else 0), actions[i])
		end
	end
	for _, key in keys do
		leaving[Tag.Prompt].Fire(key)
	end
	camera.ViewportSize = direction * 0
	Mock.workspace.Raycast = raycast
	scan()
end
local late = prompt(adjacent, Tag.Offer)
arriving[Tag.Offer].Fire(late)
assert(late.MaxActivationDistance == 0, "newly streamed offer suppressed while seated")
before = accesses(offer) + accesses(neighbor)
human.SeatPart = seat
human.seated.Fire(human)
assert(lie.MaxActivationDistance == 0, "no choice before owner replicates")
lie:SetAttribute(N.Attr.Occupant, player.UserId)
lie.changed.Fire(lie)
assert(lie.MaxActivationDistance == S.Distance, "late owner enables the seated choice")
assert(accesses(remote) == remoteBefore, "local change leaves bystander choice untouched")
assert(accesses(offer) + accesses(neighbor) == before, "no repeat work while seated")
remote:SetAttribute(N.Attr.Occupant, player.UserId)
remote.changed.Fire(remote)
assert(remote.MaxActivationDistance == 0, "owner alone cannot activate another seat")
human.SeatPart = partner
human.seated.Fire(human)
assert(lie.MaxActivationDistance == 0 and remote.MaxActivationDistance == S.Distance, "seat switch")
remote:SetAttribute(N.Attr.Occupant, nil)
remote.changed.Fire(remote)
assert(remote.MaxActivationDistance == 0, "loss of ownership hides the choice")
leaving[Tag.Choice].Fire(lie)
leaving[Tag.Offer].Fire(offer)
human.Sit, human.SeatPart = false, nil
human.seated.Fire(human)
assert(neighbor.MaxActivationDistance == S.Distance and offer.MaxActivationDistance == 0, "only live offers restore")
assert(late.MaxActivationDistance == S.Distance, "late offer follows standing")
human.Health = 0
human.Died.Fire(human)
assert(neighbor.MaxActivationDistance == 0, "dead avatar")
player.CharacterRemoving.Fire(body)
local replacement = child(Mock.workspace, "Model", "Replacement")
replacement.ChildAdded, replacement.ChildRemoved = signal(), signal()
player.Character = replacement
player.CharacterAdded.Fire(replacement)
assert(neighbor.MaxActivationDistance == 0, "wait for new humanoid")
local nextHuman = humanoid(replacement)
replacement.ChildAdded.Fire(nextHuman)
assert(neighbor.MaxActivationDistance == S.Distance, "respawn")

-- Hold the sun vector still across both clock boundaries. The same streamed
-- pair takes manual settings and releases its projections on stream-out.
do
	local a, scene = N.Attr, N.Lighting.Scene
	local rating = N.Lighting.level(scene.Night, nil, 1)
	local white = shared.Kit.Palette.Glow[2]
	local lens = child(home, "Part", "Lens")
	local lamp = child(lens, "SurfaceLight", "Wash")
	local otherLamp = child(home, "SurfaceLight", "Ordinary")
	local black = Mock.load("return Color3.new(0,0,0)", "black", {})
	lens.Color, lamp.Brightness, otherLamp.Brightness = black, 0, 1
	local function bind(item: typeof(lamp), tag: string)
		item:SetAttribute(a.NightLight, item ~= otherLamp)
		item:SetAttribute(a.Full, if item == lens then white else 1)
		item:SetAttribute(a.Scene, scene.Auto)
		item.scene, item.level = signal(), signal()
		item.GetAttributeChangedSignal = function(_, attr: string)
			return if attr == a.Scene then item.scene else item.level
		end
		arriving[tag].Fire(item)
	end
	bind(lamp, Tag.Light)
	bind(lens, Tag.Glow)
	bind(otherLamp, Tag.Light)
	assert(lamp.Brightness == 0 and lens.Color == black, "daytime stream-in")
	local function clock(key: string)
		sun.ClockTime = sky.Keys[key].ClockTime
		now += shared.Kit.ClientGate.Ambient.ScanInterval
		scan()
		assert(sun.ClockTime == sky.Keys[key].ClockTime, "local lights leave the sky untouched")
	end
	clock(sky.Night.from)
	assert(lamp.Brightness == rating and lens.Color.R == white.R * rating, "dusk without a sun direction change")
	assert(otherLamp.Brightness == shared.Residence93Rules.daylight(direction.Y), "ordinary auto dimmer")
	clock(sky.Night.to)
	assert(lamp.Brightness == 0 and lens.Color == black, "dawn")
	for _, item in { lamp, lens, otherLamp } do
		item:SetAttribute(a.Scene, scene.Night)
		item.scene.Fire(item)
	end
	assert(lamp.Brightness == rating and otherLamp.Brightness == rating, "explicit night")
	local state = shared.Residence93Rules.room(N.Room.Gallery)
	shared.Residence93Rules.control(state, N.Control.Brightness)
	local manual = assert(state.manual, "manual override")
	for _, item in { lamp, lens, otherLamp } do
		item:SetAttribute(a.Level, manual)
		item.level.Fire(item)
	end
	assert(lamp.Brightness == rating * manual and otherLamp.Brightness == manual, "manual levels")
	assert(lens.Color.G == white.G * lamp.Brightness, "paired insert")
	leaving[Tag.Light].Fire(lamp)
	leaving[Tag.Glow].Fire(lens)
	assert(lamp.Brightness == 0 and lens.Color == black, "stream-out restores authoring")
	arriving[Tag.Light].Fire(lamp)
	assert(lamp.Brightness == rating * manual, "stream-in recalls override")
	print("PASS residence93 night wash and ordinary lights through sky changes, overrides and streaming")
end
stop.Fire(run)
assert(count == 0 and far.MaxActivationDistance == S.Distance, "release listeners and restore controls")
print("PASS residence93 seat eligibility, isolated owner events, seat changes, death and respawn")
