-- The WORK uniforms (phase 6c2; docs/detail-notes/6c/6c2-plan.md; 6c-design.md decision 6, "Apron over own outfit"): the
-- role's piece over the player's own outfit, per Kit.Work.Uniforms, put on at clock-in and taken off at clock-out.
--
--   Uniform.wear(player, key)   -- puts uniform key (a Kit.Work.Uniforms key) on the player's character, now if its
--                               -- appearance has loaded, else once it has; worn again on each new character
--                               -- (CharacterAppearanceLoaded: its body parts and their scale are final then) until
--                               -- remove. Never yields (the dressing runs in its own thread)
--   Uniform.remove(player)      -- takes it off: the pieces go, the saved HumanoidDescription is applied again
--   Uniform.refresh(player)     -- the DJ headset follows the player's own HEAD item (below); Work calls it each Tick
--
-- A uniform's parts, each skipped where the character lacks the rig part it hangs from (an R6 body):
--   garments  Garments.dress(character, kinds, Kit.Npc.Garments): the house's Part garments (the apron, the chef front,
--             the waistcoat), each in a Folder Garment_<kind> under the character, removed at clock-out
--   jacket    the Jacket item of HouseLookData.STAFF[jacket][1].layered, added to the character's applied
--             HumanoidDescription as layered clothing over the player's own (the outermost layer); the description as
--             it was before is kept per character and applied again at clock-out
--   headset   the Catalogue item's parts (ProfileParts.wear, read only), in a Model under Kit.Work.UniformParts.Model.
--             The player's own HEAD item (the profile's Profile_HEAD Model) wins: the headset is worn only while the
--             HEAD slot is empty, so the two never clip (a cap or a toque under a headset); refresh follows an equip
--             made during the shift
--   parts     Uniform's own pieces (Kit.Work.UniformParts: the earpiece, the headband, the towel), sizes as shares of
--             the rig part they hang from, in the same Model
-- Every piece is massless, takes no collision, query or touch, and is welded to its rig part (Garments' and
-- ProfileParts' welded-piece properties), so it follows the pose and costs the player nothing. In a rig part's frame the
-- rig faces -Z and its right is +X.
-- ModuleScript at ServerScriptService.DalbitWork.Uniform. Mirror of
-- studio/services/ServerScriptService/DalbitWork/Uniform.luau in the project folder.
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local build = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(build:WaitForChild("Kit"))
local Catalogue = require(build:WaitForChild("Catalogue"))
local npcs = ServerScriptService:WaitForChild("DalbitNpcs")
local Garments = require(npcs:WaitForChild("Garments"))
local HouseLookData = require(npcs:WaitForChild("HouseLookData"))
local ProfileParts = require(ServerScriptService:WaitForChild("DalbitProfile"):WaitForChild("ProfileParts"))

local W = Kit.Work
local UP = W.UniformParts

local Uniform = {}

-- the profile's HEAD wearable's Model name (ProfileParts.wear names a worn slot's Model by Kit.Profile.Parts.Model)
local function ownHeadName(id: string): string?
	local item = Catalogue.Items[id]
	return item and string.format(Kit.Profile.Parts.Model, item.slot)
end

type State = {
	key: string,
	conns: { RBXScriptConnection },
	saved: { [Model]: HumanoidDescription }, -- each character's description before the jacket
	dressing: Model?,
}
local states: { [Player]: State } = {}

local function rigPart(character: Model, name: string): BasePart?
	local p = character:FindFirstChild(name)
	return if p and p:IsA("BasePart") then p else nil
end

-- one welded piece of a Palette entry's finish, shape a PartType name or nil (a block)
local function piece(parent: Instance, part: BasePart, name: string, size: Vector3, at: CFrame, finish, shape: string?)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Material = finish[1]
	p.Color = finish[2]
	if shape then
		p.Shape = Enum.PartType[shape]
	end
	p.Anchored = false
	p.Massless = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.CFrame = part.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0 = part
	weld.Part1 = p
	weld.C0 = at
	weld.C1 = CFrame.identity
	weld.Parent = p
	p.Parent = parent
	return p
end

-- a Cylinder's axis is its X: turned upright
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

local MAKE = {}

-- a bud in the right ear and its lead hanging down to the collar
function MAKE.Earpiece(spec, part: BasePart, parent: Instance)
	local s = part.Size
	local bud = spec.bud * s.X
	piece(parent, part, "EarpieceBud", Vector3.new(bud, bud, bud), CFrame.new(s.X / 2, 0, 0), spec.finish, "Ball")
	local drop, coil = spec.drop * s.Y, spec.coil * s.X
	piece(parent, part, "EarpieceLead", Vector3.new(drop, coil, coil), CFrame.new(s.X / 2, -drop / 2, 0) * UPRIGHT,
		spec.finish, "Cylinder")
end

-- a band round the brow: four strips round the head's box, standoff thick, standing off it by half that
function MAKE.Headband(spec, part: BasePart, parent: Instance)
	local s = part.Size
	local h, t = spec.band * s.Y, spec.standoff * s.X
	local y = spec.brow * s.Y
	local fz, sx = s.Z / 2 + t / 2, s.X / 2 + t / 2
	piece(parent, part, "HeadbandFront", Vector3.new(s.X + 2 * t, h, t), CFrame.new(0, y, -fz), spec.finish)
	piece(parent, part, "HeadbandBack", Vector3.new(s.X + 2 * t, h, t), CFrame.new(0, y, fz), spec.finish)
	piece(parent, part, "HeadbandLeft", Vector3.new(t, h, s.Z), CFrame.new(-sx, y, 0), spec.finish)
	piece(parent, part, "HeadbandRight", Vector3.new(t, h, s.Z), CFrame.new(sx, y, 0), spec.finish)
end

-- a bar towel folded over the left shoulder: over its top, half its length down the front and half down the back
function MAKE.Towel(spec, part: BasePart, parent: Instance)
	local s = part.Size
	local w, len, t = spec.width * s.X, spec.length * s.Y, spec.thick * s.Z
	local x = -(s.X / 2 - w / 2)
	local fz = s.Z / 2 + t / 2
	piece(parent, part, "TowelTop", Vector3.new(w, t, s.Z + 2 * t), CFrame.new(x, s.Y / 2 + t / 2, 0), spec.finish)
	piece(parent, part, "TowelFront", Vector3.new(w, len / 2, t), CFrame.new(x, s.Y / 2 - len / 4, -fz), spec.finish)
	piece(parent, part, "TowelBack", Vector3.new(w, len / 2, t), CFrame.new(x, s.Y / 2 - len / 4, fz), spec.finish)
end

local function jacketOf(look: string)
	local looks = HouseLookData.STAFF[look]
	for _, it in if looks and looks[1] then looks[1].layered else {} do
		if it.kind == "Jacket" then
			return it
		end
	end
	return nil
end

local function humanoidOf(character: Model): Humanoid?
	return character:FindFirstChildOfClass("Humanoid")
end

-- the jacket over the player's own layers; the description before it kept for the character
local function putJacket(state: State, character: Model, look: string)
	local item = jacketOf(look)
	local humanoid = humanoidOf(character)
	if not item or not humanoid or state.saved[character] then
		return
	end
	local ok, err = pcall(function()
		local saved = humanoid:GetAppliedDescription()
		local desc = saved:Clone()
		local list = desc:GetAccessories(true)
		local order = 0
		for _, a in list do
			if a.IsLayered and a.Order then
				order = math.max(order, a.Order + 1)
			end
		end
		table.insert(list, { AssetId = item.id, AccessoryType = Enum.AccessoryType.Jacket, IsLayered = true,
			Order = order })
		desc:SetAccessories(list, true)
		state.saved[character] = saved
		humanoid:ApplyDescription(desc)
	end)
	if not ok then
		warn("DalbitWork: the uniform's jacket: " .. tostring(err))
	end
end

local function restore(state: State, character: Model)
	local saved = state.saved[character]
	state.saved[character] = nil
	local humanoid = humanoidOf(character)
	if saved and humanoid and character.Parent then
		local ok, err = pcall(humanoid.ApplyDescription, humanoid, saved)
		if not ok then
			warn("DalbitWork: the uniform's jacket off: " .. tostring(err))
		end
	end
end

-- the uniform's own Model under the character (its part pieces and the headset), made when missing
local function holder(character: Model): Model
	local m = character:FindFirstChild(UP.Model)
	if not m then
		m = Instance.new("Model")
		m.Name = UP.Model
		m.Parent = character
	end
	return m :: Model
end

local function strip(character: Model, key: string)
	local u = W.Uniforms[key]
	for _, kind in u and u.garments or {} do
		local f = character:FindFirstChild("Garment_" .. kind)
		if f then
			f:Destroy()
		end
	end
	local m = character:FindFirstChild(UP.Model)
	if m then
		m:Destroy()
	end
end

local HEADSET = "Headset" -- the headset's Model under the uniform's own

local function headset(character: Model, id: string)
	local m = holder(character)
	local own = ownHeadName(id)
	local worn = m:FindFirstChild(HEADSET)
	local mine = own ~= nil and character:FindFirstChild(own) ~= nil
	if mine and worn then
		worn:Destroy()
	elseif not mine and not worn then
		local ok, model = pcall(ProfileParts.wear, character, id, Kit, Catalogue)
		if ok and model then
			model.Name = HEADSET
			model.Parent = m
		elseif not ok then
			warn("DalbitWork: the headset: " .. tostring(model))
		end
	end
end

-- puts the uniform on the character afresh (its pieces made again; the jacket once per character)
local function dress(player: Player, state: State, character: Model)
	if state.dressing == character then
		return
	end
	state.dressing = character
	local u = W.Uniforms[state.key]
	if u.jacket then
		putJacket(state, character, u.jacket)
	end
	-- clocked out, or a new character, while the jacket went on
	if states[player] ~= state or player.Character ~= character then
		state.dressing = nil
		if states[player] ~= state then
			restore(state, character)
		end
		return
	end
	strip(character, state.key)
	if u.garments then
		local ok, err = pcall(Garments.dress, character, u.garments, Kit.Npc.Garments)
		if not ok then
			warn("DalbitWork: the uniform's garments: " .. tostring(err))
		end
	end
	if u.parts or u.headset then
		local m = holder(character)
		for _, name in u.parts or {} do
			local spec = UP[name]
			local part = rigPart(character, spec.part)
			if part then
				MAKE[name](spec, part, m)
			end
		end
		if u.headset then
			headset(character, u.headset)
		end
	end
	state.dressing = nil
end

local function dressSoon(player: Player, state: State, character: Model?)
	if character and player:HasAppearanceLoaded() then
		task.spawn(dress, player, state, character)
	end
end

function Uniform.wear(player: Player, key: string)
	assert(W.Uniforms[key], "Uniform.wear: no uniform " .. tostring(key))
	Uniform.remove(player)
	local state: State = { key = key, conns = {}, saved = {}, dressing = nil }
	states[player] = state
	table.insert(state.conns, player.CharacterAppearanceLoaded:Connect(function(character)
		task.spawn(dress, player, state, character)
	end))
	table.insert(state.conns, player.CharacterRemoving:Connect(function(character)
		state.saved[character] = nil
		if state.dressing == character then
			state.dressing = nil
		end
	end))
	dressSoon(player, state, player.Character)
end

function Uniform.remove(player: Player)
	local state = states[player]
	if not state then
		return
	end
	states[player] = nil
	for _, c in state.conns do
		c:Disconnect()
	end
	local character = player.Character
	if character then
		strip(character, state.key)
		-- a jacket still going on is taken off by its own thread once it is on
		if state.dressing ~= character then
			task.spawn(restore, state, character)
		end
	end
end

function Uniform.refresh(player: Player)
	local state = states[player]
	local character = player.Character
	local u = state and W.Uniforms[state.key]
	if u and u.headset and character and state.dressing == nil and player:HasAppearanceLoaded() then
		headset(character, u.headset)
	end
end

return Uniform
