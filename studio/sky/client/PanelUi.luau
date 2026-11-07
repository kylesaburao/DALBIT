--!strict
-- The STAFF panel's kit (README section 15; the HUD spec's 04 Staff, docs/ui-spec/moonlight-hud/docs/panels/04-staff.md):
-- the values every part of the panel reads, the panel's own words, the shared HUD components it draws with
-- (ReplicatedStorage.DalbitPlayer's HudNames, HudChips, HudTracks, HudInputs, HudLines and HudLayout; contract
-- docs/detail-notes/36/hud-components.md) and the layout frames its sections stand in: sections, heading rows with the
-- state in force on the right, and the 1 px rule between sections. Nothing here draws a chip, track, list, field or
-- rule itself: the components do. SkyPanel requires the components, makes one Ui with new() and hands it to PanelFrame
-- and to each section's module (PanelTime, PanelRain, PanelDrones, PanelMusic with the show venues' PanelVenueCrowd,
-- PanelCrowd, PanelLights, PanelLasers, PanelBanner, PanelVisit, PanelTeleport).
--   PanelUi.new(values, look, hud, comps, remote, contentW, reduced) -> Ui
--     values: the Panel Configuration's attributes; look: ReplicatedStorage.DalbitDisplay's; hud: DalbitPlayer.HudText;
--     comps: the shared components (Comps); remote: SkySync's Request RemoteEvent (the Panel's Remote,
--     Kit.Atmosphere.Staff.remote); contentW: the panel's content width (PanelLayout.contentWidth); reduced: whether the
--     player's REDUCE MOTION is on.
--   ui.values, ui.look, ui.hud, ui.contentW, ui.fade (the dance HUD's fade: the Panel's FadeTime), ui.scope (the panel's
--     one lifetime, DalbitShared.Scope: every connection, thread and per-zone scope its parts make is added to it)
--   ui.names, ui.hudChips, ui.hudTracks, ui.hudInputs, ui.hudLines   the shared components
--   ui.ask(name, value)            fires the request (name, value) on the remote
--   ui.pending                     the pressed controls' pending outlines (PanelPending; the Panel's PendingSeconds): a
--                                  section calls its method just before ui.ask, with its section frame as the slot
--   ui.fadeOver(seconds) -> TweenInfo   the panel's one easing over `seconds` (ui.fade is it over FadeTime)
--   ui.spawn(fn) -> thread         fn on a thread of its own (a wait for another system's instance), cancelled with
--                                  ui.scope if it is still waiting then
--   ui.subscope() -> Scope         a scope of its own (cleaned and reused by its maker), cleaned with ui.scope
--   ui.nextOrder() -> number       the next LayoutOrder: one counter for the whole panel, in build order (its one writer)
--   ui.corner(inst, radius), ui.pad(inst, x, y)   HudLayout's UICorner and UIPadding
--   ui.scale(viewH?) -> number     HudLayout's UIScale for a viewport viewH tall (the Panel's ReferenceHeight,
--                                  MinScale and MaxScale)
--   ui.label(parent, text, size, role, keep?) -> TextLabel   a heading-sized label (HudText, LabelTextSize)
--   ui.tween(inst, goal)           a tween over ui.fade
--   ui.section(parent) -> Frame    a section: its rows stacked RowGap apart, as tall as they are
--   ui.rule(parent)                the SectionGap between two sections, HudLines' rule across its middle
--   ui.row(parent, left, keep?) -> TextLabel   a heading row: left Primary, the state on the right (returned; keep a
--                                  HudText.Keep reason for a state in its own case)
--   ui.state(label, text, alert)   a heading's state: Secondary, or Primary as the alert (PAUSED)
--   ui.place(root)                 a component's root as its section's next row across the content width
--   ui.actions(parent, labels, onPress) -> { Chip }   card-footer actions two to a row in an equal grid
--     (HudChips.pair; an odd last one alone across the row), each calling onPress(its index)
--   ui.strip(parent, labels, onPress) -> { Chip }   card-footer actions all in one row, in equal cells RowGap apart
--     (DalbitPlayer.HudLayout.tabSpan, a tab track's cells), ChipHeight tall, each calling onPress(its index)
--   PanelUi.split(list) -> { string }   a list the server publishes as one comma-joined attribute
--   PanelUi.WORDS                  the panel's own words: its headings, the tools' actions and box, the states it shows,
--                                  and BUILD before the header's build version (PanelVersion)
-- Types: PanelValues, Look, Comps, Chip, Tabs, List, Section (what each section's module returns), Ui, HudTextApi and the
-- components' Api types.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelUi. Mirror of studio/sky/client/PanelUi.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local N = require("./SkyNames")
local PanelLayout = require("./PanelLayout")
local PanelPending = require("./PanelPending")

local O, ROLE = N.Other, N.Role

export type HudTextApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
export type HudNamesApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudNames))
export type HudChipsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips))
export type HudTracksApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudTracks))
export type HudInputsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudInputs))
export type HudLinesApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudLines))
export type HudGridApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudLayout))
-- a chip's handle, as HudChips.chip makes it
export type Chip = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips).chip(Instance.new("Frame"), {}))
-- a tab track's handle, as HudTracks.tabs makes it
export type Tabs =
	typeof(require(ReplicatedStorage.DalbitPlayer.HudTracks).tabs(Instance.new("Frame"), { labels = {} }))
-- a list box's handle, as HudTracks.list makes it
export type List = typeof(require(ReplicatedStorage.DalbitPlayer.HudTracks).list(Instance.new("Frame"), { items = {} }))
type HudLayoutApi = typeof(require(ReplicatedStorage.DalbitShared.HudLayout))
type ScopeApi = typeof(require(ReplicatedStorage.DalbitShared.Scope))
local shared = ReplicatedStorage:WaitForChild(O.DalbitShared)
local HudLayout = require(shared:WaitForChild(O.HudLayout)) :: HudLayoutApi
local Scope = require(shared:WaitForChild(O.Scope)) :: ScopeApi
export type Scope = typeof(Scope.new())

-- the shared HUD components the panel draws with (SkyPanel requires them)
export type Comps = {
	names: HudNamesApi,
	chips: HudChipsApi,
	tracks: HudTracksApi,
	inputs: HudInputsApi,
	lines: HudLinesApi,
	grid: HudGridApi,
}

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
	TeleportGroupOf: string,
	TeleportGroupIds: string,
	TeleportGroupLabels: string,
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
	EventOff: string,
	LockAttribute: string,
	LockReason: string,
	BannerMax: number,
	BannerHold: number,
	BannerFade: number,
	VisitKeys: string,
	VisitLabels: string,
	VisitRandom: string,
	VisitAttribute: string,
	WaitingAttribute: string,
	VisitFolder: string,
	VisitName: string,
	MaxHeight: number,
	KeyColumns: number,
	Width: number,
	ScrollPadding: number,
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
	PendingSeconds: number,
	Unit: number,
	ScrollBarWidth: number,
	CornerRadius: number,
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	TeleportFadeOut: number,
	TeleportFadeIn: number,
	TeleportFadeColor: Color3,
}

-- the house UI kit's values (Kit.Display, ReplicatedStorage.DalbitDisplay), published once
export type Look = {
	Glass: Color3,
	GlassTransparency: number,
	Ring: Color3,
	RingTransparency: number,
	RingWidth: number,
	EdgeButtons: string,
	EdgePresence: string,
	EdgeOpenAttribute: string,
}

-- a row of actions made under parent, each chip calling onPress(its index)
type Actions = (parent: Instance, labels: { string }, onPress: (index: number) -> ()) -> { Chip }

-- a section's module: refresh shows its states from the state in force
export type Section = { refresh: () -> () }

export type Ui = {
	values: PanelValues,
	look: Look,
	hud: HudTextApi,
	contentW: number,
	fade: TweenInfo,
	scope: Scope,
	names: HudNamesApi,
	hudChips: HudChipsApi,
	hudTracks: HudTracksApi,
	hudInputs: HudInputsApi,
	hudLines: HudLinesApi,
	ask: (name: string, value: string) -> (),
	pending: PanelPending.Pending,
	fadeOver: (seconds: number) -> TweenInfo,
	spawn: (fn: () -> ()) -> thread,
	subscope: () -> Scope,
	nextOrder: () -> number,
	corner: (inst: Instance, radius: UDim) -> (),
	pad: (inst: Instance, x: number, y: number) -> (),
	scale: (viewH: number?) -> number,
	label: (parent: Instance, text: string, size: UDim2, role: string, keep: string?) -> TextLabel,
	tween: (inst: Instance, goal: { [string]: any }) -> (),
	section: (parent: Instance) -> Frame,
	rule: (parent: Instance) -> (),
	row: (parent: Instance, left: string, keep: string?) -> TextLabel,
	state: (label: TextLabel, text: string, alert: boolean) -> (),
	place: (root: GuiObject) -> (),
	actions: Actions,
	strip: Actions,
}

local HALF = 0.5 -- a heading row's halves (the heading left, its state right) and a rule's middle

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
	Showing = "Showing",
	Paused = "Paused",
	Playing = "Playing",
	OnStage = "On stage",
	Waiting = "Waiting",
	Drones = "Drones",
	Start = "Start",
	Stop = "Stop",
	Live = "Live",
	Lights = "Lights",
	Lasers = "Lasers",
	Build = "Build",
})

function PanelUi.split(list: string): { string }
	return string.split(list, N.ListSeparator)
end

-- a component's root as the next row of its section, across the content width, its own height kept
local function placeOf(nextOrder: () -> number): (GuiObject) -> ()
	return function(root: GuiObject)
		root.Size = UDim2.new(1, 0, root.Size.Y.Scale, root.Size.Y.Offset)
		root.LayoutOrder = nextOrder()
	end
end

-- the frames: a section and the rule between sections, each the panel's next in order
local function frames(
	v: PanelValues,
	lines: HudLinesApi,
	nextOrder: () -> number
): ((Instance) -> Frame, (Instance) -> ())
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
		local gap = Instance.new("Frame")
		gap.BackgroundTransparency = 1
		gap.Size = UDim2.new(1, 0, 0, v.SectionGap)
		gap.LayoutOrder = nextOrder()
		gap.Parent = parent
		local r = lines.rule(gap)
		r.AnchorPoint = Vector2.new(0, HALF)
		r.Position = UDim2.fromScale(0, HALF)
		r.Size = UDim2.new(1, 0, r.Size.Y.Scale, r.Size.Y.Offset)
	end
	return section, rule
end

type Label = (parent: Instance, text: string, size: UDim2, role: string, keep: string?) -> TextLabel
type Row = (parent: Instance, left: string, keep: string?) -> TextLabel

-- the words: a heading-sized label and a heading row
local function words(v: PanelValues, hud: HudTextApi, nextOrder: () -> number): (Label, Row)
	local function label(parent: Instance, text: string, size: UDim2, role: string, keep: string?): TextLabel
		local l = hud.new(N.Class.TextLabel, parent, { text = text, size = N.Size.Label, role = role, keep = keep })
		l.Size = size
		return l
	end
	local function row(parent: Instance, left: string, keep: string?): TextLabel
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Size = UDim2.new(1, 0, 0, v.LabelHeight)
		f.LayoutOrder = nextOrder()
		f.Parent = parent
		local l = label(f, left, UDim2.fromScale(HALF, 1), ROLE.Primary)
		l.TextXAlignment = Enum.TextXAlignment.Left
		local r = label(f, "", UDim2.fromScale(HALF, 1), ROLE.Secondary, keep)
		r.Position = UDim2.fromScale(HALF, 0)
		r.TextXAlignment = Enum.TextXAlignment.Right
		r.TextTruncate = Enum.TextTruncate.AtEnd
		return r
	end
	return label, row
end

-- card-footer actions two to a row (PanelLayout.pairs; HudChips.pair's halves are Footer chips), an odd last one alone
local function actionsOf(comps: Comps, place: (GuiObject) -> ()): Actions
	return function(parent: Instance, labels: { string }, onPress: (index: number) -> ()): { Chip }
		local out: { Chip } = {}
		for _, row in PanelLayout.pairs(#labels) do
			local first, second = row[1], row[2]
			if second ~= nil then
				local a, b, frame = comps.chips.pair(parent, {
					text = labels[first],
					onActivated = function()
						onPress(first)
					end,
				}, {
					text = labels[second],
					onActivated = function()
						onPress(second)
					end,
				})
				place(frame)
				out[first], out[second] = a, b
			else
				local a = comps.chips.chip(parent, {
					text = labels[first],
					kind = comps.names.ChipKind.Footer,
					onActivated = function()
						onPress(first)
					end,
				})
				place(a.root)
				out[first] = a
			end
		end
		return out
	end
end

-- card-footer actions all in one row: equal cells (a tab track's, HudLayout.tabSpan) gap apart, height tall
local function stripOf(comps: Comps, place: (GuiObject) -> (), height: number, gap: number): Actions
	return function(parent: Instance, labels: { string }, onPress: (index: number) -> ()): { Chip }
		local frame = Instance.new("Frame")
		frame.BackgroundTransparency = 1
		frame.BorderSizePixel = 0
		frame.Size = UDim2.new(1, 0, 0, height)
		local out: { Chip } = {}
		local columns = #labels
		for i, text in labels do
			local chip = comps.chips.chip(frame, {
				text = text,
				kind = comps.names.ChipKind.Footer,
				onActivated = function()
					onPress(i)
				end,
			})
			local xs, xo, ws, wo = comps.grid.tabSpan(i, columns, gap)
			chip.root.AutomaticSize = Enum.AutomaticSize.None
			chip.root.Size = UDim2.new(ws, wo, 1, 0)
			chip.root.Position = UDim2.new(xs, xo, 0, 0)
			out[i] = chip
		end
		frame.Parent = parent
		place(frame)
		return out
	end
end

function PanelUi.new(
	values: PanelValues,
	look: Look,
	hud: HudTextApi,
	comps: Comps,
	remote: RemoteEvent,
	contentW: number,
	reduced: () -> boolean
): Ui
	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end
	local scope = Scope.new()
	local function fadeOver(seconds: number): TweenInfo
		return TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end
	local fade = fadeOver(values.FadeTime)
	local section, rule = frames(values, comps.lines, nextOrder)
	local label, row = words(values, hud, nextOrder)
	local place = placeOf(nextOrder)
	return {
		values = values,
		look = look,
		hud = hud,
		contentW = contentW,
		fade = fade,
		scope = scope,
		names = comps.names,
		hudChips = comps.chips,
		hudTracks = comps.tracks,
		hudInputs = comps.inputs,
		hudLines = comps.lines,
		ask = function(name: string, value: string)
			remote:FireServer(name, value)
		end,
		pending = PanelPending.new(values.PendingSeconds, reduced, comps.chips, comps.tracks, scope),
		fadeOver = fadeOver,
		spawn = function(fn: () -> ()): thread
			local thread = task.spawn(fn)
			scope:add(function() -- a thread still waiting ends with the panel (a finished one: no-op)
				task.cancel(thread)
			end)
			return thread
		end,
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
		label = label,
		tween = function(inst: Instance, goal: { [string]: any })
			TweenService:Create(inst, fade, goal):Play()
		end,
		section = section,
		rule = rule,
		row = row,
		state = function(l: TextLabel, text: string, alert: boolean)
			hud.text(l, text)
			hud.role(l, if alert then ROLE.Primary else ROLE.Secondary, fade)
		end,
		place = place,
		actions = actionsOf(comps, place),
		strip = stripOf(comps, place, values.ChipHeight, values.RowGap),
	}
end

return table.freeze(PanelUi)
