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
-- The disc's breath (brief 27): while active, in a show venue (env.venue) with its rig streamed in, the rig's Swell drives
-- EdgeDisc.level as the halo's glow does (DanceHudRules.breathLevel), on each change of the Swell attribute (no
-- per-frame callback): the lit violet ring and its glow rise and fall with it (EdgeDisc.level while lit); otherwise
-- EdgeDisc.level is nil. ECLIPSE's rig is the Model named Rig under Workspace.Dalbit.Building holding the ClubRig script
-- (it streams in and out whole), with that script's own GlowMin; another venue's is the Model tagged VenueNames.Tag.Rig
-- naming the venue (VenueNames.Attr.Venue; VenueRigSession writes its Swell), with config.venueGlowMin.
--
--   DanceHudLook.new(env) -> Look   env: { player, config, view, state, tabs, randomChoices(), throwReady(),
--                                   venue() (DanceHudVenue's id: the show venue the player is in) }
--   look.refresh()                  every chip (placed: DanceHudView.placeChips), tab, control and the disc by the
--                                   state; the speed slider re-shown;
--                                   THROW shown in a show venue with glowsticks on (DanceHudRules.showThrow), Unavailable
--                                   while its cooldown runs (env.throwReady)
--   look.showTab(i)                 opens tab i: its grid shown, the body scrolled to the top
--   look.showPanel(show)            opens (on the tab of the dance playing, if any; at once) or closes the panel
--   look.watchRig() -> { RBXScriptConnection }   finds the Rig in the Building and watches the tagged rigs, now and
--                                   as they stream in; the caller holds these watches and ends them with the HUD; a
--                                   rig's own connections (its stream-out watch, its Swell) drop on the GUI's Destroying
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudLook. Mirror of studio/club/client/DanceHudLook.luau in the
-- project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local DanceHudRules = require("./DanceHudRules")
local DanceHudView = require("./DanceHudView")
local DanceHudDance = require("./DanceHudDance")
local VenueNames = require("./VenueNames")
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
	venue: () -> string?,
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

-- a rig's venue id: its attribute
local function venueOf(rig: Instance): unknown
	return rig:GetAttribute(VenueNames.Attr.Venue)
end

-- the disc's breath with the Swell of the player's venue's rig while active() and that rig is streamed in; nil otherwise
local function newBreath(env: Env, active: () -> boolean): Breath
	local c, view = env.config, env.view
	local model: Instance? = nil -- ECLIPSE's Rig model streamed in
	local glowMin: number? = nil -- its ClubRig script's GlowMin
	local rigConnections: { RBXScriptConnection } = {} -- the Rig's stream-out watch
	local breathing: Instance? = nil -- the rig whose Swell the disc follows
	local breathMin: number? = nil -- that rig's GlowMin
	local swell: RBXScriptConnection? = nil -- that rig's Swell signal, while the disc breathes
	local glowWarned = false

	local function level()
		local lift = if breathing ~= nil then breathing:GetAttribute(N.Attr.Swell) else nil
		EdgeDisc.level(view.disc, DanceHudRules.breathLevel(breathMin, if type(lift) == "number" then lift else nil))
	end

	local function stopSwell()
		if swell ~= nil then
			swell:Disconnect()
			swell = nil
		end
		breathing, breathMin = nil, nil
	end

	-- the rig of the venue the player is in, and its GlowMin
	local function rigHere(): (Instance?, number?)
		local here = env.venue()
		if here == nil then
			return nil, nil
		end
		if here == VenueNames.Default then
			return model, glowMin
		end
		return DanceHudRules.venueRig(CollectionService:GetTagged(VenueNames.Tag.Rig), here, venueOf), c.venueGlowMin
	end

	local function update()
		local rig, min = rigHere()
		if rig == nil or not active() then
			stopSwell()
			EdgeDisc.level(view.disc, nil)
			return
		end
		if rig ~= breathing then
			stopSwell()
			swell = rig:GetAttributeChangedSignal(N.Attr.Swell):Connect(level)
		end
		breathing, breathMin = rig, min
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

	-- ECLIPSE's Rig as it streams in: its ClubRig script's GlowMin, and a stream-out watch that drops it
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

	-- the Rig now and as it streams in, and the tagged rigs' comings and goings; the rigs' own connections drop with the
	-- GUI (a connection on the GUI itself, so it ends with it, whatever order the GUI's Destroying handlers run in)
	local function watchRig(): { RBXScriptConnection }
		for _, d in c.building:GetDescendants() do
			take(d)
		end
		view.gui.Destroying:Once(drop)
		return {
			c.building.DescendantAdded:Connect(take),
			CollectionService:GetInstanceAddedSignal(VenueNames.Tag.Rig):Connect(update),
			CollectionService:GetInstanceRemovedSignal(VenueNames.Tag.Rig):Connect(update),
		}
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

	-- lit while active, and breathing with the venue's Swell where it may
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
		local fix = DanceHudRules.switchFix(view.sticks.on, on)
		if fix ~= nil then
			HudInputs.setOn(view.sticks, fix)
		end
		view.throw.root.Visible = DanceHudRules.showThrow(env.venue() ~= nil, on)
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
			view.panel.Visible = true
			DanceHudView.rescale(view, c, player)
		else
			view.panel.Visible = false
		end
		look.refresh()
	end

	return look
end

return table.freeze(DanceHudLook)
