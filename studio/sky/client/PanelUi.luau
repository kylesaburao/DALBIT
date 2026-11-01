--!strict
-- The STAFF panel's drawing kit (README section 15; docs/detail-notes/5d/time-of-day.md sections 7 and 9): the values
-- every part of the panel reads, the panel's own words, and the sections, headings, edge lines, rows and pill chips its
-- parts are made of, in the house look (Kit.Display, published on ReplicatedStorage.DalbitDisplay) at the Panel
-- Configuration's spacing (Kit.Atmosphere.Panel on SkySync's Panel). SkyPanel makes one Ui with new() and hands it to
-- PanelFrame and to each section's module (PanelTime, PanelRain, PanelDrones, PanelMusic, PanelCrowd, PanelLights,
-- PanelBanner, PanelVisit, PanelTeleport).
--   PanelUi.new(values, look, hud, remote, contentW) -> Ui
--     values: the Panel Configuration's attributes; look: ReplicatedStorage.DalbitDisplay's; hud: DalbitPlayer.HudText;
--     remote: SkySync's Request RemoteEvent (the Panel's Remote, Kit.Atmosphere.Staff.remote); contentW: the panel's
--     content width (PanelWidth.content).
--   ui.values, ui.look, ui.hud, ui.contentW, ui.fade (the dance HUD's fade: the Panel's FadeTime), ui.scope (the panel's
--     one lifetime, DalbitShared.Scope: every connection, thread and per-zone scope its parts make is added to it)
--   ui.ask(name, value)            fires the request (name, value) on the remote
--   ui.subscope() -> Scope         a scope of its own (cleaned and reused by its maker), cleaned with ui.scope
--   ui.nextOrder() -> number       the next LayoutOrder: one counter for the whole panel, in build order (its one writer)
--   ui.corner(inst, radius), ui.pad(inst, x, y)   HudLayout's UICorner and UIPadding
--   ui.scale(viewH?) -> number     HudLayout's UIScale for a viewport viewH tall (the Panel's ReferenceHeight,
--                                  MinScale and MaxScale)
--   ui.hairline(inst, color, transparency) -> UIStroke   a RingWidth line round inst's border
--   ui.label(parent, text, size, role) -> TextLabel     a heading-sized label (HudText, LabelTextSize)
--   ui.pill(parent, text, keep?) -> (TextButton, UIStroke)   a flush black-glass chip, its ring and label at rest
--   ui.tween(inst, goal)           a tween over ui.fade
--   ui.section(parent) -> Frame    a section: its rows stacked RowGap apart, as tall as they are
--   ui.rule(parent)                the SectionGap between two sections, an edge line across its middle
--   ui.row(parent, left, right?) -> TextLabel?   a heading row: left Primary, right (returned) Secondary
--   ui.chipRow(parent) -> Frame    a horizontal row of chips, ChipHeight tall (never wraps)
--   ui.chips(parent, cues, columns, ask, labels?) -> { [cue]: Chip }
--     rows of chips, `columns` to a row, each PanelWidth.cell wide; a chip shows labels[i] (else its cue) and asks for
--     (ask, its cue), or, when ask is a function, for what it returns for the cue (nothing when it returns nil)
--   ui.light(chip, ringOn, labelOn)   a chip's ring RingLit or at rest (Ring), its label Primary or Secondary
--   ui.pillState(chip, active)     lit (light(chip, true, true)) or at rest
--   PanelUi.split(list) -> { string }   a list the server publishes as one comma-joined attribute
--   PanelUi.WORDS                  the panel's own words: its headings, the tools' chips and box, the states it shows
--   PanelUi.ROUND                  a full round (a UDim): discs, pills and the banner box
-- Types: PanelValues, Look, Chip, Ask, Section (what each section's module returns), Ui, HudTextApi.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelUi. Mirror of studio/sky/client/PanelUi.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local N = require("./SkyNames")
local PanelWidth = require("./PanelWidth")

local O, ROLE = N.Other, N.Role

export type HudTextApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
type HudLayoutApi = typeof(require(ReplicatedStorage.DalbitShared.HudLayout))
type ScopeApi = typeof(require(ReplicatedStorage.DalbitShared.Scope))
local shared = ReplicatedStorage:WaitForChild(O.DalbitShared)
local HudLayout = require(shared:WaitForChild(O.HudLayout)) :: HudLayoutApi
local Scope = require(shared:WaitForChild(O.Scope)) :: ScopeApi
export type Scope = typeof(Scope.new())

local PanelUi = {}

-- the Panel Configuration's values (Kit.Atmosphere.Panel with the staff tools', the dance HUD's spacing and the
-- EventNights lock's, published once by the server)
export type PanelValues = {
	StaffAttribute: string,
	Remote: string,
	Keys: string,
	Cues: string,
	RainCues: string,
	Teleports: string,
	TeleportLabels: string,
	Title: string,
	MusicZones: string,
	MusicLabels: string,
	MusicSkip: string,
	MusicPause: string,
	MusicResume: string,
	MusicPick: string,
	CrowdLevels: string,
	CrowdAttribute: string,
	CrowdFolder: string,
	CrowdName: string,
	EventOn: string,
	LockAttribute: string,
	LockReason: string,
	BannerMax: number,
	VisitKeys: string,
	VisitLabels: string,
	VisitAttribute: string,
	WaitingAttribute: string,
	VisitFolder: string,
	VisitName: string,
	MaxHeight: number,
	KeyColumns: number,
	EdgeName: string,
	DisplayOrder: number,
	ScreenMargin: number,
	ButtonSize: number,
	ButtonGap: number,
	PanelPadding: number,
	SectionGap: number,
	RowGap: number,
	ChipHeight: number,
	ChipPaddingX: number,
	LabelHeight: number,
	FadeTime: number,
	Unit: number,
	CornerRadius: number,
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	TeleportFadeOut: number,
	TeleportFadeIn: number,
}

-- the house UI kit's values (Kit.Display, ReplicatedStorage.DalbitDisplay), published once
export type Look = {
	Glass: Color3,
	GlassTransparency: number,
	Ring: Color3,
	RingTransparency: number,
	RingLit: Color3,
	GlassEdge: Color3,
	GlassEdgeTransparency: number,
	RingWidth: number,
	Button: Color3,
	ButtonTransparency: number,
	EdgeButtons: string,
	EdgePresence: string,
	EdgeOpenAttribute: string,
}

export type Chip = { button: TextButton, stroke: UIStroke }
export type Ask = (string) -> (string?, string?)
-- a section's module: refresh lights its chips and headings from the state in force
export type Section = { refresh: () -> () }

export type Ui = {
	values: PanelValues,
	look: Look,
	hud: HudTextApi,
	contentW: number,
	fade: TweenInfo,
	scope: Scope,
	ask: (name: string, value: string) -> (),
	subscope: () -> Scope,
	nextOrder: () -> number,
	corner: (inst: Instance, radius: UDim) -> (),
	pad: (inst: Instance, x: number, y: number) -> (),
	scale: (viewH: number?) -> number,
	hairline: (inst: Instance, color: Color3, transparency: number) -> UIStroke,
	label: (parent: Instance, text: string, size: UDim2, role: string) -> TextLabel,
	pill: (parent: Instance, text: string, keep: string?) -> (TextButton, UIStroke),
	tween: (inst: Instance, goal: { [string]: any }) -> (),
	section: (parent: Instance) -> Frame,
	rule: (parent: Instance) -> (),
	row: (parent: Instance, left: string, right: string?) -> TextLabel?,
	chipRow: (parent: Instance) -> Frame,
	chips: (
		parent: Instance,
		cues: { string },
		columns: number,
		ask: string | Ask,
		labels: { string }?
	) -> { [string]: Chip },
	light: (chip: Chip, ringOn: boolean, labelOn: boolean) -> (),
	pillState: (chip: Chip, active: boolean) -> (),
}

local LIST_SEPARATOR = "," -- between the entries of a list the server publishes as one attribute
local ROUND = UDim.new(0.5, 0) -- a full round: discs and pills

PanelUi.WORDS = table.freeze({
	Time = "Time",
	Rain = "Rain",
	Music = "Music",
	Crowd = "Crowd",
	Banner = "Banner",
	Visit = "Visit",
	Teleport = "Teleport",
	Event = "Event",
	Send = "Send",
	BannerHint = "Message for everyone",
	Paused = "Paused",
	Drones = "Drones",
	Start = "Start",
	Live = "Live",
	Lights = "Lights",
})

function PanelUi.split(list: string): { string }
	return string.split(list, LIST_SEPARATOR)
end

-- the frames: a section, the rule between sections, and a row of chips, each the panel's next in order
local function frames(
	v: PanelValues,
	k: Look,
	nextOrder: () -> number
): ((Instance) -> Frame, (Instance) -> (), (Instance) -> Frame)
	local function section(parent: Instance): Frame
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 0)
		f.AutomaticSize = Enum.AutomaticSize.Y
		f.LayoutOrder = nextOrder()
		f.Parent = parent
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, v.RowGap)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = f
		return f
	end
	local function rule(parent: Instance)
		local g = Instance.new("Frame")
		g.BackgroundTransparency = 1
		g.Size = UDim2.new(1, 0, 0, v.SectionGap)
		g.LayoutOrder = nextOrder()
		g.Parent = parent
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0, 0.5)
		r.Position = UDim2.fromScale(0, 0.5)
		r.Size = UDim2.new(1, 0, 0, k.RingWidth)
		r.BackgroundColor3 = k.GlassEdge
		r.BackgroundTransparency = k.GlassEdgeTransparency
		r.BorderSizePixel = 0
		r.Parent = g
	end
	local function chipRow(parent: Instance): Frame
		local line = Instance.new("Frame")
		line.BackgroundTransparency = 1
		line.Size = UDim2.new(1, 0, 0, v.ChipHeight)
		line.LayoutOrder = nextOrder()
		line.Parent = parent
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.Padding = UDim.new(0, v.RowGap)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = line
		return line
	end
	return section, rule, chipRow
end

-- A line round inst's border, RingWidth wide: a ring at rest (Ring) or a panel's edge (GlassEdge).
local function hairlineOf(k: Look): (Instance, Color3, number) -> UIStroke
	return function(inst: Instance, color: Color3, transparency: number): UIStroke
		local s = Instance.new("UIStroke")
		s.Color = color
		s.Thickness = k.RingWidth
		s.Transparency = transparency
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = inst
		return s
	end
end

type Label = (parent: Instance, text: string, size: UDim2, role: string) -> TextLabel
type Pill = (parent: Instance, text: string, keep: string?) -> (TextButton, UIStroke)
type Row = (parent: Instance, left: string, right: string?) -> TextLabel?

-- the words: a heading-sized label, a heading row and a pill
local function words(
	v: PanelValues,
	k: Look,
	hud: HudTextApi,
	nextOrder: () -> number,
	hairline: (Instance, Color3, number) -> UIStroke
): (Label, Row, Pill)
	local function label(parent: Instance, text: string, size: UDim2, role: string): TextLabel
		local l = hud.new(N.Class.TextLabel, parent, { text = text, size = N.Size.Label, role = role })
		l.Size = size
		return l
	end
	local function row(parent: Instance, left: string, right: string?): TextLabel?
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.new(1, 0, 0, v.LabelHeight)
		f.LayoutOrder = nextOrder()
		f.Parent = parent
		local l = label(f, left, UDim2.fromScale(0.5, 1), ROLE.Primary)
		l.TextXAlignment = Enum.TextXAlignment.Left
		if right == nil then
			return nil
		end
		local r = label(f, right, UDim2.fromScale(0.5, 1), ROLE.Secondary)
		r.Position = UDim2.fromScale(0.5, 0)
		r.TextXAlignment = Enum.TextXAlignment.Right
		return r
	end
	-- ChipPaddingX clear of each end; `keep` a HudText.Keep reason for a label in its own case
	local function pill(parent: Instance, text: string, keep: string?): (TextButton, UIStroke)
		local b: TextButton = hud.new(N.Class.TextButton, nil, { text = text, role = ROLE.Secondary, keep = keep })
		b.BackgroundColor3 = k.Button
		b.BackgroundTransparency = k.ButtonTransparency
		b.BorderSizePixel = 0
		HudLayout.corner(b, ROUND)
		HudLayout.pad(b, v.ChipPaddingX, 0)
		b.Parent = parent
		return b, hairline(b, k.Ring, k.RingTransparency)
	end
	return label, row, pill
end

type Chips = (
	parent: Instance,
	cues: { string },
	columns: number,
	ask: string | Ask,
	labels: { string }?
) -> { [string]: Chip }

-- rows of pills that ask
local function chipsOf(
	v: PanelValues,
	contentW: number,
	scope: Scope,
	chipRow: (Instance) -> Frame,
	pill: Pill,
	fire: (string, string) -> ()
): Chips
	return function(
		parent: Instance,
		cues: { string },
		columns: number,
		ask: string | Ask,
		labels: { string }?
	): { [string]: Chip }
		local cellW = PanelWidth.cell(contentW, columns, v.RowGap)
		local out: { [string]: Chip } = {}
		local line: Instance = parent -- the chips' row, made at each row's first chip
		for i, cue in cues do
			if (i - 1) % columns == 0 then
				line = chipRow(parent)
			end
			local b, s = pill(line, if labels ~= nil then labels[i] else cue)
			b.Size = UDim2.fromOffset(cellW, v.ChipHeight)
			b.LayoutOrder = i
			scope:add(b.Activated:Connect(function()
				if type(ask) == "function" then
					local name, value = ask(cue)
					if name ~= nil and value ~= nil then
						fire(name, value)
					end
				else
					fire(ask, cue)
				end
			end))
			out[cue] = { button = b, stroke = s }
		end
		return out
	end
end

function PanelUi.new(values: PanelValues, look: Look, hud: HudTextApi, remote: RemoteEvent, contentW: number): Ui
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local scope = Scope.new()
	local fade = TweenInfo.new(values.FadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local function fire(name: string, value: string)
		remote:FireServer(name, value)
	end
	local function tween(inst: Instance, goal: { [string]: any })
		TweenService:Create(inst, fade, goal):Play()
	end
	local function light(chip: Chip, ringOn: boolean, labelOn: boolean)
		tween(chip.stroke, {
			Color = if ringOn then look.RingLit else look.Ring,
			Transparency = if ringOn then 0 else look.RingTransparency,
		})
		hud.role(chip.button, if labelOn then ROLE.Primary else ROLE.Secondary, fade)
	end
	local hairline = hairlineOf(look)
	local section, rule, chipRow = frames(values, look, nextOrder)
	local label, row, pill = words(values, look, hud, nextOrder, hairline)
	return {
		values = values,
		look = look,
		hud = hud,
		contentW = contentW,
		fade = fade,
		scope = scope,
		ask = fire,
		subscope = function(): Scope
			local s = Scope.new()
			scope:add(function()
				s:clean()
			end)
			return s
		end,
		nextOrder = nextOrder,
		corner = function(inst: Instance, radius: UDim)
			HudLayout.corner(inst, radius)
		end,
		pad = function(inst: Instance, x: number, y: number)
			HudLayout.pad(inst, x, y)
		end,
		scale = function(viewH: number?): number
			return HudLayout.scale(viewH, values)
		end,
		hairline = hairline,
		label = label,
		pill = pill,
		tween = tween,
		section = section,
		rule = rule,
		row = row,
		chipRow = chipRow,
		chips = chipsOf(values, contentW, scope, chipRow, pill, fire),
		light = light,
		pillState = function(chip: Chip, active: boolean)
			light(chip, active, active)
		end,
	}
end

PanelUi.ROUND = ROUND

return table.freeze(PanelUi)
