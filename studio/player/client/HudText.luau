--!strict
-- Every screen text (docs/ops/rules.md "Screen UI"; README section 15, "House UI kit"): the one way a screen UI client
-- makes a TextLabel, TextButton or TextBox and sets its words and its look, from ReplicatedStorage.DalbitDisplay
-- (Kit.Display): every word in the HUD face, HudFont at HudFontWeight (Regular, with a warning, where Roblox has no
-- weight of that name), in capitals, at one of the spacing system's text sizes, in one of the text
-- roles (Primary, Secondary, Disabled, Inverted: Kit.Display's Text<Role> colour and Text<Role>Transparency).
-- A text keeps its own case only when it is marked with one of Keep's reasons: words a player typed (the staff's
-- banner box and the banner they send) and a track's title. Nothing else in a client sets a text's words, font,
-- colour, transparency, size or line height (studio/gates/tests/screen_text_test.py checks it). The 3D displays
-- (SurfaceGuis) are not screen UI and keep the world face, LabelFont at LabelFontWeight: one that draws its texts
-- through HudText makes them with `face` World. The rings and glass plates round screen text take their roles
-- here too (Kit.Display's ring and plate roles).
-- API:
--   HudText.new(class, parent, opts) -> the instance: class "TextLabel", "TextButton" or "TextBox"; opts (all
--     optional): text, role (default "Primary"), size ("Chip", "Label", "Title", "Message" or "Control": Kit.Display's <size>TextSize;
--     default "Chip"), scaled (true: TextScaled to its box instead of a size), lines (true: several lines, its height
--     following them, AutomaticSize Y, at Kit.Display.LineHeight), keep (a Keep reason), face (a Face: Hud, the
--     default, or World for an in-world SurfaceGui's text). A TextLabel's background is
--     clear; a button's or box's is its caller's.
--   HudText.pixels(inst, px): set the base text size from HudLook.screen, as with new option pixels.
--   HudText.scale(inst, s): its size at the HUD scale `s` (a text whose parent has no UIScale: an edge disc's word).
--   HudText.text(inst, text): its words, in capitals unless it was made with `keep`.
--   HudText.accent(label, colour) applies a Kit-owned accent at the current text role’s opacity.
--   HudText.role(inst, role, tween?): its role's colour and transparency, faded over TweenInfo `tween` when given.
--   HudText.show(inst, shown, tween?): its role's transparency or fully clear (a text fading in or out whole).
--   HudText.placeholder(box, text): a TextBox's hint, in capitals, in the Secondary role over the glass.
--   HudText.width(text, size, keep?, face?): the px width of `text` as shown at a size name (in capitals, or in its own
--     case with a Keep reason) in a Face (default Hud), for sizing a chip or a display's row. It yields (TextService's
--     measure, in a pcall tried Kit.Display.MeasureTries times) and never raises for a failed measure: past the tries
--     it warns once per text and returns its estimate, in the Hud face the HUD face's measured advances
--     (HudFontMetrics.width), in the World face HudLayout.estimateWidth at Kit.Display.TextAdvanceEstimate (the table
--     is HudFont's alone). A size or face that isn't one of the names is a caller's error and raises.
--   HudText.upper(text): the capitals a text is shown in.
--   HudText.ring(parent, role) -> a UIStroke round parent's border, RingWidth wide, in a ring role (Rest, Lit, Strong,
--     Disabled: Kit.Display's Ring<Role> colour and Ring<Role>Transparency).
--   HudText.ringRole(ring, role, tween?): its ring role, faded over TweenInfo `tween` when given.
--   HudText.plate(frame, role) -> frame as a glass plate in a plate role (Panel, Solid: Plate<Role> at
--     Plate<Role>Transparency), its GlassEdge line (a UIStroke, returned) at Plate<Role>EdgeTransparency.
-- Names (frozen tables, for callers to pass instead of writing a name out; a plain string naming one still works):
--   HudText.Role.<r>: the text roles (Primary, Secondary, Disabled, Inverted);
--   HudText.Size.<s>: the text sizes (Chip, Label, Title, Message, Control);
--   HudText.RingRole.<r>: the ring roles (Rest, Lit, Strong, Disabled);
--   HudText.PlateRole.<r>: the plate roles (Panel, Solid, Opaque);
--   HudText.Keep.<k>: the reasons a text keeps its own case (Typed, Track);
--   HudText.Face.<f>: the faces (Hud: every screen text; World: an in-world SurfaceGui's text).
-- text, role and show take a TextLabel, TextButton or TextBox and error naming anything else.
-- Each role name is checked against Kit.Display's TextRoles, RingRoles and PlateRoles when the module loads (a warning
-- names any Kit doesn't list).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudText. Mirror of studio/player/client/HudText.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local HudFontMetrics = require("./HudFontMetrics")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local PlayerNames = require("./PlayerNames")

-- the shared PlaceNames' type from its static path; the runtime require below waits for it by name
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
local SHARED = PlayerNames.Shared
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local look = ReplicatedStorage:WaitForChild(P.Display) -- Kit.Display, the house UI kit
local function kit(name: string): any
	return look:GetAttribute(name)
end

local HudText = {}

-- the reasons a text keeps its own case
HudText.Keep = table.freeze({
	Typed = "Typed", -- words a player typed
	Track = "Track", -- a track's title
})

-- the text roles (Kit.Display.TextRoles: Text<Role> and Text<Role>Transparency)
HudText.Role = table.freeze({
	Primary = "Primary",
	Secondary = "Secondary",
	Disabled = "Disabled",
	Inverted = "Inverted",
	Brass = "Brass",
	Robux = "Robux",
})

-- the text sizes (Kit.Display's <Size>TextSize)
HudText.Size = table.freeze({
	Chip = "Chip",
	Label = "Label",
	Title = "Title",
	Message = "Message",
	Control = "Control",
})

-- the ring roles (Kit.Display.RingRoles: Ring<Role> and Ring<Role>Transparency)
HudText.RingRole = table.freeze({
	Rest = "Rest",
	Lit = "Lit",
	Strong = "Strong",
	Disabled = "Disabled",
})

-- the plate roles (Kit.Display.PlateRoles: Plate<Role>Transparency and Plate<Role>EdgeTransparency)
HudText.PlateRole = table.freeze({
	Panel = "Panel",
	Solid = "Solid",
	Opaque = "Opaque",
})

-- the faces: Hud (Kit.Display's HudFont, every screen text) and World (LabelFont, an in-world SurfaceGui's text)
export type Face = "Hud" | "World"
-- each name typed as its own singleton, so a caller passes HudText.Face.World as a Face with no cast
HudText.Face = table.freeze({
	Hud = "Hud" :: "Hud",
	World = "World" :: "World",
})

-- HudText.new's options (all optional; see the header)
export type Options = {
	text: string?,
	role: string?,
	size: string?,
	pixels: number?,
	scaled: boolean?,
	lines: boolean?,
	keep: string?,
	face: Face?,
}

-- a face from Kit.Display's family and weight names; a weight Roblox has no Enum.FontWeight for warns and falls back to
-- Roblox's default weight (Regular)
local function fontOf(family: string, weight: string): Font
	local name = HudLook.text(weight)
	local fontWeight = Enum.FontWeight:FromName(name)
	if fontWeight == nil then
		warn(
			"HudText: Kit.Display's " .. weight .. " " .. tostring(name) .. " is no Enum.FontWeight; texts are Regular"
		)
		fontWeight = Enum.FontWeight.Regular
	end
	return Font.new(HudLook.text(family), fontWeight)
end

local FACES: { [Face]: Font } = table.freeze({
	[HudText.Face.Hud :: Face] = fontOf(HudLook.Name.HudFont, HudLook.Name.HudFontWeight),
	[HudText.Face.World :: Face] = fontOf(HudLook.Name.LabelFont, HudLook.Name.LabelFontWeight),
})
-- the instance attributes holding its role, its keep reason and its size's name
local ROLE, KEEP, SIZE = "HudTextRole", "HudTextKeep", "HudTextSize"
-- the text role and size a text takes when its caller names none, and a TextBox hint's role
local DEFAULT_ROLE, DEFAULT_SIZE, PLACEHOLDER_ROLE = HudText.Role.Primary, HudText.Size.Chip, HudText.Role.Secondary

local function roles(list: string): { [string]: boolean }
	local set = {}
	for _, role in string.split(list, ",") do
		set[role] = true
	end
	return set
end
local ROLES, RING_ROLES, PLATE_ROLES = roles(kit("TextRoles")), roles(kit("RingRoles")), roles(kit("PlateRoles"))

-- every exported role name is one Kit.Display lists, so a caller passing it gets its look
local function check(names: { [string]: string }, set: { [string]: boolean }, what: string)
	for _, name in names do
		if set[name] ~= true then
			warn("HudText: " .. what .. " " .. name .. " is not in Kit.Display's list, so passing it fails")
		end
	end
end
check(HudText.Role, ROLES, "text role")
check(HudText.RingRole, RING_ROLES, "ring role")
check(HudText.PlateRole, PLATE_ROLES, "plate role")

-- an instance HudText.show is given without a role of its own (not made by HudText.new) is warned of once
local roleless = false

local function roleOf(role: string): (Color3, number)
	assert(ROLES[role], "HudText: no text role " .. tostring(role))
	return kit("Text" .. role), kit("Text" .. role .. "Transparency")
end

local function sizeOf(size: string): number
	local px = kit(size .. "TextSize")
	assert(type(px) == "number", "HudText: no text size " .. tostring(size))
	return px
end

function HudText.upper(text: string): string
	return HudFontMetrics.upper(text)
end

-- props tweened over `tween` when given, else `apply` (which writes the same values at once)
local function set(inst: Instance, props: { [string]: any }, tween: TweenInfo?, apply: () -> ())
	if tween ~= nil then
		TweenService:Create(inst, tween, props):Play()
	else
		apply()
	end
end

-- Roblox's three text classes share Text, TextColor3 and TextTransparency but no type that can write them, so the
-- writes below go per class; anything else is an error naming the instance
local function notText(inst: Instance): never
	error("HudText: " .. inst:GetFullName() .. " is not a TextLabel, TextButton or TextBox")
end

local function textOf(inst: Instance): string
	if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
		return inst.Text
	end
	return notText(inst)
end

local function writeText(inst: Instance, text: string)
	if inst:IsA("TextLabel") then
		local label: TextLabel = inst
		label.Text = text
	elseif inst:IsA("TextButton") then
		local button: TextButton = inst
		button.Text = text
	elseif inst:IsA("TextBox") then
		local box: TextBox = inst
		box.Text = text
	else
		notText(inst)
	end
end

-- its TextTransparency, and its TextColor3 when `colour` is given
local function writeLook(inst: Instance, colour: Color3?, alpha: number)
	if inst:IsA("TextLabel") then
		local label: TextLabel = inst
		label.TextColor3 = if colour ~= nil then colour else label.TextColor3
		label.TextTransparency = alpha
	elseif inst:IsA("TextButton") then
		local button: TextButton = inst
		button.TextColor3 = if colour ~= nil then colour else button.TextColor3
		button.TextTransparency = alpha
	elseif inst:IsA("TextBox") then
		local box: TextBox = inst
		box.TextColor3 = if colour ~= nil then colour else box.TextColor3
		box.TextTransparency = alpha
	else
		notText(inst)
	end
end

function HudText.text(inst: Instance, text: string)
	local shown = if inst:GetAttribute(KEEP) ~= nil then text else HudText.upper(text)
	if textOf(inst) ~= shown then
		writeText(inst, shown)
	end
end

function HudText.role(inst: Instance, role: string, tween: TweenInfo?)
	local colour, alpha = roleOf(role)
	inst:SetAttribute(ROLE, role)
	set(inst, { TextColor3 = colour, TextTransparency = alpha }, tween, function()
		writeLook(inst, colour, alpha)
	end)
end

function HudText.accent(label: TextLabel, colour: Color3)
	writeLook(label, colour, label.TextTransparency)
end

function HudText.show(inst: Instance, shown: boolean, tween: TweenInfo?)
	local role = inst:GetAttribute(ROLE)
	if type(role) ~= "string" then
		if not roleless then
			roleless = true
			warn(
				"HudText.show: "
					.. inst:GetFullName()
					.. " has no text role (not made by HudText.new); shown as "
					.. DEFAULT_ROLE
			)
		end
		role = DEFAULT_ROLE
	end
	local _, alpha = roleOf(role :: string)
	local target = if shown then alpha else 1
	set(inst, { TextTransparency = target }, tween, function()
		writeLook(inst, nil, target)
	end)
end

function HudText.placeholder(box: TextBox, text: string)
	local colour, alpha = roleOf(PLACEHOLDER_ROLE)
	box.PlaceholderText = HudText.upper(text)
	-- a placeholder has no transparency of its own: the role's colour at its transparency over the glass
	box.PlaceholderColor3 = colour:Lerp(kit("Glass"), alpha)
end

function HudText.new(class: string, parent: Instance?, opts: Options?): any
	assert(class == "TextLabel" or class == "TextButton" or class == "TextBox", "HudText: not a text class " .. class)
	local o: Options = if opts ~= nil then opts else {}
	if o.keep ~= nil then
		assert(HudText.Keep[o.keep] == o.keep, "HudText: keep needs one of HudText.Keep's reasons")
	end
	local faceName: Face = if o.face ~= nil then o.face else HudText.Face.Hud
	local font: Font? = FACES[faceName]
	assert(font ~= nil, "HudText: face needs one of HudText.Face's names")
	local t: any = Instance.new(class)
	t.FontFace = font
	t.TextWrapped = false
	if o.pixels ~= nil then
		HudText.pixels(t, o.pixels)
	elseif o.scaled == true then
		t.TextScaled = true
	else
		local size = if o.size ~= nil then o.size else DEFAULT_SIZE
		t.TextScaled = false
		t.TextSize = sizeOf(size)
		t:SetAttribute(SIZE, size)
	end
	if o.lines == true then
		t.LineHeight = kit("LineHeight")
		t.AutomaticSize = Enum.AutomaticSize.Y
	end
	if class == "TextLabel" then
		t.BackgroundTransparency = 1
	end
	if class == "TextButton" then
		t.AutoButtonColor = false -- a button's states are its roles and rings, never Roblox's darkening
	end
	t:SetAttribute(KEEP, o.keep)
	HudText.role(t, if o.role ~= nil then o.role else DEFAULT_ROLE)
	t.Text = ""
	HudText.text(t, if o.text ~= nil then o.text else "")
	if parent ~= nil then
		t.Parent = parent
	end
	return t
end

local function writePixels(inst: Instance, px: number)
	if inst:IsA("TextLabel") then
		local label: TextLabel = inst
		label.TextScaled = false
		label.TextSize = px
	elseif inst:IsA("TextButton") then
		local button: TextButton = inst
		button.TextScaled = false
		button.TextSize = px
	elseif inst:IsA("TextBox") then
		local box: TextBox = inst
		box.TextScaled = false
		box.TextSize = px
	else
		notText(inst)
	end
end

function HudText.pixels(inst: Instance, px: number)
	writePixels(inst, px)
	inst:SetAttribute(SIZE, px)
end

function HudText.scale(inst: Instance, s: number)
	local size = inst:GetAttribute(SIZE)
	assert(type(size) == "string" or type(size) == "number", "HudText.scale: not made at a text size")
	writePixels(inst, (if type(size) == "number" then size else sizeOf(size)) * s)
end

-- a RingWidth line round inst's border (never round its text)
local function line(inst: Instance): UIStroke
	local s = Instance.new("UIStroke")
	s.Thickness = kit("RingWidth")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

function HudText.ringRole(ring: UIStroke, role: string, tween: TweenInfo?)
	assert(RING_ROLES[role], "HudText: no ring role " .. tostring(role))
	local colour: Color3, alpha: number = kit("Ring" .. role), kit("Ring" .. role .. "Transparency")
	set(ring, { Color = colour, Transparency = alpha }, tween, function()
		ring.Color = colour
		ring.Transparency = alpha
	end)
end

function HudText.ring(parent: Instance, role: string): UIStroke
	local ring = line(parent)
	HudText.ringRole(ring, role)
	return ring
end

function HudText.plate(frame: Frame, role: string): UIStroke
	assert(PLATE_ROLES[role], "HudText: no plate role " .. tostring(role))
	frame.BackgroundColor3 = kit("Plate" .. role)
	frame.BackgroundTransparency = kit("Plate" .. role .. "Transparency")
	frame.BorderSizePixel = 0
	local edge = line(frame)
	edge.Color = kit("GlassEdge")
	edge.Transparency = kit("Plate" .. role .. "EdgeTransparency")
	return edge
end

-- the texts whose width was estimated, warned once each
local estimated: { [string]: boolean } = {}

function HudText.width(text: string, size: string, keep: string?, face: Face?): number
	local faceName: Face = if face ~= nil then face else HudText.Face.Hud
	local font: Font? = FACES[faceName]
	assert(font ~= nil, "HudText.width: face needs one of HudText.Face's names")
	local px = sizeOf(size)
	local shown = if keep ~= nil then text else HudText.upper(text)
	-- its own params: a measure yields, so two callers never share one
	local bounds = Instance.new("GetTextBoundsParams")
	bounds.Font = font
	bounds.Size = px
	bounds.Text = shown
	local why: unknown = nil
	for _ = 1, HudLook.number(HudLook.Name.MeasureTries) do
		local ok, result = pcall(TextService.GetTextBoundsAsync, TextService, bounds)
		if ok then
			return result.X
		end
		why = result
	end
	if estimated[shown] == nil then
		estimated[shown] = true
		warn(
			"HudText.width: " .. shown .. " could not be measured (" .. tostring(why) .. "), so its width is estimated"
		)
	end
	if faceName == HudText.Face.Hud then
		return HudFontMetrics.width(shown, px)
	end
	return HudLayout.estimateWidth(shown, px, HudLook.number(HudLook.Name.TextAdvanceEstimate))
end

return HudText
