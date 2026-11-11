--!strict
-- ProfileLook: what the profile shows on a player's character and what it hands the table: the title under the name and
-- the wearable pieces welded on the rig (decisions 23 and 25, 6a-14). The profile server owns the states and passes each
-- one in.
--   Title: a BillboardGui on the character's head (Kit.Profile.Title), its text the equipped title's name; none without
--     a title. The VIP title (Kit.Store.VipTitle) is in gold (Kit.Profile.Finish.Gold's colour), every other in Led. It stands over any item worn on the head, raised when a big head's item would reach it.
--   Wearables: each equipped PIN, NECK, HEAD, FACE, POCKET and HAND item (the catalogue's PartSlots with a rig part) is
--     built by ProfileParts and welded to the character's rig part, one Model per slot under the character, rebuilt when
--     the slot's item changes or its Model is gone, removed when cleared. An item whose rig part is missing is tried
--     again at the next call; a build that errors warns with the player and item.
--
--   ProfileLook.new(d) -> Look          d: { Kit, Catalogue, ProfileParts, Meshes } (Meshes: ProfileMeshes.session(); a worn
--                                       item built before its mesh template is ready stays parts until rebuilt)
--   look.wear(player, s, v, fresh?)     the view's equips on the character; fresh rebuilds every one (a new character,
--                                       or its appearance loaded)
--   look.showTitle(player, s)           the title for s.title on the head, or none
--   look.flairOf(v) -> (set, key)       the table flair Setting.equip takes (ProfileParts.flairSet) and a key for it
-- Types: Deps, Look. Owner: the profile server. Values: Kit.Profile.Title (Name, Width, Height, Offset, MaxDistance),
-- Kit.Display (LabelFont, LabelFontWeight, Led, Glass, GlassTransparency), Kit.Store.VipTitle, Kit.Profile.Finish.Gold. Offline test: none (Instances only).
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileLook. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileLook.luau.
local ProfileState = require("./ProfileState")

local ProfileLook = {}

export type Deps = { Kit: any, Catalogue: any, ProfileParts: any, Meshes: any }
export type Look = {
	wear: (player: Player, s: ProfileState.State, v: any, fresh: boolean?) -> (),
	showTitle: (player: Player, s: ProfileState.State) -> (),
	flairOf: (v: any) -> ({ [string]: string }, string),
}

-- the names the title and the rig parts are found by
local NAME = table.freeze({ Head = "Head", Label = "Label", HeadSlot = "Head" })

function ProfileLook.new(d: Deps): Look
	local Kit, Catalogue, ProfileParts, Meshes = d.Kit, d.Catalogue, d.ProfileParts, d.Meshes
	local T = Kit.Profile.Title
	-- the wearable slots (a rig part to weld to) in the catalogue's order, and those worn on the head (the title stands
	-- over them)
	local wearable: { string } = {}
	local onHead: { [string]: boolean } = {}
	for _, slot in Catalogue.Slots do
		local part = Catalogue.PartSlots[slot]
		if part ~= nil and part.on ~= nil then
			table.insert(wearable, slot)
			onHead[slot] = part.on == NAME.HeadSlot
		end
	end

	-- the title's height over the head's centre: Title.Offset, or higher when an item on the head reaches the title's
	-- bottom there (a scaled-up head's)
	local function titleOffset(s: ProfileState.State): number
		local top = -math.huge
		for slot, w in s.worn do
			if onHead[slot] == true and w.top ~= nil then
				top = math.max(top, w.top)
			end
		end
		return math.max(T.Offset, top + T.Height / 2)
	end

	local labelWeight = Enum.FontWeight:FromName(Kit.Display.LabelFontWeight)
	if labelWeight == nil then
		warn(
			"DalbitProfile: Kit.Display's weight "
				.. tostring(Kit.Display.LabelFontWeight)
				.. " is no Enum.FontWeight; titles are Regular"
		)
		labelWeight = Enum.FontWeight.Regular
	end

	local function newTitleGui(head: BasePart): BillboardGui
		local gui = Instance.new("BillboardGui")
		gui.Name = T.Name
		gui.Size = UDim2.fromScale(T.Width, T.Height)
		gui.MaxDistance = T.MaxDistance
		gui.LightInfluence = 0 -- an LED's light, never shaded by the room
		gui.Adornee = head
		local label = Instance.new("TextLabel")
		label.Name = NAME.Label
		label.Size = UDim2.fromScale(1, 1) -- the whole billboard
		label.BackgroundTransparency = 1 -- no plate: the words alone
		label.TextScaled = true
		label.FontFace = Font.new(Kit.Display.LabelFont, labelWeight)
		label.TextColor3 = Kit.Display.Led
		label.TextStrokeColor3 = Kit.Display.Glass
		label.TextStrokeTransparency = Kit.Display.GlassTransparency
		label.Parent = gui
		gui.Parent = head
		return gui
	end

	local function showTitle(player: Player, s: ProfileState.State)
		local character = player.Character
		local head = if character ~= nil then character:FindFirstChild(NAME.Head) else nil
		if head == nil or not head:IsA("BasePart") then
			return
		end
		local found = head:FindFirstChild(T.Name)
		local gui = if found ~= nil and found:IsA("BillboardGui") then found else nil
		local item = Catalogue.Items[s.title or ""]
		if item == nil then
			if gui ~= nil then
				gui:Destroy()
			end
			return
		end
		if gui == nil then
			gui = newTitleGui(head)
		end
		local shown = gui :: BillboardGui
		shown.StudsOffset = Vector3.new(0, titleOffset(s), 0)
		local label = shown:FindFirstChild(NAME.Label)
		if label ~= nil and label:IsA("TextLabel") then
			label.Text = item.name
			label.TextColor3 = if item.id == Kit.Store.VipTitle then Kit.Profile.Finish.Gold[2] else Kit.Display.Led
		end
	end

	local function wearSlot(player: Player, s: ProfileState.State, character: Model, slot: string, want: string?)
		local cur: ProfileState.Worn? = s.worn[slot]
		if cur ~= nil and (cur.id ~= want or cur.model.Parent ~= character) then
			cur.model:Destroy()
			s.worn[slot] = nil
			cur = nil
		end
		if want == nil or cur ~= nil then
			return
		end
		local ok, model, top = pcall(ProfileParts.wear, character, want, Kit, Catalogue, Meshes)
		if ok and model ~= nil then
			model.Parent = character
			s.worn[slot] = { id = want, model = model, top = top }
		elseif not ok then
			warn("DalbitProfile: " .. want .. " on " .. player.Name .. ": " .. tostring(model))
		end
	end

	-- the equipped wearables on the player's character (the view's equips): each slot's Model rebuilt when its item
	-- changes or its Model is gone, removed when cleared; fresh, every one rebuilt
	local function wear(player: Player, s: ProfileState.State, v: any, fresh: boolean?)
		local character = player.Character
		if character == nil then
			return
		end
		if fresh == true or s.wornIn ~= character then
			for _, w in s.worn do
				w.model:Destroy()
			end
			table.clear(s.worn)
			s.wornIn = character
		end
		for _, slot in wearable do
			wearSlot(player, s, character, slot, v.equipped[slot])
		end
	end

	local function flairOf(v: any): ({ [string]: string }, string)
		local set: { [string]: string } = ProfileParts.flairSet(Kit, v.equipped)
		local parts = {}
		for name, id in set do
			table.insert(parts, name .. "=" .. id)
		end
		table.sort(parts)
		return set, table.concat(parts, ",")
	end

	return { wear = wear, showTitle = showTitle, flairOf = flairOf }
end

return table.freeze(ProfileLook)
