--!strict
-- Server-wide footwear visibility for the installed residence. Leave every
-- accessory attached so an outfit change can replace it normally. Each visit
-- owns only the visual overrides on the current character's separate shoes.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require("./Residence93Shared")
local Rules = require("./Residence93ShoeRules")
local Kit, Scope = Shared.Kit, Shared.Scope
type Lifetime = Shared.Lifetime
type TowerApi = typeof(require(ReplicatedStorage.DalbitShared.TowerSound))
type LayoutApi = typeof(require(ReplicatedStorage.DalbitShared.ResidenceLayout))
type StructureApi = typeof(require(ReplicatedStorage.DalbitShared.Residence93StructurePlan))
type DoorApi = typeof(require(ReplicatedStorage.DalbitShared.ResidenceDoor))
local MODULE = table.freeze({
	Shared = "DalbitShared",
	Tower = "TowerSound",
	Layout = "ResidenceLayout",
	Structure = "Residence93StructurePlan",
	Door = "ResidenceDoor",
})
local folder = ReplicatedStorage:WaitForChild(MODULE.Shared)
local Tower = require(folder:WaitForChild(MODULE.Tower)) :: TowerApi
local Layout = require(folder:WaitForChild(MODULE.Layout)) :: LayoutApi
local Structure = require(folder:WaitForChild(MODULE.Structure)) :: StructureApi
local Door = require(folder:WaitForChild(MODULE.Door)) :: DoorApi
local SCALE = Kit.DataCentre.MetresPerStud
local PLAN = Layout.make(Kit.Plan, SCALE, Kit.Residence)
local PROP = table.freeze({ Kind = "AccessoryType", Transparency = "Transparency", Enabled = "Enabled" })
local HIDDEN = 1 -- fully transparent on Roblox's transparency scale

-- One lifetime per current instance. Removing a shoe or one of its parts
-- releases the override immediately, even if it is re-used on another rig.
local function observe<T>(
	owner: Lifetime,
	current: { T },
	added: RBXScriptSignal,
	removed: RBXScriptSignal,
	bind: (Lifetime, T) -> ()
)
	local live: { [T]: Lifetime? } = {}
	local function remove(item: T)
		local scope = live[item]
		if scope ~= nil then
			live[item] = nil
			scope:clean()
		end
	end
	local function add(item: T)
		if live[item] == nil then
			local scope = Scope.new()
			live[item] = scope
			bind(scope, item)
		end
	end
	owner:add(function()
		for item in live do
			remove(item)
		end
	end)
	owner:add(removed:Connect(remove))
	owner:add(added:Connect(add))
	for _, item in current do
		add(item)
	end
end

-- A description refresh can update an existing handle as well as swap it.
-- Preserve the most recent value supplied by the appearance owner.
local function override<T>(scope: Lifetime, signal: RBXScriptSignal, read: () -> T, write: (T) -> (), hidden: T)
	local saved = read()
	local function apply()
		local value = read()
		if value ~= hidden then
			saved = value
			write(hidden)
		end
	end
	scope:add(function()
		if read() == hidden then
			write(saved)
		end
	end)
	scope:add(signal:Connect(apply))
	apply()
end

local function conceal(scope: Lifetime, part: Instance)
	if part:IsA("BasePart") or part:IsA("Decal") then
		override(scope, part:GetPropertyChangedSignal(PROP.Transparency), function()
			return part.Transparency
		end, function(value)
			if part:IsA("Decal") then
				part.Transparency = value
				return
			end
			part.Transparency = value
		end, HIDDEN)
	elseif part:IsA("WrapLayer") then
		-- A transparent layered shoe must also stop masking the foot beneath.
		override(scope, part:GetPropertyChangedSignal(PROP.Enabled), function()
			return part.Enabled
		end, function(value)
			part.Enabled = value
		end, false)
	end
end

local function accessory(scope: Lifetime, item: Instance)
	if not item:IsA("Accessory") then
		return
	end
	local shoe = Scope.new()
	local function classify()
		shoe:clean()
		local kind = item.AccessoryType
		if kind == Enum.AccessoryType.LeftShoe or kind == Enum.AccessoryType.RightShoe then
			observe(shoe, item:GetDescendants(), item.DescendantAdded, item.DescendantRemoving, conceal)
		end
	end
	scope:add(function()
		shoe:clean()
	end)
	scope:add(item:GetPropertyChangedSignal(PROP.Kind):Connect(classify))
	classify()
end

local function location(body: Model?, installed: boolean): Rules.Zone
	if not installed or body == nil or not body:IsDescendantOf(workspace) then
		return Rules.Zone.Outside
	end
	local root = body.PrimaryPart
	if root == nil then
		return Rules.Zone.Outside
	end
	local point = root.Position
	local u, v = Tower.residence(point)
	return Rules.zone(PLAN.Core, PLAN.Arrival, Structure.basins, u, v, (point.Y - PLAN.GroundY) * SCALE)
end

local scans: { [Player]: (boolean) -> () } = {}
local function watch(scope: Lifetime, player: Player)
	local visit = Scope.new()
	local current = player.Character
	local mode: Rules.Mode = Rules.Mode.Worn
	local function replace(body: Model?)
		visit:clean()
		current, mode = body, Rules.Mode.Worn
	end
	scope:add(function()
		scans[player] = nil
		replace(nil)
	end)
	scope:add(player.CharacterRemoving:Connect(function(body)
		if current == body then
			replace(nil)
		end
	end))
	scope:add(player.CharacterAdded:Connect(replace))
	scans[player] = function(installed)
		local body = current
		local nextMode: Rules.Mode = Rules.transition(mode, location(body, installed))
		if nextMode == mode then
			return
		end
		mode = nextMode
		if mode == Rules.Mode.Barefoot and body ~= nil then
			observe(visit, body:GetChildren(), body.ChildAdded, body.ChildRemoved, accessory)
		else
			visit:clean()
		end
	end
end

local session = Scope.new()
observe(session, Players:GetPlayers(), Players.PlayerAdded, Players.PlayerRemoving, watch)
local elapsed = 0
session:add(RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < Door.Scan then
		return
	end
	elapsed %= Door.Scan
	local world = workspace:FindFirstChild(Kit.WorldRoots.Dalbit)
	local installed = world ~= nil and world:FindFirstChild(Kit.Residence.Root) ~= nil
	for _, scan in scans do
		scan(installed)
	end
end))
session:add(script.Destroying:Connect(function()
	session:clean()
end))
