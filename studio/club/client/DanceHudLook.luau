--!strict
-- The DANCE HUD's look by its state (DanceHud): the chips, the tabs and the disc, redrawn from DanceHudDance's state.
-- UvViolet (the AccentColor) is the one accent, for the active state only (the open tab, the playing dance, glowsticks
-- on). A chip is active (violet ring and fill, its text Primary), resting (its resting ring, its text Secondary) or
-- unavailable (its ring dimmed to the Disabled role's transparency, its text Disabled; a shop dance the player may not
-- use, spanning its row with its lock and price showing): DanceHudRules.pillLook. The open tab is solid violet in the
-- track and the GLOWSTICKS switch follows the server's attribute (DanceHudControls.select and setOn). The disc's ring rests as every edge disc's does (HudText's Rest ring role, its word
-- Secondary) and lights, the accent at full with its word Primary, only while active: its panel open, a dance playing
-- or glowsticks on (brief 27 item 4). While active in ECLIPSE the lit rim breathes with the club's Swell like the halo's
-- glow (from the halo's own GlowMin on the ClubRig script in the Model named Rig, which streams in and out whole);
-- elsewhere, or with no Rig streamed in, it stays full.
--
--   DanceHudLook.new(env) -> Look   env: { player, config, view, state, randomChoices(), throwReady() }
--   look.refresh()                  every chip (placed: DanceHudView.placeChips), tab, control and the disc by the
--                                   state; the speed slider re-shown;
--                                   THROW shown in ECLIPSE with glowsticks on (DanceHudRules.showThrow), dimmed
--                                   while its cooldown runs (env.throwReady)
--   look.showTab(i)                 opens tab i: its grid shown, the body scrolled to the top
--   look.showPanel(show)            opens (on the tab of the dance playing, if any; fading in) or closes the panel
--   look.breathe(on)                the rim's breath on (in ECLIPSE) or off
--   look.watchRig() -> { RBXScriptConnection }   finds the ClubRig script in the Building, now and as it streams in
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudLook. Mirror of studio/club/client/DanceHudLook.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local DanceHudRules = require("./DanceHudRules")
local DanceHudView = require("./DanceHudView")
local DanceHudControls = require("./DanceHudControls")
local DanceHudDance = require("./DanceHudDance")
local HudText = require(ReplicatedStorage.DalbitPlayer.HudText)
local ProfileState = require(ReplicatedStorage.DalbitPlayer.ProfileState)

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
	breathe: (on: boolean) -> (),
	watchRig: () -> { RBXScriptConnection },
}

-- the disc's look and the rim's breath
local function discLook(env: Env)
	local c, view, s, player = env.config, env.view, env.state, env.player
	local rim, word = view.rim, view.toggleWord

	local function active(): boolean
		local sticksOn = player:GetAttribute(c.sticksAttribute) == true
		return DanceHudRules.isActive(view.panel.Visible, s.playing ~= nil, sticksOn)
	end

	-- lit (the accent at full, DANCE Primary) while active, else the edge discs' resting ring and Secondary word
	local function toggleLook()
		if active() then
			rim.Color, rim.Transparency = c.accent, 0
			HudText.role(word, N.Role.Primary, c.fade)
		else
			HudText.ringRole(rim, N.Ring.Rest, c.fade)
			HudText.role(word, N.Role.Secondary, c.fade)
		end
	end

	-- the club signal's owner: the ClubRig script in the Model named Rig
	local clubRig: Instance? = nil
	local function take(d: Instance)
		local m = d.Parent
		if d.Name == N.Inst.ClubRig and m ~= nil and m:IsA(N.Class.Model) and m.Name == N.Inst.Rig then
			clubRig = d
		end
	end
	local function watchRig(): { RBXScriptConnection }
		for _, d in c.building:GetDescendants() do
			take(d)
		end
		return { c.building.DescendantAdded:Connect(take) }
	end

	-- each frame while active: the halo's GlowMin of full at no swell, full at full swell (nothing allocated)
	local function breath()
		if not active() then
			return -- at rest the ring keeps the edge discs' Rest look
		end
		local rig = clubRig
		if rig ~= nil and not rig:IsDescendantOf(workspace) then
			clubRig, rig = nil, nil
		end
		local model = if rig ~= nil then rig.Parent else nil
		local glowMin = if rig ~= nil then rig:GetAttribute(N.Attr.GlowMin) else nil
		local swell = if model ~= nil then model:GetAttribute(N.Attr.Swell) else nil
		rim.Transparency = DanceHudRules.breathAlpha(
			if type(glowMin) == "number" then glowMin else nil,
			if type(swell) == "number" then swell else nil
		)
	end

	local heartbeat: RBXScriptConnection? = nil
	local function breathe(on: boolean)
		if heartbeat ~= nil then
			heartbeat:Disconnect()
			heartbeat = nil
		end
		toggleLook()
		if on then
			heartbeat = RunService.Heartbeat:Connect(breath)
		end
	end

	return toggleLook, breathe, watchRig
end

function DanceHudLook.new(env: Env): Look
	local c, view, s, player = env.config, env.view, env.state, env.player
	local roles = N.Role
	local alphas = { hairline = c.hairAlpha, disabled = c.dimAlpha, activeFill = c.activeFill }
	local toggleLook, breathe, watchRig = discLook(env)
	local look = {} :: Look
	look.breathe, look.watchRig = breathe, watchRig

	local function pillState(chip: DanceHudView.Chip, active: boolean, ready: boolean)
		local l = DanceHudRules.pillLook(active, ready, roles, alphas)
		local ring = if l.lit then c.accent else c.ledColor
		TweenService:Create(chip.stroke, c.fade, { Color = ring, Transparency = l.ringAlpha }):Play()
		TweenService:Create(chip.button, c.fade, { BackgroundTransparency = l.fillAlpha }):Play()
		local texts = chip.texts
		if texts ~= nil then
			for _, t in texts do
				HudText.role(t, l.role, c.fade)
			end
		else
			HudText.role(chip.button, l.role, c.fade)
		end
	end

	local shownTab: number? = nil -- the tab the track shows selected
	function look.refresh()
		DanceHudView.placeChips(view, c, ProfileState.playable)
		for slice, chip in view.moveChips do
			local ready = ProfileState.playable(slice)
			pillState(chip, s.playing == slice and not s.randomOn, ready)
			if chip.price ~= nil then
				chip.price.Visible = not ready
			end
		end
		if shownTab ~= s.tabIndex then
			shownTab = s.tabIndex
			DanceHudControls.select(view.tabTrack, s.tabIndex, c)
		end
		local canRandom = #env.randomChoices() > 0
		view.random.button.Active = canRandom
		pillState(view.random, s.randomOn, canRandom)
		local sticksOn = player:GetAttribute(c.sticksAttribute) == true
		if view.sticks.on ~= sticksOn then
			DanceHudControls.setOn(view.sticks, sticksOn, c)
		end
		local inClub = player:GetAttribute(c.inClubAttribute) == true
		view.throwBox.Visible = DanceHudRules.showThrow(inClub, sticksOn)
		local canThrow = env.throwReady()
		view.throw.button.Active = canThrow
		pillState(view.throw, false, canThrow)
		toggleLook()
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
