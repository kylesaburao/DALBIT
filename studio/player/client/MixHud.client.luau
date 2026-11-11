--!strict
-- MIX on the DJ's screen (docs/detail-notes/61/phase2-design.md, MIX): the timing game on the ECLIPSE deck. While this
-- player holds that deck (the shift State's deck, as the DECKS panel reads it) and the playing track has a target phrase
-- (MixRules.target over the club's beat, built as the server builds it: MixHudTrack), the strip (MixHudView) shows in
-- MixSlot under the DECKS plate. Taps and the drop are never refused; this only measures and reports.
--   * The clock is the DJ's own copy of the zone's music: the AudioPlayer's TimePosition (MusicState.find), read at the
--     press (TAP's press-down or its key, never the release). A tap's offset is its distance from the nearest grid beat
--     (MixRules.tapOffset); the pips show every tap's grade, the report keeps the ones inside the tap row.
--   * The RISER press is seen as every client sees a pad: ReplicatedStorage.SoundSync's attribute
--     Decks.PadAttribute .. zone .. WorkClientNames.PadSeparator .. MixNames.Pad.Riser, set to the server time it fired.
--     A fresh one (DeckRules.fired) is the DJ's press, this long ago: the press's TimePosition is now's less that age,
--     and dropMs is it against MixRules.riserAt, in ms.
--   * One report per track (MixNames.Remote.Report, { trackStart, offsetsMs, dropMs? }, trackStart as the music's
--     attribute reads): at the RISER press, or at the track change when there was none.
--   * The CROWD bar is the club's crowd level (Kit.ShowCrowd's Level_<id> on its Configuration) as a share of its levels,
--     SET n/N counts the tracks this deck has played.
--   * A rated set (MixNames.Remote.Rated, { zone, words, own }) shows a toast (MixHudToast) when it is the DJ's own or
--     the zone's music is on this client (the earshot DecksCheer uses).
-- Only ECLIPSE has the beat data; the hall deck shows nothing.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.MixHud. Mirror of studio/player/client/MixHud.client.luau
-- in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local DeckRules = require("../DalbitWork/DeckRules")
local MixConfig = require("../DalbitMix/MixConfig")
local MixHudConfig = require("../DalbitMix/MixHudConfig")
local MixHudRules = require("../DalbitMix/MixHudRules")
local MixNames = require("../DalbitMix/MixNames")
local MixRules = require("../DalbitMix/MixRules")
local Kit = require("../DalbitShared/Kit")
local SayOnce = require("../DalbitShared/SayOnce")
local Scope = require("../DalbitShared/Scope")
local MusicState = require("../DalbitSound/MusicState")
local SoundNames = require("../DalbitSound/SoundNames")
local VenueCrowdRules = require("../DalbitSky/VenueCrowdRules")
local MixHudToast = require("./MixHudToast")
local MixHudTrack = require("./MixHudTrack")
local MixHudView = require("./MixHudView")
local WorkClientNames = require("./WorkClientNames")
local WorkState = require("./WorkState")
local WorkUi = require("./WorkUi")

local WAIT = 30 -- seconds to wait for a part another system makes at its start (SoundSync, the remotes, the slot)
local PLAN_TRIES = 30 -- how many times a track's plan is asked for while the club's beat source loads, a second apart
local PLAN_WAIT = 1

-- what is held while this player is on the ECLIPSE deck: the zone's audio and the track being played
type Held = {
	audio: AudioPlayer,
	key: string,
	start: number,
	plan: MixHudTrack.Plan?,
	round: MixHudRules.Round?,
	grades: { MixNames.TapGrade },
	tracksDone: number,
	beat: RBXScriptConnection?,
	changes: { RBXScriptConnection },
}

local state = WorkState.get()
local scope = Scope.new()
local say = SayOnce.new(warn)
local MODULE = "DalbitMix.MixHud: "
local eclipse = Kit.ShowVenues.eclipse
local decks = state.config.Decks
local ui = WorkUi.new(state.T, scope)
local toast = MixHudToast.new(ui, scope)
local timing: MixRules.Timing =
	{ nextLead = decks.NextLead, padSeconds = decks.PadSeconds, barBeats = Kit.ClubLife.BarBeats }
local provider = MixHudTrack.new(eclipse.Id, timing, say)

local view: MixHudView.View? = nil
local held: Held? = nil
local reportRemote: RemoteEvent? = nil

-- sends a track's report once; the report's own shape is MixHudRules.finish's
local function send(round: MixHudRules.Round, dropMs: number?)
	local report = MixHudRules.finish(round, dropMs)
	if report == nil then
		return
	end
	local remote = reportRemote
	if remote == nil then
		say("remote", MODULE .. "the report remote isn't there yet: a tap report is dropped")
		return
	end
	remote:FireServer(report)
end

local function disconnect(list: { RBXScriptConnection })
	for _, c in list do
		c:Disconnect()
	end
	table.clear(list)
end

local function stopBeat(h: Held)
	if h.beat ~= nil then
		h.beat:Disconnect()
		h.beat = nil
	end
end

-- the strip out and the held deck dropped (the deck was left or its zone's audio went)
local function release()
	local h = held
	held = nil
	if h ~= nil then
		stopBeat(h)
		disconnect(h.changes)
	end
	if view ~= nil then
		view.show(false)
	end
end
scope:add(release)

-- one frame of the strip: the beat ring and the drop ring against the music's own clock
local function frame(h: Held, v: MixHudView.View, plan: MixHudTrack.Plan)
	local pos = h.audio.TimePosition
	local beats = plan.track.beatsAt(pos)
	if beats ~= nil then
		v.beat(MixHudRules.beatPulse(beats))
	end
	v.cue(MixHudRules.cueShare(pos, plan.riserAt))
end

local function engage(h: Held, plan: MixHudTrack.Plan)
	local v = view
	h.plan = plan
	if v == nil or not MixHudRules.shows(plan.target) then
		return
	end
	h.round = MixHudRules.newRound(h.start)
	v.show(true)
	v.set(string.format(MixHudConfig.Words.Set, MixHudRules.setNumber(h.tracksDone), MixConfig.Set.Tracks))
	v.pips(MixHudRules.pips(h.grades, MixConfig.Tap.RowTaps))
	v.offset("")
	if h.beat == nil then
		h.beat = RunService.Heartbeat:Connect(function()
			frame(h, v, plan)
		end)
	end
end

-- asks for a track's plan until the club's beat source has it, then engages it (unless the track has moved on)
local function awaitPlan(h: Held)
	local key, start = h.key, h.start
	task.spawn(function()
		for _ = 1, PLAN_TRIES do
			local plan = provider.of(key)
			if held ~= h or h.start ~= start then
				return
			end
			if plan ~= nil then
				engage(h, plan)
				return
			end
			task.wait(PLAN_WAIT)
		end
		say("plan:" .. key, MODULE .. "no MIX plan for " .. key .. ": no strip for it")
	end)
end

-- a new track on the deck: the last one's report goes if it had none, then the new one's plan is asked for
local function newTrack(h: Held, key: string, start: number)
	local old = h.round
	if old ~= nil then
		send(old, nil)
	end
	if h.start ~= 0 then
		h.tracksDone += 1
	end
	stopBeat(h)
	if view ~= nil then
		view.show(false)
	end
	h.key, h.start, h.plan, h.round = key, start, nil, nil
	table.clear(h.grades)
	awaitPlan(h)
end

local refresh: () -> ()

local function hold(zone: string): Held?
	local audio = MusicState.find(zone)
	if audio == nil then
		say("audio", MODULE .. zone .. "'s music isn't on this client: no MIX strip")
		return nil
	end
	local h: Held = {
		audio = audio,
		key = "",
		start = 0,
		plan = nil,
		round = nil,
		grades = {},
		tracksDone = 0,
		beat = nil,
		changes = {},
	}
	h.changes = MusicState.changed(audio, refresh)
	return h
end

function refresh()
	local shift = state.view()
	local deck = if shift ~= nil then state.rules.deck(shift.deck) else nil
	if deck == nil or deck.zone ~= eclipse.Zone then
		release()
		return
	end
	local h = held
	if h == nil or h.audio.Parent == nil then
		release()
		h = hold(eclipse.Zone)
		held = h
	end
	local music = if h ~= nil then MusicState.read(h.audio, nil, nil) else nil
	if h == nil or music == nil or music.start == nil then
		return
	end
	if h.start ~= music.start or h.key ~= music.key then
		newTrack(h, music.key, music.start)
	end
end

-- a tap, at the moment it is pressed: its grade shows at once; it goes in the report when it is inside the tap row
local function tap()
	local h, v = held, view
	local plan = if h ~= nil then h.plan else nil
	local round = if h ~= nil then h.round else nil
	if h == nil or v == nil or plan == nil or round == nil then
		return
	end
	local pos = h.audio.TimePosition
	local offset = MixRules.tapOffset(plan.track, pos)
	if offset == nil then
		say("grid", MODULE .. "a tap before the beat grid starts isn't graded")
		return
	end
	if
		MixHudRules.tapCounts(pos, plan.rowStart, plan.riserAt, #round.offsetsMs) and MixHudRules.addTap(round, offset)
	then
		table.insert(h.grades, MixRules.gradeTap(offset, plan.period))
		v.pips(MixHudRules.pips(h.grades, MixConfig.Tap.RowTaps))
	end
	v.offset(MixHudRules.offsetWords(offset * MixConfig.Report.MsPerSecond))
end

-- the RISER pad fired at server time `at` for the zone: this DJ's press, when it is fresh and on the track being mixed
local function riser(zone: string, at: unknown)
	local age = DeckRules.fired(at, workspace:GetServerTimeNow(), decks.PadSeconds)
	local h = held
	local plan = if h ~= nil then h.plan else nil
	local round = if h ~= nil then h.round else nil
	if age == nil or h == nil or plan == nil or round == nil or zone ~= eclipse.Zone then
		return
	end
	local pressed = h.audio.TimePosition - age
	send(round, (pressed - plan.riserAt) * MixConfig.Report.MsPerSecond)
end

-- the press of TAP: its button (down, not release) and its key
local function bindTap(v: MixHudView.View)
	scope:add(v.tap.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			tap()
		end
	end))
	local key = Enum.KeyCode:FromName(MixHudConfig.Key)
	if key == nil then
		warn(MODULE .. "no key named " .. MixHudConfig.Key .. ": TAP has its button only")
		return
	end
	scope:add(UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if not processed and input.KeyCode == key then
			tap()
		end
	end))
end

-- the strip mounts in MixSlot, which the DECKS HUD makes under its plate (found when it appears)
local function mount(slot: Frame)
	if view ~= nil then
		return
	end
	view = MixHudView.new(slot, ui, scope)
	bindTap(view :: MixHudView.View)
	refresh()
end

local function watchSlot()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local function consider(inst: Instance)
		if inst.Name == WorkClientNames.Gui.MixSlot and inst:IsA("Frame") then
			mount(inst)
		end
	end
	scope:add(playerGui.DescendantAdded:Connect(consider))
	for _, inst in playerGui:GetDescendants() do
		consider(inst)
	end
	task.delay(WAIT, function()
		if view == nil then
			warn(MODULE .. WorkClientNames.Gui.MixSlot .. " isn't under the DECKS plate: no MIX strip")
		end
	end)
end

-- the club's crowd level on the CROWD bar
local function watchCrowd()
	local order: { string } = {}
	for _, setting in Kit.ShowCrowd.order do
		local level = (Kit.ShowCrowd.Holds :: { [string]: string })[setting]
		if level ~= nil then
			table.insert(order, level)
		end
	end
	local attribute = VenueCrowdRules.levelAttribute(Kit.ShowCrowd, eclipse.Id)
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(Kit.ShowCrowd.folder, WAIT)
		local config = if folder ~= nil then folder:WaitForChild(Kit.ShowCrowd.name, WAIT) else nil
		if config == nil then
			warn(MODULE .. "the crowd level isn't published: the CROWD bar stays empty")
			return
		end
		local function paint()
			local level = config:GetAttribute(attribute)
			if view ~= nil then
				view.crowd(
					MixHudRules.crowdShare(
						if type(level) == "string" then level else nil,
						order,
						Kit.ShowCrowd.Level.Low
					)
				)
			end
		end
		scope:add(config:GetAttributeChangedSignal(attribute):Connect(paint))
		paint()
	end)
end

-- the RISER pad's attribute, once SoundSync is there
local function watchRiser()
	task.spawn(function()
		local sync = ReplicatedStorage:WaitForChild(SoundNames.Inst.SoundSync, WAIT)
		if sync == nil then
			warn(MODULE .. "SoundSync isn't there: the RISER press isn't seen")
			return
		end
		local name = decks.PadAttribute .. eclipse.Zone .. WorkClientNames.PadSeparator .. MixNames.Pad.Riser
		scope:add(sync:GetAttributeChangedSignal(name):Connect(function()
			riser(eclipse.Zone, sync:GetAttribute(name))
		end))
	end)
end

-- the report and rated remotes, once the server makes them
local function watchRemotes()
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(MixNames.Bus.Folder, WAIT)
		local report = if folder ~= nil then folder:WaitForChild(MixNames.Remote.Report, WAIT) else nil
		local rated = if folder ~= nil then folder:WaitForChild(MixNames.Remote.Rated, WAIT) else nil
		if report == nil or rated == nil or not report:IsA("RemoteEvent") or not rated:IsA("RemoteEvent") then
			warn(MODULE .. "MIX's remotes aren't there: no report goes out and no set toast shows")
			return
		end
		reportRemote = report
		scope:add(rated.OnClientEvent:Connect(function(payload: unknown)
			if type(payload) ~= "table" then
				return
			end
			local message = payload :: { [string]: unknown }
			local zone, words = message[MixNames.Field.Zone], message[MixNames.Field.Words]
			if type(zone) ~= "string" or type(words) ~= "string" then
				return
			end
			if message[MixNames.Field.Own] == true or MusicState.find(zone) ~= nil then
				toast.show(words)
			end
		end))
	end)
end

scope:add(state.changed:Connect(refresh))
watchSlot()
watchCrowd()
watchRiser()
watchRemotes()
refresh()
