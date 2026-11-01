--!strict
-- The DANCE HUD's look by its state (DanceHud): the chips, the tabs, the switch and the disc, redrawn from
-- DanceHudDance's state through the shared HUD components' setters. UvViolet (the AccentColor, each component's
-- accent) is the one accent, for the active state only (the open tab, the playing dance, glowsticks on). A chip's state
-- is DanceHudRules.chipState's HudNames state: Lit while active (the accent ring, filled with the accent at
-- AccentFillTransparency), Rest, or Unavailable (a shop dance the player may not use, spanning its row with its lock and
-- price showing; RANDOM with nothing to pick; THROW in its cooldown). An Unavailable chip takes no press (HudChips), so
-- a shop dance the player may not use opens no SHOP from its chip. The open tab is selected in the track
-- (HudTracks.select) and the GLOWSTICKS switch follows the server's attribute (HudInputs.setOn). The disc is lit
-- (EdgeDisc.lit, its violet ring) while active: its panel open, a dance playing or glowsticks on (brief 27 item 4);
-- otherwise it rests as every edge disc does.
--
--   DanceHudLook.new(env) -> Look   env: { player, config, view, state, tabs, randomChoices(), throwReady() }
--   look.refresh()                  every chip (placed: DanceHudView.placeChips), tab, control and the disc by the
--                                   state; the speed slider re-shown;
--                                   THROW shown in ECLIPSE with glowsticks on (DanceHudRules.showThrow), Unavailable
--                                   while its cooldown runs (env.throwReady)
--   look.showTab(i)                 opens tab i: its grid shown, the body scrolled to the top
--   look.showPanel(show)            opens (on the tab of the dance playing, if any; fading in) or closes the panel
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudLook. Mirror of studio/club/client/DanceHudLook.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local DanceHudConfig = require("./DanceHudConfig")
local DanceHudRules = require("./DanceHudRules")
local DanceHudView = require("./DanceHudView")
local DanceHudDance = require("./DanceHudDance")
local playerFolder = ReplicatedStorage.DalbitPlayer
local ProfileState = require(playerFolder.ProfileState)
local HudNames = require(playerFolder.HudNames)
local HudChips = require(playerFolder.HudChips)
local HudTracks = require(playerFolder.HudTracks)
local HudInputs = require(playerFolder.HudInputs)
local EdgeDisc = require(playerFolder.EdgeDisc)

local DanceHudLook = {}

export type Env = {
	player: Player,
	config: DanceHudConfig.Config,
	view: DanceHudView.View,
	state: DanceHudDance.State,
	tabs: { DanceHudRules.Tab },
	randomChoices: () -> { DanceHudRules.Slice },
	throwReady: () -> boolean,
}
export type Look = {
	refresh: () -> (),
	showTab: (i: number) -> (),
	showPanel: (show: boolean) -> (),
}

local STATE = HudNames.State

function DanceHudLook.new(env: Env): Look
	local c, view, s, player = env.config, env.view, env.state, env.player
	local look = {} :: Look

	-- a chip's state by whether it is active and ready; filled with the accent exactly while Lit (the fill is set first,
	-- so the state's fade ends on the face it gives)
	local function chipLook(chip: HudChips.Chip, active: boolean, ready: boolean)
		local state = DanceHudRules.chipState(active, ready, STATE)
		local lit = state == STATE.Lit
		if chip.state == state and chip.filled == lit then
			return
		end
		HudChips.fill(chip, lit)
		HudChips.state(chip, state, c.fade)
	end

	local function sticksOn(): boolean
		return player:GetAttribute(c.sticksAttribute) == true
	end

	local function discLook()
		EdgeDisc.lit(view.disc, DanceHudRules.isActive(view.panel.Visible, s.playing ~= nil, sticksOn()))
	end

	local shownTab: number? = nil -- the tab the track shows selected
	function look.refresh()
		DanceHudView.placeChips(view, c, ProfileState.playable)
		for slice, entry in view.moveChips do
			local ready = ProfileState.playable(slice)
			chipLook(entry.chip, s.playing == slice and not s.randomOn, ready)
			if entry.price ~= nil then
				entry.price.Visible = not ready
			end
		end
		if shownTab ~= s.tabIndex then
			shownTab = s.tabIndex
			HudTracks.select(view.tabTrack, s.tabIndex)
		end
		chipLook(view.random, s.randomOn, #env.randomChoices() > 0)
		local on = sticksOn()
		if view.sticks.on ~= on then
			HudInputs.setOn(view.sticks, on)
		end
		local inClub = player:GetAttribute(c.inClubAttribute) == true
		view.throw.root.Visible = DanceHudRules.showThrow(inClub, on)
		chipLook(view.throw, false, env.throwReady())
		discLook()
		view.speed.show(player:GetAttribute(c.speedAttribute) :: number?)
	end

	function look.showTab(i: number)
		s.tabIndex = i
		for j, grid in view.tabGrids do
			grid.Visible = j == i
		end
		view.body.CanvasPosition = Vector2.zero
		look.refresh()
	end

	function look.showPanel(show: boolean)
		if show then
			local i = DanceHudRules.tabOf(env.tabs, s.playing)
			if i ~= nil then
				look.showTab(i)
			end
			view.panel.GroupTransparency = 1
			view.panel.Visible = true
			DanceHudView.rescale(view, c, player)
			TweenService:Create(view.panel, c.fade, { GroupTransparency = 0 }):Play()
		else
			view.panel.Visible = false
		end
		look.refresh()
	end

	return look
end

return table.freeze(DanceHudLook)
