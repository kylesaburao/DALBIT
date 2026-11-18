-- The catalogue on show (phase 6c1; docs/detail-notes/6c-design.md decision 27; Kit.Profile.Display): the items in
-- the boutique's vitrines and on its long table, and the night's featured items in the 151 lift hall's vitrine.
--   Anchors: every Attachment tagged AnchorTag on a part (the builds make them, and any added later is taken up). Its
--     WorldCFrame is where an item's base sits, up its UpVector, the item's front (the wearer's -Z, a flair piece's
--     as it lies at a seat) toward its LookVector, out of the case to the viewer.
--   The boutique (Display = Places.Boutique): each slot's anchors (Slot attribute) take the slot's sold items in the
--     catalogue's order (DisplayRules.boutiqueItems), one each, in the anchors' Index order (then their names); an anchor
--     past the slot's items stays empty. A case whose slot has gone (DisplayRules.cases: the TONGS case, brief 74 item
--     36) shows its display-only items the same way.
--   The vitrine (Display = Places.Lift): the anchor of Index i shows the day's i-th featured item (DisplayRules.featured,
--     Featured of them). The day is the UTC day (ProfileRules.day on the server clock, the profile server's DAILY day),
--     so every server shows the same six; it is looked at every DayCheck seconds and the vitrine refilled when it
--     turns.
--   Each item is ProfileParts.display's Model (anchored, no collision, query or touch), its pivot on the anchor,
--     scaled to fill Fill of the anchor's Room attribute when it has one, up to MaxScale times life size or down as
--     far as it must (DisplayRules.fit, its extents measured in the anchor's frame; Model:ScaleTo about the pivot, so
--     its base stays on the anchor),
--     parented to the anchor's part and named by the Model format with the anchor's name; the anchor's Item attribute
--     is its id (none when empty). A refill keeps an anchor's Model when its item is unchanged.
--   Prompts: every ProximityPrompt tagged PromptTag gets the Item attribute the MOON panel's SHOP opens at (the client
--     reads it): a boutique prompt's (its Slot attribute) the slot's first sold item (DisplayRules.promptItem; none for a
--     case of display-only items), the vitrine's (no Slot) the day's
--     first featured item.
--     An item shown before its mesh template is ready (ProfileMeshes) is its parts version; when the template becomes
--     ready every anchor showing that item is rebuilt from the meshes (the ready signal, no polling).
-- Script (RunContext Legacy) at ServerScriptService.DalbitProfile.Displays. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/Displays.server.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local build = ServerStorage:WaitForChild("DalbitBuild")
local Kit = require(build:WaitForChild("Kit"))
local Catalogue = require(build:WaitForChild("Catalogue"))
local K = Kit.Profile
local D = K.Display
local folder = ReplicatedStorage:WaitForChild(K.Client.Folder)
local ProfileRules = require(folder:WaitForChild("ProfileRules"))
local DisplayRules = require(folder:WaitForChild("DisplayRules"))
-- the profile folder's modules this script finds by name
local NAME =
	table.freeze({ Parts = "ProfileParts", Meshes = "ProfileMeshes", Shared = "DalbitShared", Scope = "Scope" })
local ProfileParts = require(folder:WaitForChild(NAME.Parts))
local ProfileMeshes = require(folder:WaitForChild(NAME.Meshes))
local Scope = require(ReplicatedStorage:WaitForChild(NAME.Shared):WaitForChild(NAME.Scope))
local scope = Scope.new()
local DisplaySpare = require("./DisplaySpare").new(D)

-- the rules' values for the day alone (no star roster needed)
local R = ProfileRules.new(K, Catalogue, nil)

local function today(): number
	return ProfileRules.day(workspace:GetServerTimeNow(), R)
end

-- each slot's boutique items, in the catalogue's order
local bySlot = {}
for _, slot in DisplayRules.slots(Catalogue) do
	bySlot[slot] = DisplayRules.boutiqueItems(slot, Catalogue)
end
-- the cases of slots that have gone, their display-only items still on show (brief 74 item 36)
for _, slot in DisplayRules.cases(Catalogue) do
	bySlot[slot] = DisplayRules.boutiqueItems(slot, Catalogue)
end

local day = today()
local featured = DisplayRules.featured(day, Catalogue, D.Featured)

-- each anchor's item on show and its Model
local shown: { [Attachment]: { item: string, model: Model } } = {}

local warned = {}
local function warnOnce(key: string, message: string)
	if not warned[key] then
		warned[key] = true
		warn("Displays: " .. message)
	end
end

local function clear(a: Attachment)
	local s = shown[a]
	if s then
		s.model:Destroy()
		shown[a] = nil
	end
end

-- an item scaled to fill its share (Fill) of its anchor's Room, about its pivot (its base, on the anchor): up to
-- MaxScale when small, down when larger
local function fit(a: Attachment, model: Model)
	local room = a:GetAttribute(D.RoomAttribute)
	if typeof(room) ~= "Vector3" then
		return
	end
	local frame = a.WorldCFrame
	local lo = Vector3.one * math.huge
	local hi = -lo
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local h = p.Size / 2
			for _, sx in { -1, 1 } do
				for _, sy in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local c = frame:PointToObjectSpace(p.CFrame * Vector3.new(sx * h.X, sy * h.Y, sz * h.Z))
						lo, hi = lo:Min(c), hi:Max(c)
					end
				end
			end
		end
	end
	-- the anchor's frame has -Z out of the case (its LookVector), and the room's depth is centred, so the sign of Z
	-- doesn't matter to the fit
	local scale = DisplayRules.fit(lo, hi, room * D.Fill, D.MaxScale)
	if scale ~= 1 then
		model:ScaleTo(scale)
	end
end

local function show(a: Attachment, id: string?)
	local s = shown[a]
	if s and s.item == id and s.model.Parent == a.Parent then
		return
	end
	clear(a)
	local model = if id then ProfileParts.display(id, Kit, Catalogue, ProfileMeshes.session()) else nil
	if id and not model then
		warnOnce(id, id .. " has no parts to show")
	end
	if model then
		model.Name = string.format(D.Model, a.Name)
		model:PivotTo(a.WorldCFrame)
		fit(a, model)
		model.Parent = a.Parent
		shown[a] = { item = id :: string, model = model }
	end
	a:SetAttribute(D.ItemAttribute, if model then id else nil)
	DisplaySpare.apply(a, model ~= nil)
end

-- an anchor's index for ordering: its Index, or none (after every indexed one)
local function indexOf(a: Instance): number
	local i = a:GetAttribute(D.IndexAttribute)
	return if type(i) == "number" then i else math.huge
end

local function refresh()
	local want: { [Attachment]: string | false } = {}
	local boutique: { [string]: { Attachment } } = {}
	for _, a in CollectionService:GetTagged(D.AnchorTag) do
		if a:IsA("Attachment") and a.Parent and a.Parent:IsA("BasePart") then
			local place = a:GetAttribute(D.DisplayAttribute)
			if place == D.Places.Lift then
				local i = a:GetAttribute(D.IndexAttribute)
				want[a] = if type(i) == "number" then featured[i] or false else false
			elseif place == D.Places.Boutique then
				local slot = a:GetAttribute(D.SlotAttribute)
				if type(slot) == "string" and bySlot[slot] then
					boutique[slot] = boutique[slot] or {}
					table.insert(boutique[slot], a)
				else
					warnOnce("slot " .. tostring(slot), a:GetFullName() .. ": no slot with parts " .. tostring(slot))
					want[a] = false
				end
			else
				warnOnce("place " .. tostring(place), a:GetFullName() .. ": no display place " .. tostring(place))
				want[a] = false
			end
		end
	end
	for slot, anchors in boutique do
		table.sort(anchors, function(x, y)
			local ix, iy = indexOf(x), indexOf(y)
			if ix ~= iy then
				return ix < iy
			end
			return x.Name < y.Name
		end)
		for i, a in anchors do
			want[a] = bySlot[slot][i] or false
		end
	end
	for a in shown do
		if want[a] == nil then
			clear(a)
		end
	end
	for a, id in want do
		show(a, if id then id else nil)
	end
	for _, prompt in CollectionService:GetTagged(D.PromptTag) do
		if prompt:IsA("ProximityPrompt") then
			local slot = prompt:GetAttribute(D.SlotAttribute)
			local id = if type(slot) == "string" then DisplayRules.promptItem(slot, Catalogue) else featured[1]
			prompt:SetAttribute(D.ItemAttribute, id)
		end
	end
end

-- an anchor or prompt added or removed: one refresh after the burst (a whole build's anchors arrive together)
local pending = false
local function later()
	if not pending then
		pending = true
		task.defer(function()
			pending = false
			refresh()
		end)
	end
end
CollectionService:GetInstanceAddedSignal(D.AnchorTag):Connect(later)
CollectionService:GetInstanceRemovedSignal(D.AnchorTag):Connect(later)
CollectionService:GetInstanceAddedSignal(D.PromptTag):Connect(later)

refresh()

-- an item's mesh template became ready: each anchor showing it as parts is shown again, now from the meshes
scope:add(ProfileMeshes.session().onReady(function(id: string)
	for a, s in shown do
		if s.item == id then
			clear(a)
			show(a, id)
		end
	end
end))

-- the day's turn: the vitrine's next six
while true do
	task.wait(D.DayCheck)
	local d = today()
	if d ~= day then
		day = d
		featured = DisplayRules.featured(day, Catalogue, D.Featured)
		refresh()
	end
end
