--!strict
-- A booked private room's look (brief 29, decision 33; README section 14 "HOUSE LIFE", "Host desk"; HostDesk's header,
-- "Private rooms"): the booker's DisplayName on the room's door plates (parts tagged Plate.Tag, Plate.RoomAttribute =
-- the room's id, every one of them; one line, shrunk to Plate.MinLine then cut; each washed by a Plate.WashLight on an
-- Attachment Plate.WashOut in front of its face; none: nothing to write) and the room's screens lit warm (the occupancy
-- glow, LS12: a Kit.Light GlowLight on each GlowParts part of the room's screens chunk, shining toward the corridor).
-- HostDesk is its one caller; values come from Kit.Party.
--   HostRooms.relook(room, booker?)     -- the room's look for its booker, made again on a new Building or after
--                                       -- replate; no booker: none
--   HostRooms.unlook(id)                -- destroys exactly what the room's look added
--   HostRooms.replate()                 -- every look is made again at its next relook (a door plate built, or given
--                                       -- another room)
--   HostRooms.counts(id) -> (lights, plates, washes) -- what the room's look added (the command bar's rooms call)
-- Types: Room (a Kit.Party.Rooms entry, the fields read here).
-- State: each room's look (what it added, on which Building), written here alone.
-- ModuleScript at ServerScriptService.DalbitNpcs.HostRooms. Mirror of studio/npc/HostRooms.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")
local TextService = game:GetService("TextService")

local Kit = require(ServerStorage.DalbitBuild.Kit)
local BuildingFrame = require(ServerStorage.DalbitBuild.BuildingFrame)
local PlaceNames = require(ServerStorage.DalbitBuild.PlaceNames)
local HostRules = require("./HostRules")

local P = Kit.Party

export type Room = { id: string, screens: string, out: { number } }
type Look = { added: { Instance }, building: Instance? }

local HostRooms = {}

local looks: { [string]: Look } = {} -- room id -> what the booking added

local function building(): Instance?
	local dalbit = workspace:FindFirstChild(PlaceNames.Root)
	return if dalbit ~= nil then dalbit:FindFirstChild(PlaceNames.Building) else nil
end

-- the Enum.FontWeight Kit names, an error naming it where Roblox has none
local function fontWeight(name: string): Enum.FontWeight
	local weight = Enum.FontWeight:FromName(name)
	if weight == nil then
		error("HostRooms: Kit names a font weight Roblox does not have: " .. name)
	end
	return weight
end

-- the world direction from a room to its corridor (a plan direction through the building frame), and the face of part
-- looking most that way
local function outOf(room: Room): Vector3
	return BuildingFrame.toWorldVector(Kit.Building, room.out[1], room.out[2], 0)
end
local function faceToward(part: BasePart, dir: Vector3): Enum.NormalId
	local best, bestDot = Enum.NormalId.Front, -math.huge
	for _, n in Enum.NormalId:GetEnumItems() do
		local d = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(n)):Dot(dir)
		if d > bestDot then
			best, bestDot = n, d
		end
	end
	return best
end
-- a part's depth along a face's normal, in studs
local function faceDepth(part: BasePart, face: Enum.NormalId): number
	local s = part.Size
	if face == Enum.NormalId.Front or face == Enum.NormalId.Back then
		return s.Z
	elseif face == Enum.NormalId.Left or face == Enum.NormalId.Right then
		return s.X
	end
	return s.Y
end
-- a face's width and height in studs
local function faceSize(part: BasePart, face: Enum.NormalId): (number, number)
	local s = part.Size
	if face == Enum.NormalId.Front or face == Enum.NormalId.Back then
		return s.X, s.Y
	elseif face == Enum.NormalId.Left or face == Enum.NormalId.Right then
		return s.Z, s.Y
	end
	return s.X, s.Z
end

-- the booker's name on a door plate: one line in LabelFont, Plate.Margin in from every edge, Plate.Line high; a name
-- wider than the plate shrinks to Plate.MinLine, then is cut at the plate's edge with no ellipsis (b29-plates-4). The
-- width is measured in SIGN_FONT, LabelFont's family at its weight (TextService.GetTextSize takes an Enum.Font)
local function plateText(part: BasePart, room: Room, name: string): (SurfaceGui, Attachment)
	local Q = P.Plate
	local face = faceToward(part, outOf(room))
	local w, h = faceSize(part, face)
	local words = string.upper(name)
	local innerW, innerH = (w - 2 * Q.Margin) * Q.Pps, (h - 2 * Q.Margin) * Q.Pps
	local line = math.min(Q.Line * Q.Pps, innerH)
	local wide = TextService:GetTextSize(words, line, Kit.Detail.SIGN_FONT, Vector2.new(math.huge, math.huge)).X
	local size, cut = HostRules.plateLine(wide, innerW, line, Q.MinLine * Q.Pps)
	local gui = Instance.new("SurfaceGui")
	gui.Name = Q.GuiName
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = Q.Pps
	gui.LightInfluence = Q.Light
	local inner = Instance.new("Frame")
	inner.BackgroundTransparency = Kit.Palette.Invisible.Transparency
	inner.Size = UDim2.new(1, -2 * Q.Margin * Q.Pps, 1, -2 * Q.Margin * Q.Pps)
	inner.Position = UDim2.fromOffset(Q.Margin * Q.Pps, Q.Margin * Q.Pps)
	inner.ClipsDescendants = true -- a name past the minimum is cut here
	inner.Parent = gui
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = Kit.Palette.Invisible.Transparency
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Font.new(Kit.Display.LabelFont, fontWeight(Kit.Display.LabelFontWeight))
	label.TextColor3 = Q.Color
	label.TextSize = size
	label.TextScaled = false
	label.TextWrapped = false
	label.TextTruncate = Enum.TextTruncate.None
	label.TextXAlignment = if cut then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	label.Text = words
	label.Parent = inner
	-- the plate's washer, WashOut in front of the named face: an Attachment in the plate, released with the name; both
	-- made before either is parented, so a failure leaves nothing on the plate
	local wash = Instance.new("Attachment")
	wash.Name = Q.WashName
	wash.Position = Vector3.FromNormalId(face) * (faceDepth(part, face) / 2 + Q.WashOut)
	Kit.light(wash, Q.WashLight)
	gui.Parent = part
	wash.Parent = part
	return gui, wash
end

function HostRooms.unlook(id: string)
	local look: Look? = looks[id]
	if look ~= nil then
		for _, inst in look.added do
			inst:Destroy()
		end
		looks[id] = nil
	end
end

function HostRooms.relook(room: Room, booker: Player?)
	local id = room.id
	local b = building()
	if booker == nil then
		HostRooms.unlook(id)
		return
	end
	local look: Look? = looks[id]
	if look ~= nil and look.building == b then
		return
	end
	HostRooms.unlook(id)
	-- recorded before anything is made, so whatever is made is destroyed on release even if a step fails
	local added = {}
	looks[id] = { added = added, building = b }
	local screens = if b ~= nil then b:FindFirstChild(room.screens, true) else nil
	if screens ~= nil then
		local dir = outOf(room)
		for _, part in screens:GetDescendants() do
			if part:IsA("BasePart") and P.GlowParts[part.Name] then
				local light = Kit.light(part, P.GlowLight, faceToward(part, dir))
				light.Name = P.GlowName
				table.insert(added, light)
			end
		end
	end
	for _, plate in CollectionService:GetTagged(P.Plate.Tag) do
		if
			plate:IsA("BasePart")
			and plate:IsDescendantOf(workspace)
			and plate:GetAttribute(P.Plate.RoomAttribute) == id
		then
			local ok, gui, wash = pcall(plateText, plate, room, booker.DisplayName)
			if ok then
				table.insert(added, gui)
				table.insert(added, wash)
			else
				warn("HostRooms: the plate " .. plate:GetFullName() .. ": " .. tostring(gui))
			end
		end
	end
end

function HostRooms.replate()
	for _, look in looks do
		look.building = nil
	end
end

function HostRooms.counts(id: string): (number, number, number)
	local look: Look? = looks[id]
	local added: { Instance } = if look ~= nil then look.added else {}
	local lights, plates, washes = 0, 0, 0
	for _, inst in added do
		if inst:IsA("SurfaceGui") then
			plates += 1
		elseif inst:IsA("Attachment") then
			washes += 1
		else
			lights += 1
		end
	end
	return lights, plates, washes
end

return HostRooms
