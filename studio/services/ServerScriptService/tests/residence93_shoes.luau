--!strict
-- python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/tests/residence93_shoes.luau kit studio/services/ReplicatedStorage/DalbitShared/TowerSound.luau studio/services/ServerScriptService/Residence93Shoes.server.luau
-- Actual server and rotated apartment survey, with simulated player events.
local kitSource, towerSource, serverSource = ...
local Mock = require("../../../context/tests/seoul_mock")
local Frame = require("../../../build/BuildingFrame")
local Layout = require("../../../build/Build/ResidenceLayout")
local Rooms = require("../../../build/Build/ResidenceRooms")
local Structure = require("../../ReplicatedStorage/DalbitShared/Residence93StructurePlan")
local Door = require("../../ReplicatedStorage/DalbitShared/ResidenceDoor")
local Scope = require("../../ReplicatedStorage/DalbitShared/Scope")
local Signal = require("../DalbitProfile/ProfileSignal")
local Rules = require("../Residence93ShoeRules")
local Kit = Mock.kit(kitSource)
local home, scale, site = Kit.Residence, Kit.DataCentre.MetresPerStud, Kit.GroundHall
local plan = Layout.make(Kit.Plan, scale, home)
local core, arrival = plan.Core, plan.Arrival
local mid = (core.portalLeafOuterU + core.portalLeafInnerU) / 2
local level = (arrival + core.portalTop) / 2
local tower = Mock.load(towerSource, "TowerSound", {
	Kit = Kit,
	BuildingFrame = Frame,
	ResidenceLayout = Layout,
	ResidenceRooms = Rooms,
	DataCentreLayout = require("../../../build/Build/DataCentreLayout"),
})
local kind = Mock.load("return Enum.AccessoryType", "AccessoryType", {})
local function point(u: number, v: number, h: number)
	local x, _, z = Frame.plateVectorToWorld(site, u / scale, v / scale, 0)
	return { X = site.siteX + x, Y = home.GroundY + h / scale, Z = -site.siteY + z }
end

local function zone(u: number, v: number, h: number)
	return Rules.zone(core, arrival, Structure.basins, u, v, h)
end
local Z = Rules.Zone
for _, sign in { -1, 1 } do
	assert(zone(core.portalLeafInnerU * sign, 0, level) == Z.Outside, "lobby face")
	assert(zone(mid * sign, core.portalHalfV, level) == Z.Threshold, "clear width")
	assert(zone(core.portalLeafOuterU * sign, 0, level) == Z.Apartment, "outer face")
	assert(zone(mid * sign, core.corridorHalfV, level) == Z.Outside, "pocket")
	assert(zone(mid * sign, 0, plan.Ring.bottom) == Z.Outside, "below the sill")
	assert(zone(mid * sign, 0, core.corridorTop) == Z.Outside, "above the head")
	for _, u in core.bankU do
		assert(zone(u, sign * core.bankV[1], level) == Z.Outside, "lift car")
	end
end

local connections: { Signal.Connection } = {}
local function signal()
	local event: Signal.Signal<any> = Signal.new(error)
	local connect = event.Connect
	event.Connect = function(self, fn)
		local c = connect(self, fn)
		table.insert(connections, c)
		return c
	end
	return event
end

local function instance(parent: any, class: string, name: string?)
	local item = Mock.new(class)
	item.Name, item.Parent = name or class, parent
	local changes: { [string]: Signal.Signal<any> } = {}
	item.GetPropertyChangedSignal = function(_, property: string)
		if changes[property] == nil then
			changes[property] = signal()
		end
		return changes[property]
	end
	return item
end

local world = instance(Mock.workspace, "Folder", Kit.WorldRoots.Dalbit)
local flat = instance(world, "Model", home.Root)
local run = instance(Mock.game, "RunService")
run.Heartbeat = signal()
local players = instance(Mock.game, "Players")
players.GetPlayers = players.GetChildren
players.PlayerAdded, players.PlayerRemoving = signal(), signal()
local storage = instance(Mock.game, "ReplicatedStorage")
storage.WaitForChild = function(_, name)
	assert(name == "DalbitShared", "shared dependencies")
	return {
		WaitForChild = function(_, key)
			return key
		end,
	}
end
local destroying = signal()

local function avatar()
	local body = instance(Mock.workspace, "Model")
	body.ChildAdded, body.ChildRemoved = signal(), signal()
	body.PrimaryPart = instance(body, "Part")
	body.PrimaryPart.Position = point(0, 0, level)
	return body
end

local function player(body: any)
	local user = instance(players, "Player")
	user.Character = body
	user.CharacterAdded, user.CharacterRemoving = signal(), signal()
	return user
end

local function worn(body: any, category: any, opacity: number, enabled: boolean)
	local item = instance(body, "Accessory", "Boot")
	item.DescendantAdded, item.DescendantRemoving = signal(), signal()
	item.AccessoryType = category
	local handle = instance(item, "Part", "Handle")
	handle.Transparency = opacity
	local layer = instance(handle, "WrapLayer")
	layer.Enabled = enabled
	body.ChildAdded:Fire(item)
	return item, handle, layer
end

local body = avatar()
local owner = player(body)
local alpha, crestAlpha = 0.25, 0.5 -- partly transparent fixtures detect lossy restoration
local left, shoe, wrap = worn(body, kind.LeftShoe, alpha, true)
local crest = instance(shoe, "Decal")
crest.Transparency = crestAlpha
local _, hat, hatLayer = worn(body, kind.Hat, 0, true)
local foot = instance(body, "Part", "LeftFoot")
local initial = #body:GetChildren()
Mock.load("local script = require('./Script')\n" .. serverSource, "Residence93Shoes", {
	Script = { Destroying = destroying },
	Residence93Shared = { Kit = Kit, Scope = Scope },
	Residence93ShoeRules = Rules,
	ResidenceLayout = Layout,
	Residence93StructurePlan = Structure,
	ResidenceDoor = Door,
	TowerSound = tower,
})
local function tick()
	run.Heartbeat:Fire(Door.Scan)
	assert(hat.Transparency == 0 and hatLayer.Enabled and foot.Transparency == 0, "unrelated accessory and foot")
end
local function move(u: number, v: number, h: number, off: boolean)
	body.PrimaryPart.Position = point(u, v, h)
	tick()
	assert(left.Parent == body and #body:GetChildren() == initial, "outfit identities")
	assert(shoe.Transparency == (if off then 1 else alpha) and wrap.Enabled == not off, "shoe mesh and layer")
	assert(crest.Transparency == (if off then 1 else crestAlpha), "decal")
end
for _, sign in { -1, 1 } do
	move(0, 0, level, false)
	move(sign * mid, 0, level, false)
	move(sign * core.portalInnerU, 0, level, false)
	move(sign * plan.Ring.halfU, 0, level, true)
	move(0, plan.Ring.halfV, level, true)
	move(sign * plan.Stair.footU, 0, plan.Stair.landingH, true)
	move(sign * mid, 0, level, true)
	move(sign * core.portalInnerU, 0, level, false)
end
for _, b in Structure.basins do
	move((b.u0 + b.u1) / 2, (b.v0 + b.v1) / 2, -b.depth / 2, true)
end
move(plan.Stair.footU, 0, plan.SlabBottom, false)
move(plan.Stair.footU, 0, 0, true)
move(Rooms.innerGlass[3][1], Rooms.innerGlass[5][2], 0, false)
move(plan.Stair.footU, 0, 0, true)
move(plan.Stair.footU, 0, plan.RoofTop, false)
move(plan.Stair.footU, 0, 0, true)
move(plan.Stair.footU, 0, (Kit.DataCentre.WalkY - home.GroundY) * scale, false)
move(plan.Stair.footU, 0, 0, true)
flat.Parent = nil
tick()
assert(shoe.Transparency == alpha and wrap.Enabled, "residence removed")
flat.Parent = world
tick()

local right, late, disabled = worn(body, kind.Unknown, alpha, false)
assert(late.Transparency == alpha, "unknown accessory preserved")
right.AccessoryType = kind.RightShoe
right:GetPropertyChangedSignal("AccessoryType"):Fire(nil)
assert(late.Transparency == 1 and not disabled.Enabled, "late classification")
local trim = instance(right, "Part")
right.DescendantAdded:Fire(trim)
assert(trim.Transparency == 1, "late piece")
right.DescendantRemoving:Fire(trim)
trim.Parent = nil
assert(trim.Transparency == 0, "detached piece")
late.Transparency = crestAlpha
late:GetPropertyChangedSignal("Transparency"):Fire(nil)
assert(late.Transparency == 1, "outfit refresh kept hidden")
right.Parent = nil
body.ChildRemoved:Fire(right)
assert(late.Transparency == crestAlpha and not disabled.Enabled, "removed shoe released at latest appearance")
local replacement, fresh, layer = worn(body, kind.RightShoe, 0, true)
assert(fresh.Transparency == 1 and not layer.Enabled, "replacement masked")
local guestBody = avatar()
local guest = player(guestBody)
local _, guestShoe = worn(guestBody, kind.LeftShoe, 0, false)
players.PlayerAdded:Fire(guest)
tick()
assert(guestShoe.Transparency == 0 and fresh.Transparency == 1, "independent players")
body.PrimaryPart.Position = point(0, 0, level)
guestBody.PrimaryPart.Position = point(plan.Stair.footU, 0, 0)
tick()
assert(guestShoe.Transparency == 1 and fresh.Transparency == 0 and layer.Enabled, "opposite crossings")
assert(right.Parent == nil and replacement.Parent == body and #body:GetChildren() == initial + 1, "no stale copies")
players.PlayerRemoving:Fire(guest)
assert(guestShoe.Transparency == 0, "departure releases the character")
body.PrimaryPart.Position = guestBody.PrimaryPart.Position
tick()
assert(fresh.Transparency == 1, "second visit")
owner.CharacterRemoving:Fire(body)
assert(shoe.Transparency == alpha and wrap.Enabled and fresh.Transparency == 0, "respawn releases old appearance")
local nextBody = avatar()
owner.Character = nextBody
owner.CharacterAdded:Fire(nextBody)
local _, nextShoe = worn(nextBody, kind.RightShoe, alpha, true)
tick()
assert(nextShoe.Transparency == alpha and fresh.Transparency == 0, "new character starts dressed")
nextBody.PrimaryPart.Position = guestBody.PrimaryPart.Position
tick()
assert(nextShoe.Transparency == 1, "new character visit")
destroying:Fire(nil)
assert(nextShoe.Transparency == alpha, "unload restores the active character")
for _, c in connections do
	assert(not c.Connected, "retained connection")
end
print("PASS residence shoes at both portals, wells, baths, exits, outfit refresh, respawn and cleanup")
