--!strict
-- The WORK uniforms (6c-design.md decision 6, "Apron over own outfit"): the role's piece over the player's own outfit, per
-- WorkConfig.Uniforms, put on at clock-in and taken off at clock-out. ModuleScript at ServerScriptService.DalbitWork.Uniform.
--
--   Uniform.new(ctx) -> Uniform   ctx: { W (the WorkConfig), Kit, Catalogue, Garments, HouseLookData, ProfileParts, say }
--   uniform.wear(player, key, piping?)  puts the uniform (a WorkConfig.Uniforms key) on the player's character, now if its
--                                 appearance has loaded, else once it has; worn again on each new character
--                                 (CharacterAppearanceLoaded: its body parts and their scale are final then) until remove.
--                                 Never yields (the dressing runs in its own thread); an unknown key is warned and wears nothing.
--                                 `piping`, a Kit.Profile.Finish name (a SENIOR or LEAD rank's), adds a band round the hem of
--                                 a uniform with a garment or a jacket (WorkPiping): a thin Part welded to WorkConfig.Piping.Part
--   uniform.remove(player)        takes it off: the pieces go, the saved HumanoidDescription is applied again
--   uniform.refresh(player)       the DJ headset follows the player's own HEAD item (below); Work calls it each Tick
--   uniform.destroy()             every player's uniform off, every connection gone
--
-- A uniform's parts, each a Garments kind (the house's Part garments, each in a Folder Garment_<kind> under the character,
-- sized as fractions of the rig part it hangs from, so any body fits) and each skipped where the rig lacks its part:
--   garments  the apron, the chef front, the waistcoat; parts  the earpiece, the headband, the towel
--   jacket    the Jacket item of HouseLookData.STAFF[jacket][1].layered, added to the character's applied
--             HumanoidDescription as layered clothing over the player's own (UniformJacket); the description as it was
--             before is kept per character and applied again at clock-out
--   headset   the Catalogue item's parts (ProfileParts.wear, read only), in a Model under WorkConfig.UniformParts.Model.
--             The player's own HEAD item (the profile's Profile_HEAD Model) wins: the headset is worn only while the HEAD
--             slot is empty, so the two never clip (a cap or a toque under a headset); refresh follows an equip made
--             during the shift
-- Every piece is massless, takes no collision, query or touch and is welded to its rig part (Garments' and ProfileParts'
-- welded-piece properties), so it follows the pose and costs the player nothing.
-- Types: Ctx, Uniform.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkPiping = require(ReplicatedStorage.DalbitWork.WorkPiping)
local UniformJacket = require("./UniformJacket")
local WorkPaths = require("./WorkPaths")

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))
type CatalogueT = typeof(require(ServerStorage.DalbitBuild.Catalogue))
type GarmentsT = typeof(require(ServerScriptService.DalbitNpcs.Garments))
type HouseLookDataT = typeof(require(ServerScriptService.DalbitNpcs.HouseLookData))
type ProfilePartsT = typeof(require(ReplicatedStorage.DalbitProfile.ProfileParts))

export type Ctx = {
	W: WorkConfig.Config,
	Kit: KitT,
	Catalogue: CatalogueT,
	Garments: GarmentsT,
	HouseLookData: HouseLookDataT,
	ProfileParts: ProfilePartsT,
	say: (reason: string, message: string) -> (),
}
export type Uniform = {
	wear: (player: Player, key: string, piping: string?) -> (),
	remove: (player: Player) -> (),
	refresh: (player: Player) -> (),
	destroy: () -> (),
}

type State = {
	key: string,
	piping: string?, -- the Kit.Profile.Finish name of the rank's piping

	scope: Scope.Scope,
	saved: { [Model]: HumanoidDescription? }, -- each character's description before the jacket
	dressing: Model?,
}

local Uniform = {}

local JACKET_KIND = "Jacket" -- HouseLookData's item kind of a jacket
local HUMANOID_CLASS = "Humanoid" -- the class a character's Humanoid is found by
local HEADSET_MODEL = "Headset" -- the headset's Model under the uniform's own

local function humanoidOf(character: Model): Humanoid?
	return character:FindFirstChildOfClass(HUMANOID_CLASS)
end

local function jacketId(ctx: Ctx, look: string): number?
	local looks = ctx.HouseLookData.STAFF[look]
	local first = if looks ~= nil then looks[1] else nil
	if first == nil then
		ctx.say("jacket:" .. look, "DalbitWork.Uniform: no staff look " .. look .. " for its jacket")
		return nil
	end
	for _, item in first.layered do
		if item.kind == JACKET_KIND then
			return item.id
		end
	end
	ctx.say("jacket:" .. look, "DalbitWork.Uniform: the staff look " .. look .. " has no jacket")
	return nil
end

-- the Garments kinds a uniform wears: its garments, then its parts
local function kindsOf(u: WorkConfig.Uniform): { string }
	local kinds: { string } = {}
	table.move(u.garments or {}, 1, #(u.garments or {}), 1, kinds)
	table.move(u.parts or {}, 1, #(u.parts or {}), #kinds + 1, kinds)
	return kinds
end

local function strip(ctx: Ctx, character: Model, key: string)
	for _, kind in kindsOf(ctx.W.Uniforms[key]) do
		local folder = character:FindFirstChild(WorkPaths.Garment .. kind)
		if folder ~= nil then
			folder:Destroy()
		end
	end
	local holder = character:FindFirstChild(ctx.W.UniformParts.Model)
	if holder ~= nil then
		holder:Destroy()
	end
end

local function restore(state: State, character: Model)
	local saved = state.saved[character]
	state.saved[character] = nil
	local humanoid = humanoidOf(character)
	if saved ~= nil and humanoid ~= nil and character.Parent ~= nil then
		UniformJacket.restore(humanoid, saved)
	end
end

local function putJacket(ctx: Ctx, state: State, character: Model, look: string)
	local id = jacketId(ctx, look)
	local humanoid = humanoidOf(character)
	if id == nil or humanoid == nil or state.saved[character] ~= nil then
		return
	end
	local saved = UniformJacket.put(humanoid, id)
	if saved ~= nil then
		state.saved[character] = saved
	end
end

-- the uniform's own Model under the character (the headset), made when missing
local function holder(ctx: Ctx, character: Model): Instance
	local found = character:FindFirstChild(ctx.W.UniformParts.Model)
	if found ~= nil then
		return found
	end
	local m = Instance.new("Model")
	m.Name = ctx.W.UniformParts.Model
	m.Parent = character
	return m
end

local function ownHeadName(ctx: Ctx, id: string): string?
	local item = ctx.Catalogue.Items[id]
	return if item ~= nil then string.format(ctx.Kit.Profile.Parts.Model, item.slot) else nil
end

local function headset(ctx: Ctx, character: Model, id: string)
	local parent = holder(ctx, character)
	local own = ownHeadName(ctx, id)
	local worn = parent:FindFirstChild(HEADSET_MODEL)
	local mine = own ~= nil and character:FindFirstChild(own) ~= nil
	if mine and worn ~= nil then
		worn:Destroy()
	elseif not mine and worn == nil then
		local ok, model = pcall(function(): Model?
			local made = ctx.ProfileParts.wear(character, id, ctx.Kit, ctx.Catalogue)
			return made
		end)
		if ok and model ~= nil then
			model.Name = HEADSET_MODEL
			model.Parent = parent
		elseif not ok then
			ctx.say("headset", "DalbitWork.Uniform: the headset: " .. tostring(model))
		end
	end
end

-- the rank's piping: a thin band welded round the rig part's hem, in the uniform's own Model
local function pipe(ctx: Ctx, character: Model, finishName: string)
	local part = character:FindFirstChild(ctx.W.Piping.Part)
	if part == nil or not part:IsA("BasePart") then
		ctx.say(
			"piping",
			"DalbitWork.Uniform: no " .. ctx.W.Piping.Part .. " on the character, so its rank piping is not worn"
		)
		return
	end
	local parent = holder(ctx, character)
	if parent:FindFirstChild(ctx.W.Piping.Name) ~= nil then
		return
	end
	local spec = WorkPiping.spec({ part.Size.X, part.Size.Y, part.Size.Z }, ctx.W.Piping)
	local finish = ctx.ProfileParts.finish(ctx.Kit, finishName)
	local band = Instance.new("Part")
	band.Name = ctx.W.Piping.Name
	band.Size = Vector3.new(spec.size[1], spec.size[2], spec.size[3])
	band.Material = finish[1]
	band.Color = finish[2]
	band.Transparency = finish.Transparency
	band.Reflectance = finish.Reflectance
	band.Massless = true
	band.CanCollide = false
	band.CanQuery = false
	band.CanTouch = false
	band.CastShadow = false
	band.Anchored = false
	local at = CFrame.new(0, spec.y, 0)
	band.CFrame = part.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0 = part
	weld.Part1 = band
	weld.C0 = at
	weld.C1 = CFrame.identity
	weld.Parent = band
	band.Parent = parent
end

local function wearKinds(ctx: Ctx, character: Model, u: WorkConfig.Uniform)
	local kinds = kindsOf(u)
	if #kinds == 0 then
		return
	end
	local ok, err = pcall(function()
		ctx.Garments.dress(character, kinds, ctx.Kit.Npc.Garments)
	end)
	if not ok then
		ctx.say("garments", "DalbitWork.Uniform: the garments: " .. tostring(err))
	end
end

function Uniform.new(ctx: Ctx): Uniform
	local states: { [Player]: State } = {}
	local W = ctx.W

	-- puts the uniform on the character afresh (its pieces made again; the jacket once per character)
	local function dress(player: Player, state: State, character: Model)
		if state.dressing == character then
			return
		end
		state.dressing = character
		local u = W.Uniforms[state.key]
		if u.jacket ~= nil then
			putJacket(ctx, state, character, u.jacket)
		end
		-- clocked out, or a new character, while the jacket went on
		if states[player] ~= state or player.Character ~= character then
			state.dressing = nil
			if states[player] ~= state then
				restore(state, character)
			end
			return
		end
		strip(ctx, character, state.key)
		wearKinds(ctx, character, u)
		if state.piping ~= nil and WorkPiping.pipes(u) then
			pipe(ctx, character, state.piping)
		end
		if u.headset ~= nil then
			headset(ctx, character, u.headset)
		end
		state.dressing = nil
	end

	local function dressSoon(player: Player, state: State, character: Model?)
		if character ~= nil and player:HasAppearanceLoaded() then
			task.spawn(dress, player, state, character)
		end
	end

	local function remove(player: Player)
		local state = states[player]
		if state == nil then
			return
		end
		states[player] = nil
		state.scope:clean()
		local character = player.Character
		if character ~= nil then
			strip(ctx, character, state.key)
			-- a jacket still going on is taken off by its own thread once it is on
			if state.dressing ~= character then
				task.spawn(restore, state, character)
			end
		end
	end

	local function wear(player: Player, key: string, piping: string?)
		if W.Uniforms[key] == nil then
			ctx.say("wear:" .. key, "DalbitWork.Uniform: no uniform " .. key)
			return
		end
		remove(player)
		local state: State = { key = key, piping = piping, scope = Scope.new(), saved = {}, dressing = nil }
		states[player] = state
		state.scope:add(player.CharacterAppearanceLoaded:Connect(function(character)
			task.spawn(dress, player, state, character)
		end))
		state.scope:add(player.CharacterRemoving:Connect(function(character)
			state.saved[character] = nil
			if state.dressing == character then
				state.dressing = nil
			end
		end))
		dressSoon(player, state, player.Character)
	end

	local function refresh(player: Player)
		local state = states[player]
		local character = player.Character
		if state == nil or character == nil then
			return
		end
		local id = W.Uniforms[state.key].headset
		if id ~= nil and state.dressing == nil and player:HasAppearanceLoaded() then
			headset(ctx, character, id)
		end
	end

	local function destroy()
		for player in table.clone(states) do
			remove(player)
		end
	end

	return { wear = wear, remove = remove, refresh = refresh, destroy = destroy }
end

return Uniform
