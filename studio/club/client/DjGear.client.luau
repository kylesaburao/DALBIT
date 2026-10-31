-- The DJs at the gear (brief 18 items 52 to 57), on each client: the DJ models in Workspace.<CrowdFolder> play the
-- gear animations (ReplicatedStorage.ClubLife's Anim_<name>, DjGearTimes' names; an id of 0 or none skips that step)
-- locally at Action3, over the server's DjLoops and dances (ClubLife's, the base layer) and under ClubShake's drop
-- hands-up (Action4), timed on the shared clock (workspace:GetServerTimeNow()) by DjPlan's schedule, in every club mode:
--   * the deck DJ (DjRole DjPrimary, DjSlot DjDeck): the mix sequence into the player not on air (DjOnAir), PLAY's
--     contact exactly on the ECLIPSE player's NextStart (Playlists'); after each start the fader and EQ work until the
--     mix completes (DjMixEnd); a filter twist through each build cue; on each drop of the track's cue map
--     (CueMap_<key>) its drop action, the contact on the drop (DjPlan.dropAction; the action's end is set locally on
--     the model as DjGearUntil, which ClubShake's hands-up waits for); otherwise the idle chain (DjPlan.idle: the
--     weighted pool, the free deck's prep and the crate dig; hyped by DanceTempo.hyped; with company in the booth,
--     another DJ with a DjRole, no free-deck prep and no dig);
--   * the upcoming B2B DJ (DjNext, at a waiting spot): its prep on the free control from its side (DjPlan.prep),
--     yielding to the server's drop move round each drop; nothing reachable free, nothing here (it hypes);
--   * every other DJ (the third, a walking or leaving one): nothing here.
-- A one-shot starts at its event less its hit; a client that comes to it late starts it that far in, and skips it once
-- past its hit (DjPlan.late; the mix's CUE and PLAY are never skipped). Every gear animation (and the idle's dances)
-- is preloaded (ContentProvider) and loaded on each DJ's Animator as the DJ appears, so no first use waits on the
-- asset; a one-shot whose track is still loading is placed once it has loaded, at the shared clock's seconds into
-- its step then. A new plan (a track change, a new NextStart) fades out a one-shot it no longer has. A loop (the idle, the prep, the filter) plays at DanceTempo.rate from
-- DanceTempo.position and is steered every LockTick (brief 18 item 33's rule) for a name DanceBeats has; else at its
-- authored speed. Paused music: the deck DJ idles. Reduce motion leaves these alone (they are character animations).
-- Values are ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Client: the Gear* ones from Kit.ClubLife.Gear).
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.DjGear. Mirror of studio/club/client/DjGear.client.luau
-- in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")

local life = ReplicatedStorage:WaitForChild("ClubLife")
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local emotes = playerFolder:WaitForChild("Emotes") -- Kit.Emotes, published
local DancePlay = require(playerFolder:WaitForChild("DancePlay"))
local DanceTempo = require(script.Parent:WaitForChild("DanceTempo"))
local ClubCues = require(script.Parent:WaitForChild("ClubCues"))
local DjPlan = require(script.Parent:WaitForChild("DjPlan"))
local TIMES: DjPlan.Times = require(script.Parent:WaitForChild("DjGearTimes"))

local function a(name: string): any
	return life:GetAttribute(name)
end

local TEMPO_PREFIX: string = emotes:GetAttribute("TempoPrefix")
local CUE_PREFIX: string = emotes:GetAttribute("CueMapPrefix")
local PLAYERS = string.split(a("DjPlayers"), ",")
local music = DancePlay.musicOf()
local eventOn = DancePlay.eventOf(life)

-- DjPlan's cfg from the Gear* attributes (DropWeights as name=weight, Idle as name=club/hyped/low/high, comma-joined)
local function readCfg(): DjPlan.Cfg
	local weights = {}
	for _, pair in string.split(a("GearDropWeights"), ",") do
		local parts = string.split(pair, "=")
		weights[parts[1]] = tonumber(parts[2]) :: number
	end
	-- an idle entry whose Anim id is 0 or missing is left out (not uploaded yet), so the draw is over the rest; the
	-- free deck's prep has no id of its own (its steps' variants do)
	local idle = {}
	for _, pair in string.split(a("GearIdle"), ",") do
		local parts = string.split(pair, "=")
		local v = string.split(parts[2], "/")
		local id = a("Anim_" .. parts[1])
		if parts[1] == DjPlan.FREE_DECK or (type(id) == "number" and id ~= 0) then
			idle[parts[1]] = { club = tonumber(v[1]) :: number, hyped = tonumber(v[2]) :: number,
				beats = { tonumber(v[3]) :: number, tonumber(v[4]) :: number } }
		end
	end
	return {
		stepGap = a("GearStepGap"),
		phonesHold = a("GearPhonesHold"),
		mixPhrases = a("GearMixPhrases"),
		peakDrop = a("GearPeakDrop"),
		dropWeights = weights,
		idle = idle,
		dropClear = a("GearDropClear"),
		phraseBeats = a("PhraseBeats"),
		barBeats = a("BarBeats"),
		prepYield = a("GearPrepYield"),
		hypeBeats = a("GearHypeBeats"),
		lateShare = a("GearLateShare"),
	}
end
local cfg = readCfg()
local FADE: number = a("GearFade")
local IDLE_REST: string = a("GearIdleRest")

-- the Animation for each name played here (DjGearTimes' and the idle's dances), made once; none for an id of 0 or no
-- id. Looped: DjGearTimes' loop, else an idle dance's (a loop)
local anims: { [string]: Animation } = {}
local looped: { [string]: boolean } = {}
do
	local names = {}
	for name, t in TIMES do
		names[name] = t.loop
	end
	for name in cfg.idle do
		if not TIMES[name] and name ~= DjPlan.FREE_DECK then
			names[name] = true
		end
	end
	for name, loop in names do
		local id = a("Anim_" .. name)
		if type(id) == "number" and id ~= 0 then
			local anim = Instance.new("Animation")
			anim.AnimationId = "rbxassetid://" .. id
			anims[name], looped[name] = anim, loop
		end
	end
	local list = {}
	for _, anim in anims do
		table.insert(list, anim)
	end
	task.spawn(function()
		ContentProvider:PreloadAsync(list)
	end)
end

-- each animator's gear tracks by name, loaded once at Action3 (none for an id of 0 or no id)
local loaded = setmetatable({}, { __mode = "k" }) -- Animator -> { [name] = AnimationTrack | false }
local function trackFor(model: Model, name: string): AnimationTrack?
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	if not animator then
		return nil
	end
	local set = loaded[animator] or {}
	loaded[animator] = set
	if set[name] == nil then
		local anim = anims[name]
		if not anim then
			set[name] = false
		else
			local track = animator:LoadAnimation(anim)
			track.Priority = Enum.AnimationPriority.Action3
			track.Looped = looped[name]
			set[name] = track
		end
	end
	return set[name] or nil
end

-- every track loaded on a DJ's Animator up front, as the scan first finds it
local warmed = setmetatable({}, { __mode = "k" }) -- Model -> true
local function warm(model: Model)
	if warmed[model] or not model:FindFirstChildWhichIsA("Animator", true) then
		return
	end
	warmed[model] = true
	for name in anims do
		trackFor(model, name)
	end
end

-- what a DJ model shows: the step's key (its name and start, or the loop's name), its track and name; a one-shot,
-- whether its track has been placed at its seconds in (not while its asset is loading: Length 0)
type Showing = { key: string?, track: AnimationTrack?, name: string?, loop: boolean, placed: boolean? }
local showing: { [Model]: Showing } = setmetatable({}, { __mode = "k" }) :: any
local skipped: { [string]: boolean } = {} -- the one-shots this client came to too late

local function stop(model: Model)
	local s = showing[model]
	if s and s.track then
		s.track:Stop(FADE)
	end
	showing[model] = nil
end

-- the music's place: key, seconds into the track, its TrackStart and NextStart, whether paused, the tempo and the
-- first downbeat
type Music = {
	key: string?,
	seconds: number?,
	start: number?,
	nextStart: number?,
	paused: boolean,
	bpm: number?,
	downbeat: number,
	cues: { ClubCues.Cue },
}
local parsed: { [string]: { ClubCues.Cue } } = {}
local function cuesOf(key: string): { ClubCues.Cue }
	if not parsed[key] then
		local map = a(CUE_PREFIX .. key)
		parsed[key] = (ClubCues.parse(if type(map) == "string" then map else nil))
	end
	return parsed[key]
end
local function readMusic(): Music?
	local audio = music()
	if not audio then
		return nil
	end
	local key, seconds = DanceTempo.track(audio)
	if not key then
		return nil
	end
	local start, nextStart = audio:GetAttribute("TrackStart"), audio:GetAttribute("NextStart")
	local bpm = a(TEMPO_PREFIX .. key)
	local cues = cuesOf(key)
	return {
		key = key,
		seconds = seconds,
		start = if type(start) == "number" then start else nil,
		nextStart = if type(nextStart) == "number" then nextStart else nil,
		paused = type(audio:GetAttribute("PausedAt")) == "number",
		bpm = if type(bpm) == "number" and bpm > 0 then bpm else nil,
		downbeat = if cues[1] then cues[1].t else 0,
		cues = cues,
	}
end

-- play a loop on model: at DanceTempo's rate from its position (on the beat) for a DanceBeats name, else from `into`
local function showLoop(model: Model, name: string, m: Music?, into: number)
	local s = showing[model]
	if s and s.key == name then
		return
	end
	stop(model)
	local track = trackFor(model, name)
	showing[model] = { key = name, track = track, name = name, loop = true, placed = true } -- placed on the beat below
	if track then
		local hyped = DanceTempo.hyped(eventOn(), m and m.key)
		local bpm = m and m.bpm
		track:Play(FADE, 1, DanceTempo.rate(name, bpm, hyped))
		local at = m and m.seconds and DanceTempo.position(name, bpm, m.seconds, m.downbeat, hyped)
		track.TimePosition = if at then at else into % math.max(track.Length, FADE)
	end
end

-- play a step on model; a one-shot first reached past DjPlan.late is skipped (nothing shows for it)
local function showStep(model: Model, step: DjPlan.Step, elapsed: number, m: Music?): boolean
	local key = DjPlan.key(step)
	local s = showing[model]
	if s and s.key == key then
		-- a one-shot whose asset was loading: placed now, at the shared clock's seconds into its step
		if not s.loop and not s.placed and s.track and s.track.Length > 0 then
			s.track.TimePosition = math.min(elapsed, s.track.Length)
			s.placed = true
		end
		return true
	end
	if skipped[key] then
		return false
	end
	if step.loop then
		showLoop(model, step.name, m, elapsed)
		local now = showing[model]
		if now then
			now.key = key
		end
		return true
	end
	if DjPlan.late(step, elapsed, cfg) then
		skipped[key] = true
		return false
	end
	stop(model)
	local track = trackFor(model, step.name)
	local placed = track ~= nil and track.Length > 0
	showing[model] = { key = key, track = track, name = step.name, loop = false, placed = placed }
	if track then
		track:Play(FADE)
		if placed then
			track.TimePosition = elapsed
		end
		if step.prio == DjPlan.PRIO.drop then
			model:SetAttribute(a("DjGearUntil"), step.start + step.length)
		end
	end
	return true
end

-- the deck DJ's plan, made again when its inputs change; the player on air is the one the last mix played into once
-- its track has started (DjPlan.onAirFor), so a change holds its PLAY whichever of TrackStart and DjOnAir arrives first
local planKey, plan, shown, planTrack = nil, {}, {}, nil
local company = false -- another DJ in the booth (a DjRole on a model besides the deck DJ's), found by the scan
local mixes: { DjPlan.Mixed } = {} -- the latest mixes first
local MIXES_KEPT = 2 -- the mix into the playing track and the one coming
-- returns the plan (the mix, builds and drops: the upcoming DJ's prep yields to these) and what the deck DJ shows
-- (those and the idle chain under them)
local function deckPlan(m: Music?): ({ DjPlan.Step }, { DjPlan.Step }, boolean)
	if not m or m.paused then
		return {}, {}, false
	end
	local fresh = false
	local onAir = DjPlan.onAirFor(mixes, m.start, a("DjOnAir"), a("SeekJump"))
	local into = DjPlan.intoFor(mixes, m.nextStart, onAir, PLAYERS)
	local mixEnd = a("DjMixEnd")
	local hyped = DanceTempo.hyped(eventOn(), m.key)
	local key = table.concat({ m.key or "", tostring(m.start), tostring(m.nextStart), onAir, into,
		tostring(mixEnd), tostring(hyped), tostring(company) }, "|")
	if key ~= planKey then
		planKey, fresh = key, true
		if m.key ~= planTrack then
			planTrack = m.key
			table.clear(skipped) -- a step's key carries its start, so the skips of one track never match another's
		end
		if m.nextStart and not (mixes[1] and mixes[1].start == m.nextStart) then
			table.insert(mixes, 1, { into = into, start = m.nextStart })
			mixes[MIXES_KEPT + 1] = nil
		end
		plan = DjPlan.deck({
			nextStart = m.nextStart,
			trackStart = m.start,
			mixEnd = if type(mixEnd) == "number" then mixEnd else nil,
			onAir = onAir,
			into = into,
			players = PLAYERS,
			key = m.key,
			cues = m.cues,
			times = TIMES,
			cfg = cfg,
		})
		shown = table.clone(plan)
		for _, x in DjPlan.idle({
			trackStart = m.start,
			nextStart = m.nextStart,
			mixEnd = if type(mixEnd) == "number" then mixEnd else nil,
			downbeat = m.downbeat,
			bpm = m.bpm,
			key = m.key,
			cues = m.cues,
			onAir = onAir,
			players = PLAYERS,
			hyped = hyped,
			company = company,
			times = TIMES,
			cfg = cfg,
		}) do
			table.insert(shown, x)
		end
	end
	return plan, shown, fresh
end

-- the DJ models: the deck DJ and the upcoming one, found every GearScan seconds
local deckDj: Model?, nextDj: Model? = nil, nil
task.spawn(function()
	while true do
		local crowd = workspace:FindFirstChild(a("CrowdFolder"))
		local deck, upcoming, roles = nil, nil, 0
		for _, model in (if crowd then crowd:GetChildren() else {}) do
			if model:IsA("Model") then
				local slot = model:GetAttribute(a("DjSlot"))
				if model:GetAttribute(a("DjRole")) ~= nil then
					roles += 1
					warm(model)
				end
				if model:GetAttribute(a("DjRole")) == a("DjPrimary") and slot == a("DjDeck") then
					deck = model
				elseif model:GetAttribute(a("DjNext")) == true and type(slot) == "number" then
					upcoming = model
				elseif showing[model] then
					stop(model)
				end
			end
		end
		for _, old in { deckDj, nextDj } do
			if old and old ~= deck and old ~= upcoming then
				stop(old)
			end
		end
		deckDj, nextDj = deck, upcoming
		company = roles > 1
		task.wait(a("GearScan"))
	end
end)

local nextLock = 0
RunService.Heartbeat:Connect(function()
	if not (deckDj or nextDj) then
		return
	end
	local now = workspace:GetServerTimeNow()
	local m = readMusic()
	local steps, all, fresh = deckPlan(m)
	-- a new plan: a one-shot it no longer has fades out (a held drop action across a skip, a seek)
	local held = deckDj and showing[deckDj]
	if fresh and held and not held.loop then
		if not DjPlan.has(all, held.key :: string) then
			stop(deckDj :: Model)
		end
	end
	if deckDj then
		local step, elapsed = DjPlan.at(all, now)
		if not (step and showStep(deckDj, step, elapsed, m)) then
			showLoop(deckDj, IDLE_REST, m, 0)
		end
	end
	if nextDj then
		local drops = {}
		if m and m.start then
			for _, c in m.cues do
				if c.kind == "drop" then
					table.insert(drops, m.start + c.t)
				end
			end
		end
		local name = DjPlan.prep({
			side = nextDj:GetAttribute(a("DjSlot")),
			onAir = DjPlan.onAirFor(mixes, m and m.start, a("DjOnAir"), a("SeekJump")),
			players = PLAYERS,
			deckSteps = steps,
			drops = drops,
			bpm = m and m.bpm,
			now = now,
			times = TIMES,
			cfg = cfg,
		})
		if name then
			showLoop(nextDj, name, m, 0)
		else
			stop(nextDj)
		end
	end
	-- the loops' lock (DanceTempo.steer) every LockTick
	if os.clock() >= nextLock and m and m.seconds then
		nextLock = os.clock() + a("LockTick")
		local hyped = DanceTempo.hyped(eventOn(), m.key)
		for _, s in showing do
			if s.loop and s.track and s.name and s.track.IsPlaying then
				DanceTempo.steer(s.track, s.name, m.bpm, m.seconds, m.downbeat, hyped)
			end
		end
	end
end)
