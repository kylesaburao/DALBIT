--!strict
-- The local player's dancing (DanceHud; README section 17): what plays, what the server is told, random mode, the
-- glass arm and the character's hooks. It owns the HUD's state (DanceHudDance.State, made once by DanceHud and read by
-- DanceHudLook); nothing else writes it.
-- A dance plays looped at Action priority on the character's Animator and keeps playing while walking and jumping;
-- every chip toggles, so tapping the playing dance (or RANDOM in random mode) stops it, and so do sitting, dying or
-- respawning. An anim dance plays its uploaded id; a default dance (an entry's emote, Roblox's dance, dance2 and dance3)
-- one of the Animation children of the StringValue of that name in the character's Animate script. It plays as
-- ReplicatedStorage.DalbitPlayer.DancePlay says (dance.follow). A dance the player may not use
-- (ReplicatedStorage.DalbitPlayer.ProfileState.playable) is passed over by random mode, and choose opens the MOON
-- panel's SHOP at that item (ProfileState.openShop): its chip is Unavailable in look but pressable (HudChips).
-- Random mode: a random anim dance (DanceHudRules.randomPool, those the player may play), then a different one every
-- RandomMin..RandomMax seconds, like the club's dancers; picking a dance, tapping RANDOM again or anything that stops a
-- dance ends it.
-- The server is told the anim dance playing (the Playing remote on ReplicatedStorage.DalbitPlayer.Emotes), for the
-- paired Jumpstyle (Emotes.server): the pair entry (on HARD) dances the first half and offers the pair; when a player
-- joins, the server sets the second in front, and both start on the server's clock (Start), the joiner on the partner
-- half; when the other leaves, the server says Solo and the player swaps to the first half; Stop is the server ending
-- the dance. A jump leaves the pair (offering or paired): the stop reaches the server, which hands the partner Solo.
-- The pair's JOIN prompt on the player's own character is drawn by the others only: the server makes and parents it
-- (Emotes.server), so this client marks it as it arrives (the character's DescendantAdded): its Style Custom, which
-- draws nothing, and HudNames.Attr.PromptOff true, which the house prompt look (HousePrompts) leaves alone or, if it
-- took the prompt first, stops drawing.
-- While a dance plays in a show venue with a glass in the hand (the character's HeldKind is Kit.Bars.HeldKind: the champagne
-- tower's coupe, builder2's glasses), the GlassHold arm override plays over it (GlassHold, Kit.Bars.GlassHold), on as
-- either starts and off as either ends.
--
--   DanceHudDance.newState() -> State
--   DanceHudDance.new(env) -> Dance    env: { config, state, dance (DancePlay.new's), pair (the pair slice or
--                                      nil), pool (DanceHudRules.randomPool's), inClub(), refresh() }
--   d.syncGlass()                      the glass arm on or off by the dance, the club and the hand
--   d.stopDance(quiet?)                stops dancing altogether, random mode included; quiet when the server asked
--   d.choose(slice)                    a dance chip's press: plays it, or for a dance the player may not use opens
--                                      the SHOP at it
--   d.toggleRandom(canRandom)          the RANDOM chip's tap
--   d.randomChoices() -> { Slice }     the dances random mode may pick now
--   d.onStart(mirror, startedAt), d.onSolo()   the pair's Start and Solo from the server
--   d.bind(character)                  hooks a new character (sitting, dying, a jump in the pair, the held glass, the
--                                      pair's prompt), dropping the last one's hooks
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceHudDance. Mirror of studio/club/client/DanceHudDance.luau in the
-- project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local DanceHudRules = require("./DanceHudRules")
local DanceGate = require(ReplicatedStorage.DalbitShared.DanceGate)
local GlassHold = require("./GlassHold")
local ProfileState = require(ReplicatedStorage.DalbitPlayer.ProfileState)
local DancePlay = require(ReplicatedStorage.DalbitPlayer.DancePlay)
local HudNames = require(ReplicatedStorage.DalbitPlayer.HudNames)

local DanceHudDance = {}

type Slice = DanceHudRules.Slice
type Handle = DancePlay.Handle
type Sync = DancePlay.Sync
-- what DancePlay.new gives: a dance's tempo hold and the speed slider's reading
export type Tempo = {
	follow: (track: AnimationTrack, name: string, sync: Sync?) -> Handle,
	reading: (name: string?, value: number?) -> (number, { number }?),
}

export type State = {
	humanoid: Humanoid?,
	animator: Animator?,
	track: AnimationTrack?,
	following: Handle?, -- the tempo's hold on track
	reported: boolean, -- whether the server has been told of the dance playing
	playing: Slice?, -- the slice playing
	mirrored: boolean, -- whether it plays the pair's partner half
	randomOn: boolean,
	randomRound: number, -- bumped on each random pick, so only the latest pick's timer acts
	tabIndex: number, -- the open tab
	holder: GlassHold.Holder?, -- the character's GlassHold holder
	warned: { [string]: boolean }, -- the warnings given, each once
}

export type Env = {
	config: DanceHudConfig.Config,
	state: State,
	dance: Tempo,
	pair: Slice?,
	pool: { Slice },
	inClub: () -> boolean,
	refresh: () -> (),
}

type Controls = {
	syncGlass: () -> (),
	stopTrack: (quiet: boolean?) -> (),
	stopDance: (quiet: boolean?) -> (),
	follow: (track: AnimationTrack, slice: Slice, mirror: boolean, sync: Sync?) -> (),
	start: (slice: Slice, mirror: boolean, sync: Sync?) -> boolean,
}

export type Dance = {
	syncGlass: () -> (),
	stopDance: (quiet: boolean?) -> (),
	choose: (slice: Slice) -> (),
	toggleRandom: (canRandom: boolean) -> (),
	randomChoices: () -> { Slice },
	onStart: (mirror: unknown, startedAt: unknown) -> (), -- the remote's arguments, checked
	onSolo: () -> (),
	bind: (character: Model) -> (),
}

function DanceHudDance.newState(): State
	return {
		humanoid = nil,
		animator = nil,
		track = nil,
		following = nil,
		reported = false,
		playing = nil,
		mirrored = false,
		randomOn = false,
		randomRound = 0,
		tabIndex = 1,
		holder = nil,
		warned = {},
	}
end

-- warns once per reason (a reason that repeats every dance stays one line)
local function warnOnce(s: State, reason: string, message: string)
	if not s.warned[reason] then
		s.warned[reason] = true
		warn("DanceHudDance: " .. message)
	end
end

-- the Animation a slice plays and whether it is this module's own: an anim dance's (its id; the pair's partner half
-- when mirror), or a default dance's, one of the Animation children of the StringValue named for it in the character's
-- Animate script (none, or no Animate script: nil)
local function animationOf(s: State, rng: Random, slice: Slice, mirror: boolean): (Animation?, boolean)
	local id = if mirror then slice.pairId else slice.id
	if slice.id ~= nil then
		local animation = Instance.new("Animation")
		animation.AnimationId = N.AssetPrefix .. tostring(id)
		return animation, true
	end
	local character = if s.humanoid ~= nil then s.humanoid.Parent else nil
	local animate = if character ~= nil then character:FindFirstChild(N.Inst.Animate) else nil
	local entry = if animate ~= nil and slice.emote ~= nil then animate:FindFirstChild(slice.emote) else nil
	local options: { Animation } = {}
	if entry ~= nil then
		for _, child in entry:GetChildren() do
			if child:IsA(N.Class.Animation) then
				table.insert(options, child :: Animation)
			end
		end
	end
	return options[rng:NextInteger(1, math.max(#options, 1))], false
end

-- the glass arm's track, loaded on the bound Animator
local function glassLoader(glass: DanceHudConfig.Glass, animator: Animator): () -> AnimationTrack
	return function()
		local anim = Instance.new("Animation")
		anim.AnimationId = N.AssetPrefix .. tostring(glass.id)
		local t = animator:LoadAnimation(anim)
		anim:Destroy()
		t.Priority = glass.priority
		t.Looped = true
		return t
	end
end

-- The playing dance's controls: stopping, starting, picking and the server's replays.
local function controls(env: Env, rng: Random): Controls
	local s, remote = env.state, env.config.remotes.playing
	local ctl = {} :: Controls

	function ctl.syncGlass()
		local character = if s.humanoid ~= nil then s.humanoid.Parent else nil
		if s.holder ~= nil then
			local held = if character ~= nil then character:GetAttribute(env.config.glass.attr) else nil
			local want = GlassHold.wants(s.track ~= nil, env.inClub(), held, env.config.glass.kind)
			s.holder.sync(want, env.config.glass.fade)
		end
	end

	-- Stops the playing dance only (random mode carries on to its next pick); quiet when the server asked for it or is
	-- changing it itself, so nothing is reported back.
	function ctl.stopTrack(quiet: boolean?)
		if s.following ~= nil then
			s.following.stop()
			s.following = nil
		end
		if s.track ~= nil then
			s.track:Stop()
			s.track:Destroy()
			s.track = nil
		end
		s.playing, s.mirrored = nil, false
		ctl.syncGlass()
		if s.reported then
			s.reported = false
			if not quiet then
				remote:FireServer(nil, false)
			end
		end
	end

	function ctl.stopDance(quiet: boolean?)
		s.randomOn = false
		ctl.stopTrack(quiet)
		env.refresh()
	end

	-- the tempo's hold on the track for a slice (DancePlay), when it has a name to play under
	function ctl.follow(track: AnimationTrack, slice: Slice, mirror: boolean, sync: Sync?)
		local name = DanceHudRules.nameOf(slice, mirror)
		s.following = nil
		if name == nil then
			warnOnce(
				s,
				"name:" .. slice.name,
				"the dance " .. slice.name .. " has no name for the tempo; it plays at its own"
			)
			return
		end
		s.following = env.dance.follow(track, name, sync)
	end

	-- Plays a slice (the pair's partner half when mirror; sync: where a pair's dance starts, DancePlay.Sync) in place of
	-- whatever plays, quietly; true when it plays (false at once on a dead, seated or absent character).
	function ctl.start(slice: Slice, mirror: boolean, sync: Sync?): boolean
		local humanoid = s.humanoid
		local seated = humanoid ~= nil and (humanoid.SeatPart ~= nil or humanoid.Sit)
		if not DanceGate.canDance(if humanoid ~= nil then humanoid.Health else nil, seated) then
			ctl.stopTrack(true)
			return false
		end
		ctl.stopTrack(true)
		local animator = s.animator
		if animator == nil or animator.Parent == nil then
			warnOnce(s, "animator", "no Animator on the character; the dance does not play")
			return false
		end
		local anim, own = animationOf(s, rng, slice, mirror)
		if anim == nil then
			warnOnce(
				s,
				"animate:" .. slice.name,
				"the character's Animate script has no " .. slice.name .. "; it does not play"
			)
			return false
		end
		local t = animator:LoadAnimation(anim)
		if own then
			anim:Destroy()
		end
		t.Looped = slice.loop
		t.Priority = Enum.AnimationPriority.Action
		t:Play()
		s.track = t
		ctl.follow(t, slice, mirror, sync)
		s.playing, s.mirrored = slice, mirror
		ctl.syncGlass()
		return true
	end

	return ctl
end

-- the character's hooks: the held glass, sitting, dying, a jump in the pair, and the pair's prompt hidden here
local function hooks(env: Env, d: Dance, character: Model, humanoid: Humanoid): { RBXScriptConnection }
	local s = env.state
	local function hideOwn(inst: Instance)
		if inst:IsA(N.Class.ProximityPrompt) and inst.Name == env.config.pairPrompt then
			(inst :: ProximityPrompt).Style = Enum.ProximityPromptStyle.Custom
			inst:SetAttribute(HudNames.Attr.PromptOff, true) -- the house prompt look leaves it unshown too
		end
	end
	for _, desc in character:GetDescendants() do
		hideOwn(desc)
	end
	return {
		character:GetAttributeChangedSignal(env.config.glass.attr):Connect(d.syncGlass),
		humanoid.Seated:Connect(function(active: boolean)
			if active then
				d.stopDance()
			end
		end),
		humanoid.Died:Connect(function()
			d.stopDance()
		end),
		-- a jump leaves the pair (offering or paired): the stop reaches the server, which hands the partner Solo
		humanoid.StateChanged:Connect(function(_, new: Enum.HumanoidStateType)
			if env.pair ~= nil and s.playing == env.pair and new == Enum.HumanoidStateType.Jumping then
				d.stopDance()
			end
		end),
		character.DescendantAdded:Connect(hideOwn),
	}
end

-- The bind for a new character: the last one's hooks dropped, dancing stopped, the Humanoid and Animator waited for,
-- a fresh glass holder, the new hooks.
local function binder(env: Env, d: Dance): (Model) -> ()
	local s = env.state
	local connections: { RBXScriptConnection } = {}
	return function(character: Model)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		d.stopDance()
		local humanoid = character:WaitForChild(N.Inst.Humanoid) :: Humanoid
		s.humanoid = humanoid
		local animator = humanoid:WaitForChild(N.Inst.Animator) :: Animator
		s.animator = animator
		if s.holder ~= nil then
			s.holder.reset()
		end
		s.holder = GlassHold.new(glassLoader(env.config.glass, animator))
		for _, connection in hooks(env, d, character, humanoid) do
			table.insert(connections, connection)
		end
	end
end

-- the dances random mode may pick now: those of the pool the player may play
local function randomChoices(env: Env): { Slice }
	return DanceHudRules.choices(env.pool, ProfileState.playable)
end

-- The picks: the player's (pick), the server's (replay) and random mode's (randomPick).
local function picks(env: Env, rng: Random, ctl: Controls)
	local s, remote = env.state, env.config.remotes.playing
	-- A pick: plays the slice and tells the server the anim dance (and that it offers the pair), or tells it of none.
	local function pick(slice: Slice)
		if s.playing == slice then
			ctl.stopDance()
			return
		end
		local had = s.reported
		s.reported = false
		if ctl.start(slice, false, nil) and slice.dance then
			s.reported = true
			remote:FireServer(slice.key, slice.pair ~= nil)
		elseif had then
			remote:FireServer(nil, false)
		end
		env.refresh()
	end

	-- The server's call to play a half of the pair: the server already has this player's dance, so nothing is reported,
	-- except when it cannot be played here.
	local function replay(slice: Slice, mirror: boolean, sync: Sync?)
		s.randomOn = false
		s.reported = false
		if ctl.start(slice, mirror, sync) then
			s.reported = true
		else
			remote:FireServer(nil, false)
		end
		env.refresh()
	end

	-- Random mode: play a random anim dance other than the current one (or keep the current one when it is the only
	-- one), then pick again after RandomMin..RandomMax seconds.
	local function randomPick()
		local choices = DanceHudRules.others(randomChoices(env), s.playing)
		if #choices > 0 then
			pick(choices[rng:NextInteger(1, #choices)])
		end
		s.randomRound += 1
		local round = s.randomRound
		local live = env.config.live
		task.delay(rng:NextNumber(live(N.Config.RandomMin), live(N.Config.RandomMax)), function()
			if s.randomOn and round == s.randomRound then
				randomPick()
			end
		end)
	end

	return pick, replay, randomPick
end

function DanceHudDance.new(env: Env): Dance
	local s = env.state
	local rng = Random.new()
	local ctl = controls(env, rng)
	local pick, replay, randomPick = picks(env, rng, ctl)
	local d = {} :: Dance
	d.syncGlass, d.stopDance = ctl.syncGlass, ctl.stopDance

	function d.randomChoices(): { Slice }
		return randomChoices(env)
	end

	function d.choose(slice: Slice)
		-- a dimmed shop dance opens the MOON panel's SHOP at it, and plays nothing
		if not ProfileState.playable(slice) then
			ProfileState.openShop(slice.item)
			return
		end
		if s.randomOn then
			-- picking a dance ends random mode; picking the one already playing keeps it on
			s.randomOn = false
			if s.playing == slice then
				env.refresh()
				return
			end
		end
		pick(slice)
	end

	function d.toggleRandom(canRandom: boolean)
		if s.randomOn then
			ctl.stopDance()
		elseif canRandom then
			s.randomOn = true
			randomPick()
			env.refresh()
		end
	end

	-- the pair (Emotes.server): it began, so the joiner (mirror) plays the partner half and the picker, already dancing,
	-- is set to the start
	function d.onStart(mirror: unknown, startedAt: unknown)
		local pair = env.pair
		if pair == nil or type(startedAt) ~= "number" then
			warnOnce(s, "start", "the pair's Start came with no pair uploaded or no start time; ignored")
			return
		end
		if mirror == true then
			replay(pair, true, { startedAt = startedAt })
		elseif s.playing == pair and s.track ~= nil then
			if s.following ~= nil then
				s.following.stop()
			end
			ctl.follow(s.track, pair, false, { startedAt = startedAt })
		end
	end

	-- the other left: the partner half swaps to the first, from where it is; the first carries on under the slider again
	function d.onSolo()
		local pair, track = env.pair, s.track
		if pair == nil or s.playing ~= pair or track == nil then
			return
		end
		if s.mirrored then
			replay(pair, false, { position = track.TimePosition })
		else
			if s.following ~= nil then
				s.following.stop()
			end
			ctl.follow(track, pair, false, nil)
		end
	end

	d.bind = binder(env, d)
	return d
end

return table.freeze(DanceHudDance)
