--!strict
-- The DANCE HUD's values and the place's instances it reads them from (DanceHud). Every number and colour is an
-- attribute of ReplicatedStorage.ClubLife (Kit.ClubLife.Client; ClubLife publishes them), the club box included; the
-- dances, the pair's names and the remotes' names are ReplicatedStorage.DalbitPlayer.Emotes' (Kit.Emotes); the edge
-- discs' order, presence and open attribute are ReplicatedStorage.DalbitDisplay's (Kit.Display); the glass hold is
-- Kit.Bars.GlassHold and Kit.Bars.HeldKind from ReplicatedStorage.DalbitShared.Kit, the held-kind attribute
-- Kit.Food.Eat.HeldKindAttribute.
--
-- The shared HUD look values b5 is adding to Kit.Display (brief 36: the tab track, the switch, the row action, the
-- rail, the rule, the small icon) are PENDING_DISPLAY below until they land; each then reads from ClubLife (Kit's
-- displaySpacing copies the sizes into Kit.ClubLife.Client) or ReplicatedStorage.DalbitDisplay, and the table goes.
--
--   DanceHudConfig.read() -> Config   waits for the instances and reads the values the HUD is built with, once
--   config.live(name) -> any          a ReplicatedStorage.ClubLife attribute read now (DanceHudNames.Config's name): the
--                                     scale's ReferenceHeight, MinScale and MaxScale, the random mode's RandomMin and
--                                     RandomMax and the club check's CheckInterval, read each time they are used
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudConfig. Mirror of studio/club/client/DanceHudConfig.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./DanceHudNames")
local DanceHudLayout = require("./DanceHudLayout")

local DanceHudConfig = {}

-- b5's Kit.Display names, one each, until they land (brief 36 "Order of work" 1; the spec's design system)
local PENDING_DISPLAY = table.freeze({
	TabHeight = 28, -- b5 Kit.Display TabHeight when it lands
	TrackPadding = 4, -- b5 Kit.Display TrackPadding when it lands
	RowActionWidth = 120, -- b5 Kit.Display RowActionWidth when it lands
	SwitchWidth = 44, -- b5 Kit.Display SwitchWidth when it lands
	SwitchHeight = 24, -- b5 Kit.Display SwitchHeight when it lands
	SwitchThumb = 14, -- b5 Kit.Display SwitchThumb when it lands
	RailHeight = 12, -- b5 Kit.Display's rail height when it lands
	IconSmall = 18, -- b5 Kit.Display IconSmall when it lands
	IconStroke = 1.6, -- b5 Kit.Display IconStroke when it lands
	RuleTransparency = 0.82, -- b5 Kit.Display RuleTransparency when it lands
	TrackFillTransparency = 0.94, -- b5 Kit.Display TrackFillTransparency when it lands
	TrackBorderTransparency = 0.9, -- b5 Kit.Display TrackBorderTransparency when it lands
	RailFillTransparency = 0.92, -- b5 Kit.Display RailFillTransparency when it lands
	RailBorderTransparency = 0.78, -- b5 Kit.Display RailBorderTransparency when it lands
})

export type Glass = { id: number, priority: Enum.AnimationPriority, fade: number, kind: string, attr: string }

export type Config = {
	life: Instance, -- ReplicatedStorage.ClubLife
	emotes: Instance, -- ReplicatedStorage.DalbitPlayer.Emotes
	building: Instance, -- Workspace.Dalbit.Building
	live: (name: string) -> any, -- any: an attribute's value, whatever ClubLife published
	club: DanceHudLayout.ClubBox,
	panelColor: Color3,
	ledColor: Color3,
	accent: Color3,
	stroke: number,
	margin: number,
	buttonSize: number,
	buttonGap: number,
	panelPad: number,
	sectionGap: number,
	rowGap: number,
	chipH: number,
	chipPadX: number,
	labelH: number,
	knobSize: number,
	hitH: number,
	dimAlpha: number,
	hairAlpha: number,
	activeFill: number,
	panelAlpha: number,
	cornerRadius: number,
	displayOrder: number,
	columns: number,
	unit: number,
	panelW: number,
	gutter: number,
	border: number,
	edgeAlpha: number,
	barThick: number,
	barAlpha: number,
	notchH: number,
	notchAlpha: number,
	thumbRestAlpha: number,
	decimals: number,
	speedTickStep: number,
	shakeTickStep: number,
	tabH: number,
	trackPad: number,
	rowActionW: number,
	switchW: number,
	switchH: number,
	switchThumb: number,
	railH: number,
	iconS: number,
	iconStroke: number,
	ruleAlpha: number,
	trackFillAlpha: number,
	trackEdgeAlpha: number,
	railFillAlpha: number,
	railEdgeAlpha: number,
	fade: TweenInfo,
	inClubAttribute: string,
	speedAttribute: string,
	sticksAttribute: string,
	pairPrompt: string,
	edgeButtons: string,
	edgePresence: string,
	edgeOpenAttribute: string,
	disc: string,
	shake: { min: number, max: number, step: number, default: number },
	speed: { min: number, max: number, default: number },
	tempoPrefix: string,
	cuePrefix: string,
	loadWait: number,
	remotes: { playing: RemoteEvent, sticks: RemoteEvent, start: RemoteEvent, solo: RemoteEvent, stop: RemoteEvent },
	glass: Glass,
}

-- a box corner as DanceHudLayout takes it
local function point(v: Vector3): DanceHudLayout.Point
	return DanceHudLayout.point(v.X, v.Y, v.Z)
end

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
	local C, G, E, D, P = N.Config, N.Geometry, N.Emotes, N.Display, PENDING_DISPLAY
	local life = ReplicatedStorage:WaitForChild(N.Inst.ClubLife)
	local display = ReplicatedStorage:WaitForChild(N.Inst.DalbitDisplay) -- Kit.Display, the house UI kit
	local emotes = ReplicatedStorage:WaitForChild(N.Inst.DalbitPlayer):WaitForChild(N.Inst.Emotes) -- Kit.Emotes
	local building = workspace:WaitForChild(N.Inst.Dalbit):WaitForChild(N.Inst.Building)
	local function cfg(name: string): any -- any: an attribute's value, typed by the Config field it fills
		return life:GetAttribute(name)
	end
	return {
		life = life,
		emotes = emotes,
		building = building,
		live = cfg,
		club = {
			clubMin = point(cfg(G.ClubMin)),
			clubMax = point(cfg(G.ClubMax)),
			vestMin = point(cfg(G.VestibuleMin)),
			vestMax = point(cfg(G.VestibuleMax)),
		},
		panelColor = cfg(C.PanelColor),
		ledColor = cfg(C.LedColor),
		accent = cfg(C.AccentColor),
		stroke = cfg(C.StrokeThickness),
		margin = cfg(C.ScreenMargin),
		buttonSize = cfg(C.ButtonSize),
		buttonGap = cfg(C.ButtonGap),
		panelPad = cfg(C.PanelPadding),
		sectionGap = cfg(C.SectionGap),
		rowGap = cfg(C.RowGap),
		chipH = cfg(C.ChipHeight),
		chipPadX = cfg(C.ChipPaddingX),
		labelH = cfg(C.LabelHeight),
		knobSize = cfg(C.KnobSize),
		hitH = cfg(C.SliderHitHeight),
		dimAlpha = cfg(C.DisabledTransparency),
		hairAlpha = cfg(C.HairlineTransparency),
		activeFill = cfg(C.ActiveFillTransparency),
		panelAlpha = cfg(C.PanelTransparency),
		cornerRadius = cfg(C.CornerRadius),
		displayOrder = cfg(C.DisplayOrder),
		columns = cfg(C.MoveColumns),
		unit = cfg(C.Unit),
		panelW = cfg(C.PanelWidth),
		gutter = cfg(C.ScrollGutter),
		border = cfg(C.BorderThickness),
		edgeAlpha = cfg(C.PanelEdgeTransparency),
		barThick = cfg(C.ScrollBarThickness),
		barAlpha = cfg(C.ScrollBarTransparency),
		notchH = cfg(C.NotchHeight),
		notchAlpha = cfg(C.NotchTransparency),
		thumbRestAlpha = cfg(C.ThumbRestTransparency),
		decimals = cfg(C.ReadoutDecimals),
		speedTickStep = cfg(C.SpeedTickStep),
		shakeTickStep = cfg(C.ShakeTickStep),
		tabH = P.TabHeight,
		trackPad = P.TrackPadding,
		rowActionW = P.RowActionWidth,
		switchW = P.SwitchWidth,
		switchH = P.SwitchHeight,
		switchThumb = P.SwitchThumb,
		railH = P.RailHeight,
		iconS = P.IconSmall,
		iconStroke = P.IconStroke,
		ruleAlpha = P.RuleTransparency,
		trackFillAlpha = P.TrackFillTransparency,
		trackEdgeAlpha = P.TrackBorderTransparency,
		railFillAlpha = P.RailFillTransparency,
		railEdgeAlpha = P.RailBorderTransparency,
		fade = TweenInfo.new(cfg(C.FadeTime), Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		inClubAttribute = cfg(C.InClubAttribute),
		speedAttribute = emotes:GetAttribute(E.SpeedAttribute) :: string,
		sticksAttribute = emotes:GetAttribute(E.SticksAttribute) :: string,
		pairPrompt = emotes:GetAttribute(E.PairPromptName) :: string,
		edgeButtons = display:GetAttribute(D.EdgeButtons) :: string,
		edgePresence = display:GetAttribute(D.EdgePresence) :: string,
		edgeOpenAttribute = display:GetAttribute(D.EdgeOpenAttribute) :: string,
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
