--!strict
-- The DANCE HUD's look by its state (DanceHud): the chips, the tabs, the switch and the disc, redrawn from
-- DanceHudDance's state through the shared HUD components' setters. UvViolet (the AccentColor, each component's
-- accent) is the one accent, for the active state only (the open tab, the playing dance, glowsticks on). A chip's state
-- is DanceHudRules.chipState's HudNames state: Lit while active (the accent ring, filled with the accent at
-- AccentFillTransparency), Rest, or Unavailable (a shop dance the player may not use, spanning its row with its lock and
-- price showing; RANDOM with nothing to pick; THROW in its cooldown). A shop dance's chip stays pressable while
-- Unavailable (DanceHudView, HudChips), so its tap opens the SHOP at it. The open tab is selected in the track
-- (HudTracks.select) and the GLOWSTICKS switch follows the server's attribute (HudInputs.setOn). The disc is lit
-- (EdgeDisc.lit, its violet ring) while active: its panel open, a dance playing or glowsticks on (brief 27 item 4);
-- otherwise it rests as every edge disc does.
-- The disc's breath (brief 27): while active, in ECLIPSE (the InClubAttribute) and with the club's Rig streamed in
-- (the Model named Rig under Workspace.Dalbit.Building holding the ClubRig script; it streams in and out whole), the
-- Rig's Swell drives EdgeDisc.level as the halo's glow does (DanceHudRules.breathLevel, from the ClubRig script's own
-- GlowMin), on each change of the Swell attribute (no per-frame callback); otherwise EdgeDisc.level is nil. The disc
-- breathes only once EdgeDisc.level applies while lit (b3): EdgeDisc drives the level only where a motion would run,
-- and an active disc is lit.
--
--   DanceHudLook.new(env) -> Look   env: { player, config, view, state, tabs, randomChoices(), throwReady() }
--   look.refresh()                  every chip (placed: DanceHudView.placeChips), tab, control and the disc by the
--                                   state; the speed slider re-shown;
--                                   THROW shown in ECLIPSE with glowsticks on (DanceHudRules.showThrow), Unavailable
--                                   while its cooldown runs (env.throwReady)
--   look.showTab(i)                 opens tab i: its grid shown, the body scrolled to the top
--   look.showPanel(show)            opens (on the tab of the dance playing, if any; fading in) or closes the panel
--   look.watchRig() -> { RBXScriptConnection }   finds the Rig in the Building, now and as it streams in; the caller
--                                   holds the Building's watch and ends it with the HUD; the Rig's own connections
--                                   (its stream-out watch, its Swell) drop on the GUI's Destroying
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudLook. Mirror of studio/club/client/DanceHudLook.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local N = require("./DanceHudNames")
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
	watchRig: () -> { RBXScriptConnection },
}
type Breath = { update: () -> (), watchRig: () -> { RBXScriptConnection } }

local STATE = HudNames.State
local WARN = "DanceHudLook: "

-- the disc's breath with the club's Swell while active() and in ECLIPSE with the Rig streamed in; nil otherwise
local function newBreath(env: Env, active: () -> boolean): Breath
	local c, view, player = env.config, env.view, env.player
	local model: Instance? = nil -- the Rig model streamed in
	local glowMin: number? = nil -- its ClubRig script's GlowMin
	local rigConnections: { RBXScriptConnection } = {} -- the Rig's stream-out watch
	local swell: RBXScriptConnection? = nil -- the Rig's Swell signal, while the disc breathes
	local glowWarned = false

	local function level()
		local lift = if model ~= nil then model:GetAttribute(N.Attr.Swell) else nil
		EdgeDisc.level(view.disc, DanceHudRules.breathLevel(glowMin, if type(lift) == "number" then lift else nil))
	end

	local function stopSwell()
		if swell ~= nil then
			swell:Disconnect()
			swell = nil
		end
	end

	local function update()
		local rig = model
		if rig == nil or not active() or player:GetAttribute(c.inClubAttribute) ~= true then
			stopSwell()
			EdgeDisc.level(view.disc, nil)
			return
		end
		if swell == nil then
			swell = rig:GetAttributeChangedSignal(N.Attr.Swell):Connect(level)
		end
		level()
	end

	local function drop()
		stopSwell()
		for _, connection in rigConnections do
			connection:Disconnect()
		end
		table.clear(rigConnections)
		model, glowMin = nil, nil
	end

	-- the club's Rig as it streams in: its ClubRig script's GlowMin, and a stream-out watch that drops it
	local function take(d: Instance)
		local m = d.Parent
		if d.Name ~= N.Inst.ClubRig or m == nil or not m:IsA(N.Class.Model) or m.Name ~= N.Inst.Rig then
			return
		end
		drop()
		local g = d:GetAttribute(N.Attr.GlowMin)
		if type(g) ~= "number" and not glowWarned then
			glowWarned = true
			warn(WARN .. "the club's ClubRig script has no GlowMin; the DANCE disc does not breathe with the Swell")
		end
		model, glowMin = m, if type(g) == "number" then g else nil
		table.insert(
			rigConnections,
			m.AncestryChanged:Connect(function()
				if model == m and not m:IsDescendantOf(workspace) then
					drop()
					update()
				end
			end)
		)
		update()
	end

	-- the Rig now and as it streams in; the Rig's own connections drop with the GUI (a connection on the GUI itself,
	-- so it ends with it, whatever order the GUI's Destroying handlers run in)
	local function watchRig(): { RBXScriptConnection }
		for _, d in c.building:GetDescendants() do
			take(d)
		end
		view.gui.Destroying:Once(drop)
		return { c.building.DescendantAdded:Connect(take) }
	end

	return { update = update, watchRig = watchRig }
end

function DanceHudLook.new(env: Env): Look
	local c, view, s, player = env.config, env.view, env.state, env.player
	local look = {} :: Look

	-- a chip's state by whether it is active and ready; filled with the accent exactly while Lit (the fill is set first,
	-- so the state's fade ends on the face it gives)
	local function chipLook(chip: HudChips.Chip, active: boolean, ready: boolean)
		local state = STATE[DanceHudRules.chipState(active, ready)]
		local lit = state == STATE.Lit
		if chip.state ~= state or chip.filled ~= lit then
			HudChips.fill(chip, lit)
			HudChips.state(chip, state, c.fade)
		end
	end

	local function sticksOn(): boolean
		return player:GetAttribute(c.sticksAttribute) == true
	end

	local function active(): boolean
		return DanceHudRules.isActive(view.panel.Visible, s.playing ~= nil, sticksOn())
	end
	local breath = newBreath(env, active)
	look.watchRig = breath.watchRig

	-- lit while active, and breathing with the club's Swell where it may
	local function discLook()
		EdgeDisc.lit(view.disc, active())
		breath.update()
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
