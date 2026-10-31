-- Every screen text (docs/ops/rules.md "Screen UI"; README section 15, "House UI kit"): the one way a screen UI client
-- makes a TextLabel, TextButton or TextBox and sets its words and its look, from ReplicatedStorage.DalbitDisplay
-- (Kit.Display): every word in LabelFont, in capitals, at one of the spacing system's text sizes, in one of the text
-- roles (Primary, Secondary, Disabled, Inverted: Kit.Display's Text<Role> colour and Text<Role>Transparency).
-- A text keeps its own case only when it is marked with one of Keep's reasons: words a player typed (the staff's
-- banner box and the banner they send) and a track's title. Nothing else in a client sets a text's words, font,
-- colour or transparency (studio/gates/tests/screen_text_test.py checks it); the 3D displays (SurfaceGuis) are not
-- screen UI and keep their own.
-- API:
--   HudText.new(class, parent, opts) -> the instance: class "TextLabel", "TextButton" or "TextBox"; opts (all
--     optional): text, role (default "Primary"), size ("Chip", "Label", "Title", "Message" or "Control": Kit.Display's <size>TextSize;
--     default "Chip"), scaled (true: TextScaled to its box instead of a size), keep (a Keep reason). A TextLabel's
--     background is clear; a button's or box's is its caller's.
--   HudText.text(inst, text): its words, in capitals unless it was made with `keep`.
--   HudText.role(inst, role, tween?): its role's colour and transparency, faded over TweenInfo `tween` when given.
--   HudText.show(inst, shown, tween?): its role's transparency or fully clear (a text fading in or out whole).
--   HudText.placeholder(box, text): a TextBox's hint, in capitals, in the Secondary role over the glass.
--   HudText.width(text, size): the px width of `text` as shown (in capitals) at a size name, for sizing a chip.
--   HudText.upper(text): the capitals a text is shown in.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudText. Mirror of studio/player/client/HudText.luau in the project
-- folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local look = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local function kit(name: string): any
	return look:GetAttribute(name)
end

local HudText = {}

-- the reasons a text keeps its own case
HudText.Keep = {
	Typed = "Typed", -- words a player typed
	Track = "Track", -- a track's title
}

local FACE = Font.new(kit("LabelFont"), Enum.FontWeight[kit("LabelFontWeight")])
local ROLE, KEEP = "HudTextRole", "HudTextKeep" -- the instance attributes holding its role and its keep reason

local ROLES = {}
for _, role in string.split(kit("TextRoles"), ",") do
	ROLES[role] = true
end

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
	return string.upper(text)
end

local function set(inst: Instance, props, tween: TweenInfo?)
	if tween then
		TweenService:Create(inst, tween, props):Play()
	else
		for k, v in props do
			(inst :: any)[k] = v
		end
	end
end

function HudText.text(inst: Instance, text: string)
	local shown = if inst:GetAttribute(KEEP) then text else HudText.upper(text)
	if (inst :: any).Text ~= shown then
		(inst :: any).Text = shown
	end
end

function HudText.role(inst: Instance, role: string, tween: TweenInfo?)
	local colour, alpha = roleOf(role)
	inst:SetAttribute(ROLE, role)
	set(inst, { TextColor3 = colour, TextTransparency = alpha }, tween)
end

function HudText.show(inst: Instance, shown: boolean, tween: TweenInfo?)
	local _, alpha = roleOf(inst:GetAttribute(ROLE) or "Primary")
	set(inst, { TextTransparency = if shown then alpha else 1 }, tween)
end

function HudText.placeholder(box: TextBox, text: string)
	local colour, alpha = roleOf("Secondary")
	box.PlaceholderText = HudText.upper(text)
	-- a placeholder has no transparency of its own: the role's colour at its transparency over the glass
	box.PlaceholderColor3 = colour:Lerp(kit("Glass"), alpha)
end

function HudText.new(class: string, parent: Instance?, opts: { [string]: any }?): any
	assert(class == "TextLabel" or class == "TextButton" or class == "TextBox", "HudText: not a text class " .. class)
	local o = opts or {}
	if o.keep ~= nil then
		assert(HudText.Keep[o.keep] == o.keep, "HudText: keep needs one of HudText.Keep's reasons")
	end
	local t = Instance.new(class)
	t.FontFace = FACE
	t.TextWrapped = false
	if o.scaled then
		t.TextScaled = true
	else
		t.TextScaled = false
		t.TextSize = sizeOf(o.size or "Chip")
	end
	if class == "TextLabel" then
		t.BackgroundTransparency = 1
	end
	if class == "TextButton" then
		(t :: any).AutoButtonColor = false -- a button's states are its roles and rings, never Roblox's darkening
	end
	t:SetAttribute(KEEP, o.keep)
	HudText.role(t, o.role or "Primary")
	t.Text = ""
	HudText.text(t, o.text or "")
	if parent then
		t.Parent = parent
	end
	return t
end

local bounds = Instance.new("GetTextBoundsParams")
bounds.Font = FACE

function HudText.width(text: string, size: string): number
	bounds.Size = sizeOf(size)
	bounds.Text = HudText.upper(text)
	return TextService:GetTextBoundsAsync(bounds).X
end

return HudText
