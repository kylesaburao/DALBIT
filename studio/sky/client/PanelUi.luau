--!strict
-- The STAFF panel's kit (README section 15; brief 54 items 6 to 9): the values every part of the panel reads, the
-- panel's own words and the shared HUD components it draws with (ReplicatedStorage.DalbitPlayer's HudNames, HudChips,
-- HudInputs, HudLines and HudPulse; contract docs/detail-notes/36/hud-components.md). Nothing here draws a control:
-- the components do, laid out by PanelControls. SkyPanel requires the components, makes one Ui with new() and hands it
-- to PanelFrame, PanelRail, PanelControls and each category's module (PanelTime, PanelRain, PanelDrones, PanelBanner,
-- PanelMusic, PanelCrowds, PanelLights, PanelLasers, PanelVisit, PanelTeleport).
--   PanelUi.new(values, look, hud, comps, remote, reduced) -> Ui
--     values: the Panel Configuration's attributes; look: ReplicatedStorage.DalbitDisplay's; hud: DalbitPlayer.HudText;
--     comps: the shared components (Comps); remote: SkySync's Request RemoteEvent (the Panel's Remote,
--     Kit.Atmosphere.Staff.remote); reduced: whether the player's REDUCE MOTION is on.
--   ui.values, ui.look, ui.hud, ui.fade (the dance HUD's fade: the Panel's FadeTime), ui.scope (the panel's one
--     lifetime, DalbitShared.Scope: every connection, thread and per-zone scope its parts make is added to it)
--   ui.paneW                       the pane's content width: PaneWidth less ColumnPadding each side
--   ui.names, ui.hudChips, ui.hudInputs, ui.hudLines   the shared components
--   ui.ask(name, value, sequence?)            fires the request (name, value) on the remote
--   ui.pending                     the pressed controls' pending outlines (PanelPending; the Panel's PendingSeconds): a
--                                  category calls its method just before ui.ask, with its slot (a frame of its own)
--   ui.phone() -> boolean          whether the panel is in phone mode (PanelFrame's decision, one column at a time); a
--                                  category that lays out differently there reads it and watches it with ui.onPhone
--   ui.setPhone(on)                PanelFrame's one write of it: calls what ui.onPhone holds when it changes
--   ui.onPhone(fn)                 fn(on) when phone mode changes, for the panel's lifetime
--   ui.fadeOver(seconds) -> TweenInfo   the panel's one easing over `seconds` (ui.fade is it over FadeTime)
--   ui.spawn(fn) -> thread         fn on a thread of its own (a wait for another system's instance), cancelled with
--                                  ui.scope if it is still waiting then
--   ui.subscope() -> Scope         a scope of its own (cleaned and reused by its maker), cleaned with ui.scope
--   ui.nextOrder() -> number       the next LayoutOrder: one counter for the whole panel, in build order (its one writer)
--   ui.corner(inst, radius), ui.pad(inst, x, y)   HudLayout's UICorner and UIPadding
--   ui.scale(viewH?) -> number     HudLayout's UIScale for a viewport viewH tall (the Panel's ReferenceHeight,
--                                  MinScale and MaxScale)
--   ui.label(parent, text, size, role, keep?) -> TextLabel   a label at LabelTextSize (HudText)
--   ui.width(text, size?, keep?) -> number   a text's px width at a HudText size (default Chip), rounded up; yields
--   PanelUi.split(list) -> { string }   a list the server publishes as one comma-joined attribute
--   PanelUi.WORDS                  the panel's own words: its categories and groups, the tools' actions and box, the
--                                  states it shows, and BUILD before the rail's build version (PanelVersion)
-- Types: PanelValues, Look, Comps, Chip, Section (what each category's module returns), Ui, HudTextApi and the
-- components' Api types.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelUi. Mirror of studio/sky/client/PanelUi.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./SkyNames")
local PanelPending = require("./PanelPending")

local O = N.Other

export type HudTextApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
export type HudNamesApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudNames))
export type HudChipsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips))
export type HudInputsApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudInputs))
export type HudLinesApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudLines))
export type HudPulseApi = typeof(require(ReplicatedStorage.DalbitPlayer.HudPulse))
-- a chip's handle, as HudChips.chip makes it
export type Chip = typeof(require(ReplicatedStorage.DalbitPlayer.HudChips).chip(Instance.new("Frame"), {}))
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
	inputs: HudInputsApi,
	lines: HudLinesApi,
	pulse: HudPulseApi,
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
	EdgeName: string,
	DisplayOrder: number,
	ScreenMargin: number,
	ButtonSize: number,
	ButtonGap: number,
	PanelPadding: number,
	SectionGap: number,
	RowGap: number,
	TargetSpacing: number,
	ChipHeight: number,
	ChipPaddingX: number,
	LabelHeight: number,
	FadeTime: number,
	PendingSeconds: number,
	ScrollBarWidth: number,
	CornerRadius: number,
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	TeleportFadeOut: number,
	TeleportFadeIn: number,
	TeleportFadeColor: Color3,
	RailWidth: number,
	PaneWidth: number,
	CategoryHeight: number,
	ColumnPadding: number,
	GroupHeadHeight: number,
	FadeHeight: number,
	RailGap: number,
	RailTitleTextSize: number,
	PaneTitleTextSize: number,
}

-- the house UI kit's values (Kit.Display, ReplicatedStorage.DalbitDisplay), published once
export type Look = {
	Glass: Color3,
	GlassTransparency: number,
	Ring: Color3,
	RingTransparency: number,
	RingWidth: number,
	Led: Color3,
	AccentFillTransparency: number,
	ChipTextSize: number,
	TagPaddingX: number,
	EdgeButtons: string,
	EdgePresence: string,
	EdgeOpenAttribute: string,
	EdgeJumpAttribute: string,
	EdgeCoverAttribute: string,
}

-- a category's module: refresh shows its controls from the state in force, rail its state for the rail's row (""
-- for none), opened (where there is one) what the category does as its pane opens (its VENUE chip set again)
export type Section = { refresh: () -> (), rail: () -> string, opened: (() -> ())? }

export type Ui = {
	values: PanelValues,
	look: Look,
	hud: HudTextApi,
	paneW: number,
	fade: TweenInfo,
	scope: Scope,
	names: HudNamesApi,
	hudChips: HudChipsApi,
	hudInputs: HudInputsApi,
	hudLines: HudLinesApi,
	ask: (name: string, value: string, sequence: number?) -> (),
	pending: PanelPending.Pending,
	phone: () -> boolean,
	setPhone: (on: boolean) -> (),
	onPhone: (fn: (on: boolean) -> ()) -> (),
	fadeOver: (seconds: number) -> TweenInfo,
	spawn: (fn: () -> ()) -> thread,
	subscope: () -> Scope,
	nextOrder: () -> number,
	corner: (inst: Instance, radius: UDim) -> (),
	pad: (inst: Instance, x: number, y: number) -> UIPadding,
	scale: (viewH: number?) -> number,
	label: (parent: Instance, text: string, size: UDim2, role: string, keep: string?) -> TextLabel,
	width: (text: string, size: string?, keep: string?) -> number,
}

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
	Ready = "Ready",
	Lights = "Lights",
	Lasers = "Lasers",
	Build = "Build",
	Everywhere = "Everywhere",
	Venues = "Venues",
	People = "People",
	Venue = "Venue",
	Tracks = "Tracks",
	House = "House",
	Acts = "Acts",
	-- a zone handed to a player DJ's decks (HallDj): its heading, its two actions, and what a refused skip, pause or
	-- pick shows
	PlayerDj = "Player DJ on",
	RemoveDj = "Remove DJ",
	RemoveBar = "Remove and bar",
	DjRefused = "A player DJ has the decks",
})

function PanelUi.split(list: string): { string }
	return string.split(list, N.ListSeparator)
end

function PanelUi.new(
	values: PanelValues,
	look: Look,
	hud: HudTextApi,
	comps: Comps,
	remote: RemoteEvent,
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
	local function label(parent: Instance, text: string, size: UDim2, role: string, keep: string?): TextLabel
		local l = hud.new(N.Class.TextLabel, parent, { text = text, size = N.Size.Label, role = role, keep = keep })
		l.Size = size
		return l
	end
	local phoneOn = false
	local phoneWatchers: { (on: boolean) -> () } = {}
	return {
		values = values,
		look = look,
		hud = hud,
		paneW = values.PaneWidth - 2 * values.ColumnPadding,
		fade = fadeOver(values.FadeTime),
		scope = scope,
		names = comps.names,
		hudChips = comps.chips,
		hudInputs = comps.inputs,
		hudLines = comps.lines,
		ask = function(name: string, value: string, sequence: number?)
			remote:FireServer(name, value, sequence)
		end,
		pending = PanelPending.new(values.PendingSeconds, reduced, comps.chips, comps.pulse, look.Led, scope),
		phone = function(): boolean
			return phoneOn
		end,
		setPhone = function(on: boolean)
			if on == phoneOn then
				return
			end
			phoneOn = on
			for _, fn in phoneWatchers do
				fn(on)
			end
		end,
		onPhone = function(fn: (on: boolean) -> ())
			table.insert(phoneWatchers, fn)
			scope:add(function()
				table.clear(phoneWatchers)
			end)
		end,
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
		pad = function(inst: Instance, x: number, y: number): UIPadding
			return HudLayout.pad(inst, x, y)
		end,
		scale = function(viewH: number?): number
			return HudLayout.scale(viewH, values)
		end,
		label = label,
		width = function(text: string, size: string?, keep: string?): number
			return math.ceil(hud.width(text, if size ~= nil then size else N.Size.Chip, keep))
		end,
	}
end

return table.freeze(PanelUi)
