--!strict
-- The DANCE HUD's values and the place's instances it reads them from (DanceHud). Every size and the club's own
-- numbers and colours are attributes of ReplicatedStorage.ClubLife (Kit.ClubLife.Client; ClubLife publishes them), the
-- house spacing system's sizes among them (Kit.displaySpacing). The shared HUD components
-- (ReplicatedStorage.DalbitPlayer's HudChips, HudTracks, HudInputs, HudLines, EdgeDisc) read their own looks from
-- Kit.Display; this reads only the edge discs' order, presence and open attribute and the edge panels' box attribute
-- prefix (EdgeBoxAttribute) from ReplicatedStorage.DalbitDisplay. The dances, the pair's names and the remotes' names
-- are ReplicatedStorage.DalbitPlayer.Emotes' (Kit.Emotes); the glass hold is Kit.Bars.GlassHold and Kit.Bars.HeldKind from
-- ReplicatedStorage.DalbitShared.Kit, the held-kind attribute Kit.Food.Eat.HeldKindAttribute. The club's Rig (its
-- Swell, the disc's breath) is found under Workspace.Dalbit.Building; a rig with no ClubRig script has no GlowMin of its own, so
-- its breath starts at Kit.Detail.HALO_GLOW_MIN, the value Build gives the ClubRig script.
--
--   DanceHudConfig.read() -> Config   waits for the instances and reads the values the HUD is built with, once
--   config.live(name) -> any          a ReplicatedStorage.ClubLife attribute read now (DanceHudNames.Config's name): the
--                                     scale's ReferenceHeight, MinScale and MaxScale, the random mode's RandomMin and
--                                     RandomMax and the club check's CheckInterval, read each time they are used
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudConfig. Mirror of studio/club/client/DanceHudConfig.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./DanceHudNames")

local DanceHudConfig = {}

export type Glass = { id: number, priority: Enum.AnimationPriority, fade: number, kind: string, attr: string }

export type Config = {
	life: Instance, -- ReplicatedStorage.ClubLife
	emotes: Instance, -- ReplicatedStorage.DalbitPlayer.Emotes
	building: Instance, -- Workspace.Dalbit.Building (the club's Rig streams in and out under it)
	live: (name: string) -> any, -- any: an attribute's value, whatever ClubLife published
	panelColor: Color3,
	ledColor: Color3,
	accent: Color3,
	margin: number,
	buttonSize: number,
	buttonGap: number,
	panelPad: number,
	sectionGap: number,
	rowGap: number,
	targetSpacing: number,
	chipH: number,
	chipPadX: number,
	labelH: number,
	panelAlpha: number,
	cornerRadius: number,
	displayOrder: number,
	columns: number,
	minListRows: number,
	panelW: number,
	gutter: number,
	border: number,
	edgeAlpha: number,
	barThick: number,
	barAlpha: number,
	decimals: number,
	speedTickStep: number,
	fade: TweenInfo,
	venueGlowMin: number,
	speedAttribute: string,
	sticksAttribute: string,
	sticksSettle: number,
	pairPrompt: string,
	edgeButtons: string,
	edgePresence: string,
	edgeOpenAttribute: string,
	edgeBoxAttribute: string,
	edgeJumpAttribute: string,
	edgeCoverAttribute: string,
	phoneShortSide: number,
	panelMinScale: number,
	disc: string,
	shake: { min: number, max: number, step: number, default: number },
	speed: { min: number, max: number, default: number },
	tempoPrefix: string,
	cuePrefix: string,
	loadWait: number,
	remotes: { playing: RemoteEvent, sticks: RemoteEvent, start: RemoteEvent, solo: RemoteEvent, stop: RemoteEvent },
	glass: Glass,
}

-- the remote named by the Emotes attribute `name`, a child of Emotes
local function remote(emotes: Instance, name: string): RemoteEvent
	return emotes:WaitForChild(emotes:GetAttribute(name) :: string) :: RemoteEvent
end

-- the glass arm over a dance (6b2, decision 22; GlassHold): Kit.Bars.GlassHold's id, priority and fade, the glass's
-- held kind and the character attribute holding it
local function glassOf(): Glass
	local Kit = require(ReplicatedStorage.DalbitShared.Kit)
	local hold = Kit.Bars.GlassHold
	local priority = Enum.AnimationPriority:FromName(hold.Priority)
	assert(priority ~= nil, "DanceHudConfig: Kit.Bars.GlassHold.Priority is no AnimationPriority: " .. hold.Priority)
	return {
		id = hold.Anim,
		priority = priority,
		fade = hold.Fade,
		kind = Kit.Bars.HeldKind,
		attr = Kit.Food.Eat.HeldKindAttribute,
	}
end

function DanceHudConfig.read(): Config
	local Kit = require(ReplicatedStorage.DalbitShared.Kit)
	local C, E, D = N.Config, N.Emotes, N.Display
	local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
	local display = ReplicatedStorage:WaitForChild(N.Inst.DalbitDisplay) -- Kit.Display, the house UI kit
	local emotes = ReplicatedStorage:WaitForChild(N.Inst.DalbitPlayer):WaitForChild(N.Inst.Emotes) -- Kit.Emotes
	local building = workspace:WaitForChild(N.Inst.Dalbit):WaitForChild(N.Inst.Building)
	local function cfg(name: string): any -- any: an attribute's value, typed by the Config field it fills
		return life:GetAttribute(name)
	end
	local function look(name: string): any -- any: a DalbitDisplay attribute's value, typed by the field it fills
		return display:GetAttribute(name)
	end
	return {
		life = life,
		emotes = emotes,
		building = building,
		live = cfg,
		panelColor = cfg(C.PanelColor),
		ledColor = cfg(C.LedColor),
		accent = cfg(C.AccentColor),
		margin = cfg(C.ScreenMargin),
		buttonSize = cfg(C.ButtonSize),
		buttonGap = cfg(C.ButtonGap),
		panelPad = cfg(C.PanelPadding),
		sectionGap = cfg(C.SectionGap),
		rowGap = cfg(C.RowGap),
		targetSpacing = cfg(C.TargetSpacing),
		chipH = cfg(C.ChipHeight),
		chipPadX = cfg(C.ChipPaddingX),
		labelH = cfg(C.LabelHeight),
		panelAlpha = cfg(C.PanelTransparency),
		cornerRadius = cfg(C.CornerRadius),
		displayOrder = cfg(C.DisplayOrder),
		columns = cfg(C.MoveColumns),
		minListRows = cfg(C.MinListRows),
		panelW = cfg(C.PanelWidth),
		gutter = cfg(C.ScrollGutter),
		border = cfg(C.BorderThickness),
		edgeAlpha = cfg(C.PanelEdgeTransparency),
		barThick = cfg(C.ScrollBarWidth),
		barAlpha = cfg(C.ScrollBarTransparency),
		decimals = cfg(C.ReadoutDecimals),
		speedTickStep = cfg(C.SpeedTickStep),
		fade = TweenInfo.new(cfg(C.FadeTime), Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		venueGlowMin = Kit.Detail.HALO_GLOW_MIN,
		speedAttribute = emotes:GetAttribute(E.SpeedAttribute) :: string,
		sticksAttribute = emotes:GetAttribute(E.SticksAttribute) :: string,
		sticksSettle = emotes:GetAttribute(E.SticksSettle) :: number,
		pairPrompt = emotes:GetAttribute(E.PairPromptName) :: string,
		edgeButtons = look(D.EdgeButtons),
		edgePresence = look(D.EdgePresence),
		edgeOpenAttribute = look(D.EdgeOpenAttribute),
		edgeBoxAttribute = look(D.EdgeBoxAttribute),
		edgeJumpAttribute = look(D.EdgeJumpAttribute),
		edgeCoverAttribute = look(D.EdgeCoverAttribute),
		phoneShortSide = look(D.PhoneShortSide),
		panelMinScale = look(D.PanelMinScale),
		disc = cfg(C.EdgeName),
		shake = {
			min = cfg(C.ShakeSliderMin),
			max = cfg(C.ShakeSliderMax),
			step = cfg(C.ShakeSliderStep),
			default = cfg(C.ShakeSliderDefault),
		},
		speed = { min = cfg(C.SliderMin), max = cfg(C.SliderMax), default = cfg(C.SliderDefault) },
		tempoPrefix = emotes:GetAttribute(E.TempoPrefix) :: string,
		cuePrefix = emotes:GetAttribute(E.CueMapPrefix) :: string,
		loadWait = emotes:GetAttribute(E.LoadWait) :: number,
		remotes = {
			playing = remote(emotes, E.RemotePlaying),
			sticks = remote(emotes, E.RemoteSticks),
			start = remote(emotes, E.RemoteStart),
			solo = remote(emotes, E.RemoteSolo),
			stop = remote(emotes, E.RemoteStop),
		},
		glass = glassOf(),
	}
end

return table.freeze(DanceHudConfig)
