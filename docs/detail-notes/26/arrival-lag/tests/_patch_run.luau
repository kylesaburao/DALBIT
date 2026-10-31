local FILES, ARGS = {}, {}
FILES[0] = [==[-- The DJs at the gear (brief 18 items 52 to 57), on each client: the DJ models in Workspace.<CrowdFolder> play the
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
]==]; table.insert(ARGS, 0)
FILES[1] = [==[-- ECLIPSE's camera shake (phase 6e), on each client, from the club signal ClubRig sets on its Rig model (Swell,
-- Beat, Drop). While the local character's root is in the club (the box ClubMin..ClubMax, not the vestibule
-- VestibuleMin..VestibuleMax) the camera takes a small turn and shift each frame: ShakeAngle degrees and ShakeMove
-- studs at full, along a wandering direction (noise at ShakeFreq per second), scaled by the strength and the pulse.
-- The strength is ShakeClub across the club, rising to ShakePit inside the dance pit's oval (PitCenter, semi-axes
-- PitRadii) and easing back over ShakeRim of the radii outside it; seated, it is ShakeClub. The pulse is the Beat
-- envelope, scaled from ShakeSwellMin at no swell to 1 at full swell, plus a jolt of ShakeDrop on each Drop that
-- falls over ShakeDropDecay seconds. The whole shake, beat pulse and drop jolt, is multiplied by the player's own
-- scale: the local player's ClubShakeScale attribute (a number the HUD's shake slider sets; unset, it is
-- ShakeSliderDefault), and 0 while the player's reduce motion setting is on (the player attribute ClubLife's
-- ReduceMotion names). The offset is taken back off before the camera's own update and laid on after it, so it
-- never accumulates; outside the club, at a scale of 0, or with no Rig streamed in, it is zero.
-- The primary DJ's drop hands-up: on each Drop, Anim_DjgHandsUp (authored for the deck spot; while its id is 0,
-- Anim_DjHandsUp; skipped while that is 0 too) plays once, locally, on the DJ in
-- Workspace.DalbitCrowd whose DjRole attribute (ClubLife's) is DjPrimary: Hina outside the club event, whoever holds
-- the deck in its B2B; when DjGear plays that DJ's drop action, the hands-up waits for the action's end (the
-- DjGearUntil attribute DjGear sets on the model, a server time), so the contact shows first. The hype DJs' drop move
-- is the server's (ClubLife, on the club's drop signal).
-- Values are ReplicatedStorage.ClubLife's attributes (Kit.ClubLife.Client and the club geometry), read each frame
-- so they can be tuned live. Script (RunContext Client) at ReplicatedStorage.DalbitClub.ClubShake. Mirror of
-- studio/club/client/ClubShake.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild("ClubLife")
local building = workspace:WaitForChild("Dalbit"):WaitForChild("Building")

local function a(name)
	return life:GetAttribute(name)
end

-- the Rig: the Model named Rig holding the ClubRig script; it streams in and out whole
local rig = nil
local lastDrop = 0
local function take(inst)
	local m = inst.Parent
	if inst.Name == "ClubRig" and m and m:IsA("Model") and m.Name == "Rig" then
		rig = m
		-- a new Rig's drop count starts afresh: no jolt on first sight
		lastDrop = m:GetAttribute("Drop") or 0
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
building.DescendantAdded:Connect(take)

local function inBox(p, lo, hi)
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

-- the primary's hands-up, its track loaded once per Animator, over the server's loops on it
local loaded = setmetatable({}, { __mode = "k" }) -- Animator -> { [animation id] = track }
local function playOn(model, id)
	local animator = model:FindFirstChildWhichIsA("Animator", true)
	if not id or id == 0 or not animator then
		return
	end
	local set = loaded[animator] or {}
	loaded[animator] = set
	local track = set[id]
	if not track then
		local anim = Instance.new("Animation")
		anim.AnimationId = "rbxassetid://" .. id
		track = animator:LoadAnimation(anim)
		track.Looped = false
		track.Priority = Enum.AnimationPriority.Action4
		set[id] = track
	end
	track:Play()
end

local function djDrop()
	local crowd = workspace:FindFirstChild("DalbitCrowd")
	local roleName = a("DjRole")
	if not (crowd and roleName) then
		return
	end
	for _, m in crowd:GetChildren() do
		local role = m:GetAttribute(roleName)
		if role == a("DjPrimary") then
			local after = m:GetAttribute(a("DjGearUntil"))
			local wait = if type(after) == "number" then after - workspace:GetServerTimeNow() else 0
			local id = a("Anim_DjgHandsUp")
			if type(id) ~= "number" or id == 0 then
				id = a("Anim_DjHandsUp")
			end
			if wait > 0 then
				task.delay(wait, playOn, m, id)
			else
				playOn(m, id)
			end
		end
	end
end

local jolt, applied = 0, CFrame.identity
local start = os.clock()

-- before the camera's update: take last frame's offset back off
RunService:BindToRenderStep("ClubShakeUndo", Enum.RenderPriority.Camera.Value - 1, function()
	local camera = workspace.CurrentCamera
	if camera and applied ~= CFrame.identity then
		camera.CFrame *= applied:Inverse()
	end
	applied = CFrame.identity
end)

-- after the camera's update: lay this frame's offset on
RunService:BindToRenderStep("ClubShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = workspace.CurrentCamera
	-- the values come with the Configuration's attributes: none yet, no shake
	if not a("ShakeDropDecay") then
		return
	end
	if rig and not rig:IsDescendantOf(workspace) then
		rig = nil
	end
	jolt *= math.exp(-dt / a("ShakeDropDecay"))
	local beat, swell = 0, 0
	if rig then
		local drop = rig:GetAttribute("Drop") or lastDrop
		if drop > lastDrop then
			jolt = 1
			djDrop()
		end
		lastDrop = drop
		beat, swell = rig:GetAttribute("Beat") or 0, rig:GetAttribute("Swell") or 0
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- the player's own scale from the HUD's shake slider
	local scale = player:GetAttribute("ClubShakeScale") or a("ShakeSliderDefault")
	-- none with reduce motion on (the player attribute ReduceMotion names, Kit.Settings)
	local calm = a("ReduceMotion")
	if calm and player:GetAttribute(calm) == true then
		scale = 0
	end
	if not (camera and rig and root and scale > 0) then
		return
	end
	local p = root.Position
	if not inBox(p, a("ClubMin"), a("ClubMax")) or inBox(p, a("VestibuleMin"), a("VestibuleMax")) then
		return
	end
	-- the strength: ShakeClub, rising to ShakePit inside the pit's oval and easing back over ShakeRim outside it
	local club = a("ShakeClub")
	local strength = club
	if not (humanoid and humanoid.SeatPart) then
		local c, r = a("PitCenter"), a("PitRadii")
		local d = math.sqrt(((p.X - c.X) / r.X) ^ 2 + ((p.Z - c.Z) / r.Y) ^ 2)
		local x = math.clamp((d - 1) / a("ShakeRim"), 0, 1)
		local w = 1 - x * x * (3 - 2 * x)
		strength = club + (a("ShakePit") - club) * w
	end
	local swellMin = a("ShakeSwellMin")
	local pulse = beat * (swellMin + (1 - swellMin) * swell) + a("ShakeDrop") * jolt
	local k = strength * pulse * scale
	if k <= 0 then
		return
	end
	-- a wandering direction: each axis its own noise track (off the lattice, where math.noise is 0; it runs about -0.5..0.5)
	local t = (os.clock() - start) * a("ShakeFreq")
	local angle, move = math.rad(a("ShakeAngle")) * k, a("ShakeMove") * k
	applied = CFrame.new(math.noise(t, 11.5) * move, math.noise(t, 23.5) * move, 0)
		* CFrame.Angles(math.noise(t, 37.5) * angle, math.noise(t, 41.5) * angle, math.noise(t, 53.5) * angle)
	camera.CFrame *= applied
end)
]==]; table.insert(ARGS, 1)
FILES[2] = [==[-- The glowsticks follow ECLIPSE's colour (brief 27, the user: "when inside ECLIPSE club, the glowsticks color follow
-- the club's color. Outside, they remain purple."): inside the club (ClubLife's ClubMin..ClubMax, vestibule included,
-- the zone of the crowd) every glowstick, a player's or the crowd's, takes the wash colour of ClubRig on this client,
-- the Neon stick and its PointLight alike; outside it is the stick's own colour (StickColor, StickLightColor).
-- The wash is ClubRig's one source: it writes it on ClubLife as the attribute StickWashAttribute names, on this client
-- alone (so every client's sticks follow what its own ClubRig shows), and nothing here works it out; the sticks keep
-- the last wash under the "Off" cue, and are their own colour until ClubRig has published one. Across the boundary the
-- colour blends over StickFade seconds (StickTone.step), at once with reduce motion on (the player attribute
-- ClubLife's ReduceMotion names).
-- Which sticks: every StickScan seconds, the parts named StickName in the players' characters and in the models of
-- Workspace.<CrowdFolder> (ClubDance.sticks makes them there). Colours are set here alone, on this client; nothing is
-- sent to the server.
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.StickColor. Mirror of
-- studio/club/client/StickColor.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild("ClubLife")
local StickTone = require(script.Parent:WaitForChild("StickTone"))
local function cfg(name: string): any
	return life:GetAttribute(name)
end

type Stick = { part: BasePart, light: PointLight? }
local sticks: { Stick } = {}
local mixOf: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any -- kept across scans, gone with the part

local function scan()
	local name = cfg("StickName")
	local found: { Stick } = {}
	local function add(body: Instance)
		for _, child in body:GetChildren() do
			if child.Name == name and child:IsA("BasePart") then
				table.insert(found, { part = child, light = child:FindFirstChildOfClass("PointLight") })
			end
		end
	end
	local crowd = workspace:FindFirstChild(cfg("CrowdFolder"))
	if crowd then
		for _, body in crowd:GetChildren() do
			add(body)
		end
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			add(p.Character)
		end
	end
	sticks = found
end

task.spawn(function()
	while true do
		scan()
		task.wait(cfg("StickScan"))
	end
end)

RunService.RenderStepped:Connect(function(dt)
	if #sticks == 0 then
		return
	end
	local wash: Color3? = cfg(cfg("StickWashAttribute"))
	local reduce = cfg("ReduceMotion")
	local calm = reduce ~= nil and player:GetAttribute(reduce) == true
	local lo, hi, fade = cfg("ClubMin"), cfg("ClubMax"), cfg("StickFade")
	local own, ownLight = cfg("StickColor"), cfg("StickLightColor")
	for _, s in sticks do
		local part = s.part
		if part.Parent then
			local inside = StickTone.inside(part.Position, lo, hi)
			local mix = StickTone.step(mixOf[part] or (if inside then 1 else 0), inside, dt, fade, calm)
			mixOf[part] = mix
			local colour = StickTone.colour(own, wash, mix)
			if part.Color ~= colour then
				part.Color = colour
			end
			local light = s.light
			if light and light.Parent then
				local lit = StickTone.colour(ownLight, wash, mix)
				if light.Color ~= lit then
					light.Color = lit
				end
			end
		end
	end
end)
]==]; table.insert(ARGS, 2)
FILES[3] = [==[-- ECLIPSE's rave (brief 18 items 21 and 29, README "ECLIPSE rave"), on each client. At Club (a club track on a normal
-- night) it runs HaloShow's calm patterns on the overhead loop (the halo's two glow lines and the corona); at Rave and
-- Event it also drives every laser beam on its own (its on and off, angle, sweep direction and speed), wider and faster than the club show, and flashes the heads
-- and strobes on the beat through ClubRig. At Normal (a staff cue other than Music, or the player's reduce motion on)
-- it writes nothing and ClubRig's show runs as it is. The pure half (the levels, the clock, the sections, the laser
-- patterns) is ClubRave's; the loop's patterns and colour are HaloShow's.
-- The level: Event while ReplicatedStorage.SkySync's Event is on (the staff's event mode), Rave while the club set's
-- Track is one of the hard tracks (ClubLife's Rave_Hard), else Club.
-- Ownership: it sets the rig attribute ClubLife's Rave_Own names (on this client only) to a scope: Rave_OwnLoop at
-- Club, Rave_OwnAll at Rave and Event. A ClubRig with the rave hook leaves it the loop (and, under Rave_OwnAll, the
-- lasers) and answers the scope on the attribute Rave_Yield names; only then does this script write them ("own"), so
-- the two never write one property in the same frame. Under Rave_OwnAll it flashes the heads and strobes by setting
-- the attribute Rave_Flash names to the level's FlashBoost for FlashOn seconds on each flash beat (ClubRig keeps
-- FlashMaxRate and lights those flashes FlashBoost times as bright); at Club it never does. With no answer after
-- Rave_HookWait seconds (a ClubRig without the hook): at Rave and Event it writes the lasers and the loop after ClubRig
-- each frame instead ("over"), deferred from its RenderStepped handler, so they run once every RenderStepped handler
-- has, before the frame renders, with no beat flashes; at Club it leaves ClubRig's show.
-- The loop's colour: each Glow part (and each corona light) takes its built Color lerped toward ClubRig's LensA (the
-- ClubUv lens's violet) by HaloShow's violet, in Rave_ColorSteps steps, each colour made once, written only on a step
-- change. Handing anything back, in the frame it stops asking for it: the loop's, the beams' and the laser lenses'
-- built colours exactly (ClubRig never writes them) and the beams' built widths (nor those), and, after "over", the
-- beams' club transparency and the lenses' built one; ClubRig takes the rest again on its next frame.
-- The clock: a track with a published tempo (ClubLife's Tempo_<key>, BPM) runs on a beat grid anchored on its cue
-- map's first drop (the track's start with no drop in the map), beats = (TimePosition - anchor) * BPM / 60; any other
-- runs on ClubRig's Beat onsets (the rig's Beat reaching 1), the beat's length the last onset gap (Rave_NominalBeat
-- until there is one), re-anchored on each drop. A phrase is Rave_PhraseBeats beats. A beat faster than ClubRig's
-- FlashMaxRate is counted half time (ClubRave.tempoBeat, ClubRave.onset), so every once-a-beat flash keeps the cap. The sections come from the track's
-- cue map (ClubLife's CueMap_<key>, ClubCues.parse, a drop's peak flag where the map carries one) against the set's
-- TimePosition, else from ClubRig's detector (its Drop count and Burst). While the player carries PausedAt the music's
-- TimePosition holds, so the grid and the sections hold too. A seek (TimePosition jumping more than a beat) moves the
-- grid and the sections with it and starts the onset clock's phrase there.
-- The lasers keep the club show's rules (DECISIONS "ECLIPSE detail" 10b): the fan tilts between LaserRise and
-- LaserTilt above level, never down; each lit beam ends where a ray along it hits (characters and the lasers
-- excluded), at most LaserMax; an emitter whose lens stands under LaserMinY stays dark. Each beam's transparency
-- moves in BeamFadeSteps steps, each step's NumberSequence made once per level.
-- Each laser's lens follows its beams (brief 19 item 12), in the lens colour the heads pair with its beams' light colour
-- (LensWhite for White, the accent's lens colour, LensWhite toned ClubLaserTone toward it at Club; ClubRig's built
-- blue lens at Normal): at Club it takes its beams' colour while ClubRig lights it with them; at Rave and Event it is
-- lit as its brightest lit beam (Transparency Dim * (1 - its step)) and at Dim while none is, in the accent while any
-- lit beam takes it (with none lit, while any of its beams does), else white, so even a dim lens never shows an old
-- accent beside the room's.
-- Values: the rave's from ReplicatedStorage.ClubLife (Kit.ClubLife.Rave), the rig's from ClubRig's own build
-- attributes. Nothing it sets replicates. Script (RunContext Client) at ReplicatedStorage.DalbitClub.RaveRig. Mirror of
-- studio/club/client/RaveRig.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClubRave = require(script.Parent:WaitForChild("ClubRave"))
local ClubCues = require(script.Parent:WaitForChild("ClubCues"))
local HaloShow = require(script.Parent:WaitForChild("HaloShow"))

local TURN = 2 * math.pi -- a full turn, in radians
-- the attribute prefix of a track's tempo on ReplicatedStorage.ClubLife (Kit.ClubLife.TempoAttribute, which the
-- tempo publisher defines; named here as the clients name ClubLife's other attributes)
local TEMPO = "Tempo_"
-- Sky.server's event flag on ReplicatedStorage.SkySync (named as SkyPanel names it)
local SKY_SYNC, SKY_EVENT = "SkySync", "Event"
-- the halo's rings in build order (Club.halo's Ring_<i>) and the corona, as HaloShow names them
local RINGS = { "Outer", "Inner" }
local CORONA = "Corona"

local player = Players.LocalPlayer
local building = workspace:WaitForChild("Dalbit"):WaitForChild("Building")

-- the rig's parts, cached when a Rig streams in (it streams whole)
local rig = nil
local cache = nil

local function build(m)
	local cs = m:FindFirstChild("ClubRig")
	local function a(name)
		return cs:GetAttribute(name)
	end
	local c = {
		script = cs, loop = {}, lights = {}, lasers = {}, exclude = {}, rays = RaycastParams.new(),
		dim = a("Dim"), glowMin = a("GlowMin"), coronaGlow = a("CoronaGlow"), coronaBright = a("CoronaBrightness"),
		flashOn = a("FlashOn"), fastest = 1 / a("FlashMaxRate"), laserT = a("LaserT"), laserFan = math.rad(a("LaserFan")),
		laserRise = math.rad(a("LaserRise")), laserTilt = math.rad(a("LaserTilt")), laserSweep = math.rad(a("LaserSweep")),
		laserMax = a("LaserMax"), laserMinY = a("LaserMinY"), steps = a("BeamFadeSteps"),
		-- the room's white and violet, ClubRig's own (lights and lenses)
		white = a("White"), lensWhite = a("LensWhite"), violet = a("WashA"), violetLens = a("LensA"),
	}
	c.rays.FilterType = Enum.RaycastFilterType.Exclude
	-- the loop's segments: each Glow part with its ring, its plan angle u (0..1, counter-clockwise from plan +x)
	-- about the halo's centre (the pit's), and its index in its ring by u
	local halo, corona = m:FindFirstChild("Halo"), m:FindFirstChild("Corona")
	local rings = {}
	for i, name in RINGS do
		local ring = halo and halo:FindFirstChild("Ring_" .. i)
		rings[name] = {}
		for _, p in ring and ring:GetChildren() or {} do
			if p:IsA("BasePart") and p.Name == "Glow" then
				table.insert(rings[name], p)
			end
		end
	end
	rings[CORONA] = {}
	for _, p in corona and corona:GetChildren() or {} do
		if p:IsA("BasePart") and p.Name == "Glow" then
			table.insert(rings[CORONA], p)
		end
	end
	local mid, count = Vector3.zero, 0
	for _, name in RINGS do
		for _, p in rings[name] do
			mid += p.Position
			count += 1
		end
	end
	mid = count > 0 and mid / count or mid
	local function around(pos)
		return (math.atan2(-(pos.Z - mid.Z), pos.X - mid.X) / TURN) % 1
	end
	for _, name in { RINGS[1], RINGS[2], CORONA } do
		local list = {}
		for _, p in rings[name] do
			table.insert(list, { part = p, u = around(p.Position), ring = name,
				scale = name == CORONA and c.coronaGlow or 1, built = p.Color, ramp = {}, step = nil, accent = nil })
		end
		table.sort(list, function(p, q)
			return p.u < q.u
		end)
		for i, e in list do
			e.i = i
			table.insert(c.loop, e)
		end
	end
	-- the corona's lights, each on its carrier at its own u
	for _, l in corona and corona:GetDescendants() or {} do
		if l:IsA("Light") and l.Parent:IsA("BasePart") then
			table.insert(c.lights, { light = l, u = around(l.Parent.Position), i = #c.lights + 1, built = l.Color, ramp = {},
				step = nil, accent = nil })
		end
	end
	-- the lasers in name order, each beam by its Target's Index, with its width as built, and each lens with its
	-- colour and transparency as built
	local lasers = m:FindFirstChild("Lasers")
	local models = lasers and lasers:GetChildren() or {}
	table.sort(models, function(p, q)
		return p.Name < q.Name
	end)
	for _, lm in models do
		local lens = lm:FindFirstChild("Lens")
		if lens then
			local l = { lens = lens, origin = lens:FindFirstChild("Origin"), beams = {}, built = lens.Color,
				rest = lens.Transparency, colour = nil }
			for _, b in lens:GetChildren() do
				local k = b:IsA("Beam") and b.Attachment1 and b.Attachment1:GetAttribute("Index")
				if k then
					l.beams[k] = { beam = b, target = b.Attachment1, w0 = b.Width0, w1 = b.Width1, built = b.Color,
						colour = nil }
				end
			end
			table.insert(c.lasers, l)
		end
	end
	c.lasersModel = lasers
	-- the cones (ClubRave.cones): each head (by its number, at its tilt pivot) and par (by its lens), mirrored across the
	-- rig's middle line (world Z through the cones' middle): its partner the cone nearest its mirror image (itself on the
	-- line), its side (-1 or 1 along Z, 0 on the line), and its places in order round the halo from the DJ's end (east,
	-- +X): pair, with Kit's Mirror, its place in a half (the side -1 and the line; a side 1 cone takes its partner's),
	-- and own, without it, its own place round the whole halo (side -1 first). half and count: the places of each
	c.heads, c.pars = {}, {}
	local all = {}
	for _, h in (m:FindFirstChild("Heads") or cs):GetChildren() do
		local tilt = h:FindFirstChild("Pan") and h.Pan:FindFirstChild("Tilt")
		local pivot = tilt and tilt:GetAttribute("Pivot")
		local index = tonumber(string.match(h.Name, "%d+"))
		if pivot and index then
			local e = { index = index, pos = pivot.Position, vip = h:GetAttribute("VipLo") ~= nil }
			table.insert(c.heads, e)
			table.insert(all, e)
		end
	end
	for _, pm in (m:FindFirstChild("Pars") or cs):GetChildren() do
		local lens = pm:FindFirstChild("Lens")
		if lens then
			local e = { lens = lens, pos = lens.Position }
			table.insert(c.pars, e)
			table.insert(all, e)
		end
	end
	local centre = Vector3.zero
	for _, e in all do
		centre += e.pos / #all
	end
	local ranked, round = {}, {}
	for _, e in all do
		local image = Vector3.new(e.pos.X, e.pos.Y, 2 * centre.Z - e.pos.Z)
		local best = math.huge
		for _, q in all do
			if (q.pos - image).Magnitude < best then
				e.partner, best = q, (q.pos - image).Magnitude
			end
		end
		e.side = e.partner == e and 0 or math.sign(e.pos.Z - centre.Z)
		if e.side <= 0 then
			e.round = math.atan2(math.abs(centre.Z - e.pos.Z), e.pos.X - centre.X)
			table.insert(ranked, e)
		end
		e.around = math.atan2(centre.Z - e.pos.Z, e.pos.X - centre.X) % (2 * math.pi)
		table.insert(round, e)
	end
	table.sort(ranked, function(p, q)
		return p.round < q.round
	end)
	for k, e in ranked do
		e.pair = k
	end
	for _, e in all do
		e.pair = e.pair or e.partner.pair
	end
	table.sort(round, function(p, q)
		return p.around < q.around
	end)
	for k, e in round do
		e.own = k
	end
	c.half, c.count = #ranked, #round
	-- the pit's box the heads aim into (ClubRig's), and the VIP sweep's period
	local pitMin, pitMax = a("PitMin"), a("PitMax")
	c.pitMid, c.pitHalf, c.pitY = (pitMin + pitMax) / 2, (pitMax - pitMin) / 2, pitMin.Y
	-- each head's distance from the pit's middle in plan and its height over the pit's floor, for a moment's lap
	-- (ClubRave.momentFactor, its drop to the circle Air of the way up that)
	c.momentHeads = {}
	for _, e in c.heads do
		local dx, dz = e.pos.X - c.pitMid.X, e.pos.Z - c.pitMid.Z
		table.insert(c.momentHeads, { r = math.sqrt(dx * dx + dz * dz), height = e.pos.Y - c.pitY, drop = 0 })
	end
	c.vipPeriod = a("VipPeriod")
	-- the pit's haze emitter the machines' puffs copy (the one in the tallest haze box: the column over the pit)
	local wash = m:FindFirstChild("Wash")
	for _, e in wash and wash:GetDescendants() or {} do
		local box = e.Parent
		if e:IsA("ParticleEmitter") and e.Name == "Haze" and box:IsA("BasePart")
			and not (c.haze and c.haze.Parent.Size.Y >= box.Size.Y) then
			c.haze = e
		end
	end

	return c
end

-- the haze machines' nozzle emitters (Club.hazeMachine's Haze, in the club's Haze chunk, streamed by part), each with
-- the puff made for it (false until the first drop)
local machines = {}
local function take(inst)
	local m = inst.Parent
	if inst.Name == "ClubRig" and m and m:IsA("Model") and m.Name == "Rig" then
		rig, cache = m, nil
	elseif inst.Name == "Haze" and m and m.Name == "Nozzle" and inst:IsA("ParticleEmitter") then
		machines[inst] = false
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
building.DescendantAdded:Connect(take)

-- the rave's values, read again whenever ClubLife's attributes change (or ClubLife is replaced)
local life, P, haloP, dirty = nil, nil, nil, true
local lifeConn = nil

-- the frame's state: the clock, the scope asked and for how long, what this script has written (the loop, the
-- lasers, and those over a ClubRig without the hook), the sections, the flash
local clock, asked, asking = 0, 0, nil
local ownedLoop, ownedLasers, overLasers = false, false, false
local state, sec, lsec, lastHalf, lastPos = {}, ClubRave.newSection(), ClubRave.newSection(), nil, nil
local onsets, lastEnv = nil, 0
local cueTrack, cueMap, cues, anchor = nil, nil, {}, 0
local lastDropAt, detDrops, detDropAt = nil, nil, nil
local flashUntil, flashKey, flashDrop, flashing = -math.huge, nil, nil, false
-- the cones' special moments: the cue map's for the level (ClubRave.moments, made again on a new map or the event mode
-- turning), and one the player's MomentForce attribute starts (a shape's name; its drop the lead after it is set)
local moments, momentCues, momentEvent = {}, nil, nil
local forceLast, forced = nil, nil
local level = ClubRave.NORMAL

-- the accent ClubRig's wash was last handed (nil: none set)
local washAccent = nil

-- hands back what this script no longer keeps (loop, lasers: whether it may go on writing each): the loop's built
-- colours, the beams' built widths (and, after "over", the club show's beam transparency), the beat flash
local function handBack(loop: boolean, lasers: boolean)
	if cache and ownedLasers and not lasers then
		local rest = overLasers and NumberSequence.new(cache.laserT)
		for _, l in cache.lasers do
			for _, e in l.beams do
				e.beam.Width0, e.beam.Width1 = e.w0, e.w1
				if rest then
					e.beam.Transparency = rest
				end
			end
			-- after "over" the lens as built (a ClubRig without the hook never writes it); else ClubRig's next frame's
			if rest then
				l.lens.Transparency = l.rest
			end
		end
	end
	if not lasers then
		ownedLasers, overLasers = false, false
		if flashing and rig and P then
			rig:SetAttribute(P.Flash, false)
		end
		flashing = false
	end
	if cache and ownedLoop and not loop then
		for _, list in { cache.loop, cache.lights } do
			for _, e in list do
				if e.step ~= nil then
					if e.part then
						e.part.Color = e.built
					else
						e.light.Color = e.built
					end
					e.step, e.accent = nil, nil
				end
			end
		end
		-- the beams' and the lenses' built colours, and the wash's own colours back to ClubRig
		for _, l in cache.lasers do
			for _, e in l.beams do
				if e.colour ~= nil then
					e.beam.Color = e.built
					e.colour = nil
				end
			end
			if l.colour ~= nil then
				l.lens.Color = l.built
				l.colour = nil
			end
		end
	end
	if not loop then
		ownedLoop = false
		if washAccent and rig and P then
			rig:SetAttribute(P.AccentAttr, nil)
			rig:SetAttribute(P.AccentLensAttr, nil)
		end
		washAccent = nil
	end
end

-- hands everything back and stops asking
-- the accents' colours (lights and lenses): violet ClubRig's, red Kit's (filled by accents(), with the values)
local accentLight, accentLens = {}, {}

-- the cones' values for ClubRig (ClubRave.bus), or none: cleared whenever this script stops driving them, so nothing
-- carries over a hand-off
local bus = ClubRave.bus
-- the DJ front light this script drives (ClubRig's ObjectValue DjLight; it streams with the booth) and its built
-- brightness and colour, put back on a hand-off
local dj, djBrightness, djColor = nil, nil, nil
local function djBack()
	if dj then
		dj.Brightness, dj.Color = djBrightness, djColor
		dj = nil
	end
end
-- the cones this frame, from state: each head's and par's level and colour (white, or the room's accent where the wash
-- takes it) at its place (its pair's with Kit's Mirror, else its own), and each head's aim into the pit's box: across
-- it by u, along it by v toward its own end (its side; the middle line for a cone on it), on the floor or up at Air of
-- the way to its own height. With VipJoin off the VIP heads keep ClubRig's ledge sweep through its half of each
-- VipPeriod. The heads and pars only while Kit's Cones.Enabled; the DJ front light whenever on.
-- A special moment (ClubRave.moment, momentAge beats into one of momentShape, set by the frame; from its lead before
-- the drop, the heads moving in black): every head, the VIP heads and floods too, aims by the shape at Air of the way
-- up to its own height, moving at the moment's speed share and acceleration, the bus's share of its aim blending back
-- to ClubRig's scan after it. The lap comes from the circle's fastest-turning beam (ClubRave.momentFactor)
local momentAge, momentShape = nil, nil
local function cones(on: boolean)
	local C = P and P.cones
	if on and cache and C and C.Enabled then
		local n = C.Mirror and cache.half or cache.count
		ClubRave.cones(state, P, n, cache.fastest)
		if cache.momentAir ~= C.Air then
			-- the heads' drop to the circle: (1 - Air) of their height over the floor, made again when Air changes
			cache.momentAir = C.Air
			for _, h in cache.momentHeads do
				h.drop = (1 - C.Air) * h.height
			end
		end
		local ring = C.MomentRing * math.min(cache.pitHalf.X, cache.pitHalf.Z)
		ClubRave.moment(state, P, n, momentAge, momentShape, cache.fastest,
			ClubRave.momentFactor(ring, cache.momentHeads))
		local fixtures = state.L and state.L.fixtures or P.clubFixtures
		local wash = fixtures.Wash == true
		local mid, half, floor = cache.pitMid, cache.pitHalf, cache.pitY
		local ledge = not C.VipJoin and workspace:GetServerTimeNow() % cache.vipPeriod < cache.vipPeriod / 2
		local blend = state.momentBlend
		for _, e in cache.heads do
			local k = C.Mirror and e.pair or e.own
			bus.heads[e.index] = state.coneG[k]
			bus.headWhite[e.index] = not (wash and state.coneAccent[k])
			if blend then
				local x, z = ClubRave.momentAim(C, state.momentShape, state.momentAge, e.around / TURN, state.momentLap,
					half.X, half.Z)
				bus.aim[e.index] = Vector3.new(mid.X + x, floor + C.Air * (e.pos.Y - floor), mid.Z + z)
			elseif not C.Aim or e.vip and ledge then
				bus.aim[e.index] = nil
			else
				local y = state.coneDown[k] and floor or floor + C.Air * (e.pos.Y - floor)
				bus.aim[e.index] = Vector3.new(mid.X + half.X * state.coneU[k], y,
					mid.Z + e.side * half.Z * state.coneV[k])
			end
		end
		for _, e in cache.pars do
			local k = C.Mirror and e.pair or e.own
			bus.pars[e.lens] = state.coneG[k]
			bus.parWhite[e.lens] = not (wash and state.coneAccent[k])
		end
		bus.shaft = C.Shaft
		-- with Aim off the heads keep ClubRig's own speed and cone opening as well as its aim (but in a moment)
		if C.Aim then
			bus.speed, bus.open, bus.openRange = state.coneL.Speed, C.Open, C.Open
		else
			bus.speed, bus.open, bus.openRange = nil, nil, nil
		end
		if blend then
			bus.speed, bus.accel, bus.blend = C.MomentSpeed, math.rad(C.MomentAccel), blend
		else
			bus.accel, bus.blend = nil, nil
		end
		bus.active = true
	elseif bus.active then
		bus.active = false
		bus.accel, bus.blend = nil, nil
		for _, t in { bus.heads, bus.aim, bus.headWhite, bus.pars, bus.parWhite } do
			table.clear(t)
		end
	end
	if on and cache and C then
		-- the DJ front light
		local ref = cache.script:FindFirstChild("DjLight")
		local light = ref and ref.Value
		if light ~= dj then
			djBack()
			if light then
				dj, djBrightness, djColor = light, light.Brightness, light.Color
			end
		end
		if dj then
			local level, accented = ClubRave.dj(state, P)
			dj.Brightness = C.DjBrightness * level
			dj.Color = accented and state.accent and accentLight[state.accent] or cache.white
		end
	else
		djBack()
	end
end

local function release()
	cones(false)
	handBack(false, false)
	if asking and rig and P then
		rig:SetAttribute(P.Own, false)
	end
	asking = nil
end

local function accents()
	accentLight[ClubRave.VIOLET], accentLens[ClubRave.VIOLET] = cache.violet, cache.violetLens
	accentLight[ClubRave.RED], accentLens[ClubRave.RED] = P.RedLight, P.RedLens
end

-- e's colour at accent step `step` of `steps` toward `accent`: its built colour lerped toward the accent's lens
-- colour, made once
local function tint(e, accent: string, step: number, steps: number)
	if step == 0 then
		return e.built
	end
	local ramp = e.ramp[accent]
	if not ramp then
		ramp = {}
		e.ramp[accent] = ramp
	end
	local col = ramp[step]
	if not col then
		col = e.built:Lerp(accentLens[accent], step / steps)
		ramp[step] = col
	end
	return col
end

-- a laser colour key's colour: White (white), an accent (its colour) or Club's toned accent (Club_<accent>: ClubLaserTone
-- of the way from white to it), from a white and the accents' colours (the lights' for the beams, the lenses' for the
-- lenses, as the heads pair them)
local function keyColour(key: string, accent: string?, white: Color3, colours: { [string]: Color3 }): Color3
	if accent and key == accent then
		return colours[accent]
	elseif accent then
		return white:Lerp(colours[accent], P.ClubLaserTone)
	end
	return white
end

-- the beams' colour sequences and the lenses' colours by key, made once
local beamSeqs, lensColours = {}, {}
local function beamSeq(key: string, accent: string?)
	local seq = beamSeqs[key]
	if not seq then
		seq = ColorSequence.new(keyColour(key, accent, cache.white, accentLight))
		beamSeqs[key] = seq
	end
	return seq
end
local CLUB_KEY = { Violet = "Club_Violet", Red = "Club_Red" }

-- a beam's colour by key, written on a change
local function colourBeam(e, key: string, accent: string?)
	if e.colour ~= key then
		e.colour = key
		e.beam.Color = beamSeq(key, accent)
	end
end

-- a laser unit's lens colour by its beams' key (brief 19 item 12: the lens follows its beams), the lens's own colour
-- for it as the heads' lenses take theirs, written on a change
local function colourLens(l, key: string, accent: string?)
	if l.colour ~= key then
		l.colour = key
		local col = lensColours[key]
		if not col then
			col = keyColour(key, accent, cache.lensWhite, accentLens)
			lensColours[key] = col
		end
		l.lens.Color = col
	end
end

-- a lit beam's transparency at level values L and lit step q, made once each and written every frame (so a ClubRig
-- without the hook, which rewrites it only when its own fan moves, never leaves its value showing)
local seqs = {}
local function seq(L, q)
	local byStep = seqs[L]
	if not byStep then
		byStep = {}
		seqs[L] = byStep
	end
	local s = byStep[q]
	if not s then
		s = NumberSequence.new(1 - (1 - L.LaserT) * q)
		byStep[q] = s
	end
	return s
end

-- the loop, and with writeAll the lasers, for this frame's state
local writeAll, writeOver = false, false
local accentDirty = true
local function write()
	local c = cache
	if not (c and rig and rig.Parent and P) then
		return
	end
	ownedLoop = true
	local steps, accent = P.ColorSteps, state.accent
	local L = state.L
	local fixtures = L and L.fixtures or P.clubFixtures
	-- the wash's accent, through ClubRig's hook. ClubRig takes a new one on its next frame, or this one, whichever
	-- order the two run in, so for the frame the accent is handed over this script's own fixtures show white: the old
	-- and the new accent never show together
	local wash = fixtures.Wash and accent or nil
	if wash ~= washAccent then
		washAccent = wash
		rig:SetAttribute(P.AccentAttr, wash and accentLight[wash])
		rig:SetAttribute(P.AccentLensAttr, wash and accentLens[wash])
		accent = nil
	end
	-- the loop: HaloShow's glow, its accent share toward the room's accent (none where the halo takes no accent)
	local haloAccent = fixtures.Halo == true
	for _, e in c.loop do
		local g, share = HaloShow.glow(state, haloP, e.u, e.i, e.ring)
		e.part.Transparency = c.dim * (1 - g * e.scale)
		local step = haloAccent and accent and math.round((share or 0) * steps) or 0
		if step ~= e.step or (step > 0 and accent ~= e.accent) then
			e.step, e.accent = step, accent
			e.part.Color = tint(e, accent, step, steps)
		end
	end
	for _, e in c.lights do
		local g, share = HaloShow.glow(state, haloP, e.u, e.i, CORONA)
		e.light.Brightness = c.coronaBright * c.coronaGlow * g
		local step = haloAccent and accent and math.round((share or 0) * steps) or 0
		if step ~= e.step or (step > 0 and accent ~= e.accent) then
			e.step, e.accent = step, accent
			e.light.Color = tint(e, accent, step, steps)
		end
	end
	if not writeAll then
		-- Club: the lasers stay ClubRig's but for their colour (Rave_ClubLaserColor)
		if P.ClubLaserColor ~= "Blue" then
			local toned = P.ClubLaserColor == "Accent" and accent or nil
			local key = toned and CLUB_KEY[toned] or "White"
			for _, l in c.lasers do
				for _, e in l.beams do
					colourBeam(e, key, toned)
				end
				colourLens(l, key, toned)
			end
		end
		return
	end
	ownedLasers, overLasers = true, writeOver
	ClubRave.lasers(state, P, c.lasers[1] and #c.lasers[1].beams or 0)
	-- the lasers: the fan full, swept and tilted on the beat
	-- a beam's yaw of 1 is the fan's half and the level's sweep either side of the unit's aim (Kit keeps it inside a
	-- quarter turn); its tilt runs from LaserRise to LaserTilt, never down
	local span = c.laserFan / 2 + c.laserSweep * L.SweepScale
	table.clear(c.exclude)
	table.insert(c.exclude, c.lasersModel or script)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(c.exclude, p.Character)
		end
	end
	c.rays.FilterDescendantsInstances = c.exclude
	for i, l in c.lasers do
		local n = #l.beams
		local o = l.origin and l.origin.Position or Vector3.zero
		local cf = l.lens.CFrame
		local from = cf * o
		local safe = from.Y >= c.laserMinY
		-- the lens follows its beams: lit as its brightest lit beam; in the accent while any lit beam takes it (with none
		-- lit, while any beam does), else white
		local lit, toned, anyToned = 0, false, false
		for k, e in l.beams do
			local g, yaw, tilt, accented = ClubRave.beam(state, i, k, n)
			local q = safe and math.round(g * c.steps) / c.steps or 0
			if accented and accent and L.fixtures.Lasers then
				colourBeam(e, accent, accent)
				toned, anyToned = toned or q > 0, true
			else
				colourBeam(e, "White", nil)
			end
			lit = math.max(lit, q)
			e.beam.Enabled = q > 0
			if q > 0 then
				local phi = span * math.clamp(yaw, -1, 1)
				local pitch = c.laserRise + (c.laserTilt - c.laserRise) * math.clamp(tilt, 0, 1)
				local dir = Vector3.new(math.cos(pitch) * math.cos(phi), math.sin(pitch), -math.cos(pitch) * math.sin(phi))
				local hit = workspace:Raycast(from, cf:VectorToWorldSpace(dir) * c.laserMax, c.rays)
				e.target.Position = o + dir * (hit and (hit.Position - from).Magnitude or c.laserMax)
				e.beam.Transparency = seq(L, q)
				e.beam.Brightness = L.LaserBrightness
				e.beam.Width0, e.beam.Width1 = e.w0 * L.LaserWidth, e.w1 * L.LaserWidth
			end
		end
		l.lens.Transparency = c.dim * (1 - lit)
		local keyed = if lit > 0 then toned else anyToned
		colourLens(l, keyed and accent or "White", keyed and accent or nil)
	end
end

-- the haze machines' puff on a drop (brief 18 item 50; ClubLife's RaveHaze_ values, Kit.ClubLife.Rave.Haze): each machine
-- streamed in blows ClubLife's RaveHaze_Burst puffs (PeakBurst times as many on a peak drop) from a copy of the pit's
-- haze emitter on its nozzle, out along its aim, in the haze's colour now (the room's accent toned toward white, as
-- ClubRig's hook shows it) at the haze's brightness and LightEmission now
local function puff(peak: boolean)
	local c = cache
	if not (c and c.haze and life) then
		return
	end
	local function h(name)
		return life:GetAttribute("RaveHaze_" .. name)
	end
	local count = h("Burst") * (peak and h("PeakBurst") or 1)
	local accent = state.accent and accentLight[state.accent]
	local color = ColorSequence.new(accent and c.white:Lerp(accent, h("Tone")) or c.haze.Color.Keypoints[1].Value)
	for src, e in machines do
		if not src:IsDescendantOf(workspace) then
			machines[src] = nil
			continue
		end
		if not e then
			e = c.haze:Clone()
			e.Name, e.Rate = "Puff", 0
			e.Shape = Enum.ParticleEmitterShape.Box
			e.EmissionDirection = src.EmissionDirection
			e.Parent = src.Parent
			machines[src] = e
		end
		local size = c.haze.Size.Keypoints[1].Value
		e.Speed = NumberRange.new(h("PuffSpeed") / 2, h("PuffSpeed"))
		e.Drag = h("PuffDrag")
		e.SpreadAngle = Vector2.new(h("PuffSpread"), h("PuffSpread"))
		e.Size = NumberSequence.new(size, size * h("PuffGrow"))
		e.Color, e.Brightness, e.LightEmission = color, c.haze.Brightness, h("Emission")
		e:Emit(count)
	end
end

RunService.RenderStepped:Connect(function(dt)
	clock += dt
	local now = ReplicatedStorage:FindFirstChild("ClubLife")
	if now ~= life then
		life, dirty = now, true
		if lifeConn then
			lifeConn:Disconnect()
		end
		lifeConn = life and life.AttributeChanged:Connect(function()
			dirty = true
		end)
	end
	if dirty and life then
		local attrs = life:GetAttributes()
		P = ClubRave.params(attrs)
		haloP = P and HaloShow.params(attrs)
		table.clear(seqs)
		table.clear(beamSeqs)
		table.clear(lensColours)
		accentDirty = true
		dirty = false
	end
	if rig and not rig.Parent then
		rig, cache = nil, nil
	end
	if rig and not cache and rig:FindFirstChild("ClubRig") then
		cache = build(rig)
		table.clear(beamSeqs)
		table.clear(lensColours)
		accentDirty = true
	end
	local music = cache and cache.script:FindFirstChild("Music") and cache.script.Music.Value
	if not (cache and P and haloP and life and music) then
		release()
		return
	end
	-- the level
	local track = music:GetAttribute("Track")
	local sky = ReplicatedStorage:FindFirstChild(SKY_SYNC)
	local calmName = life:GetAttribute("ReduceMotion")
	local calm = calmName ~= nil and player:GetAttribute(calmName) == true
	level = ClubRave.level(track, P.hard, sky ~= nil and sky:GetAttribute(SKY_EVENT) == true, rig:GetAttribute("Cue"),
		calm)
	local scope = ClubRave.scope(level, P)
	if scope ~= asking then
		asking, asked = scope, 0
		rig:SetAttribute(P.Own, scope or false)
	end
	asked += dt
	local mode = ClubRave.drive(scope, rig:GetAttribute(P.Yield), asked, P.HookWait, P)
	-- what may stay this script's: the scope asked, while ClubRig answers it or the answer is awaited
	local holding = mode ~= "none"
	handBack(holding, holding and scope == P.OwnAll)
	-- the clock (kept through Normal, so a level change lands on the beat)
	local map = track and life:GetAttribute("CueMap_" .. track)
	if not onsets or track ~= cueTrack or map ~= cueMap then
		cueTrack, cueMap = track, map
		cues = ClubCues.parse(map)
		anchor = ClubRave.anchor(cues)
		onsets, lastDropAt, detDrops, detDropAt = ClubRave.newOnsets(P.NominalBeat), nil, nil, nil
	end
	local env = rig:GetAttribute("Beat") or 0
	if env >= 1 and lastEnv < 1 then
		ClubRave.onset(onsets, clock, P.OnsetSlowest, cache.fastest)
	end
	lastEnv = env
	local bpm = track and life:GetAttribute(TEMPO .. track)
	local pos = music.TimePosition
	-- a seek (the set's TimePosition jumping more than a beat off its run): the onset clock starts a phrase there (the
	-- tempo grid and the sections follow the position by themselves)
	local jumped = lastPos ~= nil and math.abs(pos - lastPos - dt * music.PlaybackSpeed) > onsets.len
	lastPos = pos
	local b, beatLen, base, phraseBase
	if bpm then
		beatLen = ClubRave.tempoBeat(bpm, 1 / cache.fastest)
		b, base, phraseBase = (pos - anchor) / beatLen, 0, 0
	else
		beatLen = onsets.len
		b, base, phraseBase = ClubRave.onsetBeats(onsets, clock), onsets.base, onsets.phrases
	end
	-- the sections: the cue map's, else the detector's; on the onset clock each drop starts a phrase
	if #cues > 0 then
		ClubRave.section(sec, cues, pos, beatLen, P.RampBeats)
		-- the lasers' section, on the half-beat grid: every laser start and stop falls on it
		ClubRave.section(lsec, cues, pos - (b * 2 % 1) / 2 * beatLen, beatLen, P.RampBeats)
	else
		local drops = rig:GetAttribute("Drop") or 0
		if detDrops and drops > detDrops then
			detDropAt = clock
		end
		detDrops = drops
		ClubRave.detected(sec, clock, detDropAt, rig:GetAttribute("Burst") == true, beatLen)
		-- the lasers take the detector's section at each half-beat only
		if math.floor(b * 2) ~= lastHalf then
			lastHalf = math.floor(b * 2)
			lsec.section, lsec.dropAge, lsec.buildProgress, lsec.peak = sec.section, sec.dropAge, sec.buildProgress, sec.peak
		end
	end
	-- a drop's start (not a seek into one): the haze machines puff, at Club, Rave and Event only
	local newDrop = sec.dropAt ~= nil and sec.dropAt ~= lastDropAt and not jumped
	if sec.dropAt ~= lastDropAt or jumped then
		lastDropAt = sec.dropAt
		if (sec.dropAt or jumped) and not bpm then
			ClubRave.reanchor(onsets, clock, P.PhraseBeats)
			base, phraseBase = onsets.base, onsets.phrases
		end
	end
	if mode ~= "own" and mode ~= "over" then
		cones(false)
		return
	end
	-- the special moment now or within its lead (its heads moving in black before the drop), the latest of the map's and
	-- a forced one, and the beats into it (negative in the lead)
	local C = P.cones
	local event = level == ClubRave.EVENT
	if cues ~= momentCues or event ~= momentEvent then
		momentCues, momentEvent = cues, event
		moments = ClubRave.moments(cues, event, C, (C.MomentPhrases * P.PhraseBeats + C.MomentEaseBeats) * beatLen)
	end
	local lead = ClubRave.momentLead(C) * beatLen
	local force = player:GetAttribute(C.MomentForce)
	if force ~= forceLast then
		forceLast = force
		forced = ClubRave.MOMENT_SHAPES[force] and { t = pos + lead, shape = force } or nil
	end
	local m = ClubRave.momentAt(moments, pos + lead)
	if forced and pos + lead >= forced.t and (not m or forced.t >= m.t) then
		m = forced
	end
	momentAge, momentShape = m and (pos - m.t) / beatLen, m and m.shape
	if accentDirty then
		accents()
		accentDirty = false
	end
	local breath = cache.glowMin + (1 - cache.glowMin) * (rig:GetAttribute("Swell") or 0)
	ClubRave.frame(state, P, level, b, beatLen, sec, breath, base, phraseBase, lsec)
	if newDrop then
		puff(sec.peak)
	end
	writeAll, writeOver = scope == P.OwnAll, mode == "over"
	-- the cones, through ClubRig's hook (a ClubRig without it never reads them)
	cones(mode == "own")
	-- the beat flashes, through ClubRig (one with the hook), under Rave_OwnAll only
	if mode == "own" then
		if writeAll then
			if state.flashKey and (state.flashKey ~= flashKey or sec.dropAt ~= flashDrop) then
				flashUntil = clock + cache.flashOn
			end
			flashKey, flashDrop = state.flashKey, sec.dropAt
			-- the flag carries the level's FlashBoost while on (false while off)
			local on = clock < flashUntil and state.L.FlashBoost
			if on ~= flashing then
				flashing = on
				rig:SetAttribute(P.Flash, on)
			end
		end
		write()
	else
		task.defer(write)
	end
end)
]==]; table.insert(ARGS, 3)
FILES[4] = [==[-- The bounce (brief 18 item 33, the user: "plus a per-beat bounce layer for energy"): while the club is hyped (a hard
-- track, or the event: DanceTempo.hyped), every dancing body in ECLIPSE dips its root on each beat of the playing
-- track's grid, laid on its dance on this client alone (no animation, nothing replicated). The dip is DanceTempo.dip's
-- (Kit.ClubLife BounceDepth, BounceAttack, BounceDecay), none for an airborne move (DanceBeats' airborne), for a
-- BounceSkip move (the DJs' deck loops, whose hands stay on the decks) or with reduce motion on (the player attribute
-- ClubLife's ReduceMotion names).
-- Who dances: every BounceScan seconds, the models in Workspace.<CrowdFolder> (ClubLife's crowd and DJs) and the
-- players' characters standing in the club (ClubMin..ClubMax, not the vestibule: the box DanceHud keeps the local
-- player's InEclipse attribute from, tested here for every player since that attribute is each client's own and does
-- not replicate), each with an R15 LowerTorso Root joint (a Motor6D, or an AnimationConstraint on Roblox's newer
-- rigs, which the place's characters and crowd have; both carry Transform), whose Animator plays a track whose animation id is a
-- DanceBeats animation's (ClubLife's Anim_<Name>); the first such track playing is its dance. Each frame (RunService.Stepped, after the Animator has written the joints'
-- Transform) a dancer whose dance still plays has its Root joint's Transform lowered by the dip.
-- The track's bpm is ClubLife's Tempo_<key> (Kit.Emotes' TempoPrefix), its downbeat the first cue of CueMap_<key>
-- (CueMapPrefix), its time DanceTempo.track's on the ECLIPSE AudioPlayer (DancePlay.musicOf); the event SkySync's
-- (DancePlay.eventOf).
-- Script (RunContext Client) at ReplicatedStorage.DalbitClub.DanceBounce. Mirror of
-- studio/club/client/DanceBounce.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild("ClubLife")
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local emotes = playerFolder:WaitForChild("Emotes") -- Kit.Emotes, published
local DancePlay = require(playerFolder:WaitForChild("DancePlay"))
local DanceTempo = require(script.Parent:WaitForChild("DanceTempo"))
local DanceBeats = require(script.Parent:WaitForChild("DanceBeats"))
local function cfg(name: string): any
	return life:GetAttribute(name)
end

local ROOT_JOINT = "Root" -- R15's LowerTorso joint to the HumanoidRootPart (Roblox's name)
local TEMPO_PREFIX: string = emotes:GetAttribute("TempoPrefix")
local CUE_PREFIX: string = emotes:GetAttribute("CueMapPrefix")
local music = DancePlay.musicOf()
local eventOn = DancePlay.eventOf(life)

-- the DanceBeats animations by their uploaded id's digits (ids of 0 are not uploaded)
local names: { [string]: string } = {}
for name in DanceBeats do
	local id = tonumber(cfg("Anim_" .. name))
	if id and id ~= 0 then
		names[tostring(id)] = name
	end
end

local function inBox(p: Vector3, lo: Vector3, hi: Vector3): boolean
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end

local downbeats: { [string]: number } = {} -- each track's first downbeat, parsed once

type Dancer = { joint: Motor6D | AnimationConstraint, track: AnimationTrack, name: string }
local dancers: { Dancer } = {}

-- the body's dance, if it has an R15 Root joint and plays a DanceBeats animation
local function dancerOf(body: Instance): Dancer?
	local torso = body:FindFirstChild("LowerTorso")
	local joint = torso and torso:FindFirstChild(ROOT_JOINT)
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not (joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) and animator) then
		return nil
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		local name = names[string.match(track.Animation and track.Animation.AnimationId or "", "%d+") or ""]
		if name then
			return { joint = joint, track = track, name = name }
		end
	end
	return nil
end

local function scan()
	local found = {}
	local function add(body: Instance)
		local d = dancerOf(body)
		if d then
			table.insert(found, d)
		end
	end
	local crowd = workspace:FindFirstChild(cfg("CrowdFolder"))
	if crowd then
		for _, body in crowd:GetChildren() do
			add(body)
		end
	end
	local clubMin, clubMax, vestMin, vestMax = cfg("ClubMin"), cfg("ClubMax"), cfg("VestibuleMin"), cfg("VestibuleMax")
	for _, p in Players:GetPlayers() do
		local body = p.Character
		local root = body and body:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local at = root.Position
			if inBox(at, clubMin, clubMax) and not inBox(at, vestMin, vestMax) then
				add(body :: Model)
			end
		end
	end
	dancers = found
end

task.spawn(function()
	while true do
		scan()
		task.wait(cfg("BounceScan"))
	end
end)

RunService.Stepped:Connect(function()
	local calm = cfg("ReduceMotion")
	if #dancers == 0 or (calm and player:GetAttribute(calm) == true) then
		return
	end
	local audio = music()
	if not audio then
		return
	end
	local key, seconds = DanceTempo.track(audio)
	if not (key and seconds and DanceTempo.hyped(eventOn(), key)) then
		return
	end
	local bpm = cfg(TEMPO_PREFIX .. key)
	if type(bpm) ~= "number" then
		return
	end
	if downbeats[key] == nil then
		local map = cfg(CUE_PREFIX .. key)
		downbeats[key] = DanceTempo.downbeat(if type(map) == "string" then map else nil)
	end
	local downbeat = downbeats[key]
	for _, d in dancers do
		if d.track.IsPlaying and d.joint.Parent then
			local dip = DanceTempo.dip(d.name, bpm, seconds, downbeat)
			if dip > 0 then
				d.joint.Transform = CFrame.new(0, -dip, 0) * d.joint.Transform
			end
		end
	end
end)
]==]; table.insert(ARGS, 4)
FILES[5] = [==[-- Player dancing (phase 6e, README section 17; brief 18 item 34: every dance lives here, the DANCE disc shows
-- everywhere). A dance button on the right edge opens a panel with every dance on three tabs (Kit.Emotes.DanceTabs:
-- CLUB, HARD and MORE; each tab's dances are the entries of Kit.Emotes.List in its group, as published on
-- ReplicatedStorage.DalbitPlayer.Emotes: List and DanceTabs as JSON, each anim's id resolved, a dance not uploaded yet
-- left out). Under the tabs, whatever the tab: a RANDOM chip for random mode (a random uploaded anim dance, then a
-- different one every RandomMin..RandomMax seconds, like the club's dancers; picking a dance, tapping RANDOM again or
-- anything that stops a dance ends it), a GLOWSTICKS toggle (gear, not a dance: a stick in each hand over whatever
-- dance plays, or none; it asks the server through Kit.Emotes.RemoteSticks and is lit while the server's Player
-- attribute Kit.Emotes.SticksAttribute is true; the sticks stay till toggled off, death or leaving) and a speed slider
-- (SliderMin..SliderMax: smooth, or in ECLIPSE notched, below). Below them the tab's dances scroll, and in ECLIPSE a camera-shake slider
-- (ShakeSliderMin..ShakeSliderMax in ShakeSliderStep steps, starting at the local player's attribute ClubShakeScale or,
-- unset, ShakeSliderDefault) that sets ClubShakeScale (a number; 0 is no shake; ClubShake reads it). Both sliders come
-- from one helper and look alike. A dance plays looped at Action priority on the character's Animator and keeps playing
-- while walking and jumping; every chip toggles, so tapping the playing dance (or RANDOM in random mode) stops it, and
-- so do sitting, dying or respawning. An anim dance plays its uploaded id; a default dance (an entry's emote, Roblox's
-- dance, dance2 and dance3) one of the Animation children of the StringValue of that name in the character's Animate
-- script.
-- A dance plays as ReplicatedStorage.DalbitPlayer.DancePlay says: in ECLIPSE a move with a beat at the step the
-- slider picks (0.5x, 1x, 1.5x and, for a double-time move, 2x of its own beats at the playing track's tempo; untouched,
-- the default notch: while hyped a double-time move's HardCycle, else 1x), started on the beat, the slider notched at
-- the steps and its label showing the step; elsewhere at its base tempo times the slider's smooth value (the slider
-- sets the player attribute Kit.Emotes.SpeedAttribute, unset until touched). In ECLIPSE is the LocalPlayer attribute InClubAttribute (Kit.ClubLife.Client), which
-- this script keeps: true while the local character's HumanoidRootPart is in the club (inside ClubMin..ClubMax and not
-- inside the vestibule VestibuleMin..VestibuleMax, checked every CheckInterval seconds).
-- The server is told the anim dance playing (the Playing remote on ReplicatedStorage.DalbitPlayer.Emotes), for the
-- paired Jumpstyle (Emotes.server): the pair entry (on HARD) dances the first half and offers the pair; when a player
-- joins, the server sets the second in front, and both start on the server's clock (Start), the joiner on the partner
-- half; when the other leaves, the server says Solo and the player swaps to the first half; Stop is the server ending
-- the dance. The pair's JOIN prompt on the player's own character is drawn by the others only (its Style is Custom here,
-- which draws nothing).
-- Look (ECLIPSE's own language, docs/detail-notes/6e-hud-design.md): near-black glass in the club's Black, thin
-- LedWhite hairlines like the halo's glow lines and the door's LED frame, every word through HudText
-- (studio/player/client/HudText.luau: the house UI kit's LabelFont, in capitals, in one of Kit.Display's text
-- roles: Primary lit, active or a value, Secondary at rest, Disabled while no dance can play), and UvViolet as the one
-- accent, for the active state only (the open tab, the playing dance). The button is an eclipse: a dark disc with a
-- bright rim (the edge discs' RingWidth) that, in ECLIPSE, breathes with the club's Swell like the halo's glow (from the
-- halo's own GlowMin on the ClubRig script); elsewhere, or with no Rig streamed in, it stays full.
-- Place: the disc DANCE (EdgeName) at its place among the right-edge discs, from
-- ReplicatedStorage.DalbitPlayer.EdgeSlot as every edge disc is placed (Kit.Display.EdgeButtons, the discs present
-- by Kit.Display.EdgePresence; DANCE is always present), re-placed when the screen or a disc's presence changes; its
-- panel opens to its left, centred on it as far as the screen's margins allow. One edge panel is open at a time
-- (EdgeSlot.panel), and it has no close button: its disc toggles it.
-- Spacing is the house spacing system's (Kit.Display, in steps of Unit): PanelPadding inside the panel,
-- SectionGap between its sections (an LED rule at the middle of some), RowGap between chips and rows;
-- layouts (UIListLayout, UIGridLayout, UIPadding) place everything, the chips are as wide as the longest name plus
-- ChipPaddingX each side, in MoveColumns. The panel is as tall as its content, up to the screen's height inside
-- ScreenMargin; beyond that the tab's dances scroll under the tabs, the toggles and the speed slider, which stay.
-- The GUI is built in code (ResetOnSpawn false) and scales with the viewport height. Every number and
-- colour comes from the attributes of ReplicatedStorage.ClubLife (Kit.ClubLife.Client; ClubLife publishes
-- them), the club box included; the dances and the pair's names are ReplicatedStorage.DalbitPlayer.Emotes'
-- (Kit.Emotes); the text roles, the rim's width and the edge discs' order are ReplicatedStorage.DalbitDisplay's
-- (Kit.Display). Mirror of studio/club/client/DanceHud.client.luau in the project folder; Rojo maps it to
-- ReplicatedStorage.DalbitClub.DanceHud (a Script, RunContext Client).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local life = ReplicatedStorage:WaitForChild("ClubLife")
local building = workspace:WaitForChild("Dalbit"):WaitForChild("Building")
local display = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local EdgeSlot = require(playerFolder:WaitForChild("EdgeSlot"))
local HudText = require(playerFolder:WaitForChild("HudText"))
local DancePlay = require(playerFolder:WaitForChild("DancePlay"))
local EmotePages = require(playerFolder:WaitForChild("EmotePages"))
local DanceTempo = require(script.Parent:WaitForChild("DanceTempo"))
local emotes = playerFolder:WaitForChild("Emotes") -- Kit.Emotes, published
local function cfg(name: string): any
	return life:GetAttribute(name)
end
local function kit(name: string): any
	return display:GetAttribute(name)
end

-- The tabs in order, each with its dances (EmotePages: the List's slices in its group, in the List's order): TABS
-- holds each tab's group (key and name) and slices; SLICES is all of them; PAIR the pair entry, if it is uploaded.
local TABS = EmotePages.split(HttpService:JSONDecode(emotes:GetAttribute("List")),
	HttpService:JSONDecode(emotes:GetAttribute("DanceTabs")))
local SLICES = {}
for _, tab in TABS do
	table.move(tab.slices, 1, #tab.slices, #SLICES + 1, SLICES)
end
local PAIR = EmotePages.pair(TABS)

local clubMin: Vector3, clubMax: Vector3 = cfg("ClubMin"), cfg("ClubMax")
local vestMin: Vector3, vestMax: Vector3 = cfg("VestibuleMin"), cfg("VestibuleMax")
local panelColor: Color3, ledColor: Color3, accent: Color3 = cfg("PanelColor"), cfg("LedColor"), cfg("AccentColor")
local stroke: number = cfg("StrokeThickness")
local margin: number, buttonSize: number, buttonGap: number = cfg("ScreenMargin"), cfg("ButtonSize"), cfg("ButtonGap")
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local chipH: number, chipPadX: number = cfg("ChipHeight"), cfg("ChipPaddingX")
local labelH: number = cfg("LabelHeight")
local knobSize: number, hitH: number = cfg("KnobSize"), cfg("SliderHitHeight")
local IN_CLUB: string = cfg("InClubAttribute")
player:SetAttribute(IN_CLUB, false)
local SPEED_ATTRIBUTE: string = emotes:GetAttribute("SpeedAttribute")
player:SetAttribute(SPEED_ATTRIBUTE, nil) -- untouched: the slider's default notch (DancePlay)
local playingRemote = emotes:WaitForChild(emotes:GetAttribute("RemotePlaying")) :: RemoteEvent
local sticksRemote = emotes:WaitForChild(emotes:GetAttribute("RemoteSticks")) :: RemoteEvent
local STICKS: string = emotes:GetAttribute("SticksAttribute")
local PAIR_PROMPT: string = emotes:GetAttribute("PairPromptName")
local dimAlpha: number = cfg("DisabledTransparency")
local hairAlpha: number = cfg("HairlineTransparency")
local activeFill: number = cfg("ActiveFillTransparency")
local fade = TweenInfo.new(cfg("FadeTime"), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local ROUND = UDim.new(0.5, 0) -- a full round: discs and pills, ECLIPSE's halo and corona forms
local RANDOM_LABEL, STICKS_LABEL = "Random", "Glowsticks"

local function inBox(p: Vector3, lo: Vector3, hi: Vector3): boolean
	return p.X >= lo.X and p.X <= hi.X and p.Y >= lo.Y and p.Y <= hi.Y and p.Z >= lo.Z and p.Z <= hi.Z
end
local function inside(p: Vector3): boolean
	return inBox(p, clubMin, clubMax) and not inBox(p, vestMin, vestMax)
end
local function inClub(): boolean
	return player:GetAttribute(IN_CLUB) == true
end

-- GUI ------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "DanceHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.Parent = player:WaitForChild("PlayerGui")

local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

-- An LED hairline round inst (resting at HairlineTransparency).
local function hairline(inst: GuiObject): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = ledColor
	s.Thickness = stroke
	s.Transparency = hairAlpha
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- A label at the spacing system's LabelTextSize in `role`, on one line at a fixed size (HudText), so labels
-- share a baseline and nothing wraps or shrinks.
local function label(parent: Instance, text: string, size: UDim2, role: string): TextLabel
	local l = HudText.new("TextLabel", nil, { text = text, size = "Label", role = role })
	l.Size = size
	l.Parent = parent
	return l
end

-- A pill: clear glass with an LED hairline, its text at ChipTextSize (at rest, Secondary until refresh sets
-- its state), ChipPaddingX clear of each end.
local function pill(parent: Instance, text: string, size: UDim2): (TextButton, UIStroke)
	local b = HudText.new("TextButton", nil, { text = text, size = "Chip", role = "Secondary" })
	b.Size = size
	b.BackgroundColor3 = accent
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	corner(b, ROUND)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	pad.Parent = b
	b.Parent = parent
	return b, hairline(b)
end

local function tween(inst: Instance, goal: { [string]: any })
	TweenService:Create(inst, fade, goal):Play()
end

local function padding(inst: Instance, top: number, side: number, bottom: number)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, top), UDim.new(0, bottom)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, side), UDim.new(0, side)
	pad.Parent = inst
end

local function stack(inst: Instance): UIListLayout
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = inst
	return list
end

-- The eclipse button: at its EdgeSlot place on the right edge (set by rescale), clear of the thumbstick
-- (bottom left) and the jump button (bottom right). A dark disc, "DANCE" centred by a list, a bright rim (the
-- corona) as wide as the other edge discs' rings.
local toggle = HudText.new("TextButton")
toggle.Size = UDim2.fromOffset(buttonSize, buttonSize)
toggle.AnchorPoint = Vector2.new(1, 0.5)
toggle.BackgroundColor3 = panelColor
toggle.BackgroundTransparency = cfg("PanelTransparency")
toggle.BorderSizePixel = 0
corner(toggle, ROUND)
toggle.Parent = gui
local rim = hairline(toggle)
rim.Thickness = kit("RingWidth")
rim.Transparency = 0
local toggleList = Instance.new("UIListLayout")
toggleList.HorizontalAlignment = Enum.HorizontalAlignment.Center
toggleList.VerticalAlignment = Enum.VerticalAlignment.Center
toggleList.SortOrder = Enum.SortOrder.LayoutOrder
toggleList.Parent = toggle
local toggleEn = label(toggle, "Dance", UDim2.new(), "Primary")
toggleEn.AutomaticSize = Enum.AutomaticSize.XY

-- The chips' width: the longest dance name (or RANDOM, GLOWSTICKS) as shown at ChipTextSize plus ChipPaddingX each
-- side, rounded up to the Unit, over every tab, so the panel keeps its width from tab to tab; the panel's content is
-- MoveColumns of them with RowGap between.
local columns: number = cfg("MoveColumns")
local unit: number = cfg("Unit")
local chipW = math.max(HudText.width(RANDOM_LABEL, "Chip"), HudText.width(STICKS_LABEL, "Chip"))
for _, slice in SLICES do
	chipW = math.max(chipW, HudText.width(slice.name, "Chip"))
end
chipW = math.ceil((chipW + chipPadX * 2) / unit) * unit
local contentW = chipW * columns + rowGap * (columns - 1)

-- The panel: a CanvasGroup (so it fades whole) holding the glass sheet, inset by the hairline's thickness
-- so the sheet's border stroke is not clipped; its height follows the glass. Left of the disc (set by rescale).
local panel = Instance.new("CanvasGroup")
panel.Size = UDim2.fromOffset(contentW + (panelPad + stroke) * 2, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.AnchorPoint = Vector2.new(1, 0.5)
panel.BackgroundTransparency = 1
panel.Visible = false
panel.Parent = gui
padding(panel, stroke, stroke, stroke)

local glass = Instance.new("Frame")
glass.Size = UDim2.fromScale(1, 0) -- its height is set by rescale: the head's and the body's
glass.BackgroundColor3 = panelColor
glass.BackgroundTransparency = cfg("PanelTransparency")
glass.BorderSizePixel = 0
corner(glass, UDim.new(0, cfg("CornerRadius")))
hairline(glass)
glass.Parent = panel
stack(glass)
-- the head stays: the tabs, the toggles and the speed slider
local head = Instance.new("Frame")
head.BackgroundTransparency = 1
head.Size = UDim2.fromScale(1, 0)
head.AutomaticSize = Enum.AutomaticSize.Y
head.LayoutOrder = 1
head.Parent = glass
padding(head, panelPad, panelPad, 0)
stack(head)
-- the body holds the tab's dances (and, in ECLIPSE, the shake slider) and scrolls when the glass has no room for it
local body = Instance.new("ScrollingFrame")
body.Size = UDim2.fromScale(1, 0) -- its height is set by rescale
body.BackgroundTransparency = 1
body.BorderSizePixel = 0
body.CanvasSize = UDim2.new()
body.AutomaticCanvasSize = Enum.AutomaticSize.Y
body.ScrollingDirection = Enum.ScrollingDirection.Y
body.ScrollBarThickness = stroke
body.ScrollBarImageColor3 = ledColor
body.ScrollBarImageTransparency = hairAlpha
body.LayoutOrder = 2
body.Parent = glass
padding(body, 0, panelPad, panelPad)
local bodyList = stack(body)

-- The disc's place among the right-edge discs (EdgeSlot), in the GUI's own units (the scale 1 under the
-- UIScale), among the discs present by Kit.Display.EdgePresence.
local EDGE: string, DISC: string, PRESENCE: string = kit("EdgeButtons"), cfg("EdgeName"), kit("EdgePresence")
local SPACING = { ScreenMargin = margin, ButtonSize = buttonSize, ButtonGap = buttonGap, RowGap = rowGap }

-- The UIScale by the viewport's height; the disc where EdgeSlot puts it on this screen, the panel left of
-- it and centred on it but kept ScreenMargin inside the screen's top and bottom (centred on the screen when
-- taller than that).
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = camera and camera.ViewportSize.Y or cfg("ReferenceHeight")
	uiScale.Scale = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
	local screenH = gui.AbsoluteSize.Y / uiScale.Scale
	local slot = EdgeSlot.place(EDGE, DISC, EdgeSlot.shown(player, PRESENCE), screenH, 1, SPACING) :: EdgeSlot.Slot
	toggle.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	-- the glass: the head, then as much of the body (its content and bottom padding) as the screen's margins and the
	-- panel's own inset leave room for
	local room = screenH - 2 * (margin + stroke)
	local headH = head.AbsoluteSize.Y / uiScale.Scale
	local bodyH = math.max(0, math.min(bodyList.AbsoluteContentSize.Y / uiScale.Scale + panelPad, room - headH))
	body.Size = UDim2.new(1, 0, 0, bodyH)
	glass.Size = UDim2.new(1, 0, 0, headH + bodyH)
	local half = panel.AbsoluteSize.Y / uiScale.Scale / 2
	local reach = math.max(0, screenH / 2 - margin - half) -- how far the panel's centre may stand off the middle
	panel.Position = UDim2.new(1, -(slot.inset + slot.size + buttonGap), 0.5, -math.clamp(slot.rise, -reach, reach))
end

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- A section of `parent`: its rows stacked RowGap apart, its height following them.
local function section(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	stack(f).Padding = UDim.new(0, rowGap)
	return f
end

-- The SectionGap between two sections of `parent`, with an LED hairline across its middle when ruled.
local function gapBetween(parent: Instance, ruled: boolean)
	local g = Instance.new("Frame")
	g.BackgroundTransparency = 1
	g.Size = UDim2.new(1, 0, 0, sectionGap)
	g.LayoutOrder = nextOrder()
	g.Parent = parent
	if ruled then
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0, 0.5)
		r.Position = UDim2.fromScale(0, 0.5)
		r.Size = UDim2.new(1, 0, 0, stroke)
		r.BackgroundColor3 = ledColor
		r.BackgroundTransparency = hairAlpha
		r.BorderSizePixel = 0
		r.Parent = g
	end
end

-- A grid of chips in `parent`, MoveColumns of chipW, RowGap apart.
local function grid(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellPadding = UDim2.fromOffset(rowGap, rowGap)
	gridLayout.CellSize = UDim2.fromOffset(chipW, chipH)
	gridLayout.FillDirectionMaxCells = columns
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = f
	return f
end

-- A row of two labels at one size (so they share a baseline), each in its role: the left one a heading,
-- the right one beside it.
local function row(parent: Instance, left: string, leftRole: string, right: string, rightRole: string):
	(Frame, TextLabel, TextLabel)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, labelH)
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	local l = label(f, left, UDim2.fromScale(0.5, 1), leftRole)
	l.TextXAlignment = Enum.TextXAlignment.Left
	local r = label(f, right, UDim2.fromScale(0.5, 1), rightRole)
	r.Position = UDim2.fromScale(0.5, 0)
	r.TextXAlignment = Enum.TextXAlignment.Right
	return f, l, r
end

-- the tabs: one pill each, side by side across the content's width, RowGap apart
local tabButtons = {}
do
	local box = section(head)
	box.AutomaticSize = Enum.AutomaticSize.None
	box.Size = UDim2.new(1, 0, 0, chipH)
	local list = box:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	list.FillDirection = Enum.FillDirection.Horizontal
	local w = (contentW - rowGap * (#TABS - 1)) / #TABS
	for i, tab in TABS do
		local b, s = pill(box, tab.group.name, UDim2.fromOffset(w, chipH))
		b.LayoutOrder = i
		tabButtons[i] = { button = b, stroke = s }
	end
end
gapBetween(head, false)
-- the toggles, under the tabs whatever the tab
local actions = grid(head)
local randomButton, randomStroke = pill(actions, RANDOM_LABEL, UDim2.new())
randomButton.LayoutOrder = 1
local sticksButton, sticksStroke = pill(actions, STICKS_LABEL, UDim2.new())
sticksButton.LayoutOrder = 2
gapBetween(head, false)

-- A slider section in `parent`: a quieter heading (Secondary) with its value lit (Primary, DancePlay.label's "1.5×")
-- on the right, RowGap above a SliderHitHeight touch area with a dim LED rail, a brighter LED fill and a small eclipse
-- knob. The rail is inset by the knob's radius and rim at both ends, so the knob stays inside the panel at min and
-- max, and at the top, so the knob sits RowGap under the heading and the touch area reaches below the rail. Dragging
-- snaps to step within min..max (smooth with no step) and calls onChange with the new value; the knob is set
-- directly so it follows the pointer. With read, a value (nil when unset) shows as read's first result, and read's
-- second, a list of values, are the rail's notches: a drag snaps to the nearest (read's pick) and each shows as a
-- full-bright LED tick across the rail, KnobSize / 2 tall so the knob covers the one it sits on. Returns the
-- function that shows a value.
local function slider(
	parent: Instance,
	name: string,
	min: number,
	max: number,
	step: number?,
	value: number?,
	onChange: (number) -> (),
	read: ((number?) -> (number, { number }?))?
): (number?) -> ()
	local box = section(parent)
	local _, _, valueLabel = row(box, name, "Secondary", "", "Primary")

	local track = HudText.new("TextButton")
	track.Size = UDim2.new(1, 0, 0, hitH)
	track.BackgroundTransparency = 1
	track.LayoutOrder = nextOrder()
	track.Parent = box
	local railInset = knobSize // 2 + stroke
	local rail = Instance.new("Frame")
	rail.AnchorPoint = Vector2.new(0, 0.5)
	rail.Position = UDim2.fromOffset(railInset, railInset)
	rail.Size = UDim2.new(1, -railInset * 2, 0, stroke)
	rail.BackgroundColor3 = ledColor
	rail.BackgroundTransparency = dimAlpha
	rail.BorderSizePixel = 0
	rail.Parent = track
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = ledColor
	fill.BorderSizePixel = 0
	fill.Parent = rail
	local knob = Instance.new("Frame")
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(knobSize, knobSize)
	knob.ZIndex = fill.ZIndex + 1 -- over the rail's notch ticks, made later at the fill's
	knob.BackgroundColor3 = panelColor
	knob.BorderSizePixel = 0
	corner(knob, ROUND)
	local knobRim = hairline(knob)
	knobRim.Transparency = 0
	knob.Parent = rail

	local ticks: { Frame } = {}
	local function notch(values: { number })
		for i, v in values do
			local tick = ticks[i]
			if not tick then
				tick = Instance.new("Frame")
				tick.AnchorPoint = Vector2.new(0.5, 0.5)
				tick.Size = UDim2.fromOffset(stroke, knobSize // 2)
				tick.BackgroundColor3 = ledColor
				tick.BorderSizePixel = 0
				tick.Parent = rail
				ticks[i] = tick
			end
			tick.Position = UDim2.fromScale((v - min) / (max - min), 0.5)
			tick.Visible = true
		end
		for i = #values + 1, #ticks do
			ticks[i].Visible = false
		end
	end

	local function show(v: number?)
		local shown: number, notches: { number }? = v :: number, nil
		if read then
			shown, notches = read(v)
		end
		local fraction = (shown - min) / (max - min)
		fill.Size = UDim2.fromScale(fraction, 1)
		knob.Position = UDim2.fromScale(fraction, 0.5)
		notch(notches or {})
		HudText.text(valueLabel, DancePlay.label(shown))
	end

	local dragging = false
	local function dragTo(x: number)
		local fraction = math.clamp((x - rail.AbsolutePosition.X) / math.max(rail.AbsoluteSize.X, 1), 0, 1)
		local v = fraction * (max - min) + min
		if step then
			v = math.clamp(math.round(fraction * (max - min) / step) * step + min, min, max)
		end
		if read then
			v = (read(v))
		end
		show(v)
		onChange(v)
	end
	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	track.InputBegan:Connect(function(input)
		if isPointer(input) then
			dragging = true
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isPointer(input) then
			dragging = false
		end
	end)

	show(value)
	return show
end

-- the body: one grid per tab, only the open tab's shown
local moveButtons = {} -- slice -> its chip
local tabGrids = {}
for i, tab in TABS do
	local g = grid(body)
	g.Visible = i == 1
	tabGrids[i] = g
	for j, slice in tab.slices do
		local b, s = pill(g, slice.name, UDim2.new())
		b.LayoutOrder = j
		moveButtons[slice] = { button = b, stroke = s }
	end
end
-- in ECLIPSE: the camera-shake slider (it sets the local player's ClubShakeScale, which ClubShake reads)
local shakeBox = section(body)
shakeBox.Visible = false
local shakeList = shakeBox:FindFirstChildOfClass("UIListLayout") :: UIListLayout
shakeList.Padding = UDim.new() -- the gap and the slider as the head's are, SectionGap apart
gapBetween(shakeBox, true)
slider(shakeBox, "Shake", cfg("ShakeSliderMin"), cfg("ShakeSliderMax"), cfg("ShakeSliderStep"),
	player:GetAttribute("ClubShakeScale") or cfg("ShakeSliderDefault"), function(v)
		player:SetAttribute("ClubShakeScale", v)
	end)

-- State ----------------------------------------------------------------------------------------

local humanoid: Humanoid? = nil
local animator: Animator? = nil
local track_: AnimationTrack? = nil
local following: DancePlay.Handle? = nil -- the tempo's hold on track_
local showSpeed: ((number) -> ())? = nil -- the speed slider's value shown again (what it reads follows the dance)
local reported = false -- whether the server has been told of the dance playing
local playing = nil -- the slice playing, or nil
local mirrored = false -- whether it plays the pair's partner half
local randomOn = false
local randomRound = 0 -- bumped on each random pick, so only the latest pick's timer acts
local rng = Random.new()
local tabIndex = 1

-- the anim dances random mode draws from: every solo one (the pair needs a partner)
local RANDOM = {}
for _, slice in SLICES do
	if slice.dance and not slice.pair then
		table.insert(RANDOM, slice)
	end
end

-- Active (violet, its text Primary), resting (LED hairline, its text Secondary) or unavailable (its ring
-- dimmed to the Disabled role's transparency, its text Disabled) look for a pill.
local function pillState(b: TextButton, s: UIStroke, active: boolean, ready: boolean)
	tween(s, { Color = active and accent or ledColor, Transparency = active and 0 or ready and hairAlpha or dimAlpha })
	tween(b, { BackgroundTransparency = active and activeFill or 1 })
	HudText.role(b, if not ready then "Disabled" elseif active then "Primary" else "Secondary", fade)
end

local function refresh()
	for slice, entry in moveButtons do
		pillState(entry.button, entry.stroke, playing == slice and not randomOn, true)
	end
	for i, entry in tabButtons do
		pillState(entry.button, entry.stroke, i == tabIndex, true)
	end
	randomButton.Active = #RANDOM > 0
	pillState(randomButton, randomStroke, randomOn, #RANDOM > 0)
	pillState(sticksButton, sticksStroke, player:GetAttribute(STICKS) == true, true)
	rim.Color = (panel.Visible or playing ~= nil) and accent or ledColor
	if showSpeed then
		showSpeed(player:GetAttribute(SPEED_ATTRIBUTE))
	end
end

local function showTab(i: number)
	tabIndex = i
	for j, g in tabGrids do
		g.Visible = j == i
	end
	body.CanvasPosition = Vector2.zero
	refresh()
end

-- opening shows the tab of the dance playing, if any
local function showPanel(show: boolean)
	if show then
		for i, tab in TABS do
			if playing and table.find(tab.slices, playing) then
				showTab(i)
			end
		end
		panel.GroupTransparency = 1
		panel.Visible = true
		rescale()
		tween(panel, { GroupTransparency = 0 })
	else
		panel.Visible = false
	end
	refresh()
end

-- Stops the playing dance only (random mode carries on to its next pick); quiet when the server asked for it or is
-- changing it itself, so nothing is reported back.
local function stopTrack(quiet: boolean?)
	if following then
		following.stop()
		following = nil
	end
	if track_ then
		track_:Stop()
		track_:Destroy()
		track_ = nil
	end
	playing, mirrored = nil, false
	if reported then
		reported = false
		if not quiet then
			playingRemote:FireServer(nil, false)
		end
	end
end

-- Stops dancing altogether, random mode included.
local function stopDance(quiet: boolean?)
	randomOn = false
	stopTrack(quiet)
	refresh()
end

local eventOn, eventChanged = DancePlay.eventOf(life)
local dance = DancePlay.new({
	tempo = DanceTempo,
	life = life,
	player = player,
	music = DancePlay.musicOf(),
	inClub = inClub,
	clubChanged = player:GetAttributeChangedSignal(IN_CLUB),
	eventOn = eventOn,
	eventChanged = eventChanged,
	now = function()
		return workspace:GetServerTimeNow()
	end,
	speedAttribute = SPEED_ATTRIBUTE,
	speedDefault = cfg("SliderDefault"),
	tempoPrefix = emotes:GetAttribute("TempoPrefix"),
	cuePrefix = emotes:GetAttribute("CueMapPrefix"),
})

-- the name a slice's dance plays under (DancePlay's): the pair's partner half when mirror, an anim dance's key, or a
-- default dance's emote
local function nameOf(slice, mirror: boolean): string
	return if mirror then slice.pair else slice.key or slice.emote
end

-- the Animation a slice plays and whether it is this script's own: an anim dance's (its id; the pair's partner half
-- when mirror), or a default dance's, one of the Animation children of the StringValue named for it in the character's
-- Animate script (none, or no Animate script: nil)
local function animationOf(slice, mirror: boolean): (Animation?, boolean)
	if slice.id then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. (if mirror then slice.pairId else slice.id)
		return animation, true
	end
	local character = humanoid and humanoid.Parent
	local animate = character and character:FindFirstChild("Animate")
	local entry = animate and animate:FindFirstChild(slice.emote)
	local options = {}
	if entry then
		for _, child in entry:GetChildren() do
			if child:IsA("Animation") then
				table.insert(options, child)
			end
		end
	end
	return options[rng:NextInteger(1, math.max(#options, 1))], false
end

-- Plays a slice (the pair's partner half when mirror; sync: where a pair's dance starts, DancePlay.Sync) in place of
-- whatever plays, quietly; true when it plays.
local function start(slice, mirror: boolean, sync: DancePlay.Sync?): boolean
	stopTrack(true)
	if not animator or not animator.Parent then
		return false
	end
	local anim, own = animationOf(slice, mirror)
	if not anim then
		return false
	end
	local t = (animator :: Animator):LoadAnimation(anim)
	if own then
		anim:Destroy()
	end
	t.Looped = slice.loop
	t.Priority = Enum.AnimationPriority.Action
	t:Play()
	track_ = t
	following = dance.follow(t, nameOf(slice, mirror), sync)
	playing, mirrored = slice, mirror
	return true
end

-- A pick: plays the slice and tells the server the anim dance (and that it offers the pair), or tells it of none.
local function pick(slice)
	if playing == slice then
		stopDance()
		return
	end
	local had = reported
	reported = false
	if start(slice, false, nil) and slice.dance then
		reported = true
		playingRemote:FireServer(slice.key, slice.pair ~= nil)
	elseif had then
		playingRemote:FireServer(nil, false)
	end
	refresh()
end

-- The server's call to play a half of the pair: the server already has this player's dance, so nothing is reported,
-- except when it cannot be played here.
local function replay(slice, mirror: boolean, sync: DancePlay.Sync?)
	randomOn = false
	reported = false
	if start(slice, mirror, sync) then
		reported = true
	else
		playingRemote:FireServer(nil, false)
	end
	refresh()
end

-- Random mode: play a random anim dance other than the current one (or keep the current one when it is the only
-- one), then pick again after RandomMin..RandomMax seconds.
local function randomPick()
	local choices = {}
	for _, slice in RANDOM do
		if slice ~= playing then
			table.insert(choices, slice)
		end
	end
	if #choices > 0 then
		pick(choices[rng:NextInteger(1, #choices)])
	end
	randomRound += 1
	local round = randomRound
	task.delay(rng:NextNumber(cfg("RandomMin"), cfg("RandomMax")), function()
		if randomOn and round == randomRound then
			randomPick()
		end
	end)
end

-- The speed slider, last in the head (it sets the player's SPEED_ATTRIBUTE, which a playing dance follows), then the
-- rule over the body. Smooth from SliderMin to SliderMax; in ECLIPSE, for a playing dance with a beat, it has a notch
-- per step the move offers (Kit.ClubLife.SliderSteps, DanceTempo.scales) and snaps to them, showing the step the dance
-- plays at: while untouched, the default notch (DancePlay's reading), re-shown as the dance changes and every
-- CheckInterval.
showSpeed = slider(head, "Speed", cfg("SliderMin"), cfg("SliderMax"), nil,
	player:GetAttribute(SPEED_ATTRIBUTE), function(v)
		player:SetAttribute(SPEED_ATTRIBUTE, v)
	end, function(v)
		return dance.reading(playing and nameOf(playing, mirrored), v)
	end)
gapBetween(head, true)

-- Input ----------------------------------------------------------------------------------------

for slice, entry in moveButtons do
	entry.button.Activated:Connect(function()
		if randomOn then
			-- picking a dance ends random mode; picking the one already playing keeps it on
			randomOn = false
			if playing == slice then
				refresh()
				return
			end
		end
		pick(slice)
	end)
end
for i, entry in tabButtons do
	entry.button.Activated:Connect(function()
		showTab(i)
	end)
end
-- the glowsticks toggle: the server's attribute lights it once it has them on or off
sticksButton.Activated:Connect(function()
	sticksRemote:FireServer(player:GetAttribute(STICKS) ~= true)
end)
player:GetAttributeChangedSignal(STICKS):Connect(refresh)
randomButton.Activated:Connect(function()
	if randomOn then
		stopDance()
	elseif randomButton.Active then
		randomOn = true
		randomPick()
		refresh()
	end
end)
-- the disc toggles its panel, and another disc's panel closes it
local edge = EdgeSlot.panel(player, kit("EdgeOpenAttribute"), PRESENCE, DISC, showPanel)
toggle.Activated:Connect(edge.toggle)

-- the pair (Emotes.server): it began, so the joiner (mirror) plays the partner half and the picker, already dancing,
-- is set to the start
local remoteStart = emotes:WaitForChild(emotes:GetAttribute("RemoteStart")) :: RemoteEvent
local remoteSolo = emotes:WaitForChild(emotes:GetAttribute("RemoteSolo")) :: RemoteEvent
local remoteStop = emotes:WaitForChild(emotes:GetAttribute("RemoteStop")) :: RemoteEvent
remoteStart.OnClientEvent:Connect(function(mirror: boolean, startedAt: number)
	if not PAIR then
		return
	end
	if mirror then
		replay(PAIR, true, { startedAt = startedAt })
	elseif playing == PAIR and track_ then
		if following then
			following.stop()
		end
		following = dance.follow(track_, PAIR.key, { startedAt = startedAt })
	end
end)
-- the other left: the partner half swaps to the first, from where it is; the first carries on under the slider again
remoteSolo.OnClientEvent:Connect(function()
	if not (PAIR and playing == PAIR and track_) then
		return
	end
	if mirrored then
		replay(PAIR, false, { position = track_.TimePosition })
	else
		if following then
			following.stop()
		end
		following = dance.follow(track_, PAIR.key, nil)
	end
end)
-- the server ended the dance
remoteStop.OnClientEvent:Connect(function()
	stopDance(true)
end)

-- Character ------------------------------------------------------------------------------------

local charConnections = {}
local function bind(character: Model)
	for _, c in charConnections do
		c:Disconnect()
	end
	table.clear(charConnections)
	stopDance()
	humanoid = character:WaitForChild("Humanoid") :: Humanoid
	animator = (humanoid :: Humanoid):WaitForChild("Animator") :: Animator
	table.insert(charConnections, (humanoid :: Humanoid).Seated:Connect(function(active)
		if active then
			stopDance()
		end
	end))
	table.insert(charConnections, (humanoid :: Humanoid).Died:Connect(function()
		stopDance()
	end))
	-- a jump leaves the pair (offering or paired): the stop reaches the server, which hands the partner Solo
	table.insert(charConnections, (humanoid :: Humanoid).StateChanged:Connect(function(_, new)
		if PAIR and playing == PAIR and new == Enum.HumanoidStateType.Jumping then
			stopDance()
		end
	end))
	-- the pair's JOIN prompt on this character is for the others
	local function hideOwn(inst: Instance)
		if inst:IsA("ProximityPrompt") and inst.Name == PAIR_PROMPT then
			inst.Style = Enum.ProximityPromptStyle.Custom
		end
	end
	for _, d in character:GetDescendants() do
		hideOwn(d)
	end
	table.insert(charConnections, character.DescendantAdded:Connect(hideOwn))
end

player.CharacterAdded:Connect(bind)
if player.Character then
	task.spawn(bind, player.Character)
end

-- The rim's breath -----------------------------------------------------------------------------

-- The club signal's owner: the ClubRig script in the Model named Rig (it streams in and out whole). The
-- rim glows like the halo's glow lines: the halo's GlowMin of full at no swell, full at full swell.
local clubRig: Instance? = nil
local function take(d: Instance)
	local m = d.Parent
	if d.Name == "ClubRig" and m and m:IsA("Model") and m.Name == "Rig" then
		clubRig = d
	end
end
for _, d in building:GetDescendants() do
	take(d)
end
building.DescendantAdded:Connect(take)

local breath: RBXScriptConnection? = nil
local function breathe(on: boolean)
	if breath then
		breath:Disconnect()
		breath = nil
	end
	rim.Transparency = 0
	if on then
		breath = RunService.Heartbeat:Connect(function()
			local s = clubRig
			if s and not s:IsDescendantOf(workspace) then
				clubRig, s = nil, nil
			end
			local rig = s and s.Parent
			local glowMin = s and s:GetAttribute("GlowMin")
			local swell = rig and rig:GetAttribute("Swell")
			rim.Transparency = (glowMin and swell) and (1 - glowMin) * (1 - swell) or 0
		end)
	end
end

-- Presence -------------------------------------------------------------------------------------

rescale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
panel:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
head:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
bodyList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(rescale)
EdgeSlot.watch(player, PRESENCE, rescale)
refresh()

-- in ECLIPSE (IN_CLUB): the tempo follows the music (DancePlay), the rim breathes and the shake slider shows
local function clubChanged()
	local here = inClub()
	breathe(here)
	shakeBox.Visible = here
end
player:GetAttributeChangedSignal(IN_CLUB):Connect(clubChanged)
clubChanged()
task.spawn(function()
	while true do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local here = root ~= nil and inside((root :: BasePart).Position)
		if here ~= inClub() then
			player:SetAttribute(IN_CLUB, here)
		end
		if showSpeed then
			showSpeed(player:GetAttribute(SPEED_ATTRIBUTE))
		end
		task.wait(cfg("CheckInterval"))
	end
end)
]==]; table.insert(ARGS, 5)
FILES[6] = [==[-- The day (phase 5d, a 24 h day in 20 minutes; docs/detail-notes/5d/time-of-day.md), on each client: from
-- ReplicatedStorage.SkySync (ServerScriptService.DalbitSky.Sky publishes it from Kit.Atmosphere) it works out where
-- the day stands and sets Lighting, its Atmosphere, Sky and SunRaysEffect locally, so nothing replicates and the
-- saved place stays at Golden.
--
-- Where the day stands: the server time since CycleStart, modulo the period (the Segments' seconds, which loop), or
-- HoldAt while a jump holds it. In a segment, every value is its `from` key's interpolated into its `to` key's by
-- how far the segment has run (numbers linearly, colours by Color3:Lerp; ClockTime with them, forward through
-- midnight, so it is the same as interpolating by ClockTime).
-- The floor: the camera's height gives a weight from 0 below LowerTop (the lower floor) to 1 above MainEye (the
-- main floor and outside); with no camera it is 1. ExposureCompensation runs from LowerExposure to the look's by
-- it, so the lower floor keeps its tuned exposure at every hour and the stair blends the two.
-- The moonrise and the moonset: the engine switches the moon's light on (and off) at once, at full strength,
-- somewhere in Moonrise's (Moonset's) early..late (ClockTimes), so Brightness is 0 across each bracket and eases
-- (smoothstep) back to the look's over `fade` either side of it. It goes by the ClockTime shown, so it holds under
-- every cue: a jump holds a key (never in a fade), and an ease through a bracket passes it softly.
-- Rain: the rain level (RainLevel, 0..1) times the floor's weight takes the look by Rain.Shift (added) and
-- Rain.Scale (multiplied at full rain), so a shower greys and dims the main floor and outside, never the club.
-- Interiors (Kit.Atmosphere.Interiors): the parts tagged Interiors.Tag are zones, each naming its entry in its
-- Interiors.Attribute. With the camera inside a zone's oriented box (the darkest entry where zones overlap; Interior
-- picks it), Ambient and OutdoorAmbient are multiplied by the entry's AmbientScale and its Exposure is added to
-- ExposureCompensation, on top of the look, the floor's exposure and the rain; Interior eases every change of zone
-- over Interiors.EaseS. A zone's CFrame is read every frame, so a zone on a lift cab rides with it.
-- Cues: when CueAt changes, the look eases from the one shown to the new one over Ease seconds (ClockTime the
-- shorter way round the day); a client that joins during an ease starts it from the look at CueFrom.
-- Each group of values is set on the instance of its name's class, the Lighting service or Lighting's first child
-- of that class; one that is missing is left alone. A property the rain changes that no key sets would rest at
-- the instance's own value, read before the first write.
-- It updates every UpdateInterval seconds, and every frame while an ease runs, the camera moves between the
-- floors or an interior's ease runs. SkySync's values are read again after any of its attributes changes.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.SkyCycle. Mirror of studio/sky/client/SkyCycle.client.luau in
-- the project folder.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local read = require(script.Parent:WaitForChild("SkyRead"))
local rainLevel = require(script.Parent:WaitForChild("RainLevel"))
local Interior = require(script.Parent:WaitForChild("Interior"))

local sync = ReplicatedStorage:WaitForChild("SkySync")

-- ---------------------------------------------------------------- the published values
local v -- SkySync's values
local segments, period, DAY
local function load()
	v = read(sync)
	-- the Segments in order (their Configurations are named by index), and the period, their whole length
	segments, period = {}, 0
	while v.Segments[tostring(#segments + 1)] do
		local seg = v.Segments[tostring(#segments + 1)]
		table.insert(segments, seg)
		period += seg.seconds
	end
	DAY = v.Sun.day
end
load()

local dirty = false
local function mark()
	dirty = true
end
sync.AttributeChanged:Connect(mark)
for _, d in sync:GetDescendants() do
	if d:IsA("Configuration") then
		d.AttributeChanged:Connect(mark)
	end
end

-- ---------------------------------------------------------------- looks
local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- a and b blended by k: tables entry by entry, colours by Lerp, numbers linearly
local function mix(a, b, k)
	if type(a) == "table" then
		local out = {}
		for name, x in a do
			out[name] = mix(x, b[name], k)
		end
		return out
	elseif type(a) == "number" then
		return a + (b - a) * k
	end
	return a:Lerp(b, k) -- a Color3, the only other kind of value
end

-- ClockTime a carried by k toward b: forward through midnight, or (nearer) the shorter way round; in 0..DAY
local function forward(a, b, k)
	return (a + (b - a) % DAY * k) % DAY
end
local function nearer(a, b, k)
	local d = (b - a) % DAY
	if d > DAY / 2 then
		d -= DAY
	end
	return (a + d * k) % DAY
end

-- the look t seconds into the cycle: a key's ClockTime and groups
local function lookAt(t)
	local keys = v.Keys
	local into = t
	for _, seg in segments do
		if into < seg.seconds then
			local a, b = keys[seg.from], keys[seg.to]
			local k = into / seg.seconds
			local look = mix(a, b, k)
			look.ClockTime = forward(a.ClockTime, b.ClockTime, k)
			return look
		end
		into -= seg.seconds
	end
	return table.clone(keys[segments[1].from]) -- the period's end is its start
end

-- ---------------------------------------------------------------- applying a look
local function target(group)
	if group == Lighting.ClassName then
		return Lighting
	end
	return Lighting:FindFirstChildOfClass(group)
end

-- instance -> property -> its own value, read before this script first writes it
local rest = setmetatable({}, { __mode = "k" })
local function restOf(inst, prop)
	local r = rest[inst]
	if not r then
		r = {}
		rest[inst] = r
	end
	if r[prop] == nil then
		r[prop] = inst[prop]
	end
	return r[prop]
end

-- take out's values (group -> property -> value) by `changes` (group -> property -> change) with how(value,
-- change), from the instance's rest value where the look has none
local function each(out, changes, how)
	for group, props in changes do
		local inst = target(group)
		if inst then
			local values = out[group] or {}
			out[group] = values
			for prop, change in props do
				local base = values[prop]
				if base == nil then
					base = restOf(inst, prop)
				end
				values[prop] = how(base, change)
			end
		end
	end
end

-- base multiplied by f: a number, or a Color3 channel by channel (Color3 has no arithmetic)
local function scaled(base, f)
	if type(base) == "number" then
		return base * f
	end
	return Color3.new(base.R * f, base.G * f, base.B * f)
end

-- the look shown with the floor's weight w, the rain level r and the interior's ambient scale and exposure step
local function apply(look, w, r, scale, exposure)
	-- the look's groups, copied so the published tables are never written
	local out = {}
	for group, props in look do
		if type(props) == "table" then
			out[group] = table.clone(props)
		end
	end
	local rain = v.Rain
	if rain and r * w > 0 then
		local k = r * w
		each(out, rain.Shift, function(base, d)
			return base + d * k
		end)
		each(out, rain.Scale, function(base, s)
			return scaled(base, 1 + (s - 1) * k)
		end)
	end
	-- the interior: both ambients scaled (Ambient from its own value, as no key sets it)
	each(out, { [Lighting.ClassName] = { Ambient = scale, OutdoorAmbient = scale } }, scaled)
	local l = out[Lighting.ClassName]
	l.ExposureCompensation = mix(v.LowerExposure, l.ExposureCompensation, w) + exposure
	-- the moonrise and the moonset: the light's strength 0 across each switch, eased to and from it over `fade`
	local c = look.ClockTime
	for _, moon in { v.Moonrise, v.Moonset } do
		l.Brightness *= smooth(math.max(moon.early - c, c - moon.late, 0) / moon.fade)
	end
	Lighting.ClockTime = look.ClockTime
	for group, props in out do
		local inst = target(group)
		if inst then
			for prop, value in props do
				if prop == "StarCount" then
					value = math.round(value) -- an integer property: whole stars
				end
				inst[prop] = value
			end
		end
	end
end

-- 0 on the lower floor to 1 on the main floor and outside, by the camera's height
local function floorWeight()
	local camera = workspace.CurrentCamera
	if not camera then
		return 1 -- no camera: the main floor's look
	end
	local lo, hi = v.LowerTop, v.MainEye
	return math.clamp((camera.CFrame.Position.Y - lo) / (hi - lo), 0, 1)
end

-- ---------------------------------------------------------------- the interior zones
local zones = {} -- the tagged zone parts, as a set
local function addZone(part)
	if part:IsA("BasePart") then
		zones[part] = true
	end
end
local zoneTag = v.Interiors.Tag
for _, part in CollectionService:GetTagged(zoneTag) do
	addZone(part)
end
CollectionService:GetInstanceAddedSignal(zoneTag):Connect(addZone)
CollectionService:GetInstanceRemovedSignal(zoneTag):Connect(function(part)
	zones[part] = nil
end)

-- the entry of the darkest zone holding the camera, or nil
local function interiorEntry()
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local I = v.Interiors
	local list = {}
	for part in zones do
		local cf = part.CFrame
		table.insert(list, { pos = cf.Position, x = cf.XVector, y = cf.YVector, z = cf.ZVector, size = part.Size,
			name = part:GetAttribute(I.Attribute) })
	end
	return Interior.pick(camera.CFrame.Position, list, I.Entries)
end
local inside = Interior.new()

-- ---------------------------------------------------------------- the update
local shown = nil -- the look last applied, before the floor's weight
local easeAt, easeFrom = nil, nil -- the CueAt being eased from, and the look the ease starts at
local lastAt, lastW = -math.huge, nil
local lastScale, lastExposure = nil, nil

RunService.Heartbeat:Connect(function(dt)
	if dirty then
		dirty = false
		load()
	end
	local now = workspace:GetServerTimeNow()
	local hold = v.HoldAt
	local t = if type(hold) == "number" then hold else (now - v.CycleStart) % period
	-- an ease toward the look of the latest cue
	local k = nil
	local cueAt = v.CueAt
	if type(cueAt) == "number" then
		if cueAt ~= easeAt then
			easeAt = cueAt
			easeFrom = shown or lookAt(v.CueFrom)
		end
		local f = (now - cueAt) / v.Ease
		if f < 1 then
			k = smooth(f)
		end
	end
	local w = floorWeight()
	local scale, exposure = Interior.step(inside, interiorEntry(), dt, v.Interiors.EaseS)
	if k or w ~= lastW or scale ~= lastScale or exposure ~= lastExposure or os.clock() - lastAt >= v.UpdateInterval then
		local look = lookAt(t)
		if k then
			local clock = nearer(easeFrom.ClockTime, look.ClockTime, k)
			look = mix(easeFrom, look, k)
			look.ClockTime = clock
		end
		apply(look, w, rainLevel(sync, now), scale, exposure)
		shown, lastW, lastAt = look, w, os.clock()
		lastScale, lastExposure = scale, exposure
	end
end)
]==]; table.insert(ARGS, 6)
FILES[7] = [==[-- The staff's sky panel (phase 5d; docs/detail-notes/5d/time-of-day.md sections 7 and 9): a disc that opens a
-- panel of chips cueing the sky and the rain, shown only while the local player's staff attribute
-- (Kit.Atmosphere.Staff.attribute) is true, which ServerScriptService.DalbitSky.Sky sets for the place's owner and the
-- members of the staff community. Nothing is built for anyone else. The server checks every request again; this
-- panel only asks.
-- The heading STAFF (the Panel's Title) alone, then one list that scrolls when the screen is short: TIME, the jumps in
-- the day's order (Kit.Atmosphere.Jumps: Sunrise, Noon, Golden, Sunset, Blue, Night, three to a row: go to that time
-- and hold it), then Cycle across the full row (the automatic day on the shared clock); RAIN, On, Off and Auto in one
-- row; the staff tools (phase 5q): MUSIC HALL, MUSIC HWA and MUSIC ECLIPSE (Kit.Sound.Staff), each SKIP and PAUSE
-- (RESUME, lit, while paused) and a chip per track of the zone's list in force, the playing one lit; CROWD, one
-- choice in one row: LOW, NORMAL, BUSY and EVENT, one lit (EVENT while the event mode is on, else the level in force;
-- a level while the event is on ends it first, on the server); BANNER, a text box and SEND; then TELEPORT, a chip per
-- lift floor lowest first (the Panel's Teleports, labelled by its TeleportLabels: the key and the English name, as the
-- lift HUD shows them: "181 SKY GARDEN"), three to a row. A chip fires SkySync's RemoteEvent
-- Request (Kit.Atmosphere.Staff.remote) with ("Cue", its cue), ("RainCue", its cue), ("Music", "<zone> <verb>" or
-- "<zone> Pick <key>"), ("Crowd", its level), ("Event", On), ("Banner", the box's text) or ("Teleport", its
-- floor key). The chip of what is in force is lit (SkySync's Cue, RainCue and Event; ReplicatedStorage.SoundSync's
-- Track_<zone> and Paused_<zone>; the crowd level's Configuration, Kit.Npc.Crowd), and the headings show it on their
-- right (TIME: the held key's name, or CYCLE; a music zone: PAUSED; CROWD: BUSY, EVENT and so on); all follow the
-- state, never the tap. Teleport, SKIP and SEND chips light for nothing. Every word is English (docs/ops/rules.md,
-- "Screen UI") and goes through ReplicatedStorage.DalbitPlayer.HudText: LabelFont, capitals (a track's title and the
-- banner box's typed words keep their own case), a text role.
-- The teleport's fade: the server fires Request back with ("Fade", "Out") once it takes a teleport (from a chip or
-- /tp in chat) and ("Fade", "In") once the character stands on the new floor; a full-screen black sheet in its own
-- ScreenGui (TeleportFade, over the whole screen and above the panel) fades in over the Panel's TeleportFadeOut and
-- out over its TeleportFadeIn.
-- Look: the house UI kit's (ReplicatedStorage.DalbitDisplay, Kit.Display): a black-glass disc with a ring (its label
-- Kit.Atmosphere.Panel.Title, the panel's first heading too), lit while the panel is open; a black-glass panel with a
-- faint LED edge and LED rules; headings Primary with what is in force Secondary on their right; flush black-glass
-- pill chips with thin rings, the cue in force lit (its ring RingLit, its label Primary), the rest at rest (the ring
-- Ring, the label Secondary). Its spacing and UIScale by viewport height are Kit.Display's spacing system, its fade the
-- dance HUD's, published with the chips' order and the jumps' columns in SkySync's Panel Configuration
-- (Kit.Atmosphere.Panel); the other sky cues share one row, as do the rain cues and the crowd row; the teleports fill
-- KeyColumns to a row, a music zone's SKIP and PAUSE two to a row, and its tracks and SEND one. The panel is as wide as its widest set,
-- each chip there as wide as that set's longest label plus ChipPaddingX each side, and every row's chips are a
-- column's width (rows are horizontal lists, which never wrap). The list stands as tall as its content, at most the
-- Panel's MaxHeight of the screen and never past the screen's top or bottom ScreenMargin clear of them, and scrolls
-- beyond that.
-- Placement: on the right edge (clear of the thumbstick and the jump button), at its place in Kit.Display.EdgeButtons
-- (the Panel's EdgeName), from ReplicatedStorage.DalbitPlayer.EdgeSlot as every edge disc is placed; its panel opens to
-- its left, centred on it as far as the screen's margins allow, as the dance panel does on the dance disc. It shows
-- everywhere.
-- The GUI is built in code (ResetOnSpawn false). Mirror of studio/sky/client/SkyPanel.client.luau in the project folder;
-- Rojo maps it to ReplicatedStorage.DalbitSky.SkyPanel (a Script, RunContext Client).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local sync = ReplicatedStorage:WaitForChild("SkySync")
local panelCfg = sync:WaitForChild("Panel")
local function cfg(name: string): any
	return panelCfg:GetAttribute(name)
end
local STAFF: string = cfg("StaffAttribute") -- Kit.Atmosphere.Staff.attribute

-- nothing until this player is staff
while player:GetAttribute(STAFF) ~= true do
	player:GetAttributeChangedSignal(STAFF):Wait()
end

local look = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local remote = sync:WaitForChild(cfg("Remote"))
local function kit(name: string): any
	return look:GetAttribute(name)
end

-- the chips: the cues' own names, in the Panel's orders
local KEYS = string.split(panelCfg:GetAttribute("Keys"), ",")
local CUES = string.split(panelCfg:GetAttribute("Cues"), ",")
local RAIN_CUES = string.split(panelCfg:GetAttribute("RainCues"), ",")
local TELEPORTS = string.split(panelCfg:GetAttribute("Teleports"), ",") -- floor keys
local TELEPORT_LABELS = string.split(panelCfg:GetAttribute("TeleportLabels"), ",") -- their chips' labels, in order
local TITLE: string = panelCfg:GetAttribute("Title") -- the disc's label and the first heading
-- the staff tools (Kit.Sound.Staff, Kit.Atmosphere.Event and Banner, Kit.Npc.Crowd, published on the Panel)
local MUSIC_ZONES = string.split(cfg("MusicZones"), ",")
local MUSIC_LABELS = string.split(cfg("MusicLabels"), ",")
local TITLES = panelCfg:WaitForChild("TrackTitles") -- each track's pick chip label, by key
local SKIP: string, PAUSE: string, RESUME: string, PICK: string =
	cfg("MusicSkip"), cfg("MusicPause"), cfg("MusicResume"), cfg("MusicPick")
local CROWD_LEVELS = string.split(cfg("CrowdLevels"), ",")
local EVENT_ON: string = cfg("EventOn")
local LOCK: string, LOCK_REASON: string = cfg("LockAttribute"), cfg("LockReason") -- an automatic event night's lock
local CrowdRow = require(script.Parent:WaitForChild("CrowdRow"))
local BANNER_MAX: number = cfg("BannerMax")
-- the words of the tools' own chips and box
local EVENT_CHIP, SEND_CHIP, BANNER_HINT, PAUSED = "Event", "Send", "Message for everyone", "Paused"
local maxShare: number = panelCfg:GetAttribute("MaxHeight")

local glass, glassAlpha = kit("Glass"), kit("GlassTransparency")
local ringColor, ringAlpha, ringLit = kit("Ring"), kit("RingTransparency"), kit("RingLit")
local edgeColor, edgeAlpha = kit("GlassEdge"), kit("GlassEdgeTransparency")
local stroke: number = kit("RingWidth")
local margin: number, buttonSize: number, buttonGap: number = cfg("ScreenMargin"), cfg("ButtonSize"), cfg("ButtonGap")
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local chipH: number, chipPadX: number = cfg("ChipHeight"), cfg("ChipPaddingX")
local labelH: number = cfg("LabelHeight")
local fade = TweenInfo.new(cfg("FadeTime"), Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local HudText = require(ReplicatedStorage:WaitForChild("DalbitPlayer"):WaitForChild("HudText")) -- every word
local ROUND = UDim.new(0.5, 0) -- a full round: discs and pills
-- The disc's place among the right-edge discs (EdgeSlot), in the GUI's own units (the scale 1 under the UIScale),
-- among the discs present by Kit.Display.EdgePresence.
local EdgeSlot = require(ReplicatedStorage:WaitForChild("DalbitPlayer"):WaitForChild("EdgeSlot"))
local EDGE: string, DISC: string, PRESENCE: string = kit("EdgeButtons"), cfg("EdgeName"), kit("EdgePresence")
local SPACING = { ScreenMargin = margin, ButtonSize = buttonSize, ButtonGap = buttonGap, RowGap = rowGap }

-- GUI ------------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "SkyPanel"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.Parent = player:WaitForChild("PlayerGui")

local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

local function corner(inst, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

-- A line round inst's border, RingWidth wide: a ring at rest (Ring) or a panel's edge (GlassEdge).
local function hairline(inst, color: Color3, transparency: number)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = stroke
	s.Transparency = transparency
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- A heading-sized label (LabelTextSize) in `role`, `size` its box.
local function label(parent, text: string, size, role: string)
	local l = HudText.new("TextLabel", parent, { text = text, size = "Label", role = role })
	l.Size = size
	return l
end

-- A pill: a flush black-glass button with its ring at rest, its label at rest (Secondary), ChipPaddingX clear of each
-- end; `keep` a HudText.Keep reason for a label in its own case.
local function pill(parent, text: string, keep: string?)
	local b = HudText.new("TextButton", nil, { text = text, role = "Secondary", keep = keep })
	b.BackgroundColor3 = kit("Button")
	b.BackgroundTransparency = kit("ButtonTransparency")
	b.BorderSizePixel = 0
	corner(b, ROUND)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	pad.Parent = b
	b.Parent = parent
	return b, hairline(b, ringColor, ringAlpha)
end

local function tween(inst, goal)
	TweenService:Create(inst, fade, goal):Play()
end

-- The disc: the dance disc's form at its EdgeSlot place (set by rescale), in black glass. Its label is the panel's
-- first heading (TITLE) in the heading's style, one line, in full Led; its ring lights while the panel is open.
local toggle = HudText.new("TextButton", nil)
toggle.Size = UDim2.fromOffset(buttonSize, buttonSize)
toggle.AnchorPoint = Vector2.new(1, 0.5)
toggle.BackgroundColor3 = glass
toggle.BackgroundTransparency = glassAlpha
toggle.BorderSizePixel = 0
corner(toggle, ROUND)
toggle.Parent = gui
local rim = hairline(toggle, ringColor, ringAlpha)
label(toggle, TITLE, UDim2.fromScale(1, 1), "Primary")

-- Each set's columns: the jumps and the teleports KeyColumns to a row; the other sky cues one row, as the rain cues.
local keyCols: number = panelCfg:GetAttribute("KeyColumns")
local cueCols, rainCols = #CUES, #RAIN_CUES
-- The panel's content width: the widest set, each its columns of chips as wide as its longest label at ChipTextSize
-- plus ChipPaddingX each side (rounded up to the Unit), RowGap between. The crowd row's segments are the levels and
-- EVENT.
local fineStep: number = cfg("Unit")
local contentW = 0
local crowdSegments = table.clone(CROWD_LEVELS)
table.insert(crowdSegments, EVENT_CHIP)
local titleList = {}
for _, title in TITLES:GetAttributes() do
	table.insert(titleList, title)
end
for _, set in {
	{ KEYS, keyCols }, { CUES, cueCols }, { RAIN_CUES, rainCols }, { TELEPORT_LABELS, keyCols },
	{ { SKIP, PAUSE, RESUME }, 2 }, { titleList, 1 }, { crowdSegments, #crowdSegments }, { { SEND_CHIP, LOCK_REASON }, 1 },
} do
	local labels, columns = set[1], set[2]
	local chipW = 0
	for _, text in labels do
		chipW = math.max(chipW, HudText.width(text, "Chip"))
	end
	chipW = math.ceil((chipW + chipPadX * 2) / fineStep) * fineStep
	contentW = math.max(contentW, chipW * columns + rowGap * (columns - 1))
end

-- The panel: a CanvasGroup (so it fades whole) holding the glass sheet, inset by the hairline's thickness;
-- left of the disc and centred on it as far as the screen's margins allow.
local panel = Instance.new("CanvasGroup")
panel.Size = UDim2.fromOffset(contentW + (panelPad + stroke) * 2, 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.AnchorPoint = Vector2.new(1, 0.5)
panel.BackgroundTransparency = 1
panel.Visible = false
panel.Parent = gui
local inset = Instance.new("UIPadding")
inset.PaddingLeft, inset.PaddingRight = UDim.new(0, stroke), UDim.new(0, stroke)
inset.PaddingTop, inset.PaddingBottom = UDim.new(0, stroke), UDim.new(0, stroke)
inset.Parent = panel

local sheet = Instance.new("Frame")
sheet.Size = UDim2.fromScale(1, 0)
sheet.AutomaticSize = Enum.AutomaticSize.Y
sheet.BackgroundColor3 = glass
sheet.BackgroundTransparency = glassAlpha
sheet.BorderSizePixel = 0
corner(sheet, UDim.new(0, cfg("CornerRadius")))
hairline(sheet, edgeColor, edgeAlpha)
sheet.Parent = panel
local sheetPad = Instance.new("UIPadding")
sheetPad.PaddingLeft, sheetPad.PaddingRight = UDim.new(0, panelPad), UDim.new(0, panelPad)
sheetPad.PaddingTop, sheetPad.PaddingBottom = UDim.new(0, panelPad), UDim.new(0, panelPad)
sheetPad.Parent = sheet
local sheetList = Instance.new("UIListLayout")
sheetList.SortOrder = Enum.SortOrder.LayoutOrder
sheetList.Parent = sheet

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- A section of `parent` (the sheet or the list): its rows stacked RowGap apart, its height following them.
local function section(parent)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, rowGap)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = f
	return f
end

-- The SectionGap between two sections of `parent`, with an edge line across its middle.
local function rule(parent)
	local g = Instance.new("Frame")
	g.BackgroundTransparency = 1
	g.Size = UDim2.new(1, 0, 0, sectionGap)
	g.LayoutOrder = nextOrder()
	g.Parent = parent
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0, 0.5)
	r.Position = UDim2.fromScale(0, 0.5)
	r.Size = UDim2.new(1, 0, 0, stroke)
	r.BackgroundColor3 = edgeColor
	r.BackgroundTransparency = edgeAlpha
	r.BorderSizePixel = 0
	r.Parent = g
end

-- A heading row: the left label (Primary), with a quieter one on the right (Secondary) when `right` is given
-- (returned): what is in force.
local function row(parent, left: string, right: string?)
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, labelH)
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	local l = label(f, left, UDim2.fromScale(0.5, 1), "Primary")
	l.TextXAlignment = Enum.TextXAlignment.Left
	if right == nil then
		return nil
	end
	local r = label(f, right, UDim2.fromScale(0.5, 1), "Secondary")
	r.Position = UDim2.fromScale(0.5, 0)
	r.TextXAlignment = Enum.TextXAlignment.Right
	return r
end

-- A row of chips in `parent`: a horizontal list, chipH tall.
local function chipRow(parent)
	local line = Instance.new("Frame")
	line.BackgroundTransparency = 1
	line.Size = UDim2.new(1, 0, 0, chipH)
	line.LayoutOrder = nextOrder()
	line.Parent = parent
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, rowGap)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = line
	return line
end

-- Rows of chips in `parent`, `columns` to a row. Each row is a horizontal list, which never wraps (a grid layout
-- whose cells fill its width exactly may put one fewer on a row), and each chip is (content width less the RowGaps)
-- / columns wide, so every full row fills the content width. Each chip shows its label (labels[i], else the cue) and
-- asks for (attribute, its cue), or, when `attribute` is a function, for what it returns for the cue (nothing when it
-- returns nil). Returns the chips by cue.
local function chips(parent, cues: { string }, columns: number, attribute: string | (string) -> (string, string),
	labels: { string }?)
	local cellW = (contentW - rowGap * (columns - 1)) / columns
	local out = {}
	local line = nil
	for i, cue in cues do
		if (i - 1) % columns == 0 then
			line = chipRow(parent)
		end
		local b, s = pill(line, if labels then labels[i] else cue)
		b.Size = UDim2.fromOffset(cellW, chipH)
		b.LayoutOrder = i
		b.Activated:Connect(function()
			if type(attribute) == "function" then
				local name, value = attribute(cue)
				if name then
					remote:FireServer(name, value)
				end
			else
				remote:FireServer(attribute, cue)
			end
		end)
		out[cue] = { button = b, stroke = s }
	end
	return out
end

row(section(sheet), TITLE)
rule(sheet)

-- The list: TIME, RAIN, the staff tools and TELEPORT in one ScrollingFrame, its canvas as tall as they are. Its scroll bar, Unit wide,
-- stands in the sheet's right padding (the frame reaches that far past the content width), so the chips keep the
-- content width whether it shows or not. The frame clips what it holds, and a chip's hairline is drawn outside the
-- chip, so the frame reaches clip px past the content on every side (into the sheet's padding) and pads it back in:
-- the hairline's thickness, whole pixels, and one more for its antialiased edge. The sheet's list layout places
-- `holder` (the content's width), and the frame stands in it clip px to the left.
local barW = fineStep
local clip = math.ceil(stroke) + 1
local list = Instance.new("ScrollingFrame")
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.VerticalScrollBarInset = Enum.ScrollBarInset.Always
list.ScrollBarThickness = barW
list.ScrollBarImageColor3 = ringColor
list.ScrollBarImageTransparency = ringAlpha
list.Position = UDim2.fromOffset(-clip, 0)
local holder = Instance.new("Frame")
holder.BackgroundTransparency = 1
holder.LayoutOrder = nextOrder()
holder.Parent = sheet
list.Parent = holder
local listPad = Instance.new("UIPadding")
listPad.PaddingLeft, listPad.PaddingRight = UDim.new(0, clip), UDim.new(0, clip)
listPad.PaddingTop, listPad.PaddingBottom = UDim.new(0, clip), UDim.new(0, clip)
listPad.Parent = list
local listLayout = Instance.new("UIListLayout")
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = list

local timeBox = section(list)
local timeNow = row(timeBox, "Time", "")
local skyChips = chips(timeBox, KEYS, keyCols, "Cue")
for cue, chip in chips(timeBox, CUES, cueCols, "Cue") do
	skyChips[cue] = chip
end
rule(list)
local rainBox = section(list)
local rainNow = row(rainBox, "Rain", "")
local rainChips = chips(rainBox, RAIN_CUES, rainCols, "RainCue")
rule(list)

-- MUSIC: a section per staff zone (Kit.Sound.Staff), its heading the zone's label with PAUSED on the right while it
-- is paused; SKIP and PAUSE (RESUME while paused, lit) in one row; then a chip per track of the zone's list in force
-- (ReplicatedStorage.SoundSync's List_<zone>, rebuilt as it changes: the event mode swaps it), one to a row, the
-- playing one (Track_<zone>) lit. Each asks for ("Music", "<zone> <verb>"), a pick ("Music", "<zone> Pick <key>").
local musicRows = {}
for i, zone in MUSIC_ZONES do
	local box = section(list)
	local m = { picks = {} }
	m.now = row(box, "Music " .. MUSIC_LABELS[i], "")
	local line = chipRow(box)
	local cellW = (contentW - rowGap) / 2
	local skip = pill(line, SKIP)
	skip.Size = UDim2.fromOffset(cellW, chipH)
	skip.Activated:Connect(function()
		remote:FireServer("Music", zone .. " " .. SKIP)
	end)
	local hold, holdRing = pill(line, PAUSE)
	hold.Size = UDim2.fromOffset(cellW, chipH)
	hold.LayoutOrder = 1
	m.hold = { button = hold, stroke = holdRing }
	hold.Activated:Connect(function()
		remote:FireServer("Music", zone .. " " .. (if m.paused then RESUME else PAUSE))
	end)
	m.pickBox = section(box)
	musicRows[zone] = m
	rule(list)
end

-- CROWD: one choice in one row, the crowd levels and EVENT. A level asks for ("Crowd", it), which ends the event mode
-- first while it is on (the server's StaffRules.crowd); EVENT asks for ("Event", On): the night, the party music and
-- the full club. One segment is lit: EVENT while the event mode is on (SkySync's Event), else the level in force
-- (Kit.Npc.Crowd's Level), and the heading names it on the right (CrowdRow.state). While SkySync's lock is true (an
-- automatic event night, which staff can't end) EVENT is lit, the levels are Disabled and take no press, and the
-- lock's reason stands under the heading in the Disabled role.
local crowdBox = section(list)
local crowdNow = row(crowdBox, "Crowd", "")
local crowdReason = label(crowdBox, LOCK_REASON, UDim2.new(1, 0, 0, labelH), "Disabled")
crowdReason.TextXAlignment = Enum.TextXAlignment.Left
crowdReason.LayoutOrder = nextOrder()
crowdReason.Visible = false
local crowdOpen = {} -- each segment: whether it takes a press now
local crowdChips = chips(crowdBox, crowdSegments, #crowdSegments, function(segment: string)
	if not crowdOpen[segment] then
		return nil
	end
	if segment == EVENT_CHIP then
		return "Event", EVENT_ON
	end
	return "Crowd", segment
end)
rule(list)

-- BANNER: a black-glass box with its ring, for at most BannerMax characters, and SEND below it; SEND or Enter asks
-- for ("Banner", the text) and clears the box (the server filters it and shows it to everyone)
local bannerBox = section(list)
row(bannerBox, "Banner")
local box = HudText.new("TextBox", nil, { keep = HudText.Keep.Typed }) -- the staff's own words, in their case
box.Size = UDim2.fromOffset(contentW, chipH)
box.LayoutOrder = nextOrder()
box.BackgroundColor3 = kit("Button")
box.BackgroundTransparency = kit("ButtonTransparency")
box.BorderSizePixel = 0
HudText.placeholder(box, BANNER_HINT)
box.ClearTextOnFocus = false
box.TextXAlignment = Enum.TextXAlignment.Left
box.TextTruncate = Enum.TextTruncate.AtEnd
corner(box, ROUND)
do
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	pad.Parent = box
end
hairline(box, ringColor, ringAlpha)
box.Parent = bannerBox
box:GetPropertyChangedSignal("Text"):Connect(function()
	local n = utf8.len(box.Text)
	if n and n > BANNER_MAX then
		HudText.text(box, string.sub(box.Text, 1, (utf8.offset(box.Text, BANNER_MAX + 1) :: number) - 1))
	end
end)
local function sendBanner()
	if string.match(box.Text, "%S") then
		remote:FireServer("Banner", box.Text)
		HudText.text(box, "")
	end
end
box.FocusLost:Connect(function(enter)
	if enter then
		sendBanner()
	end
end)
do
	local line = chipRow(bannerBox)
	local send = pill(line, SEND_CHIP)
	send.Size = UDim2.fromOffset(contentW, chipH)
	send.Activated:Connect(sendBanner)
end
rule(list)

local teleportBox = section(list)
row(teleportBox, "Teleport")
chips(teleportBox, TELEPORTS, keyCols, "Teleport", TELEPORT_LABELS)

-- The panel round the list: the hairline inset and PanelPadding top and bottom, the heading and its rule.
local chrome = (stroke + panelPad) * 2 + labelH + sectionGap
-- The UIScale by the viewport's height, and the list's height: its content's, at most MaxHeight of the screen less
-- the chrome, and at most the screen less ScreenMargin over and under the panel. The disc stands where EdgeSlot puts
-- it on this screen; the panel beside it, centred on it, moved to stay ScreenMargin inside the screen's top and
-- bottom. All in the GUI's own units (screen pixels over the scale).
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = camera and camera.ViewportSize.Y or cfg("ReferenceHeight")
	uiScale.Scale = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
	local screenH = gui.AbsoluteSize.Y / uiScale.Scale
	local slot = EdgeSlot.place(EDGE, DISC, EdgeSlot.shown(player, PRESENCE), screenH, 1, SPACING) :: EdgeSlot.Slot
	toggle.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	local panelMax = math.min(maxShare * screenH, screenH - 2 * margin)
	local contentH = listLayout.AbsoluteContentSize.Y / uiScale.Scale + clip * 2
	local h = math.max(0, math.min(contentH, panelMax - chrome))
	holder.Size = UDim2.new(1, 0, 0, h)
	list.Size = UDim2.new(1, barW + clip * 2, 0, h)
	local room = math.max(0, screenH / 2 - margin - (h + chrome) / 2) -- how far the panel's centre may stand off
	                                                                  -- the middle
	panel.Position = UDim2.new(1, -(slot.inset + slot.size + buttonGap), 0.5, -math.clamp(slot.rise, -room, room))
end
listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(rescale)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
EdgeSlot.watch(player, PRESENCE, rescale)

-- The teleport's fade: a black sheet over the whole screen, above the panel, clear until the server fires it.
local fadeGui = Instance.new("ScreenGui")
fadeGui.Name = "TeleportFade"
fadeGui.ResetOnSpawn = false
fadeGui.IgnoreGuiInset = true
fadeGui.DisplayOrder = gui.DisplayOrder + 1
fadeGui.Parent = gui.Parent
local black = Instance.new("Frame")
black.Size = UDim2.fromScale(1, 1)
black.BackgroundColor3 = Color3.new() -- black
black.BackgroundTransparency = 1
black.BorderSizePixel = 0
black.Parent = fadeGui
local fadeTime = { Out = panelCfg:GetAttribute("TeleportFadeOut"), In = panelCfg:GetAttribute("TeleportFadeIn") }
remote.OnClientEvent:Connect(function(verb, way)
	if verb == "Fade" and fadeTime[way] then
		TweenService:Create(black, TweenInfo.new(fadeTime[way], Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundTransparency = if way == "Out" then 0 else 1,
		}):Play()
	end
end)

-- State ----------------------------------------------------------------------------------------

-- Lit (the ring RingLit, the label Primary) or at rest (the ring Ring, the label Secondary) look for a pill.
local function pillState(chip, active: boolean)
	tween(chip.stroke, { Color = if active then ringLit else ringColor, Transparency = if active then 0 else ringAlpha })
	HudText.role(chip.button, if active then "Primary" else "Secondary", fade)
end

-- the playlists' state (ReplicatedStorage.SoundSync, the server's Playlists) and the crowd level's Configuration,
-- once each is here
local soundSync: Instance? = nil
local crowdCfg: Instance? = nil
local CROWD_ATTRIBUTE: string = cfg("CrowdAttribute")

-- the zone's pick chips, from its list in force
local function buildPicks(zone: string)
	local m = musicRows[zone]
	for _, chip in m.picks do
		chip.button.Parent:Destroy()
	end
	m.picks = {}
	local keys = soundSync and soundSync:GetAttribute("List_" .. zone)
	if type(keys) ~= "string" or keys == "" then
		return
	end
	for _, key in string.split(keys, ",") do
		local line = chipRow(m.pickBox)
		local b, ring = pill(line, TITLES:GetAttribute(key) or key, HudText.Keep.Track) -- a track's title, its own case
		b.Size = UDim2.fromOffset(contentW, chipH)
		b.Activated:Connect(function()
			remote:FireServer("Music", zone .. " " .. PICK .. " " .. key)
		end)
		m.picks[key] = { button = b, stroke = ring }
	end
end

-- light the chips of the cues in force and show them on the headings
local function refresh()
	local cue, rainCue = sync:GetAttribute("Cue"), sync:GetAttribute("RainCue")
	for c, chip in skyChips do
		pillState(chip, c == cue)
	end
	for c, chip in rainChips do
		pillState(chip, c == rainCue)
	end
	HudText.text(timeNow, tostring(cue or ""))
	HudText.text(rainNow, tostring(rainCue or ""))
	for zone, m in musicRows do
		m.paused = soundSync ~= nil and soundSync:GetAttribute("Paused_" .. zone) == true
		local track = soundSync and soundSync:GetAttribute("Track_" .. zone)
		HudText.text(m.now, if m.paused then PAUSED else "")
		HudText.text(m.hold.button, if m.paused then RESUME else PAUSE)
		pillState(m.hold, m.paused)
		for key, chip in m.picks do
			pillState(chip, key == track)
		end
	end
	-- the crowd row (CrowdRow.state): its one lit segment, each segment's role and whether it takes a press, the reason
	local crowd = CrowdRow.state(CROWD_LEVELS, EVENT_CHIP, crowdCfg and crowdCfg:GetAttribute(CROWD_ATTRIBUTE),
		sync:GetAttribute("Event") == true, sync:GetAttribute(LOCK) == true)
	for c, chip in crowdChips do
		pillState(chip, c == crowd.lit)
		HudText.role(chip.button, crowd.roles[c], fade)
		chip.button.Interactable = crowd.open[c]
		crowdOpen[c] = crowd.open[c]
	end
	crowdReason.Visible = crowd.reason
	HudText.text(crowdNow, tostring(crowd.lit or ""))
	rim.Color = if panel.Visible then ringLit else ringColor
	rim.Transparency = if panel.Visible then 0 else ringAlpha
end
sync:GetAttributeChangedSignal("Cue"):Connect(refresh)
sync:GetAttributeChangedSignal("RainCue"):Connect(refresh)
sync:GetAttributeChangedSignal("Event"):Connect(refresh)
sync:GetAttributeChangedSignal(LOCK):Connect(refresh)
task.spawn(function()
	soundSync = ReplicatedStorage:WaitForChild("SoundSync")
	for _, zone in MUSIC_ZONES do
		buildPicks(zone)
	end
	soundSync.AttributeChanged:Connect(function(name)
		for _, zone in MUSIC_ZONES do
			if name == "List_" .. zone then
				buildPicks(zone)
			end
		end
		refresh()
	end)
	refresh()
end)
task.spawn(function()
	crowdCfg = ReplicatedStorage:WaitForChild(cfg("CrowdFolder")):WaitForChild(cfg("CrowdName"))
	crowdCfg:GetAttributeChangedSignal(CROWD_ATTRIBUTE):Connect(refresh)
	refresh()
end)

local function showPanel(show: boolean)
	if show then
		panel.GroupTransparency = 1
		panel.Visible = true
		tween(panel, { GroupTransparency = 0 })
	else
		panel.Visible = false
	end
	refresh()
end
-- the one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it
local edge = EdgeSlot.panel(player, kit("EdgeOpenAttribute"), PRESENCE, DISC, showPanel)
toggle.Activated:Connect(edge.toggle)

-- Presence -------------------------------------------------------------------------------------

rescale()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end
-- shown while this player is staff; closed if they stop being
local function present()
	gui.Enabled = player:GetAttribute(STAFF) == true
	if not gui.Enabled then
		edge.close()
	end
end
player:GetAttributeChangedSignal(STAFF):Connect(present)
present()
refresh()
]==]; table.insert(ARGS, 7)
FILES[8] = [==[-- The staff's announcement banner (phase 5q, brief 18 §1 item 3; README section 15), on every client: when SkySync's
-- BannerAt changes (ServerScriptService.DalbitSky.Sky sets it with BannerText, the staff's message filtered for
-- broadcast), an LED strip at the top centre shows BannerText, fades in over the Banner Configuration's Fade, holds for
-- its Hold and fades out over Fade. A player who joins while one is up sees it for the time it has left; a new message
-- replaces the one shown.
-- Look: the house UI kit's (ReplicatedStorage.DalbitDisplay, Kit.Display): a black-glass pill with a lit LED ring
-- (RingLit, RingWidth: a live message) and its words through HudText (studio/player/client/HudText.luau): in the
-- label font, in the Primary role, in the staff's own case, centred, wrapping onto more lines past MaxWidth of the
-- screen. Its sizes are px at ReferenceHeight under a UIScale by the viewport's height, the panel's,
-- from SkySync's Banner Configuration (Kit.Atmosphere.Banner); Top px under the core UI's top bar. It takes no input.
-- The GUI is built in code (ResetOnSpawn false). Script (RunContext Client) at ReplicatedStorage.DalbitSky.Banner.
-- Mirror of studio/sky/client/Banner.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local sync = ReplicatedStorage:WaitForChild("SkySync")
local values = sync:WaitForChild("Banner")
local look = ReplicatedStorage:WaitForChild("DalbitDisplay")
local HudText = require(ReplicatedStorage:WaitForChild("DalbitPlayer"):WaitForChild("HudText"))
local function cfg(name: string): any
	return values:GetAttribute(name)
end
local function kit(name: string): any
	return look:GetAttribute(name)
end

local hold: number, fadeTime: number = cfg("Hold"), cfg("Fade")
local fade = TweenInfo.new(fadeTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local gui = Instance.new("ScreenGui")
gui.Name = "DalbitBanner"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

-- the strip: a CanvasGroup (so it fades whole) holding the glass sheet, inset by the ring's thickness (a CanvasGroup
-- clips what it holds, and the ring is drawn outside the sheet); the sheet as wide as its words plus PaddingX each
-- side
local stroke: number = kit("RingWidth")
local strip = Instance.new("CanvasGroup")
strip.AnchorPoint = Vector2.new(0.5, 0)
strip.Position = UDim2.new(0.5, 0, 0, cfg("Top"))
strip.AutomaticSize = Enum.AutomaticSize.XY
strip.Size = UDim2.new()
strip.BackgroundTransparency = 1
strip.GroupTransparency = 1
strip.Visible = false
strip.Parent = gui
local inset = Instance.new("UIPadding")
inset.PaddingLeft, inset.PaddingRight = UDim.new(0, stroke), UDim.new(0, stroke)
inset.PaddingTop, inset.PaddingBottom = UDim.new(0, stroke), UDim.new(0, stroke)
inset.Parent = strip

local sheet = Instance.new("Frame")
sheet.AutomaticSize = Enum.AutomaticSize.XY
sheet.Size = UDim2.new()
sheet.BackgroundColor3 = kit("Glass")
sheet.BackgroundTransparency = kit("GlassTransparency")
sheet.BorderSizePixel = 0
sheet.Parent = strip
local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(0.5, 0) -- a full round: the house's pill
round.Parent = sheet
local ring = Instance.new("UIStroke")
ring.Color = kit("RingLit")
ring.Thickness = stroke
ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
ring.Parent = sheet
local pad = Instance.new("UIPadding")
pad.PaddingLeft, pad.PaddingRight = UDim.new(0, cfg("PaddingX")), UDim.new(0, cfg("PaddingX"))
pad.PaddingTop, pad.PaddingBottom = UDim.new(0, cfg("PaddingY")), UDim.new(0, cfg("PaddingY"))
pad.Parent = sheet

-- its words: what the staff typed, so in their own case (HudText.Keep.Typed), in the Primary role, at MessageTextSize
local text = HudText.new("TextLabel", nil, { keep = HudText.Keep.Typed, size = "Message" })
text.AutomaticSize = Enum.AutomaticSize.XY
text.Size = UDim2.new()
text.TextWrapped = true
text.TextXAlignment = Enum.TextXAlignment.Center
text.Parent = sheet
local widest = Instance.new("UISizeConstraint")
widest.Parent = text

-- the UIScale by the viewport's height, and the words' widest: MaxWidth of the screen less the padding, in the GUI's
-- own units
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = camera and camera.ViewportSize.Y or cfg("ReferenceHeight")
	uiScale.Scale = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
	local screenW = gui.AbsoluteSize.X / uiScale.Scale
	widest.MaxSize = Vector2.new(math.max(0, cfg("MaxWidth") * screenW - 2 * cfg("PaddingX")), math.huge)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end
rescale()

local shown = 0 -- counts the messages shown, so an older one's fade-out leaves a newer one up
local function show()
	local at, words = sync:GetAttribute("BannerAt"), sync:GetAttribute("BannerText")
	if type(at) ~= "number" or type(words) ~= "string" then
		return
	end
	local left = at + hold - workspace:GetServerTimeNow()
	if left <= 0 then
		return
	end
	shown += 1
	local my = shown
	HudText.text(text, words)
	strip.Visible = true
	TweenService:Create(strip, fade, { GroupTransparency = 0 }):Play()
	task.delay(left, function()
		if shown ~= my then
			return
		end
		local out = TweenService:Create(strip, fade, { GroupTransparency = 1 })
		out.Completed:Connect(function()
			if shown == my then
				strip.Visible = false
			end
		end)
		out:Play()
	end)
end
sync:GetAttributeChangedSignal("BannerAt"):Connect(show)
show()
]==]; table.insert(ARGS, 8)
FILES[9] = [==[-- The cloud deck below the junction and the rain (phase 5d; DECISIONS 5d-14, 5d-15; docs/detail-notes/5d/
-- time-of-day.md sections 5 and 6), on each client: from ReplicatedStorage.SkySync's Clouds and Rain (published by
-- ServerScriptService.DalbitSky.Sky, with every carrier's world frame) it creates invisible carrier parts, each with
-- a Box ParticleEmitter filling it, under a folder of its own in the current camera, so nothing replicates and
-- neither snapshot changes. Built-in textures only (rbxasset), no uploads.
-- A carrier's emitter flies its particles along the carrier's look vector (EmissionDirection Front).
-- Clouds: every bank emits at its Rate all the time, prefilled at start with a bank's worth of puffs; their colour
-- follows the sky's ClockTime (set on this client by SkyCycle) between the keys in Clouds.Colors, by each key's
-- ClockTime (Keys), round the day: from the last key's through midnight to the first's.
-- Rain: the level (RainLevel, 0..1, the same as the server's and the sounds') times each carrier's Rate. Drop
-- carriers emit only within Rain.range of the camera (to the nearest point of the carrier). Streak and Portal
-- carriers emit at any distance. A Terrain.Clouds overhead, made here unless the place has its own, takes
-- Rain.Overcast's Density and its Cover times the level.
-- It updates every UpdateInterval seconds.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.Weather. Mirror of studio/sky/client/Weather.client.luau in the
-- project folder.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local read = require(script.Parent:WaitForChild("SkyRead"))
local rainLevel = require(script.Parent:WaitForChild("RainLevel"))

local sync = ReplicatedStorage:WaitForChild("SkySync")
local v = read(sync)
local clouds, rain = v.Clouds, v.Rain

local folder = Instance.new("Folder")
folder.Name = script.Name
folder.Parent = workspace.CurrentCamera
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	folder.Parent = workspace.CurrentCamera
end)

-- ---------------------------------------------------------------- values
-- a list published with its entries named by index, in order
local function list(t)
	local out = {}
	while t[tostring(#out + 1)] do
		table.insert(out, t[tostring(#out + 1)])
	end
	return out
end

-- a {min, max} as a range, and as a size that varies between them per particle
local function range(r)
	return NumberRange.new(r.min, r.max)
end
local function spread(r)
	local mid, half = (r.min + r.max) / 2, (r.max - r.min) / 2
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, mid, half), NumberSequenceKeypoint.new(1, mid, half) })
end

-- ---------------------------------------------------------------- carriers
-- an invisible carrier part at c.CFrame of c.Size, its emitter filling it and emitting nothing yet
local function carrier(c, name)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1 -- invisible: only its particles show
	p.Size = c.Size
	p.CFrame = c.CFrame
	local e = Instance.new("ParticleEmitter")
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Front
	e.Rate = 0
	e.Parent = p
	p.Parent = folder
	return p, e
end

-- the cloud deck's banks
local banks = {}
for _, c in list(clouds.Carriers) do
	local _, e = carrier(c, "Cloud")
	e.Texture = clouds.Texture
	e.Size = spread(clouds.size)
	e.Lifetime = range(clouds.life)
	e.Speed = NumberRange.new(clouds.speed)
	local tr = clouds.transparency
	-- in from the edge value to mid by the middle of a puff's life, and out again
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, tr.edge),
		NumberSequenceKeypoint.new(0.5, tr.mid), NumberSequenceKeypoint.new(1, tr.edge) })
	e.Rotation = NumberRange.new(0, 360) -- any turn, so the puffs don't repeat
	e.LightInfluence = clouds.light_influence
	e.Rate = c.Rate
	e:Emit(math.round(c.Rate * (clouds.life.min + clouds.life.max) / 2)) -- a bank's worth, so the deck is there at once
	table.insert(banks, e)
end

-- the cloud colour by ClockTime: the keys with a colour, in ClockTime order
local tints = {}
for key, color in clouds.Colors do
	table.insert(tints, { t = v.Keys[key].ClockTime, color = color })
end
table.sort(tints, function(a, b)
	return a.t < b.t
end)
local DAY = v.Sun.day -- hours in ClockTime's loop
local function tintAt(t)
	for i = 2, #tints do
		local a, b = tints[i - 1], tints[i]
		if t >= a.t and t <= b.t then
			return a.color:Lerp(b.color, (t - a.t) / (b.t - a.t))
		end
	end
	-- between the last key and the first, through midnight
	local a, b = tints[#tints], tints[1]
	local span = (b.t - a.t) % DAY
	return a.color:Lerp(b.color, ((t - a.t) % DAY) / span)
end

-- the rain's carriers: {emitter, rate at full rain, part when it shows only near the camera, rate shown}
local showers = {}
local Dr, St = rain.Drop, rain.Streak
local function streaks(e)
	e.Texture = St.Texture
	e.Size = spread(St.size)
	e.Squash = NumberSequence.new(St.squash)
	e.Transparency = NumberSequence.new(St.Transparency)
	e.LightInfluence = St.LightInfluence
	e.Color = ColorSequence.new(St.Color)
	e.Orientation = Enum.ParticleOrientation.VelocityParallel
end
for _, c in list(rain.Carriers) do
	local p, e = carrier(c, c.kind)
	local near = nil
	if c.kind == "Drop" then
		e.Texture = Dr.Texture
		e.Size = spread(Dr.size)
		e.Lifetime = range(Dr.life)
		e.Speed = NumberRange.new(0) -- a drop lands and sits; only the fall moves it
		e.Acceleration = Vector3.new(0, -Dr.fall, 0) -- down the glass: world up is +Y (Kit.world)
		e.Drag = Dr.Drag
		e.Squash = NumberSequence.new(0, Dr.squash) -- round when it lands, stretched as it slides
		e.Transparency = NumberSequence.new(Dr.Transparency)
		e.LightInfluence = Dr.LightInfluence
		e.Color = ColorSequence.new(Dr.Color)
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		near = p
	elseif c.kind == "Streak" then
		streaks(e)
		e.Lifetime = NumberRange.new(St.life)
		e.Speed = range(St.speed)
	else -- Portal: the streaks' look, at the carrier's own speed, living exactly the fall to the floor
		streaks(e)
		e.Lifetime = NumberRange.new(c.Lifetime)
		e.Speed = NumberRange.new(c.Speed)
	end
	table.insert(showers, { emitter = e, rate = c.Rate, near = near })
end

-- Terrain.Clouds overhead while it rains, unless the place has its own
local overcast = nil
if not workspace.Terrain:FindFirstChildOfClass("Clouds") then
	overcast = Instance.new("Clouds")
	overcast.Cover = 0
	overcast.Density = rain.Overcast.Density
	overcast.Parent = workspace.Terrain
end

-- distance from world point q to the nearest point of part p's box
local function distance(p, q)
	local at = p.CFrame:PointToObjectSpace(q)
	local h = p.Size / 2
	local nearest = Vector3.new(math.clamp(at.X, -h.X, h.X), math.clamp(at.Y, -h.Y, h.Y), math.clamp(at.Z, -h.Z, h.Z))
	return (at - nearest).Magnitude
end

-- ---------------------------------------------------------------- the update
local lastAt = -math.huge
local tint = nil
RunService.Heartbeat:Connect(function()
	if os.clock() - lastAt < v.UpdateInterval then
		return
	end
	lastAt = os.clock()
	local c = tintAt(Lighting.ClockTime)
	if c ~= tint then
		tint = c
		local seq = ColorSequence.new(c)
		for _, e in banks do
			e.Color = seq
		end
	end
	local r = rainLevel(sync, workspace:GetServerTimeNow())
	local camera = workspace.CurrentCamera
	local eye = camera and camera.CFrame.Position
	for _, s in showers do
		local rate = s.rate * r
		if s.near and not (eye and distance(s.near, eye) <= rain.range) then
			rate = 0
		end
		if s.shown ~= rate then
			s.shown = rate
			s.emitter.Rate = rate
		end
	end
	if overcast then
		overcast.Cover = rain.Overcast.Cover * r
	end
end)
]==]; table.insert(ARGS, 9)
FILES[10] = [==[-- The outdoor lights and the Sky Garden's day and night sounds on the day (phase 5o; docs/detail-notes/5o-atmos/
-- design.md), on each client, by the sky's ClockTime (set on this client by SkyCycle, so a staff cue and its ease carry
-- them), with the lit rule CityLights uses (SkyLit).
-- Lights: every part tagged DayNight.tag (Kit.dayNight; the district's street lamps, shelter and stalls, the Sky
-- Garden's lanterns, step lights, bollards and uplights, and the shops, signs, lobbies and canopy at an hour that is
-- lit all day) is lit from its hour to that hour's dawn mirror: its
-- DayNight.attribute when set, else the hour of its light's kind (a child named in DayNight.kinds). Lit, its lights
-- are on and a Neon part shows its own finish, read when it is found; off, its lights are off and a Neon part shows
-- DayNight.Off (the dark lens). Sounds: every AudioFader tagged DayNight.tag (SkyGardenSound) whose DayNight.sound
-- attribute is "day" or "night" runs at its own volume, read when it is found, while the sun is up (day) or from
-- sunset to sunrise (night), else 0, easing over its DayNight.fade attribute's seconds when the hour crosses Sun.set or
-- its mirror. Parts and faders are
-- found as they stream in (the district and the garden stream) and dropped as they stream out. Only this client's
-- copies change, so nothing replicates and no snapshot changes.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.DayNight. Mirror of studio/sky/client/DayNight.client.luau in
-- the project folder.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local read = require(script.Parent:WaitForChild("SkyRead"))
local SkyLit = require(script.Parent:WaitForChild("SkyLit"))

local v = read(ReplicatedStorage:WaitForChild("SkySync"))
local DN = v.DayNight
local hours = SkyLit(v.Sun)
local sunset = v.Sun.set
local OFF_MATERIAL = Enum.Material[DN.Off.Material]
local NEON = Enum.Material.Neon
local DAY, NIGHT = "day", "night" -- a fader's DayNight.sound attribute (Kit.Atmosphere.DayNight)

-- ---------------------------------------------------------------- lights
local parts = {} -- part -> {at, lights = {Light}, neon = {material, color, reflectance} or nil, on}

local function showPart(part, item, on)
	item.on = on
	for _, l in item.lights do
		l.Enabled = on
	end
	if item.neon then
		part.Material = if on then item.neon.material else OFF_MATERIAL
		part.Color = if on then item.neon.color else DN.Off.Color
		part.Reflectance = if on then item.neon.reflectance else DN.Off.Reflectance
	end
end

local function addPart(part)
	if parts[part] or not part:IsA("BasePart") then
		return
	end
	local at = part:GetAttribute(DN.attribute)
	local lights = {}
	for _, c in part:GetChildren() do
		if c:IsA("Light") then
			table.insert(lights, c)
			at = at or DN.kinds[c.Name]
		end
	end
	if type(at) ~= "number" then
		warn("DayNight: " .. part:GetFullName() .. " has no " .. DN.attribute .. " and no light of a known kind")
		return
	end
	local item = { at = at, lights = lights, on = nil }
	if part.Material == NEON then
		item.neon = { material = part.Material, color = part.Color, reflectance = part.Reflectance }
	end
	parts[part] = item
	showPart(part, item, hours.lit(at, Lighting.ClockTime))
end

-- ---------------------------------------------------------------- sounds
local faders = {} -- fader -> {day = whether it plays by day, level = its own volume, on, tween}

local function setFader(fader, item, on, ease)
	item.on = on
	if item.tween then
		item.tween:Cancel()
		item.tween = nil
	end
	local target = if on then item.level else 0
	if ease then
		item.tween = TweenService:Create(fader, TweenInfo.new(item.fadeS), { Volume = target })
		item.tween:Play()
	else
		fader.Volume = target
	end
end

local function addFader(fader)
	if faders[fader] or not fader:IsA("AudioFader") then
		return
	end
	local sound = fader:GetAttribute(DN.sound)
	if sound ~= DAY and sound ~= NIGHT then
		return
	end
	local item = { day = sound == DAY, level = fader.Volume, fadeS = fader:GetAttribute(DN.fade) or 0, on = nil }
	faders[fader] = item
	-- night is lit from sunset to its mirror, the sunrise
	setFader(fader, item, hours.lit(sunset, Lighting.ClockTime) ~= item.day, false)
end

-- ---------------------------------------------------------------- both
local function add(inst)
	if inst:IsA("BasePart") then
		addPart(inst)
	else
		addFader(inst)
	end
end

local function remove(inst)
	parts[inst] = nil
	local item = faders[inst]
	if item and item.tween then
		item.tween:Cancel()
	end
	faders[inst] = nil
end

local function update()
	local t = Lighting.ClockTime
	for part, item in parts do
		local on = hours.lit(item.at, t)
		if on ~= item.on then
			showPart(part, item, on)
		end
	end
	local night = hours.lit(sunset, t)
	for fader, item in faders do
		local on = night ~= item.day
		if on ~= item.on then
			setFader(fader, item, on, true)
		end
	end
end

for _, inst in CollectionService:GetTagged(DN.tag) do
	add(inst)
end
CollectionService:GetInstanceAddedSignal(DN.tag):Connect(add)
CollectionService:GetInstanceRemovedSignal(DN.tag):Connect(remove)
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(update)
]==]; table.insert(ARGS, 10)
FILES[11] = [==[-- The city's lights through the day (phase 5d; DECISIONS 5d-5, 5d-28; docs/detail-notes/5d/time-of-day.md section
-- 3), on each client: from ReplicatedStorage.SkySync's City (ContextPlan.CITY, published by
-- ServerScriptService.DalbitSky.Sky) it switches the context's lit window panels, their people and the feature
-- glows by the sky's ClockTime, which SkyCycle sets on this client (so a staff cue and its ease carry the lights).
-- Only Transparency changes, and only here: an off part is fully transparent and shows what is behind it (an off
-- panel its tower's own curtain wall), an on part its own value, read when it is found. The server's parts never
-- change, so the context's snapshot doesn't.
-- Floor lines: every panel and person under Workspace[ContextRoot] belongs to one, in its tower (the outermost model
-- under the context folder: a skyline slot or the own tower): a panel and its people share the bottom up to float
-- error, so a part joins the tower's line whose bottom is within City.key_step of its own (floor lines are a
-- floor-to-floor apart), whichever way its bottom rounds. A line's key is its tower and its first part's bottom in
-- City.key_step steps; the key's FNV-1a hash, h in 0..1, is the same on every client, so all players see the same
-- floors (a bottom within float error of a half step could key differently on two clients: that line comes on at
-- another time there, its panel and people still together). A line with h below City.on_at_start is lit from golden
-- hour; the rest come on at a ClockTime spread linearly by h across its tower's tier's window (City.Towers; a tower
-- not there is the own tower), and go off again at that hour's dawn mirror (SkyLit, from SkySync's Sun), so at
-- sunrise the city goes dark floor by floor in the reverse order, down to the lines lit all day.
-- Features: a part named in City.features is on from that ClockTime to its dawn mirror. Parts are found at start and
-- as they stream in.
-- The night glow (DECISIONS 5d-24): every lit panel's Color blends from its own (Kit.Palette.Glow, read when it is
-- found) toward City.Glow.Color (Context.Finish.NightGlow) as the ClockTime runs from Glow.from to Glow.to (the Blue
-- and Night keys), and back over their dawn mirrors, in Glow.steps steps, so the panels are recoloured only when the
-- step changes. Like Transparency, only on this client.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSky.CityLights. Mirror of studio/sky/client/CityLights.client.luau
-- in the project folder.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local read = require(script.Parent:WaitForChild("SkyRead"))
local SkyLit = require(script.Parent:WaitForChild("SkyLit"))

local v = read(ReplicatedStorage:WaitForChild("SkySync"))
local city = v.City
local hours = SkyLit(v.Sun)
local mirror, lit, noon = hours.mirror, hours.lit, hours.noon
local root = workspace:WaitForChild(v.ContextRoot)
local OWN = "own" -- the own tower's window in City.windows (ContextPlan.CITY)
local OFF = 1 -- an off part's Transparency: fully transparent

-- ---------------------------------------------------------------- the hash
local FNV_BASIS = 2166136261 -- the 32-bit FNV-1a offset basis (the hash's definition)
-- its prime, 16777619, is 2^24 + 403: multiplied in two parts so every step stays exact in a double
local FNV_SHIFT, FNV_LOW = 24, 403
local RANGE = 2 ^ 32 -- the hash's range: 32 bits

local function hash(s: string): number
	local h = FNV_BASIS
	for i = 1, #s do
		h = bit32.bxor(h, string.byte(s, i))
		h = (bit32.lshift(h, FNV_SHIFT) + h * FNV_LOW) % RANGE
	end
	return h / RANGE
end

-- ---------------------------------------------------------------- the parts
local items = {} -- {at = the ClockTime it is on from (to its mirror), parts = {part}, on = whether it is shown on}
local lines = {} -- tower name .. "|" .. a City.key_step bucket of the bottom -> {{bottom, item}} of its floor lines
local rest = setmetatable({}, { __mode = "k" }) -- part -> its own Transparency
local glow = city.Glow
local own = setmetatable({}, { __mode = "k" }) -- lit panel -> its own Color
local glowStep = nil -- the night glow's step last applied, 0..glow.steps

-- the night glow's step at ClockTime t (a morning hour by its dusk mirror)
local function stepAt(t)
	local dusk = if t < noon then mirror(t) else t
	return math.round(math.clamp((dusk - glow.from) / (glow.to - glow.from), 0, 1) * glow.steps)
end

local function tint(part, step)
	part.Color = own[part]:Lerp(glow.Color, step / glow.steps)
end

local function show(part, on)
	part.Transparency = if on then rest[part] else OFF
end

-- the tower a part belongs to: the outermost model under the context folder
local function towerOf(part)
	local tower, node = nil, part.Parent
	while node and node ~= root do
		if node:IsA("Model") then
			tower = node
		end
		node = node.Parent
	end
	return tower
end

-- the ClockTime a floor line comes on from
local function lineAt(key, tower)
	local h = hash(key)
	if h < city.on_at_start then
		return -math.huge -- lit from golden hour
	end
	local towerTier = city.Towers[tower.Name]
	local w = city.windows[if towerTier then towerTier.tier else OWN]
	if not w then
		return -math.huge -- a tier with no window has no lit floors (context_plan.py checks it)
	end
	return w.first + (h - city.on_at_start) / (1 - city.on_at_start) * (w.last - w.first)
end

local function add(part)
	if not part:IsA("BasePart") then
		return
	end
	local item
	local feature = city.features[part.Name]
	if feature then
		item = { at = feature, parts = {}, on = lit(feature, Lighting.ClockTime) }
		table.insert(items, item)
	elseif part.Name == city.panel or part.Name == city.person then
		local tower = towerOf(part)
		if not tower then
			return
		end
		local bottom = part.Position.Y - part.Size.Y / 2
		local bucket = math.floor(bottom / city.key_step)
		-- a line within key_step is in this bucket or a neighbour
		for b = bucket - 1, bucket + 1 do
			for _, line in lines[tower.Name .. "|" .. b] or {} do
				if math.abs(line.bottom - bottom) <= city.key_step then
					item = line.item
				end
			end
		end
		if not item then
			local at = lineAt(tower.Name .. "|" .. math.round(bottom / city.key_step), tower)
			item = { at = at, parts = {}, on = lit(at, Lighting.ClockTime) }
			table.insert(items, item)
			local here = tower.Name .. "|" .. bucket
			lines[here] = lines[here] or {}
			table.insert(lines[here], { bottom = bottom, item = item })
		end
	else
		return
	end
	rest[part] = part.Transparency
	table.insert(item.parts, part)
	show(part, item.on)
	if part.Name == city.panel then
		own[part] = part.Color
		tint(part, glowStep or stepAt(Lighting.ClockTime))
	end
end

local function update()
	local t = Lighting.ClockTime
	local step = stepAt(t)
	if step ~= glowStep then
		glowStep = step
		for part in own do
			tint(part, step)
		end
	end
	for _, item in items do
		local on = lit(item.at, t)
		if on ~= item.on then
			item.on = on
			for _, part in item.parts do
				show(part, on)
			end
		end
	end
end

for _, d in root:GetDescendants() do
	add(d)
end
root.DescendantAdded:Connect(add)
Lighting:GetPropertyChangedSignal("ClockTime"):Connect(update)
]==]; table.insert(ARGS, 11)
FILES[12] = [==[-- The street's sound on each client (phase 5o; docs/detail-notes/5o-atmos/design.md): a Script with RunContext
-- Client, cloned into the district's Traffic model by DistrictSound.build beside CarMotion and the copies of CarModel
-- and DistrictPlan, with Kit's values as its attributes (it can't require Kit).
-- Cars: one looping player per hum (HumAsset<i>, HumVolume<i>), made here, and an emitter on every car's body (its
-- PrimaryPart, which CarMotion moves) rolling off by HumMode between HumNear and HumFar, fed by the hums in turn by
-- the car's place in CARS; the roll-off is the pass-by. DistrictSound asserts HumFar is inside TRAFFIC.car_range, so
-- a car parked beyond CarMotion's reach is never heard.
-- Crossings: every carrier tagged CrossingTag (DistrictSound; per signalled node, its Node and its walk Phase) is
-- found as it streams in. Its node's player beeps while that phase is green, every CrossingSteady seconds from the
-- green's start, and while it flashes (amber), once at each change of the walk lamp, as CarMotion flashes it
-- (TRAFFIC.flash_hz). The beats come from workspace:GetServerTimeNow() and the phase schedule (CarModel.signals), so
-- every client beeps together. Nothing here replicates.
-- Mirror of studio/context/StreetSound.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local model = script.Parent
local DP = require(model:WaitForChild("DistrictPlan"))
local CarModel = require(model:WaitForChild("CarModel"))
local TR = DP.TRAFFIC
local SIG = CarModel.signals(DP)
local STEADY = script:GetAttribute("CrossingSteady")

-- ---------------------------------------------------------------- the cars' hum
local hums = {}
while script:GetAttribute("HumAsset" .. #hums + 1) do
	local i = #hums + 1
	local player = Instance.new("AudioPlayer")
	player.Name = "Hum" .. i
	player.Asset = script:GetAttribute("HumAsset" .. i)
	player.Volume = script:GetAttribute("HumVolume" .. i)
	player.Looping = true
	player.Parent = script
	table.insert(hums, player)
end

if #hums > 0 then
	local cm = CarModel.new(DP)
	local mode = Enum.DistanceAttenuationMode[script:GetAttribute("HumMode")]
	local bounds = NumberRange.new(script:GetAttribute("HumNear"), script:GetAttribute("HumFar"))
	for _, m in model:GetDescendants() do
		local i = m:IsA("Model") and m:GetAttribute("Loop") and cm:index(m:GetAttribute("Loop"), m:GetAttribute("Slot"))
		if i and m.PrimaryPart then
			local e = Instance.new("AudioEmitter")
			e.Name = "HumEmitter"
			e.DistanceAttenuationMode = mode
			e.DistanceAttenuationBounds = bounds
			e.Parent = m.PrimaryPart
			local w = Instance.new("Wire")
			w.SourceInstance = hums[(i - 1) % #hums + 1]
			w.TargetInstance = e
			w.Parent = e
		end
	end
	for _, player in hums do
		player:Play()
	end
end

-- ---------------------------------------------------------------- the crossings
local nodes = {} -- player -> {off, ph, carriers = {carrier -> true}, beat}

local function addCarrier(c)
	local player = c.Parent and c.Parent:FindFirstChildOfClass("AudioPlayer")
	local off, ph = SIG.offsets[c:GetAttribute("Node")], SIG.phases[c:GetAttribute("Phase")]
	if not (player and off and ph) then
		warn("StreetSound: crossing " .. c:GetFullName() .. " lacks its player, a known Node or a known Phase")
		return
	end
	local n = nodes[player]
	if not n then
		n = { off = off, ph = ph, carriers = {}, beat = nil }
		nodes[player] = n
	end
	n.carriers[c] = true
end

local function removeCarrier(c)
	for player, n in nodes do
		n.carriers[c] = nil
		if next(n.carriers) == nil then
			nodes[player] = nil
		end
	end
end

local tag = script:GetAttribute("CrossingTag")
for _, c in CollectionService:GetTagged(tag) do
	addCarrier(c)
end
CollectionService:GetInstanceAddedSignal(tag):Connect(addCarrier)
CollectionService:GetInstanceRemovedSignal(tag):Connect(removeCarrier)

-- the beat a node's walk is on at t: a steady tick through the green, a lamp change through the flash, none else
local function beatAt(n, t)
	local state, rel = CarModel.phase(SIG, n.off, n.ph, t)
	if state == "green" then
		return math.floor(rel / STEADY)
	elseif state == "amber" then
		-- negative, so it never meets a green beat: CarMotion's flash index, rel from the phase's start
		return -1 - math.floor(2 * rel * TR.flash_hz)
	end
	return nil
end

RunService.Heartbeat:Connect(function()
	local now = workspace:GetServerTimeNow()
	for player, n in nodes do
		local beat = beatAt(n, now)
		if beat ~= n.beat then
			n.beat = beat
			if beat then
				player.TimePosition = 0
				player:Play()
			end
		end
	end
end)
]==]; table.insert(ARGS, 12)
FILES[13] = [==[-- Air-taxi motion, on each client (a Script with RunContext Client, cloned into the Taxis model
-- by Context.taxis). Every craft glides along its route, a closed Catmull-Rom loop through the
-- route's waypoints, at the route's constant speed, placed by the server clock so every player
-- sees the same sky. The server's craft stay where the build parked them. Routes, speeds,
-- slots and the bank and bob values are attributes the build wrote on the Taxis model.
-- Each craft also gets its hum here (DECISIONS 5d-12), so the context build and its snapshot stay
-- as they are: a looping AudioPlayer wired to an emitter in its body, which moves with it. The craft
-- of a route take the hums HumAsset<i> (at HumVolume<i>) in turn by slot, rolling off by HumMode
-- between HumNear and HumFar (Kit.Sound.TaxiHum, attributes the build wrote on the model).
-- Mirror of studio/context/TaxiMotion.client.luau in the project folder.
local RunService = game:GetService("RunService")

local model = script.Parent
local SAMPLES = 24              -- arc-length samples per spline segment
local LOOK = 4                  -- studs ahead and behind for the heading and the turn rate
-- motion values from ContextPlan.TAXI, written on the model by the build
local BANK_MAX = math.rad(model:GetAttribute("bank_max"))
local BANK_GAIN = model:GetAttribute("bank_gain")
local BOB = model:GetAttribute("bob")
local BOB_RATE = model:GetAttribute("bob_rate")

local function catmull(p0, p1, p2, p3, t)
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
end

-- A closed route sampled into points with their cumulative arc lengths.
local function sampleRoute(folder)
	local pts = {}
	while folder:GetAttribute(string.format("P%02d", #pts + 1)) do
		table.insert(pts, folder:GetAttribute(string.format("P%02d", #pts + 1)))
	end
	local n = #pts
	local samples, lengths = {}, {}
	local total, prev = 0, nil
	for i = 1, n do
		local p0, p1, p2, p3 = pts[(i - 2) % n + 1], pts[i], pts[i % n + 1], pts[(i + 1) % n + 1]
		for s = 0, SAMPLES - 1 do
			local p = catmull(p0, p1, p2, p3, s / SAMPLES)
			if prev then
				total += (p - prev).Magnitude
			end
			table.insert(samples, p)
			table.insert(lengths, total)
			prev = p
		end
	end
	total += (samples[1] - prev).Magnitude
	return { samples = samples, lengths = lengths, total = total }
end

-- The point at arc length d along a route (wrapped round the loop).
local function at(route, d)
	d %= route.total
	local L, S = route.lengths, route.samples
	local lo, hi = 1, #L
	while lo < hi do
		local mid = (lo + hi + 1) // 2
		if L[mid] <= d then
			lo = mid
		else
			hi = mid - 1
		end
	end
	local lb = (lo == #L) and route.total or L[lo + 1]
	return S[lo]:Lerp(S[lo % #S + 1], (d - L[lo]) / math.max(lb - L[lo], 1e-6))
end

local routes = {}
for _, f in model.Routes:GetChildren() do
	routes[f.Name] = { path = sampleRoute(f), speed = f:GetAttribute("Speed"), craft = f:GetAttribute("Craft") }
end

local hums = 0
while model:GetAttribute("HumAsset" .. hums + 1) do
	hums += 1
end

local function hum(craft, slot)
	local body = craft.PrimaryPart
	if hums == 0 or not body then
		return
	end
	local i = (slot - 1) % hums + 1
	local player = Instance.new("AudioPlayer")
	player.Name = "Hum"
	player.Asset = model:GetAttribute("HumAsset" .. i)
	player.Volume = model:GetAttribute("HumVolume" .. i)
	player.Looping = true
	player.AutoPlay = true
	player.Parent = craft
	local e = Instance.new("AudioEmitter")
	e.Name = "HumEmitter"
	e.DistanceAttenuationMode = Enum.DistanceAttenuationMode[model:GetAttribute("HumMode")]
	e.DistanceAttenuationBounds = NumberRange.new(model:GetAttribute("HumNear"), model:GetAttribute("HumFar"))
	e.Parent = body
	local w = Instance.new("Wire")
	w.SourceInstance = player
	w.TargetInstance = e
	w.Parent = player
	player:Play()
end

local fleet = {}
for _, m in model:GetChildren() do
	if m:IsA("Model") and m:GetAttribute("Route") then
		local r = routes["Route" .. m:GetAttribute("Route")]
		local slot = m:GetAttribute("Slot")
		table.insert(fleet, { model = m, route = r, offset = (slot - 1) / r.craft * r.path.total, phase = slot })
		hum(m, slot)
	end
end

RunService.RenderStepped:Connect(function()
	local now = workspace:GetServerTimeNow()
	for _, c in fleet do
		local r = c.route
		local d = now * r.speed + c.offset
		local p = at(r.path, d)
		local ahead, behind = at(r.path, d + LOOK) - p, p - at(r.path, d - LOOK)
		-- heading change over 2 * LOOK studs, wrapped to -pi..pi; positive is a left turn
		local turn = (math.atan2(ahead.X, ahead.Z) - math.atan2(behind.X, behind.Z) + math.pi) % (2 * math.pi) - math.pi
		local bank = math.clamp(turn / (2 * LOOK / r.speed) * BANK_GAIN, -BANK_MAX, BANK_MAX)
		local pos = p + Vector3.new(0, BOB * math.sin(now * BOB_RATE + c.phase), 0)
		-- craft are built nose along +X; lookAt points -Z forward, so turn +X onto it, rolled by bank
		c.model:PivotTo(CFrame.lookAt(pos, pos + ahead) * CFrame.Angles(0, 0, bank) * CFrame.Angles(0, math.pi / 2, 0))
	end
end)
]==]; table.insert(ARGS, 13)
FILES[14] = [==[-- Ground traffic motion, on each client (a Script with RunContext Client, cloned into the district's
-- Traffic model by Traffic.build, beside copies of CarModel and DistrictPlan). Every car within
-- TRAFFIC.car_range of the camera is placed from workspace:GetServerTimeNow() by CarModel's smooth
-- pose (the plan's car model: leader profile, platoon delay and back offset, the rear axle trailing
-- the front), turned along its axles, its spokes turned by the distance it has run; every signal lamp
-- (tag TRAFFIC.lamp_tag, built by District) within TRAFFIC.signal_range follows the phase schedule
-- (CarModel.signals: DistrictPlan.SIGNALS, each node's offset). Cars and lamps further away keep their last state. The
-- server's cars stay where the build parked them.
-- Mirror of studio/context/CarMotion.client.luau in the project folder.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local model = script.Parent
local DP = require(model:WaitForChild("DistrictPlan"))
local CarModel = require(model:WaitForChild("CarModel"))
local TR = DP.TRAFFIC
local cm = CarModel.new(DP)
local CAR_R2 = TR.car_range * TR.car_range
local SIG_R2 = TR.signal_range * TR.signal_range
local ROAD_Y = DP.GROUND_Z + DP.GROUND.road_z
local BULK = Enum.BulkMoveMode.FireCFrameChanged

-- cars: every part with its offset from the car's frame (the pivot the build set); spokes also
-- split into their place and turn, so a spin goes between them
local fleet = {}
for _, m in model:GetDescendants() do
	if m:IsA("Model") and m:GetAttribute("Loop") then
		local i = cm:index(m:GetAttribute("Loop"), m:GetAttribute("Slot"))
		if i then
			local frame0 = m:GetPivot()
			local parts, offs, spokes, spokeAt, spokeTurn = {}, {}, {}, {}, {}
			for _, p in m:GetDescendants() do
				if p:IsA("BasePart") then
					local off = frame0:ToObjectSpace(p.CFrame)
					table.insert(parts, p)
					table.insert(offs, off)
					if p.Name == "Spoke" then
						table.insert(spokes, #parts)
						spokeAt[#parts] = CFrame.new(off.Position)
						spokeTurn[#parts] = off.Rotation
					end
				end
			end
			table.insert(fleet, {
				i = i, len = cm.cars[i].len, r = TR.shapes[cm.cars[i].type].r, parts = parts, offs = offs,
				cfs = table.clone(offs), spokes = spokes, spokeAt = spokeAt, spokeTurn = spokeTurn,
			})
		end
	end
end

-- signals: the phase schedule (CarModel.signals); lamps by part, kept in a list for the hot loop
local SIG = CarModel.signals(DP)
local PHASE, OFFSET = SIG.phases, SIG.offsets
local lamps, slotOf = {}, {}

local function addLamp(p)
	if slotOf[p] or not p:IsA("BasePart") then
		return
	end
	local off, ph = OFFSET[p:GetAttribute("Node")], PHASE[p:GetAttribute("Phase")]
	local colour, litColor = p:GetAttribute("Colour"), p:GetAttribute("LitColor")
	if not (off and ph and colour and typeof(litColor) == "Color3") then
		warn("CarMotion: signal lamp " .. p:GetFullName() .. " lacks a known Node or Phase, a Colour or a LitColor")
		return
	end
	table.insert(lamps, {
		part = p, pos = p.Position, off = off, ph = ph, colour = colour, litColor = litColor,
		material = p.Material, color = p.Color, on = false,
	})
	slotOf[p] = #lamps
end

local function removeLamp(p)
	local k = slotOf[p]
	if not k then
		return
	end
	local last = lamps[#lamps]
	lamps[k] = last
	slotOf[last.part] = k
	lamps[#lamps] = nil
	slotOf[p] = nil
end

for _, p in CollectionService:GetTagged(TR.lamp_tag) do
	addLamp(p)
end
CollectionService:GetInstanceAddedSignal(TR.lamp_tag):Connect(addLamp)
CollectionService:GetInstanceRemovedSignal(TR.lamp_tag):Connect(removeLamp)

-- Whether a lamp is lit at t: car heads green (or an arrow) in their phase's green, amber in its
-- amber, red otherwise; pedestrian heads as Seoul's: the green walker steady in the P green and
-- flashing in its amber (the flash window), the red walker dark then and steady otherwise.
local function lit(l, t): boolean
	local state, rel = CarModel.phase(SIG, l.off, l.ph, t)
	local c = l.colour
	if c == "green" or c == "arrow" then
		return state == "green"
	elseif c == "amber" then
		return state == "amber"
	elseif c == "walk" then
		return state == "green" or (state == "amber" and math.floor(2 * rel * TR.flash_hz) % 2 == 0)
	elseif c == "red" or c == "dont" then
		return state == "red"
	end
	return false
end

RunService.RenderStepped:Connect(function()
	local now = workspace:GetServerTimeNow()
	local cp = workspace.CurrentCamera.CFrame.Position
	local px, py, pz = cp.X, cp.Y, cp.Z
	for _, c in fleet do
		local x, y, h, s = cm:pose(c.i, now, true)
		local dx, dy, dz = x - px, ROAD_Y - py, -y - pz
		if dx * dx + dy * dy + dz * dz <= CAR_R2 then
			local frame = CarModel.frame(DP, x, y, h, c.len)
			local cfs, offs = c.cfs, c.offs
			for k = 1, #offs do
				cfs[k] = frame * offs[k]
			end
			-- rolling forward along +x turns a wheel's top toward +x: a negative turn about z
			local spin = CFrame.Angles(0, 0, -(s % (2 * math.pi * c.r)) / c.r)
			for _, k in c.spokes do
				cfs[k] = frame * c.spokeAt[k] * spin * c.spokeTurn[k]
			end
			workspace:BulkMoveTo(c.parts, cfs, BULK)
		end
	end
	for _, l in lamps do
		local q = l.pos
		local dx, dy, dz = q.X - px, q.Y - py, q.Z - pz
		if dx * dx + dy * dy + dz * dz <= SIG_R2 then
			local on = lit(l, now)
			if on ~= l.on then
				l.on = on
				l.part.Material = if on then Enum.Material.Neon else l.material
				l.part.Color = if on then l.litColor else l.color
			end
		end
	end
end)
]==]; table.insert(ARGS, 14)
FILES[15] = [==[-- The Sky Garden ceiling's night glow (phase 5g; brief 16), on each client: a Script with RunContext Client, cloned
-- into the SkyCeiling model by SkyCeiling.build, which puts Kit.SkyArt's values on the model as attributes.
-- By day the tiles show their day colours in DayMaterial (as built: an unlit ink painting) and the spill lights are
-- off. From WakeAt (the garden's lights' hour, DayNight's) the ceiling wakes over RampS seconds, eased: the NightNeon
-- roles turn NightMaterial (Neon) as it starts and the rest (the darkest inks, near-black) stay DayMaterial, every
-- colour ramps to its night colour, and the spill lights come on; from WakeAt's dawn mirror (SkyLit) it sleeps back
-- the same way, the Neon roles back to DayMaterial and their day colours as the ramp ends. A Neon role ramps from its
-- day colour times its scale (below), never from the full day colour, which would flash white. A ClockTime jump (a
-- staff cue) ramps too, never cuts.
-- The night colours, from the sky's ClockTime: the paper is the drift key for the hour, Dusk at the night's start,
-- Deep at its middle, Predawn at its end (WakeAt to its mirror), eased between them, times NightGain with each
-- channel clamped; ink k is K over that paper at Ink<k>; the indigo keeps its day ratio to the paper; the ochre and
-- the pavilion hold; the moon and the seal take MoonNight and SealNight; the halo is MoonNight over the paper at Halo;
-- a seam is the paper darkened by Seam. Night rain (RainLevel, the sky's shower) dims them by RainDim and draws them
-- RainSoft of the way to the paper at a full shower, and dims the spill with them. Then every night colour is times
-- NightScale (Neon's emissive calibration), the moon's times MoonScale and its halo's times HaloScale. The spill
-- lights are tinted with the night paper and run at their built Brightness times the wake.
-- The garden's own lights (the Lights named in GardenLights anywhere in the Sky Garden outside this model) run at
-- their built Brightness eased to GardenDim of it with the wake, so the ceiling leads; asleep, exactly their built
-- Brightness. DayNight switches the same lights on and off (Enabled) and never sets their Brightness, so the two
-- scripts never write the same property.
-- Cheap: the colours are computed per role (14 of them) each frame, and a role is recoloured only when its colour
-- has moved Recolour (of 255) on some channel since it was last set, its material changes, or a ramp ends (so the
-- day colours come back exactly); then its parts, and the parts that stream in, queue for at most Batch updates a
-- frame, each setting a part's material and colour in one pass. Parts are found by the Tag as they stream in and
-- dropped as they stream out. Only this client's copies change, so nothing replicates.
-- Mirror of studio/context/SkyCeilingGlow.client.luau in the project folder (the template:
-- ServerStorage.DalbitContext.SkyCeilingGlow, disabled).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local model = script.Parent
local garden = model.Parent
local A = model:GetAttributes()
local sky = ReplicatedStorage:WaitForChild("DalbitSky")
local read = require(sky:WaitForChild("SkyRead"))
local SkyLit = require(sky:WaitForChild("SkyLit"))
local rainLevel = require(sky:WaitForChild("RainLevel"))
local sync = ReplicatedStorage:WaitForChild("SkySync")
local sun = read(sync).Sun
local hours = SkyLit(sun)
local WAKE = A.WakeAt
local NIGHT_H = (hours.mirror(WAKE) - WAKE) % sun.day -- the night's length in hours, WakeAt to its mirror
local STEP = A.Recolour / 255
local DAY_MATERIAL = Enum.Material[A.DayMaterial]
local NIGHT_MATERIAL = Enum.Material[A.NightMaterial]
local NIGHT_NEON = {} -- the roles that glow at night
for role in string.gmatch(A.NightNeon, "[^,]+") do
	NIGHT_NEON[role] = true
end
local GARDEN_LIGHT = {} -- the garden's own light kinds, dimmed while the ceiling is awake
for kind in string.gmatch(A.GardenLights, "[^,]+") do
	GARDEN_LIGHT[kind] = true
end
-- each role's night scale: the moon MoonScale, its halo HaloScale (a band between the paper and the disc), the rest
-- NightScale
local NIGHT_SCALE = { Moon = A.MoonScale, Halo = A.HaloScale }
local function nightScale(role)
	return NIGHT_SCALE[role] or A.NightScale
end

-- ---------------------------------------------------------------- colours
local BLACK = Color3.new(0, 0, 0)

local function mix(a, b, s)
	return a:Lerp(b, s)
end

-- c times k on each channel (k a number or a per-channel Color3 ratio), clamped
local function scale(c, k)
	local kr, kg, kb = k, k, k
	if typeof(k) == "Color3" then
		kr, kg, kb = k.R, k.G, k.B
	end
	return Color3.new(math.min(c.R * kr, 1), math.min(c.G * kg, 1), math.min(c.B * kb, 1))
end

local function ease(s)
	s = math.clamp(s, 0, 1)
	return s * s * (3 - 2 * s)
end

-- the inks, Ink1 (darkest) up to the last Kit.SkyArt names
local INKS = {}
while A["Ink" .. (#INKS + 1)] do
	table.insert(INKS, "Ink" .. (#INKS + 1))
end
local INDIGO_RATIO = Color3.new(A.Indigo.R / A.Paper.R, A.Indigo.G / A.Paper.G, A.Indigo.B / A.Paper.B)

-- every role's colour over a paper, the moon's and seal's given
local function colours(paper, moon, seal)
	local c = {
		Paper = paper, Indigo = scale(paper, INDIGO_RATIO), Ochre = A.Ochre, Pavilion = A.Pavilion, Moon = moon,
		Seal = seal, Halo = mix(paper, moon, A.Halo), Seam = mix(paper, BLACK, A.Seam),
	}
	for _, ink in INKS do
		c[ink] = mix(paper, A.K, A[ink])
	end
	return c
end

local DAY = colours(A.Paper, A.Moon, A.Seal)

-- the night paper at ClockTime t: the drift keys over the night, times NightGain
local function nightPaper(t)
	local f = math.clamp(((t - WAKE) % sun.day) / NIGHT_H, 0, 1)
	local key
	if f < 1 / 2 then
		key = mix(A.Dusk, A.Deep, ease(2 * f))
	else
		key = mix(A.Deep, A.Predawn, ease(2 * f - 1))
	end
	return scale(key, A.NightGain)
end

-- ---------------------------------------------------------------- the parts
local members = {} -- role -> {part = true}
local roleOf = {} -- part -> role
local spills = {} -- carrier -> {light, level (its built Brightness), shown (the level set), color (the tint set)}
local gardenLights = {} -- garden light -> its built Brightness
local gardenShown = nil -- the share of the built Brightness the garden's lights are set to
local target = {} -- role -> the colour its parts are set to (committed)
local material = {} -- role -> the material its parts are set to (committed)
local queue, head, queued = {}, 1, {}

local function enqueue(part)
	if not queued[part] then
		queued[part] = true
		table.insert(queue, part)
	end
end

local function add(inst)
	if not inst:IsA("BasePart") or roleOf[inst] or spills[inst] then
		return
	end
	local light = inst:FindFirstChildWhichIsA("Light")
	if light then
		spills[inst] = { light = light, level = light.Brightness, shown = nil, color = light.Color }
		return
	end
	local role = inst.Name
	if not DAY[role] then
		warn("SkyCeilingGlow: " .. inst:GetFullName() .. " has no role named in Kit.SkyArt")
		return
	end
	roleOf[inst] = role
	members[role] = members[role] or {}
	members[role][inst] = true
	enqueue(inst)
end

local function remove(inst)
	local role = roleOf[inst]
	if role then
		members[role][inst] = nil
		roleOf[inst] = nil
	end
	queued[inst] = nil
	spills[inst] = nil
end

local function moved(a, b)
	return math.abs(a.R - b.R) >= STEP or math.abs(a.G - b.G) >= STEP or math.abs(a.B - b.B) >= STEP
end

-- ---------------------------------------------------------------- each frame
local wake = if hours.lit(WAKE, Lighting.ClockTime) then 1 else 0

local function step(dt)
	local t = Lighting.ClockTime
	local goal = if hours.lit(WAKE, t) then 1 else 0
	-- the frame a ramp ends commits every role exactly, so the day colours come back as built
	local settle = wake ~= goal
	if wake < goal then
		wake = math.min(goal, wake + dt / A.RampS)
	elseif wake > goal then
		wake = math.max(goal, wake - dt / A.RampS)
	end
	settle = settle and wake == goal
	local e = ease(wake)
	local rain = if e > 0 then rainLevel(sync, workspace:GetServerTimeNow()) else 0
	local dim = 1 - A.RainDim * rain
	local paper = nightPaper(t)
	local night = colours(paper, A.MoonNight, A.SealNight)
	-- the roles' colours and materials: commit and queue a role whose colour has moved or whose material changed
	for role, day in DAY do
		local k = nightScale(role)
		local c = scale(scale(mix(night[role], night.Paper, A.RainSoft * rain), dim), k)
		local mat = DAY_MATERIAL
		if NIGHT_NEON[role] and e > 0 then
			mat = NIGHT_MATERIAL
			c = mix(scale(day, k), c, e)
		else
			c = mix(day, c, e)
		end
		if settle or not target[role] or mat ~= material[role] or moved(c, target[role]) then
			target[role], material[role] = c, mat
			for part in members[role] or {} do
				enqueue(part)
			end
		end
	end
	-- at most Batch recolours a frame, each part to its role's latest material and colour
	local n = 0
	while head <= #queue and n < A.Batch do
		local part = queue[head]
		queue[head] = nil
		head += 1
		if queued[part] then
			queued[part] = nil
			local role = roleOf[part]
			if part.Material ~= material[role] then
				part.Material = material[role]
			end
			part.Color = target[role]
			n += 1
		end
	end
	if head > #queue then
		queue, head = {}, 1
	end
	-- the spill: tinted with the night paper, on while the ceiling is awake
	local level = e * dim
	for _, s in spills do
		if s.shown ~= level or moved(paper, s.color) then
			s.shown, s.color = level, paper
			s.light.Enabled = level > 0
			s.light.Brightness = s.level * level
			s.light.Color = paper
		end
	end
	-- the garden's own lights: eased down to GardenDim with the wake
	local share = 1 - (1 - A.GardenDim) * e
	if share ~= gardenShown then
		gardenShown = share
		for light, built in gardenLights do
			light.Brightness = built * share
		end
	end
end

-- a garden light as it streams in: its built Brightness, then the current share
local function addGardenLight(inst)
	if inst:IsA("Light") and GARDEN_LIGHT[inst.Name] and not gardenLights[inst] and not inst:IsDescendantOf(model) then
		gardenLights[inst] = inst.Brightness
		inst.Brightness = inst.Brightness * (gardenShown or 1)
	end
end

for _, inst in garden:GetDescendants() do
	addGardenLight(inst)
end
garden.DescendantAdded:Connect(addGardenLight)
garden.DescendantRemoving:Connect(function(inst)
	gardenLights[inst] = nil
end)

for _, inst in CollectionService:GetTagged(A.Tag) do
	if inst:IsDescendantOf(model) then
		add(inst)
	end
end
CollectionService:GetInstanceAddedSignal(A.Tag):Connect(function(inst)
	if inst:IsDescendantOf(model) then
		add(inst)
	end
end)
CollectionService:GetInstanceRemovedSignal(A.Tag):Connect(remove)
RunService.Heartbeat:Connect(step)
]==]; table.insert(ARGS, 15)
FILES[16] = [==[-- The lifts on each client (phase 5o; docs/detail-notes/5o/lifts.md): the doors' slide, the landing displays and the
-- car HUD, all drawn from the server's attributes (ServerScriptService.DalbitLifts.Lifts' header has the contract) on
-- the shared clock, workspace:GetServerTimeNow(). Values come from ReplicatedStorage.DalbitLifts.Config (Kit.Lifts)
-- and the HUD's look from ReplicatedStorage.DalbitDisplay (Kit.Display).
--
-- Doors. Every leaf and seam strip tagged LeafTag slides LiftSlide times the fraction its car's doors are open: a
-- landing's (with LiftFloor) only while its car stands at that floor, from the CFrame it was first seen at (the
-- server never moves it); a car's from its Cab's CFrame times LiftShut, and one with LiftServes (the service car's
-- gates: the floors whose landing door its wall meets, comma-separated) only while the car stands at one of those
-- floors. LiftSlide is any world offset: the passenger leaves slide sideways, the service lift's leaves and gates rise.
-- Linear in time, as the dispatch reckons a reopening door. Client-side CFrames only, so nothing replicates; a leaf
-- streamed out and in again is a fresh, shut copy and is picked up by its tag.
-- Displays. Every display tagged DisplayTag (over each landing door and in each car) shows its car's number (its
-- state's Number), its car's floor (during a ride the number runs from the start floor's to the destination's, by the
-- floors' numbers: G counts as GroundN and shows G; LiftGui.floor puts the display's FloorUnit after a numeral), its
-- direction arrow (LiftGui's triangle: gliding the way the car goes and fading in and out while it rides, LiftGui.glide
-- on the shared clock; still and full otherwise, or while the player has reduce motion on), and the Korean and English
-- names of that floor (the destination's during a ride) after it on the same baseline (one row, laid out by
-- LiftBuild). A landing display (LiftFloor) whose car is the one assigned to a hall call at its floor (its Halls, read
-- in ReplicatedStorage.DalbitLifts' Halls) pulses its car's number while the car comes (LiftGui.pulse; steady with
-- reduce motion on). While its car's doors are in a Kit.Lifts.InvertStates state (opening or open, waiting for
-- passengers), a landing display whose car stands at its floor, and the car's own, fade over Kit.Display.InvertFade
-- (on the clock) to the inverted look: the Field solid InvertField, the words, the rule and the arrow InvertInk; back
-- to black glass and Led as the doors start to close.
-- The arrow fades and the number pulses by colour, toward the screen's field (its part's colour, or InvertField), as
-- the arrow's frames overlap. The displays are SurfaceGuis, not screen UI: their own font and colours, their lines
-- marked "3D display" for the screen-text check (studio/gates/tests/screen_text_test.py).
-- Call LEDs. Every LED window tagged Config's CallLedTag (over each call panel's buttons) shows, for each of its rows
-- (a way, its Hall the Halls attribute of that way's call there), while that call is lit: its arrow, and the assigned
-- car's number (that car state's Number) once one is assigned, the two centred across for that number (the row's
-- LiftGui.ledAt places); dark while it is not lit. Both ways show when both are
-- lit; the server clears a call as its car opens there.
-- Held strips. Every member tagged HeldTag (round each landing door and each car's) pulses from HeldOff to HeldLit
-- and back every HeldPulse seconds (a cosine, on the shared clock, so every strip of a car throbs together) while its
-- car's HeldAttribute is set: in the car, and at a landing (LiftFloor) only while the car stands at that floor; else
-- it stays HeldOff. Client-side colour only, so nothing replicates.
-- HUD. While the player's attribute PlayerAttribute names a car: a panel ScreenMargin in from the screen's edge
-- Kit.Lifts.Hud.Side names, in the house UI kit's look (ReplicatedStorage.DalbitDisplay, Kit.Display): black glass
-- with a faint LED edge and CornerRadius corners; the title, the current floor (TitleTextSize; while the car's Loading,
-- LoadingText at ChipTextSize in its place) and the arrow, LiftGui's triangle in a CanvasGroup (faded as one by its
-- GroupTransparency, as the frames overlap), which glides in the car's direction, fading in and out, while it rides
-- and rests full otherwise or with reduce motion on (LiftGui.glide, on the shared clock); a pill button per floor the
-- car serves (its state's Floors: the service car's are its own; highest first, in FloorColumns columns filled row by
-- row: its number and its English name; re-laid when the player is in a car serving other floors); and door open and
-- door close, each a centre bar with a chevron each side pointing out from it or in to it. Every word goes through ReplicatedStorage.DalbitPlayer.HudText
-- (LabelFont, capitals, a text role); a glyph takes its role's colour. Every button is flush black glass with a ring;
-- a floor that is one of the car's calls is lit (its ring RingLit, its labels Primary), the rest at rest (the ring
-- Ring, the labels and the door symbols Secondary). The buttons fire LiftRequest (car, "Floor", floor), (car, "Open")
-- and (car, "Close"). Sized by Kit.Display's spacing system in GUI units under a UIScale (the house HUDs' scale by
-- the viewport's height), laid out by LiftGui.place: centred in the usable height (the ScreenGui's, under the
-- topbar's inset), or, while that height is under Kit.Lifts.Hud.SmallBelow, the small layout (SmallColumns columns,
-- its bottom SmallBottom of the height up from the screen's bottom), re-laid whenever the viewport or the usable
-- screen changes. Buttons take touch, mouse and gamepad (Activated).
-- Calls. While PlayerAttribute names a car (the server's Scan finds the player aboard it), every call panel's
-- ProximityPrompts (one a way, on the parts tagged CallTag) are turned off locally, and back on once it names none: no
-- calls from inside a car (the server ignores a rider's call too).
-- Rumble. While the player's car is Riding and their character is alive, the camera takes the ride's jolt, rumble and
-- settle (ReplicatedStorage.DalbitLifts.Rumble, from the car's RideT0 and RideDuration): bound to the render step just
-- after the camera's update, laid on its fresh CFrame each frame, and taken back off just before the next update, so
-- the camera's own control and zoom never see it and it never accumulates. Unbound, with the offset taken off, as soon
-- as the ride ends, the player leaves the car (the HUD hides), or the character dies or respawns.
-- Loading (brief 26 item 12). While the player's car (PlayerAttribute's, else the car of the ride last seen) carries a
-- Ride number (the server's arrival wait: from the ride's start until the destination is ready), the client watches
-- its destination (RideTo while riding, Floor once landed Loading, as first seen for that ride): once one of the car's landing leaves
-- at that floor (LeafTag, LiftFloor) has been present for LoadQuiet seconds, and at most LoadQuietMost instances have
-- arrived under Workspace in the last LoadQuiet, it fires LiftRequest (car, "Loaded", ride) once for that ride. The leaf says the destination's stream has reached this client; the quiet says it has
-- ended. The server keeps the doors shut till then (Kit.Lifts.ArrivalLoadMax at most), the HUD reading LOADING.
-- Script (RunContext Client) at ReplicatedStorage.DalbitLifts.LiftClient. Mirror of studio/lifts/client/LiftClient.client.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local folder = script.Parent
local config = folder:WaitForChild("Config")
local cars = folder:WaitForChild("Cars")
local request = folder:WaitForChild("LiftRequest")
local player = Players.LocalPlayer

local function cfg(name: string): any
	return config:GetAttribute(name)
end

-- LiftRequest's actions and the door states, shared with Lifts
local ACTION_FLOOR, ACTION_OPEN, ACTION_CLOSE, ACTION_LOADED = "Floor", "Open", "Close", "Loaded"

local FLOORS = string.split(cfg("Floors"), ",") -- lowest first
local NUMBER, LABEL = {}, {} -- floor key -> its counter number; number -> the key shown for it
for _, key in FLOORS do
	NUMBER[key] = cfg("N_" .. key)
	LABEL[NUMBER[key]] = key
end
local function names(key: string?): (string, string)
	if not key then
		return "", ""
	end
	return cfg("Ko_" .. key) or "", cfg("En_" .. key) or ""
end

-- whether key is one of list's comma-separated keys
local function listed(list: string, key: string?): boolean
	return key ~= nil and string.find("," .. list .. ",", "," .. key .. ",", 1, true) ~= nil
end

-- the fraction car state s's doors are open at time t
local function doorFrac(s: Instance, t: number): number
	local state = s:GetAttribute("DoorState")
	if state == "Open" then
		return 1
	elseif state == "Opening" or state == "Closing" then
		local from = s:GetAttribute("DoorFrom") or 0
		local t0, d = s:GetAttribute("DoorT0") or t, s:GetAttribute("DoorDuration") or 0
		local k = if d > 0 then math.clamp((t - t0) / d, 0, 1) else 1
		return if state == "Opening" then from + (1 - from) * k else from * (1 - k)
	end
	return 0
end

-- what car state s's counter shows at time t: the floor label, and the floor whose names go with it
local function shown(s: Instance, t: number): (string, string?)
	if s:GetAttribute("Riding") then
		local a, b = s:GetAttribute("RideFrom"), s:GetAttribute("RideTo")
		local na, nb = NUMBER[a], NUMBER[b]
		local t0, d = s:GetAttribute("RideT0"), s:GetAttribute("RideDuration")
		if na and nb and t0 and d and d > 0 then
			local n = math.round(na + (nb - na) * math.clamp((t - t0) / d, 0, 1))
			return LABEL[n] or tostring(n), b
		end
	end
	local floor = s:GetAttribute("Floor")
	return floor or "", floor
end

-- a 3D display's text (its SurfaceGui's own, not screen UI: HudText is the HUD's)
local function setText(label: Instance?, text: string)
	if label and label.Text ~= text then
		label.Text = text -- 3D display
	end
end

-- o's property prop to value, only when it changes (o may be missing: a display streamed in part)
local function set(o: Instance?, prop: string, value: any)
	if o and (o :: any)[prop] ~= value then
		(o :: any)[prop] = value
	end
end

-- ---------------------------------------------------------------- tagged parts
local leaves = {} -- leaf -> the CFrame it was first seen at
local displays = {} -- display part -> true
local strips = {} -- held strip member -> true
local callPanels = {} -- call panel part -> true
local leds = {} -- call LED window part -> true

local function watch(tag: string, set, value: (Instance) -> any)
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(part)
		if part:IsA("BasePart") then
			set[part] = value(part)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(part)
		set[part] = nil
	end)
	for _, part in CollectionService:GetTagged(tag) do
		if part:IsA("BasePart") then
			set[part] = value(part)
		end
	end
end
watch(cfg("LeafTag"), leaves, function(part)
	return part.CFrame
end)
watch(cfg("DisplayTag"), displays, function()
	return true
end)
watch(cfg("CallTag"), callPanels, function()
	return true
end)
watch(cfg("HeldTag"), strips, function()
	return true
end)
local LED_TAG, HALLS = cfg("CallLedTag"), cfg("HallsName") -- Lifts' Config publishes both (Kit.Lifts)
if LED_TAG then
	watch(LED_TAG, leds, function()
		return true
	end)
end

-- the lit hall calls (ReplicatedStorage.DalbitLifts' Halls: per bank, floor and way, the assigned car's name, "" before
-- one is assigned; the car stays named while it stands open for the call, until its doors begin to close; absent
-- otherwise), or nil while the server publishes none
local function halls(): Instance?
	return if HALLS then folder:FindFirstChild(HALLS) else nil
end

-- the held strips: each pulses while its car is held (and, at a landing, stands there), else HeldOff
local HELD, HELD_PULSE = cfg("HeldAttribute"), cfg("HeldPulse")
local HELD_OFF, HELD_LIT = cfg("HeldOff"), cfg("HeldLit")
local function held(t: number)
	local glow = HELD_OFF:Lerp(HELD_LIT, (1 - math.cos(2 * math.pi * t / HELD_PULSE)) / 2)
	for strip in strips do
		local s = cars:FindFirstChild(strip:GetAttribute("LiftCar") or "")
		local on = s ~= nil and s:GetAttribute(HELD) == true
		local floor = strip:GetAttribute("LiftFloor")
		if on and floor and (s:GetAttribute("Floor") ~= floor or s:GetAttribute("Riding")) then
			on = false
		end
		local colour = if on then glow else HELD_OFF
		if strip.Color ~= colour then
			strip.Color = colour
		end
	end
end

local function doors(t: number)
	for leaf, first in leaves do
		local s = cars:FindFirstChild(leaf:GetAttribute("LiftCar") or "")
		local slide = leaf:GetAttribute("LiftSlide")
		if s and slide then
			local floor = leaf:GetAttribute("LiftFloor")
			local shut, f = first, 0
			if floor then
				if s:GetAttribute("Floor") == floor and not s:GetAttribute("Riding") then
					f = doorFrac(s, t)
				end
			else
				local cab = leaf.Parent and leaf.Parent:IsA("Model") and leaf.Parent.PrimaryPart
				local offset = leaf:GetAttribute("LiftShut")
				shut = if cab and offset then cab.CFrame * offset else first
				local serves = leaf:GetAttribute("LiftServes")
				if not serves or (not s:GetAttribute("Riding") and listed(serves, s:GetAttribute("Floor"))) then
					f = doorFrac(s, t)
				end
			end
			local goal = shut + slide * f
			if leaf.CFrame ~= goal then
				leaf.CFrame = goal
			end
		end
	end
end

-- the arrow's glide (Kit.Display, from ReplicatedStorage.DalbitDisplay; LiftGui.glide, on the server clock so every
-- arrow glides together)
local LiftGui = require(folder:WaitForChild("LiftGui"))
local look = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local function kit(name: string): any
	return look:GetAttribute(name)
end
local D = setmetatable({}, { -- Kit.Display's spacing system, glide, arrow and pulse, read by name, for LiftGui
	__index = function(_, name)
		return kit(name)
	end,
})
local GLIDE, PERIOD = kit("ArrowGlide"), kit("ArrowPeriod")
local TALL = 1 + GLIDE -- an arrow's box over its height (LiftBuild's ArrowBox)

-- the inverted look (Kit.Display's InvertField and InvertInk, faded over InvertFade) in the door states
-- Kit.Lifts.InvertStates
local INVERT_STATES = {}
for _, state in string.split(cfg("InvertStates"), ",") do
	INVERT_STATES[state] = true
end
local INK, INVERT_INK, INVERT_FIELD = kit("Led"), kit("InvertInk"), kit("InvertField")
local FADE = kit("InvertFade")

-- whether display plate (of car state s) takes the inverted look: its car's doors in an InvertStates state, and over a
-- landing door (LiftFloor) only while the car stands at that floor
local function invertOf(plate: BasePart, s: Instance): boolean
	local floor = plate:GetAttribute("LiftFloor")
	if floor and (s:GetAttribute("Floor") ~= floor or s:GetAttribute("Riding")) then
		return false
	end
	return INVERT_STATES[s:GetAttribute("DoorState")] == true
end

-- whether landing display plate's car (state s) is the one assigned to a hall call at its floor, or standing open for
-- one it served there: one of its Halls names that car
local function coming(plate: BasePart, s: Instance, lit: Instance?): boolean
	local list = plate:GetAttribute("Halls")
	if not (lit and list) then
		return false
	end
	for _, name in string.split(list, ",") do
		if lit:GetAttribute(name) == s.Name then
			return true
		end
	end
	return false
end

-- a display's parts (LiftBuild's names), found once a SurfaceGui
local seen = setmetatable({}, { __mode = "k" }) -- display part -> its record
local function record(plate: BasePart, gui: SurfaceGui)
	local rec = seen[plate]
	if rec and rec.gui == gui then
		return rec
	end
	local box = gui:FindFirstChild("ArrowBox")
	local arrows = {}
	for _, a in if box then box:GetChildren() else {} do
		local frames = {}
		for _, f in a:GetChildren() do
			if f:IsA("Frame") then
				table.insert(frames, f)
			end
		end
		table.insert(arrows, { frame = a, dir = a:GetAttribute("Dir") or 0, frames = frames })
	end
	local labels = {}
	for _, o in gui:GetChildren() do
		if o:IsA("TextLabel") and o.Name ~= "Car" then
			table.insert(labels, o)
		end
	end
	rec = {
		gui = gui,
		field = gui:FindFirstChild("Field"),
		rule = gui:FindFirstChild("Rule"),
		car = gui:FindFirstChild("Car"),
		number = gui:FindFirstChild("Number"),
		unit = gui:FindFirstChild("Unit"),
		name = gui:FindFirstChild("Name"),
		labels = labels, -- every word but the car's number, which may pulse
		arrows = arrows,
		on = nil, -- the inverted look it is fading to (nil: not drawn yet, so it takes the look at once)
		t0 = -math.huge, -- when that fade began
	}
	seen[plate] = rec
	return rec
end

-- every display at server time t; still: the player has reduce motion on
local function boards(t: number, still: boolean)
	local lit = halls()
	for plate in displays do
		local s = cars:FindFirstChild(plate:GetAttribute("LiftCar") or "")
		local gui = plate:FindFirstChildOfClass("SurfaceGui")
		if s and gui then
			local rec = record(plate, gui)
			-- the inverted look: how far toward it, faded on the clock (at once on a display first drawn)
			local on = invertOf(plate, s)
			if rec.on ~= on then
				rec.t0 = if rec.on == nil then -math.huge else t
				rec.on = on
			end
			local k = math.clamp((t - rec.t0) / FADE, 0, 1)
			local inv = if on then k else 1 - k
			local ink = INK:Lerp(INVERT_INK, inv)
			local field = plate.Color:Lerp(INVERT_FIELD, inv) -- what the screen shows behind the ink
			set(rec.field, "BackgroundTransparency", 1 - inv)
			set(rec.rule, "BackgroundColor3", ink)
			for _, label in rec.labels do
				set(label, "TextColor3", ink) -- 3D display
			end
			-- the car's number, pulsing while it comes to a hall call here
			local number = s:GetAttribute("Number")
			if number then
				setText(rec.car, number)
			end
			local share = if coming(plate, s, lit) then LiftGui.pulse(t, still, D) else 1
			set(rec.car, "TextColor3", field:Lerp(ink, share)) -- 3D display
			-- the floor, its unit and its names
			local text, floor = shown(s, t)
			local figure, unit = LiftGui.floor(text, plate:GetAttribute("FloorUnit") or "")
			setText(rec.number, figure)
			setText(rec.unit, unit)
			local ko, en = names(floor)
			setText(rec.name, if floor then LiftGui.names(ko, en) else "")
			-- the arrow: the car's way, gliding and fading while it rides
			local dir = s:GetAttribute("Dir") or 0
			local offset, glow = LiftGui.glide(t, dir, s:GetAttribute("Riding") == true and not still, PERIOD, GLIDE)
			local color = field:Lerp(ink, glow)
			local at = UDim2.fromScale(0, (1 - 1 / TALL) / 2 + offset / TALL)
			for _, a in rec.arrows do
				local shows = a.dir ~= 0 and a.dir == math.sign(dir)
				set(a.frame, "Visible", shows)
				if shows then
					set(a.frame, "Position", at)
					LiftGui.paint(a.frames, color)
				end
			end
		end
	end
end

-- every call LED: each row's arrow while its call is lit, and the assigned car's number once one is
local function lamps()
	local lit = halls()
	for led in leds do
		local gui = led:FindFirstChildOfClass("SurfaceGui")
		for _, row in if gui then gui:GetChildren() else {} do
			local hall = row:GetAttribute("Hall")
			if hall then
				local car = if lit then lit:GetAttribute(hall) else nil
				local arrow, number = row:FindFirstChild("Arrow"), row:FindFirstChild("Number")
				set(arrow, "Visible", car ~= nil)
				local s = if car and car ~= "" then cars:FindFirstChild(car) else nil
				local text = if s then s:GetAttribute("Number") or "" else ""
				setText(number, text)
				-- the line's content centred across for that number (LiftBuild's places, LiftGui.ledAt)
				local arrowAt, numberAt = LiftGui.ledAt(text)
				local a, n = row:GetAttribute(arrowAt), row:GetAttribute(numberAt)
				if a and n then
					set(arrow, "Position", UDim2.fromScale(a.X, a.Y))
					set(number, "Position", UDim2.fromScale(n.X, n.Y))
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- the HUD
local HudText = require(ReplicatedStorage:WaitForChild("DalbitPlayer"):WaitForChild("HudText"))
local HUD = setmetatable({}, { -- Kit.Lifts.Hud's values, read from Config by name, for LiftGui
	__index = function(_, name)
		return cfg(name)
	end,
})
local RING_WIDTH, WEIGHT = kit("RingWidth"), kit("GlyphWeight")
local ROUND = UDim.new(0.5, 0) -- a full round: buttons and the glyphs' bars

local gui = Instance.new("ScreenGui")
gui.Name = "LiftHud"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local uiScale = Instance.new("UIScale") -- the house HUDs' scale (LiftGui.scale); every size below is in GUI units
uiScale.Parent = gui

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

-- a line round `parent`'s border in `color` at `transparency`, RingWidth wide
local function ring(parent: Instance, color: Color3, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Transparency = transparency
	s.Thickness = RING_WIDTH
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- a glyph's bars (LiftGui's) in a frame `size` square named `name`, centred in `parent`, in text role `role`'s
-- colour (a glyph reads as text)
local function glyph(parent: Instance, name: string, bars: { LiftGui.Bar }, w: number, h: number, role: string): Frame
	local g = Instance.new("Frame")
	g.Name = name
	g.AnchorPoint = Vector2.new(0.5, 0.5)
	g.Position = UDim2.fromScale(0.5, 0.5)
	g.Size = UDim2.fromOffset(w, h)
	g.BackgroundTransparency = 1
	for _, b in bars do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.new(0.5, b.x, 0.5, b.y)
		bar.Size = UDim2.fromOffset(b.length, WEIGHT)
		bar.Rotation = b.rotation
		bar.BackgroundColor3 = kit("Text" .. role)
		bar.BackgroundTransparency = kit("Text" .. role .. "Transparency")
		bar.BorderSizePixel = 0
		corner(bar, ROUND)
		bar.Parent = g
	end
	g.Parent = parent
	return g
end

-- the black-glass panel with its edge line
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.BackgroundColor3 = kit("Glass")
panel.BackgroundTransparency = kit("GlassTransparency")
panel.BorderSizePixel = 0
panel.Parent = gui
corner(panel, UDim.new(0, kit("CornerRadius")))
ring(panel, kit("GlassEdge"), kit("GlassEdgeTransparency"))

-- a flush black-glass pill button with its ring at rest
local function button(name: string, parent: Instance): (TextButton, UIStroke)
	local b = HudText.new("TextButton", nil) :: TextButton
	b.Name = name
	b.BackgroundColor3 = kit("Button")
	b.BackgroundTransparency = kit("ButtonTransparency")
	b.BorderSizePixel = 0
	corner(b, ROUND)
	local r = ring(b, kit("Ring"), kit("RingTransparency"))
	b.Parent = parent
	return b, r
end

local current = nil -- the car the player is in (its state Configuration's name), or nil

-- the title: the current floor at TitleTextSize, ChipPaddingX in as the buttons' numbers, and the arrow at the right
local title = Instance.new("Frame")
title.Name = "Title"
title.BackgroundTransparency = 1
title.Parent = panel
local titleFloor = HudText.new("TextLabel", title, { size = "Title" }) :: TextLabel
titleFloor.Name = "Floor"
titleFloor.TextXAlignment = Enum.TextXAlignment.Left
-- in the floor's place while the car is Loading (landed, its doors shut till the riders' destination has streamed in):
-- LoadingText at the chips' size, so the word fits where the floor's few digits stand
local titleLoading = HudText.new("TextLabel", title, { text = cfg("LoadingText") }) :: TextLabel
titleLoading.Name = "Loading"
titleLoading.TextXAlignment = Enum.TextXAlignment.Left
titleLoading.Visible = false
-- the arrow's glide: as tall as the title, as wide as the arrow; a CanvasGroup, so the arrow's overlapping frames fade
-- as one (its GroupTransparency)
local arrowCell = Instance.new("CanvasGroup")
arrowCell.Name = "Arrow"
arrowCell.BackgroundTransparency = 1
arrowCell.Parent = title
local glyphs = {} -- 1 (up) and -1 (down) -> the arrow's frame, drawn by fit at the layout's arrow size

-- the floor buttons' grid: the highest floor first, filled row by row
local floors = Instance.new("Frame")
floors.Name = "Floors"
floors.BackgroundTransparency = 1
floors.Parent = panel

local floorButtons = {} -- floor key -> { button, ring, labels, lit, slot }: every live floor's, shown for the cars
-- serving it
for _, key in FLOORS do
	local b, r = button("Floor_" .. key, floors)
	local _, en = names(key) -- screen UI is English only (docs/ops/rules.md "Screen UI")
	local labels = {
		HudText.new("TextLabel", b, { text = key, role = "Secondary" }),
		HudText.new("TextLabel", b, { text = en, role = "Secondary" }),
	}
	labels[1].Name, labels[2].Name = "Number", "En"
	for _, label in labels do
		label.TextXAlignment = Enum.TextXAlignment.Left
	end
	b.Activated:Connect(function()
		if current then
			request:FireServer(current, ACTION_FLOOR, key)
		end
	end)
	floorButtons[key] = { button = b, ring = r, labels = labels, lit = false, slot = 0 }
end

-- the floors the player's car serves (its state's Floors, else every live floor): their buttons shown, highest first
-- (slot 1 is the highest, as on a lift's panel), the others hidden; and the widest number and English name among them
-- at ChipTextSize, which size every floor button. Set by serve when the car's floors change
local served, shownCount = nil, 0
local numberW, nameW = 0, 0
local laidFor = nil -- the last fit's viewport height, usable height and width and the served floors, as one key
local function serve(list: string)
	if list == served then
		return
	end
	served = list
	local keys = {}
	for _, key in FLOORS do
		if listed(list, key) then
			table.insert(keys, key)
		end
	end
	numberW, nameW = 0, 0
	for _, key in keys do
		local _, en = names(key)
		numberW = math.max(numberW, HudText.width(key, "Chip"))
		nameW = math.max(nameW, HudText.width(en, "Chip"))
	end
	for key, entry in floorButtons do
		local at = table.find(keys, key)
		entry.slot = if at then #keys - at + 1 else 0
		entry.button.Visible = at ~= nil
	end
	shownCount = #keys
	laidFor = nil
end
serve(cfg("Floors"))

local doorRow = Instance.new("Frame")
doorRow.Name = "Doors"
doorRow.BackgroundTransparency = 1
doorRow.Parent = panel
local doorButtons = {} -- door open and door close, each with its symbol centred in it at rest (Secondary)
for _, d in { { name = "Open", action = ACTION_OPEN, open = true }, { name = "Close", action = ACTION_CLOSE, open = false } } do
	local b = button(d.name, doorRow)
	b.Activated:Connect(function()
		if current then
			request:FireServer(current, d.action)
		end
	end)
	table.insert(doorButtons, { button = b, open = d.open })
end

-- Lays the HUD out for the viewport's height (its scale), the usable screen (the ScreenGui's size, under the
-- topbar's inset) and the served floors (serve), by LiftGui.place; only when one of them changes.
local function fit()
	local camera = workspace.CurrentCamera
	local viewH = if camera then camera.ViewportSize.Y else kit("ReferenceHeight")
	local size = gui.AbsoluteSize
	local key = string.format("%g %g %g %s", viewH, size.Y, size.X, served)
	if key == laidFor then
		return
	end
	laidFor = key
	local at = LiftGui.place(viewH, size.Y, size.X, shownCount, numberW, nameW, HUD, D)
	local l = at.layout
	local pad, chipH, chipPad, gap = D.PanelPadding, D.ChipHeight, D.ChipPaddingX, D.RowGap
	uiScale.Scale = at.scale
	panel.Position = UDim2.fromOffset(at.left, at.top)
	panel.Size = UDim2.fromOffset(l.panelW, l.panelH)
	title.Position = UDim2.fromOffset(pad, pad)
	title.Size = UDim2.fromOffset(l.gridW, chipH)
	titleFloor.Position = UDim2.fromOffset(chipPad, 0)
	titleFloor.Size = UDim2.new(1, -2 * chipPad - l.arrowW, 1, 0)
	titleLoading.Position = titleFloor.Position
	titleLoading.Size = titleFloor.Size
	arrowCell.Position = UDim2.new(1, -chipPad - l.arrowW, 0, 0)
	arrowCell.Size = UDim2.new(0, l.arrowW, 1, 0)
	for dir, g in glyphs do
		g:Destroy()
		glyphs[dir] = nil
	end
	for _, dir in { 1, -1 } do
		local g = Instance.new("Frame")
		g.Name = if dir > 0 then "Up" else "Down"
		g.AnchorPoint = Vector2.new(0.5, 0.5)
		g.Position = UDim2.fromScale(0.5, 0.5)
		g.Size = UDim2.fromOffset(l.arrowW, l.arrow)
		g.BackgroundTransparency = 1
		g.Visible = false
		-- in the Primary role's colour (a glyph reads as text); its transparency is the group's
		LiftGui.draw(g, LiftGui.triangle(l.arrow, dir, D), kit("TextPrimary"))
		g.Parent = arrowCell
		glyphs[dir] = g
	end
	floors.Position = UDim2.fromOffset(pad, pad + chipH + D.SectionGap)
	floors.Size = UDim2.fromOffset(l.gridW, l.floorsH)
	for _, entry in floorButtons do
		local x, y, w, h = LiftGui.slot(l, math.max(entry.slot, 1), D)
		entry.button.Position = UDim2.fromOffset(x, y)
		entry.button.Size = UDim2.fromOffset(w, h)
		entry.labels[1].Position = UDim2.fromOffset(chipPad, 0)
		entry.labels[1].Size = UDim2.new(0, numberW, 1, 0)
		entry.labels[2].Position = UDim2.fromOffset(chipPad + numberW + gap, 0)
		entry.labels[2].Size = UDim2.new(1, -(2 * chipPad + numberW + gap), 1, 0)
	end
	doorRow.Position = UDim2.fromOffset(pad, pad + chipH + D.SectionGap + l.floorsH + D.SectionGap)
	doorRow.Size = UDim2.fromOffset(l.gridW, chipH)
	for i, entry in doorButtons do
		entry.button.Position = UDim2.fromOffset((i - 1) * (l.doorW + gap), 0)
		entry.button.Size = UDim2.fromOffset(l.doorW, chipH)
		local old = entry.button:FindFirstChild("Symbol")
		if old then
			old:Destroy()
		end
		local bars, w = LiftGui.door(l.door, WEIGHT, entry.open)
		glyph(entry.button, "Symbol", bars, w, l.door, "Secondary")
	end
end

-- the title's arrow for car state s at server time t: its direction's triangle, gliding while the car rides (LiftGui.glide,
-- on the shared clock), resting in place and full otherwise or when still (reduce motion); faded by the group
local LIT = kit("TextPrimaryTransparency")
local function arrow(s: Instance, t: number, still: boolean)
	local dir = s:GetAttribute("Dir") or 0
	for d, g in glyphs do
		g.Visible = d == math.sign(dir)
	end
	local g = glyphs[math.sign(dir)]
	if g then
		local offset, lit = LiftGui.glide(t, dir, s:GetAttribute("Riding") == true and not still, PERIOD, GLIDE)
		g.Position = UDim2.new(0.5, 0, 0.5, offset * g.Size.Y.Offset)
		arrowCell.GroupTransparency = 1 - lit * (1 - LIT)
	end
end

gui.Parent = player:WaitForChild("PlayerGui")

-- a floor button lit (its ring RingLit, its labels Primary) or at rest (its ring Ring, its labels Secondary)
local function light(entry, lit: boolean)
	if entry.lit == lit then
		return
	end
	entry.lit = lit
	entry.ring.Color = if lit then kit("RingLit") else kit("Ring")
	entry.ring.Transparency = if lit then 0 else kit("RingTransparency")
	for _, label in entry.labels do
		HudText.role(label, if lit then "Primary" else "Secondary")
	end
end

-- ---------------------------------------------------------------- the ride's rumble
local Rumble = require(folder:WaitForChild("Rumble"))
local RUMBLE = setmetatable({}, { -- Rumble's values (Kit.Lifts.Rumble and RideFar), read from Config by name
	__index = function(_, name)
		return cfg(name)
	end,
})
local UNDO, SHAKE = "LiftRumbleUndo", "LiftRumble" -- the render step bindings' names
local shaking = false -- bound
local applied, shaken = CFrame.identity, nil -- the offset laid on, and the camera it is on

-- the car state the player is riding in, while their character is alive with a root
local function riding(): Instance?
	local s = cars:FindFirstChild(player:GetAttribute(cfg("PlayerAttribute")) or "")
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if s and s:GetAttribute("Riding") and humanoid and humanoid.Health > 0 and humanoid.RootPart then
		return s
	end
	return nil
end

-- takes the offset back off the camera it was laid on
local function undo()
	if shaken and applied ~= CFrame.identity then
		shaken.CFrame *= applied:Inverse()
	end
	applied, shaken = CFrame.identity, nil
end

local function stopRumble()
	if shaking then
		shaking = false
		RunService:UnbindFromRenderStep(UNDO)
		RunService:UnbindFromRenderStep(SHAKE)
	end
	undo()
end

local function startRumble()
	if shaking then
		return
	end
	shaking = true
	-- before the camera's update: last frame's offset off, so the camera works from its own CFrame
	RunService:BindToRenderStep(UNDO, Enum.RenderPriority.Camera.Value - 1, undo)
	-- after it: this frame's offset on, at the ride's time on the server clock
	RunService:BindToRenderStep(SHAKE, Enum.RenderPriority.Camera.Value + 1, function()
		local s = riding()
		local camera = workspace.CurrentCamera
		if not (s and camera) then
			stopRumble()
			return
		end
		local t0, d = s:GetAttribute("RideT0"), s:GetAttribute("RideDuration")
		if t0 and d then
			local x, y, roll = Rumble.at(workspace:GetServerTimeNow() - t0, d, RUMBLE)
			applied, shaken = CFrame.new(x, y, 0) * CFrame.Angles(0, 0, roll), camera
			camera.CFrame *= applied
		end
	end)
end

-- a death, a departing character or a new one takes the rumble off at once
local function watchCharacter(character: Model)
	stopRumble()
	character:WaitForChild("Humanoid").Died:Connect(stopRumble)
end
player.CharacterAdded:Connect(watchCharacter)
player.CharacterRemoving:Connect(stopRumble)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end

-- every call panel's prompts (one a way) on, or off while the player is in a car; looked up each frame, as a panel
-- streamed in again is a fresh copy with its prompts on
local function prompts(on: boolean)
	for part in callPanels do
		for _, prompt in part:GetDescendants() do
			if prompt:IsA("ProximityPrompt") and prompt.Enabled ~= on then
				prompt.Enabled = on
			end
		end
	end
end

-- whether the player has reduce motion on (the player attribute Config's ReduceMotion names; Kit.Settings): no
-- rumble, every arrow still and full, the car numbers steady
local function calm(): boolean
	local name = cfg("ReduceMotion")
	return name ~= nil and player:GetAttribute(name) == true
end

local function hud(t: number, still: boolean)
	current = player:GetAttribute(cfg("PlayerAttribute"))
	local s = current and cars:FindFirstChild(current)
	gui.Enabled = s ~= nil
	prompts(current == nil)
	if riding() and not still then
		startRumble()
	else
		stopRumble()
	end
	if not s then
		return
	end
	serve(s:GetAttribute("Floors") or cfg("Floors"))
	fit()
	local label = shown(s, t)
	HudText.text(titleFloor, label)
	local loading = s:GetAttribute("Loading") == true
	titleFloor.Visible = not loading
	titleLoading.Visible = loading
	arrow(s, t, still)
	local calls = {}
	for _, key in string.split(s:GetAttribute("Calls") or "", ",") do
		calls[key] = true
	end
	for key, entry in floorButtons do
		light(entry, calls[key] == true)
	end
end

-- ---------------------------------------------------------------- the arrival's load
local QUIET, QUIET_MOST = cfg("LoadQuiet"), cfg("LoadQuietMost")
local added = 0 -- instances arrived under Workspace since the last frame
workspace.DescendantAdded:Connect(function()
	added += 1
end)
local recent = {} -- { t, n } a frame: the instances that arrived by each frame within the last QUIET
local ride = nil -- the ride watched: { car, id, to, since (when its destination's landing was first present), sent }

-- whether one of car's landing leaves at floor is present (streamed in)
local function landed(car: string, floor: string): boolean
	for leaf in leaves do
		if leaf.Parent and leaf:GetAttribute("LiftCar") == car and leaf:GetAttribute("LiftFloor") == floor then
			return true
		end
	end
	return false
end

-- each frame: the arrivals counted; the player's ride's destination reported Loaded once it holds
local function load(t: number)
	table.insert(recent, { t, added })
	added = 0
	while recent[1][1] <= t - QUIET do
		table.remove(recent, 1)
	end
	local name = player:GetAttribute(cfg("PlayerAttribute")) or (ride and ride.car)
	local s = name and cars:FindFirstChild(name)
	local id = s and s:GetAttribute("Ride")
	if not id then
		ride = nil
		return
	end
	if not ride or ride.car ~= name or ride.id ~= id then
		-- the destination: RideTo while riding, Floor once landed loading; neither yet: not this frame
		local to = if s:GetAttribute("Riding") then s:GetAttribute("RideTo")
			elseif s:GetAttribute("Loading") then s:GetAttribute("Floor")
			else nil
		if not to then
			return
		end
		ride = { car = name, id = id, to = to, since = nil, sent = false }
	end
	if ride.sent then
		return
	end
	if not landed(name, ride.to) then
		ride.since = nil
		return
	end
	ride.since = ride.since or t
	if t - ride.since < QUIET then
		return -- the window wholly after the landing streamed in: it may come in the stream's first batch
	end
	local n = 0
	for _, entry in recent do
		n += entry[2]
	end
	if n <= QUIET_MOST then
		ride.sent = true
		request:FireServer(name, ACTION_LOADED, id)
	end
end

RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	local still = calm()
	doors(t)
	boards(t, still)
	lamps()
	held(t)
	hud(t, still)
	load(t)
end)
]==]; table.insert(ARGS, 16)
FILES[17] = [==[-- The shared client motion script (item 19.4; README section 13): slow, small ambient motion on each client, never on
-- the server, so nothing replicates and the snapshot stays stable. Build.motion clones it once into a Building's
-- root, sets every Kit.Motion value as an attribute on it and enables it (RunContext Client). It finds the moving
-- pieces under its parent by their CollectionService tags (the attributes FlickerTag, FanTag, SwayTag, SteamTag),
-- follows them as they stream in and out (GetInstanceAddedSignal / GetInstanceRemovedSignal), assumes no parent
-- model, keeps each piece's rest state and moves only those within the Range attribute of the camera, putting a
-- piece back at rest when the camera leaves its range. Per effect:
--   Flicker  fire lights (Brightness) and ember parts (Color) dim to between FlickerMin and 1 of their rest value,
--            along a smooth noise FlickerRate steps a second; a light and its ember part share the noise, so they
--            flicker together. A grill's ember bed (a FlickerTag part named EmberName) and its light are the Ember
--            effect's instead
--   Ember    (brief 22 item 20) a grill's ember bed, the grill tables' and the communal trench's: it takes EmberColor
--            as its rest colour whatever it was built with. While lit (anyone sits at its table, found by the
--            SeatedAttribute attribute on the table's model; an ember with no table is lit) and the player's reduce
--            motion is off, it eases in over EmberEase seconds: the colour drifts toward EmberDriftColor along a
--            slow noise (EmberDriftRate steps a second, a random phase per ember), its light dips by up to
--            EmberLightDip along another (EmberLightRate), and a ParticleEmitter made here rises EmberSparkRate
--            fleck-sized sparks a second that fade out before the grate's top. Not lit, or reduce motion on (the
--            player attribute ReduceMotion names): a steady glow at rest, no sparks
--   Fan      a fan's Blades model turns about its Pivot attribute at FanSpeed degrees a second
--   Sway     each tree-canopy part leans about its tree's Pivot attribute, SwayAngle either way over SwayPeriod
--   Steam    a stone pot's steam ParticleEmitter takes the Steam values and runs
--   Smoke    (phase 5c3, by the SmokeTag attribute) a grill's smoke ParticleEmitter takes the Smoke values and runs
--   Ripple   (phase 5c3, by the RippleTag attribute) a channel's ripple sheet bobs RippleAmplitude and tilts
--            RippleTilt degrees about its long axis, a quarter period apart, over RipplePeriod
-- A piece's place in plan sets its phase, so neighbouring pieces don't move in step. Phase 5c3 extends it.
-- Mirror of studio/build/Build/Ambient.client.luau in the project folder.
local RunService = game:GetService("RunService")
if not RunService:IsClient() then
	return
end
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local TURN = 2 * math.pi -- a full turn, in radians
local root = script.Parent
-- the Kit.Motion values, read live from the script's attributes (so they can be tuned in Play)
local M = setmetatable({}, {
	__index = function(_, name)
		return script:GetAttribute(name)
	end,
})

-- each moving part's CFrame in its piece's Pivot frame, taken the first time it is seen: only this script moves it
-- and only on this client, so a part first seen (built, or streamed in) is at rest
local offsetOf = setmetatable({}, { __mode = "k" })

-- put piece's parts (the piece itself when it is a part, else the parts under it, which may stream in one by one) at
-- `turn`, a rotation about the CFrame `pivot`; CFrame.identity puts them back at rest
local function turnAbout(piece, pivot, turn)
	local function place(part)
		local offset = offsetOf[part]
		if not offset then
			offset = pivot:ToObjectSpace(part.CFrame)
			offsetOf[part] = offset
		end
		part.CFrame = pivot * turn * offset
	end
	if piece:IsA("BasePart") then
		place(piece)
	else
		for _, d in piece:GetDescendants() do
			if d:IsA("BasePart") then
				place(d)
			end
		end
	end
end

-- a flicker's level at time t for a piece at `at`: FlickerMin to 1
local function flicker(at, t)
	local n = math.clamp(math.noise(t * M.FlickerRate, at.X, at.Z) + 1 / 2, 0, 1)
	return M.FlickerMin + (1 - M.FlickerMin) * n
end

-- a grill's ember bed: a part named EmberName (the tag is the Flicker effect's, FlickerTag)
local function isEmber(piece)
	return piece:IsA("BasePart") and piece.Name == M.EmberName
end

-- whether the local player has reduce motion on (the player attribute ReduceMotion names, set from Kit.Settings)
local function reduced()
	local name = M.ReduceMotion
	return name ~= nil and Players.LocalPlayer:GetAttribute(name) == true
end

-- the grill table's model above an ember: the one carrying the SeatedAttribute attribute, else nil (the trench's)
local function tableOf(piece)
	local m = piece.Parent
	while m and m ~= root and m ~= workspace do
		if m:GetAttribute(M.SeatedAttribute) ~= nil then
			return m
		end
		m = m.Parent
	end
	return nil
end

-- a table model's Seats, kept as parts of it stream in and out
local seatsOf = setmetatable({}, { __mode = "k" })
local function seatsIn(model)
	local seats = seatsOf[model]
	if not seats then
		seats = {}
		for _, d in model:GetDescendants() do
			if d:IsA("Seat") then
				table.insert(seats, d)
			end
		end
		model.DescendantAdded:Connect(function(d)
			if d:IsA("Seat") then
				table.insert(seats, d)
			end
		end)
		seatsOf[model] = seats
	end
	return seats
end

-- whether anyone sits at a table model (a Seat streamed out is dropped)
local function occupied(model)
	local seats = seatsIn(model)
	for i = #seats, 1, -1 do
		local s = seats[i]
		if not s.Parent then
			table.remove(seats, i)
		elseif s.Occupant then
			return true
		end
	end
	return false
end

local function approach(value, target, step)
	if value < target then
		return math.min(value + step, target)
	end
	return math.max(value - step, target)
end

-- the face of a part that points most nearly up (a Kit.cylinder's runs along its local X, a Kit.box's is Top)
local function upFace(part)
	local best, bestUp = Enum.NormalId.Top, -math.huge
	for _, face in Enum.NormalId:GetEnumItems() do
		local up = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(face)).Y
		if up > bestUp then
			best, bestUp = face, up
		end
	end
	return best
end

-- an ember's spark emitter, made here (client side only) the first time it is wanted
local function sparksOf(piece, rest)
	local e = rest.sparks
	if e and e.Parent == piece then
		return e
	end
	e = Instance.new("ParticleEmitter")
	e.Name = "Sparks"
	e.EmissionDirection = upFace(piece)
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface -- from the bed's top face, not from inside it
	e.Enabled = false
	e.Rate = M.EmberSparkRate
	e.Lifetime = NumberRange.new(M.EmberSparkLife)
	e.Speed = NumberRange.new(M.EmberSparkSpeed)
	e.SpreadAngle = Vector2.new(M.EmberSparkSpread, M.EmberSparkSpread)
	e.Size = NumberSequence.new(M.EmberSparkSize)
	e.Color = ColorSequence.new(M.EmberSparkColor)
	e.LightEmission = 1
	e.LightInfluence = 0
	-- opaque for the first half of its life, then fading out
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1 / 2, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = piece
	rest.sparks = e
	return e
end

-- a steam or smoke emitter's look, from the values named prefix .. Rate, Life, Speed, Size and Transparency
-- (prefix "Steam" or "Smoke"): puffs that grow to twice their Size as they rise, fading in to their Transparency
-- halfway through their life and out again
local function puffLook(e, prefix)
	local size = M[prefix .. "Size"]
	e.Rate = M[prefix .. "Rate"]
	e.Lifetime = NumberRange.new(M[prefix .. "Life"])
	e.Speed = NumberRange.new(M[prefix .. "Speed"])
	e.Size = NumberSequence.new(size, 2 * size)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1 / 2, M[prefix .. "Transparency"]),
		NumberSequenceKeypoint.new(1, 1),
	})
end

-- one effect: the tag attribute naming its pieces; rest(piece), what to keep of a piece at rest; step(piece, rest,
-- t, at), how to move it at time t (seconds) when it is at `at` within range; stop(piece, rest), back to rest
local effects = {
	Flicker = {
		tag = "FlickerTag",
		-- not a grill's ember bed or the light on it (the Ember effect's)
		accepts = function(piece)
			return not isEmber(piece) and not (piece:IsA("Light") and piece.Parent ~= nil and isEmber(piece.Parent))
		end,
		rest = function(piece)
			return {
				brightness = if piece:IsA("Light") then piece.Brightness else nil,
				color = if piece:IsA("BasePart") then piece.Color else nil,
			}
		end,
		step = function(piece, rest, t, at)
			local k = flicker(at, t)
			if rest.brightness then
				piece.Brightness = rest.brightness * k
			elseif rest.color then
				piece.Color = rest.color:Lerp(Color3.new(), 1 - k)
			end
		end,
		stop = function(piece, rest)
			if rest.brightness then
				piece.Brightness = rest.brightness
			elseif rest.color then
				piece.Color = rest.color
			end
		end,
	},
	-- a grill's ember bed (brief 22 item 20): its light is found on it, a child Light; it is set to EmberColor when first
	-- seen, so a bed built with an older Palette glows the same
	Ember = {
		tag = "FlickerTag",
		accepts = isEmber,
		rest = function(piece)
			if typeof(M.EmberColor) == "Color3" then
				piece.Color = M.EmberColor
			end
			return { phase = math.random() * 1000, level = 0, model = tableOf(piece) or false }
		end,
		step = function(piece, rest, t)
			local dt = math.min(t - (rest.last or t), 0.1)
			rest.last = t
			local lit = not reduced() and (rest.model == false or occupied(rest.model))
			if lit then
				sparksOf(piece, rest).Enabled = true
			elseif rest.sparks and rest.sparks.Parent == piece then
				rest.sparks.Enabled = false
			end
			rest.level = approach(rest.level, if lit then 1 else 0, dt / M.EmberEase)
			if rest.level == 0 and rest.settled then
				return
			end
			rest.settled = rest.level == 0
			local light = rest.light
			if not light or light.Parent ~= piece then
				light = piece:FindFirstChildWhichIsA("Light")
				rest.light = light
				rest.lightRest = light and light.Brightness
			end
			local drift = math.clamp(math.noise(t * M.EmberDriftRate, rest.phase, 0) + 1 / 2, 0, 1)
			piece.Color = M.EmberColor:Lerp(M.EmberDriftColor, drift * rest.level)
			if light then
				local dip = math.clamp(math.noise(t * M.EmberLightRate, rest.phase + 1 / 3, 1 / 2) + 1 / 2, 0, 1)
				light.Brightness = rest.lightRest * (1 - M.EmberLightDip * dip * rest.level)
			end
		end,
		stop = function(piece, rest)
			rest.last, rest.level, rest.settled = nil, 0, false
			piece.Color = M.EmberColor
			if rest.light and rest.light.Parent == piece then
				rest.light.Brightness = rest.lightRest
			end
			if rest.sparks and rest.sparks.Parent == piece then
				rest.sparks.Enabled = false
			end
		end,
	},
	Fan = {
		tag = "FanTag",
		rest = function(piece)
			return { pivot = piece:GetAttribute("Pivot") }
		end,
		step = function(piece, rest, t)
			turnAbout(piece, rest.pivot, CFrame.Angles(0, math.rad(M.FanSpeed) * t, 0))
		end,
		stop = function(piece, rest)
			turnAbout(piece, rest.pivot, CFrame.identity)
		end,
	},
	Sway = {
		tag = "SwayTag",
		rest = function(piece)
			local pivot = piece:GetAttribute("Pivot")
			return { pivot = pivot, phase = pivot.X + pivot.Z }
		end,
		step = function(piece, rest, t)
			local lean = math.rad(M.SwayAngle) * math.sin(TURN * t / M.SwayPeriod + rest.phase)
			turnAbout(piece, rest.pivot, CFrame.Angles(lean, 0, 0))
		end,
		stop = function(piece, rest)
			turnAbout(piece, rest.pivot, CFrame.identity)
		end,
	},
	Steam = {
		tag = "SteamTag",
		rest = function(_piece)
			return {}
		end,
		-- an emitter that is off (as built, or streamed back in) takes the look and starts
		step = function(piece)
			if not piece.Enabled then
				puffLook(piece, "Steam")
				piece.Enabled = true
			end
		end,
		stop = function(piece)
			piece.Enabled = false
		end,
	},
	-- phase 5c3: a grill's smoke emitter (Furniture.grill with opts.motion), as the steam with the Smoke values
	Smoke = {
		tag = "SmokeTag",
		rest = function(_piece)
			return {}
		end,
		step = function(piece)
			if not piece.Enabled then
				puffLook(piece, "Smoke")
				piece.Enabled = true
			end
		end,
		stop = function(piece)
			piece.Enabled = false
		end,
	},
	-- phase 5c3: a ripple sheet over a channel's water bobs and tilts about its rest CFrame (Kit.box parts: their local
	-- Z runs along plan y, the channel's length)
	Ripple = {
		tag = "RippleTag",
		rest = function(piece)
			return { cframe = piece.CFrame, phase = piece.Position.X + piece.Position.Z }
		end,
		step = function(piece, rest, t)
			local a = TURN * t / M.RipplePeriod + rest.phase
			local bob = M.RippleAmplitude * math.sin(a)
			local tilt = math.rad(M.RippleTilt) * math.cos(a)
			piece.CFrame = rest.cframe * CFrame.new(0, bob, 0) * CFrame.Angles(0, 0, tilt)
		end,
		stop = function(piece, rest)
			piece.CFrame = rest.cframe
		end,
	},
}

-- a piece's place: its Pivot attribute's, a part's, else its parent part's (a light's, an emitter's)
local function where(piece)
	local pivot = piece:GetAttribute("Pivot")
	if typeof(pivot) == "CFrame" then
		return pivot.Position
	elseif piece:IsA("BasePart") then
		return piece.Position
	end
	local p = piece:FindFirstAncestorWhichIsA("BasePart")
	return p and p.Position
end

-- tracked pieces per effect (piece -> its rest state) while they are in this client's DataModel; a piece's rest
-- state outlives a stream-out, so it is taken only once
local tracked = {}
local restOf = setmetatable({}, { __mode = "k" })
local connections = {}
local function watch(name, effect)
	local tag = M[effect.tag]
	if type(tag) ~= "string" then
		return
	end
	tracked[name] = {}
	local function add(piece)
		if piece:IsDescendantOf(root) and (effect.accepts == nil or effect.accepts(piece)) then
			restOf[piece] = restOf[piece] or effect.rest(piece)
			tracked[name][piece] = restOf[piece]
		end
	end
	for _, piece in CollectionService:GetTagged(tag) do
		add(piece)
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(tag):Connect(add))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(tag):Connect(function(piece)
		tracked[name][piece] = nil
	end))
end

for name, effect in effects do
	watch(name, effect)
end

local start = os.clock()
table.insert(connections, RunService.Heartbeat:Connect(function()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local t = os.clock() - start
	for name, pieces in tracked do
		local effect = effects[name]
		for piece, rest in pieces do
			local at = where(piece)
			local near = at ~= nil and (at - eye).Magnitude <= M.Range
			if near then
				effect.step(piece, rest, t, at)
			elseif rest.near then
				effect.stop(piece, rest)
			end
			rest.near = near
		end
	end
end))

script.Destroying:Connect(function()
	for _, c in connections do
		c:Disconnect()
	end
end)
]==]; table.insert(ARGS, 17)
FILES[18] = [==[-- The music each player hears (README section 14, Kit.Sound.Rooms, DECISIONS 5d-33 and 5d-35): one music zone at each
-- spot, decided on each client, every Interval seconds, by where the listener is. It sets every music zone's fader
-- (each ObjectValue Zone_<zone>) to the floor's weight times the room's:
--   the floor: the listener's height from FloorLow (the lower ceiling) to FloorHigh (the main floor's level) gives a
--     weight from 0 to 1, the main floor's zones (Floor "Main") taking it and the lower floor's (Floor "Lower") the
--     rest, so nothing of one floor's music is heard on the other and the stair's upper flight crosses between them;
--   the room: on each floor the listener is in the room of the first zone whose rooms (its Rect attributes Room<i>,
--     world X and Z) hold it, else in the floor's Rest zone's; a zone's room level moves toward 1 in its room and 0
--     outside it by Interval / Fade a check, so a crossing fades over Fade seconds.
-- ECLIPSE's zone (the one with a Filter, its low-pass AudioFilter) plays at InsideVolume in its room, its cut-off
-- InsideFrequency; outside it, at OpenVolume through an open door into the listener's room, falling evenly to nothing
-- OpenReach studs from the door's opening, its cut-off OpenFrequency, and with no door open, not at all. The doors
-- are the ObjectValues Door_<name>, each holding the door's leaf (DoorSwing publishes its Open attribute, and a leaf not
-- yet streamed in reads as shut), the zone of the room it opens onto (Room) and its opening's centre (At).
-- Each value is reached by a linear tween over Interval, so the levels change smoothly between checks.
-- The listener is the character's head, where SoundService.DefaultListenerLocation Character puts it (DECISIONS 5d-1;
-- a client script can't read that property), else the camera while there's no character.
-- Nothing it sets replicates. Values come from Kit.Sound as attributes. Template (RunContext Client, disabled):
-- Systems.Sound clones it into the building's Sound folder.
-- Mirror of studio/build/Build/MusicRooms.client.luau in the project folder.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local interval, fade = script:GetAttribute("Interval"), script:GetAttribute("Fade")
local low, high = script:GetAttribute("FloorLow"), script:GetAttribute("FloorHigh")
local reach = script:GetAttribute("OpenReach")
local step = TweenInfo.new(interval, Enum.EasingStyle.Linear)

-- the music zones: per Zone_<zone>, its name, reference, floor, whether it is its floor's rest, rooms and room level
local zones = {}
for _, ref in script:GetChildren() do
	local name = ref:IsA("ObjectValue") and ref.Name:match("^Zone_(.+)$")
	if name then
		local rooms = {}
		while ref:GetAttribute("Room" .. #rooms + 1) do
			table.insert(rooms, ref:GetAttribute("Room" .. #rooms + 1))
		end
		table.insert(zones, {
			name = name, ref = ref, floor = ref:GetAttribute("Floor"), rest = ref:GetAttribute("Rest"), rooms = rooms,
			club = ref:FindFirstChild("Filter"), level = nil,
		})
	end
end

local function within(p, r)
	return p.X >= r.Min.X and p.X <= r.Max.X and p.Z >= r.Min.Y and p.Z <= r.Max.Y
end

-- the zone whose room on `floor` holds p
local function roomOn(p, floor)
	local rest = nil
	for _, z in zones do
		if z.floor == floor then
			if z.rest then
				rest = z.name
			end
			for _, r in z.rooms do
				if within(p, r) then
					return z.name
				end
			end
		end
	end
	return rest
end

-- the club's spill at p in the room `room`: 1 at an open door's opening into that room, falling to 0 at reach
local function spill(p, room)
	local best = 0
	for _, ref in script:GetChildren() do
		local door = ref:IsA("ObjectValue") and ref.Name:match("^Door_") and ref.Value
		local at = ref:GetAttribute("At")
		if door and at and door:GetAttribute("Open") and ref:GetAttribute("Room") == room then
			best = math.max(best, 1 - (p - at).Magnitude / reach)
		end
	end
	return best
end

local function listener()
	local character = Players.LocalPlayer.Character
	local head = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
	if head then
		return head.Position
	end
	local camera = workspace.CurrentCamera
	return camera and camera.CFrame.Position
end

local function ease(instance, goal)
	if instance then
		TweenService:Create(instance, step, goal):Play()
	end
end

while true do
	local p = listener()
	if p then
		local main = math.clamp((p.Y - low) / (high - low), 0, 1)
		local weights = { Main = main, Lower = 1 - main }
		local here = { Main = roomOn(p, "Main"), Lower = roomOn(p, "Lower") }
		for _, z in zones do
			local target = if here[z.floor] == z.name then 1 else 0
			z.level = if z.level then z.level + math.clamp(target - z.level, -interval / fade, interval / fade) else target
			local volume = z.level
			if z.club then
				volume = z.level * script:GetAttribute("InsideVolume")
					+ (1 - z.level) * script:GetAttribute("OpenVolume") * spill(p, here.Lower)
				local state = if target == 1 then "Inside" else "Open"
				ease(z.club.Value, { Frequency = script:GetAttribute(state .. "Frequency") })
			end
			ease(z.ref.Value, { Volume = weights[z.floor] * volume })
		end
	end
	task.wait(interval)
end
]==]; table.insert(ARGS, 18)
FILES[19] = [==[-- ECLIPSE light rig motion (phase 5c1), on each client, driven by the club's music: the moving heads scan
-- the dance pit and the VIP ledge and flash in place on drops; the strobes fire straight down on drops; the
-- club fills with one colour at a time (the wash, item 17); the LED wall and the console's LED face run their
-- patterns, the
-- lasers fire on bursts and sweep and spread their fan, the north glass's lines chase and the light under the
-- flush door pulses, all with the music's level; the halo's glow lines breathe with the set's swell, and the
-- corona with the halo's glow.
-- The music: an AudioAnalyzer wired off the set's AudioPlayer (ObjectValue Music) reads its level before
-- distance and muffling. The level over its running peak (falling by
-- PeakFall per second; full while the level stays under Quiet, no music) is smoothed over LevelSmooth
-- seconds into `lvl` (0..1), which sets every light's brightness; over MotionSmooth seconds into `move`,
-- which sets the heads' and the lasers' speed and spread (so the motion follows the set's energy, not each
-- beat); and over LedSmooth seconds into the LED walls' level, which lifts them from LedBase toward LedPeak only
-- on peaks (over LedKnee). A drop: the level's DropFast average jumps over its DropSlow average by DropRatio (once the
-- script has run DropSlow seconds); then for DropTime seconds (and not again for DropCooldown) the heads
-- flash where they are scanning, with the strobes. A burst (`burst`, the club-wide signal): a drop, or a peak,
-- where the fast average is over the slow one by BurstRatio while the swell's lift (`swellLift`) is over
-- BurstSwell (the set's louder half; once the script has run DropSlow seconds); a peak holds for BurstHold
-- seconds, and no new peak starts until BurstCool seconds after that. Flashes come at most FlashMaxRate a
-- second (the user's cap for the strobes and the heads), each FlashOn seconds long.
-- The halo's glow (the parts named Glow in the rig's Halo model) follows the swell: the raw level smoothed
-- twice in turn, each over half of SwellTau seconds (from LevelLo, so joining mid-set swells in), so it
-- turns smoothly even when the level steps on a beat; as the swell runs from LevelLo to LevelHi the glow
-- rises from GlowMin of full to full. The corona (the rig's Corona model: its Glow parts and its lights)
-- glows at CoronaGlow of the halo's glow, its lights at CoronaBrightness scaled the same.
-- The lasers fire on bursts only: under "Music" the fan is dark at idle (no music) and between bursts, and
-- full through a burst; it rises over a flash gap (1 / FlashMaxRate, never a flash) and eases out over
-- LaserFade once the burst ends. While it is fully dark its
-- beams are disabled and nothing is raycast.
-- The wash (item 17): one colour fills the club at a time, WashA (violet) or WashB (blue). At rest the haze over the
-- pit (the Wash model's emitter Haze) glows in it, breathing with the swell as the halo's glow does; the heads open
-- wide (WashAngle) and dim (WashLevel of HeadBrightness), their light dying out at WashRange (the pit floor), so
-- heads and shoulders take a rim from above and the floor stays dark; the lenses glow at WashLens, two hot cores
-- across the halo at full, going round it every CoreTurn seconds. As the lasers' fan opens on a burst (the club's
-- burst signal) the heads close to their ClubHead cone (BurstAngle, HeadRange, HeadBrightness on the level) and
-- their beams open: each lens's Core and Glow beams run along its aim to BeamClear over the floor it aims at (the
-- pit's, or the VIP ledge's on a VIP turn), as wide as the head's cone, fading out there, so no shaft reaches eye
-- level; they fade back with the fan. Drop flashes stay white. Under "Music" the colour changes on a drop's start
-- (a cut), on a burst's start once it has held PhraseMin seconds, or after PhraseMax (a crossfade over WashFade
-- seconds); the other cues hold it. The par cans (Pars) glow and shine in the room's colour, breathing with the swell.
-- Cues: the rig model's Cue attribute (a string; phase 6 sets it on the server for DJ or staff control):
--   "Music"  (default, or unset) the above;
--   "Scan"   the heads scan at full speed and spread, steady; no drop flashes; the halo's glow (and the
--            corona's) and the haze on the swell; the lasers and the head beams on;
--   "Strobe" the heads flash in place with the strobes at FlashMaxRate, continuously; the lasers and the
--            head beams on;
--   "Hold"   the heads and lasers stop where they are; every light, the halo's glow and the corona, the haze,
--            the lasers and the head beams steady at full; the colour holds;
--   "Off"    every rig light, panel, line (the halo's glow and the corona too), beam and the haze dark.
-- Cue maps (docs/detail-notes/eclipse-cues/README.md): while the set plays a track with a cue map (ReplicatedStorage.
-- ClubLife's CueMap_<key> for the player's Track attribute), ReplicatedStorage.DalbitClub.ClubCues reads it against the
-- player's TimePosition, skipping whatever a seek or a track change passes (SeekJump); while the player carries PausedAt
-- (the staff's pause) the reader is not stepped, and on the resume it carries on from where it stopped. Under
-- "Music" what ramps starts CueLead seconds ahead of a cue, so the lasers' fan is open enough to read on its time, and
-- what is instant lands on the time itself: a drop cue's burst (the lasers, the heads' opening and beams) rises from
-- CueLead ahead and its flashes, wash cut and count come on the time; a burst cue starts a peak's burst CueLead ahead; a break cue ends
-- the drop and the burst on its time (the rig has no look of its own for falling energy); a build cue does nothing.
-- The detector then starts no drop of its own, and no peak within CuePeakWindow of a burst cue's time (so the two never
-- double; elsewhere its peaks run), while the level, the motion, the swell and the Beat still follow the music. A track with no map (or
-- before those values are here) keeps the detector.
-- Reduce motion: while the local player's reduce motion setting is on (the player attribute that
-- ReplicatedStorage.ClubLife's ReduceMotion names; Kit.Settings), nothing flashes: the heads hold their wash through a drop and under "Strobe", the
-- strobes stay dark, and under "Strobe" glow steadily at ClubLife's CalmFlash of their brightness; the lasers' fan and
-- the head beams rise over LaserFade and BeamEase instead of a flash gap; a drop crossfades the wash's colour instead
-- of cutting it. Read each frame, so it follows the setting at once.
-- Motion runs on a frame-time clock that drifts toward workspace:GetServerTimeNow() over ClockResync seconds,
-- so every player sees about the same scan and a clock re-sync never steps it; the heads ease toward their
-- targets (HeadEase) under a speed cap per frame (dt), taking whichever of the two equivalent pan and tilt
-- pairs (pan a half turn round, tilt mirrored) is nearer, so a target passing under a head never whips the
-- yoke round. The VIP heads (the ones nearest the VIP ledge in plan, each with the part of the ledge it can
-- light as its VipLo and VipHi attributes) sweep that part for half of each VipPeriod, always in reach; a pit
-- scan target beyond a head's Range (HeadRange) comes in along the floor
-- toward the point under it, so every pool lands. The lasers tilt between LaserRise and LaserTilt above level (never down: no
-- beam toward the crowd), and each beam ends where a ray along it hits (characters and the lasers excluded), at most
-- LaserMax; an emitter whose lens stands under LaserMinY stays dark. Parts are anchored: the heads move by CFrame
-- from their rest pose (the Pan and Tilt models' Pivot attributes), which is what the server keeps.
-- The club signal, for the club's other client scripts (ClubShake, Hina's drop hands-up): each frame the rig model
-- gets the attributes Swell (swellLift, 0..1), Burst (the burst), Drop (+1 on each drop's start) and Beat (0..1, a
-- bass-pulse envelope: 1 on an onset of the low band, the spectrum's bins under BeatHz, falling over BeatDecay; an
-- onset is the band's BeatFast average over its BeatSlow average by BeatRatio, at most one each BeatGap seconds;
-- the band is the RMS level when the analyzer gives no spectrum). The Beat values (and SpectrumTopHz) come from
-- ReplicatedStorage.ClubLife (Kit.ClubLife.Client), not from this script's build attributes, so tuning them needs
-- no rebuild and leaves the Building's snapshot as it is; until they are here Beat stays 0.
-- Nothing it sets replicates. Values are attributes the build wrote on this script (Kit.Detail, Kit.Light,
-- the colours, and the pit and VIP boxes in world space). Template (RunContext Client, disabled): Build
-- clones it into the Eclipse zone's Rig model. Mirror of studio/build/Build/ClubRig.client.luau in the
-- project folder.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local ClubCues = require(ReplicatedStorage:WaitForChild("DalbitClub"):WaitForChild("ClubCues"))
local raveBus = require(ReplicatedStorage:WaitForChild("DalbitClub"):WaitForChild("ClubRave")).bus -- rave hook
local raveSlew = require(ReplicatedStorage:WaitForChild("DalbitClub"):WaitForChild("ClubRave")).slew -- rave hook

local TURN = 2 * math.pi -- a full turn, in radians
local GOLDEN = (1 + math.sqrt(5)) / 2 -- the golden ratio: the haze patches' second axis, so a path never repeats -- rave hook
local rig = script.Parent
local function a(name)
	return script:GetAttribute(name)
end
local function rad(name)
	return math.rad(a(name))
end

local panSpeed, tiltSpeed, speedMin = rad("PanSpeed"), rad("TiltSpeed"), a("SpeedMin")
local tiltMax, scanPeriod, scanRatio, spreadMin = rad("TiltMax"), a("ScanPeriod"), a("ScanRatio"), a("SpreadMin")
local vipPeriod, headMin, headFlash, headBright = a("VipPeriod"), a("HeadMin"), a("HeadFlash"), a("HeadBrightness")
local white, lensWhite = a("White"), a("LensWhite")
local washA, washB, lensA, lensB = a("WashA"), a("WashB"), a("LensA"), a("LensB")
local washAngle, washRange, washLevel, washLens = a("WashAngle"), a("WashRange"), a("WashLevel"), a("WashLens")
local burstAngle, coreTurn, coreSharp = a("BurstAngle"), a("CoreTurn"), a("CoreSharp")
local phraseMin, phraseMax, washFade = a("PhraseMin"), a("PhraseMax"), a("WashFade")
local beamT, beamGlowT, beamGlowW, beamClear = a("BeamT"), a("BeamGlowT"), a("BeamGlowW"), a("BeamClear")
local lensR, hazeBright, beamCoreW, hazeBurst = a("LensR"), a("HazeBrightness"), a("BeamCoreW"), a("HazeBurst")
local beamSoft, beamSwell, beamEase = a("BeamSoft"), a("BeamSwell"), a("BeamEase")
local parBright = a("ParBrightness")
local beamCapLen, beamSteps = a("BeamCapLength"), a("BeamFadeSteps")
local flashGap, flashOn, strobeBright = 1 / a("FlashMaxRate"), a("FlashOn"), a("StrobeBrightness")
local smooth, fall, quiet = a("LevelSmooth"), a("PeakFall"), a("Quiet")
local dropFast, dropSlow, dropRatio = a("DropFast"), a("DropSlow"), a("DropRatio")
local dropTime, dropCool = a("DropTime"), a("DropCooldown")
local dim, ledMode, ledWave, ledBright = a("Dim"), a("LedMode"), a("LedWave"), a("LedBrightness")
local laserFan, laserTilt, laserTiltPeriod = rad("LaserFan"), rad("LaserTilt"), a("LaserTiltPeriod")
local laserRise = rad("LaserRise")
local laserMax, laserMinY = a("LaserMax"), a("LaserMinY")
local laserSweep, laserPeriod = rad("LaserSweep"), a("LaserPeriod")
local moveSmooth, ledSmooth, headEase, resync = a("MotionSmooth"), a("LedSmooth"), a("HeadEase"), a("ClockResync")
local ledBase, ledPeak, ledKnee, headRange = a("LedBase"), a("LedPeak"), a("LedKnee"), a("HeadRange")
local glassChase, leakBright = a("GlassChase"), a("LeakBrightness")
local glowMin, levelLo, levelHi, swellTau = a("GlowMin"), a("LevelLo"), a("LevelHi"), a("SwellTau")
local coronaGlow, coronaBright = a("CoronaGlow"), a("CoronaBrightness")
local laserFade, laserT = a("LaserFade"), a("LaserT")
local burstRatio, burstSwell, burstHold, burstCool = a("BurstRatio"), a("BurstSwell"), a("BurstHold"), a("BurstCool")
local pitMin, pitMax = a("PitMin"), a("PitMax")

-- the heads: per head its parts' offsets from the Pan and Tilt pivots, its lens and light
local heads = {}
for _, h in rig.Heads:GetChildren() do
	local pan = h:FindFirstChild("Pan")
	local tilt = pan and pan:FindFirstChild("Tilt")
	if tilt then
		local panRest, tiltRest = pan:GetAttribute("Pivot"), tilt:GetAttribute("Pivot")
		local e = {
			index = tonumber(h.Name:match("%d+")) or #heads + 1, panRest = panRest,
			tiltOff = panRest:ToObjectSpace(tiltRest), origin = tiltRest.Position, panParts = {}, tiltParts = {},
			lens = tilt:FindFirstChild("Lens"), phi = 0, theta = 0, vipLo = h:GetAttribute("VipLo"),
			vipHi = h:GetAttribute("VipHi"),
		}
		e.light = e.lens and e.lens:FindFirstChildOfClass("SpotLight")
		-- its burst beams (item 17): the lens's Origin and End attachments, the Core and Glow beams
		if e.lens then
			e.beamFrom, e.beamTo = e.lens:FindFirstChild("Origin"), e.lens:FindFirstChild("End")
			e.core, e.glowBeam = e.lens:FindFirstChild("Core"), e.lens:FindFirstChild("Glow")
			-- the shaft runs along the light's own face, in the lens's frame
			e.aim = Vector3.FromNormalId(e.light and e.light.Face or Enum.NormalId.Right)
		end
		for _, p in pan:GetDescendants() do
			if p:IsA("BasePart") then
				if p:IsDescendantOf(tilt) then
					table.insert(e.tiltParts, { p, tiltRest:ToObjectSpace(p.CFrame) })
				else
					table.insert(e.panParts, { p, panRest:ToObjectSpace(p.CFrame) })
				end
			end
		end
		table.insert(heads, e)
	end
end
table.sort(heads, function(p, q)
	return p.index < q.index
end)
-- the floods (Kit.Detail.HALO_FLOODS: the last ClubLife RaveCone_Floods heads by number) leave the show while -- rave hook
-- Kit.ClubLife.Rave.Cones.Enabled is off: dark (no light, no beams, the lens unlit at Dim) and still -- rave hook
local clubLife = ReplicatedStorage:WaitForChild("ClubLife") -- rave hook
local floods = not clubLife:GetAttribute("RaveCone_Enabled") and clubLife:GetAttribute("RaveCone_Floods") or 0 -- rave hook
for _ = 1, math.min(floods, #heads) do -- rave hook
	local e = table.remove(heads) -- rave hook
	if e.light then e.light.Enabled = false end -- rave hook
	if e.core and e.glowBeam then e.core.Enabled, e.glowBeam.Enabled = false, false end -- rave hook
	if e.lens then e.lens.Transparency = dim end -- rave hook
end -- rave hook
-- each head's plan angle round the heads' middle (the halo's centre), for the wash's hot cores; its beams end
-- over the pit floor until it aims elsewhere
do
	local mid = Vector3.zero
	for _, e in heads do
		mid += e.origin / #heads
	end
	for _, e in heads do
		e.around = math.atan2(mid.Z - e.origin.Z, e.origin.X - mid.X)
		e.floorY = pitMin.Y + beamClear
	end
end

local function lensesOf(container)
	local out = {}
	if container then
		for _, m in container:GetChildren() do
			local lens = m:FindFirstChild("Lens")
			if lens then
				table.insert(out, { part = lens, light = lens:FindFirstChildWhichIsA("Light"), beams = {}, targets = {} })
			end
		end
	end
	return out
end
local strobes = lensesOf(rig:FindFirstChild("Strobes"))
local lasers = lensesOf(rig:FindFirstChild("Lasers"))
for _, l in lasers do
	for _, c in l.part:GetChildren() do
		if c:IsA("Beam") then
			table.insert(l.beams, c)
		elseif c:IsA("Attachment") and c:GetAttribute("Index") then
			l.targets[c:GetAttribute("Index")] = c
		elseif c:IsA("Attachment") and c.Name == "Origin" then
			l.origin = c
		end
	end
end

-- LED walls: their panels with column and row
local walls = {}
for _, name in { "LedWall", "LedFace" } do
	local m = rig:FindFirstChild(name)
	if m then
		local w = { cols = m:GetAttribute("Cols"), rows = m:GetAttribute("Rows"), panels = {},
			light = m:FindFirstChild("LedBacking") and m.LedBacking:FindFirstChildWhichIsA("Light") }
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("Col") then
				table.insert(w.panels, { p, p:GetAttribute("Col"), p:GetAttribute("Row") })
			end
		end
		table.insert(walls, w)
	end
end

local lines, lineCount = {}, 1
local glass = rig:FindFirstChild("GlassLines")
if glass then
	for _, p in glass:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("Order") then
			table.insert(lines, { p, p:GetAttribute("Order") })
			lineCount = math.max(lineCount, p:GetAttribute("Order"))
		end
	end
end

-- the halo's glow lines
local glows = {}
local halo = rig:FindFirstChild("Halo")
if halo then
	for _, p in halo:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Glow" then
			table.insert(glows, p)
		end
	end
end

-- the corona's glow pieces and lights
local coronaGlows, coronaLights = {}, {}
local corona = rig:FindFirstChild("Corona")
if corona then
	for _, p in corona:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Glow" then
			table.insert(coronaGlows, p)
		elseif p:IsA("Light") then
			table.insert(coronaLights, p)
		end
	end
end

-- the wash's haze (item 17): every emitter named Haze in the Wash model (the column over the pit and its rings) with
-- its build rate, filled at once so joining mid-set needs no wait (the white mist, Mist, runs by itself)
local hazes = {}
local wash = rig:FindFirstChild("Wash")
-- the silhouette haze (brief 18 item 50): each emitter's build rate kept (q[3]) beside the rate it runs at; the column -- rave hook
-- over the pit (the tallest haze box), which the accent's patches drift through; the field's emitters and the patches, -- rave hook
-- made on the first frame with its values and again when its shape changes; the colour and look they last took -- rave hook
local hazeField = require(ReplicatedStorage:WaitForChild("DalbitClub"):WaitForChild("ClubRave")).hazeField -- rave hook
local hazeBand, field, fieldShape, hazeLast, hazeLook, hazeEmission = nil, {}, nil, nil, nil, nil -- rave hook
-- the white mist's emitters (Mist, 17o) with their build rate, brightness and colour, and the look they last took -- rave hook
local mists, mistLast = {}, nil -- rave hook
if wash then
	for _, e in wash:GetDescendants() do
		if e:IsA("ParticleEmitter") and e.Name == "Mist" then table.insert(mists, { e = e, rate = e.Rate, bright = e.Brightness, color = e.Color }) end -- rave hook
		if e:IsA("ParticleEmitter") and e.Name == "Haze" then
			table.insert(hazes, { e, e.Rate })
			hazes[#hazes][3] = e.Rate -- rave hook
			local box = e.Parent -- rave hook
			if box:IsA("BasePart") and not (hazeBand and hazeBand.Size.Y >= box.Size.Y) then hazeBand = box end -- rave hook
			e.Enabled = true
			e:Emit(math.round(e.Rate * e.Lifetime.Max))
		end
	end
end
-- the wash's par cans (item 17): each lens and its light
local pars = {}
for _, m in (rig:FindFirstChild("Pars") or script):GetChildren() do
	local lens = m:FindFirstChild("Lens")
	if lens then
		table.insert(pars, { lens, lens:FindFirstChildOfClass("SpotLight") })
	end
end

local analyzer = Instance.new("AudioAnalyzer")
analyzer.SpectrumEnabled = true -- the Beat's low band
analyzer.Parent = script
-- the set's AudioPlayer: its level, and its Track and TimePosition for the cue maps
local music = script.Music.Value
local wire = Instance.new("Wire")
wire.SourceInstance = music
wire.TargetInstance = analyzer
wire.Parent = script

-- An angle wrapped into -half turn .. half turn.
local function wrap(x)
	return (x + TURN / 2) % TURN - TURN / 2
end

-- x moved toward target by at most step.
local function approach(x, target, step)
	return x + math.clamp(target - x, -step, step)
end

-- A head's scan target at time t in the box lo..hi (world), spread across `spread` of its half-size.
local function scan(lo, hi, t, phase, spread)
	local c, h = (lo + hi) / 2, (hi - lo) / 2
	return Vector3.new(c.X + h.X * spread * math.sin(TURN * t / scanPeriod + phase), lo.Y,
		c.Z + h.Z * spread * math.sin(TURN * t / (scanPeriod * scanRatio) + phase))
end

-- the LED wall patterns: how on (0..1) the panel at column col, row row of wall w is at time t
local ledPatterns = {
	function(t, col, row, w, glow) -- level bars, each column rising and falling in its own phase
		return (row - 1) / w.rows < glow * (1 + math.sin(TURN * t / ledWave + col)) / 2 and 1 or 0
	end,
	function(t, col, _, w, glow) -- a wave crossing the wall
		return glow * (1 + math.cos(TURN * (t / ledWave - col / w.cols))) / 2
	end,
	function(_, _, _, _, glow) -- the whole wall breathing with the music
		return glow
	end,
}

local peak, lvl, move, ledLvl, fast, slow = 0, 1, 1, 1, nil, nil
-- the lasers' fan: 0 (dark, the build's rest) .. 1 (full), and the beams' transparency it last set
local fan, fanT = 0, nil
local settle, swell = levelLo, levelLo
local clock, offset, lastFlash, dropUntil = 0, nil, -math.huge, -math.huge
-- the wash's colour (item 17): washFrom to washTo (0 = washA .. 1 = washB) from fadeAt (t) over washFade; the
-- phrase's start (t); last frame's drop and burst; the colour and fade the beams and haze last took
local washFrom, washTo, fadeAt, phraseAt, wasDrop, wasBurst = 0, 0, -math.huge, nil, false, false
local washSeq, washLast = nil, nil
-- the head beams' level (0 .. 1), apart from the fan: they also show, softer, through the set's louder passages
local beamLvl = 0
-- a peak's burst runs until peakUntil; a mapped drop's burst rises ahead of it until rampUntil
local peakUntil, rampUntil = -math.huge, -math.huge
-- the club signal: drops so far; the low band's fast and slow averages, the last onset (clock) and the envelope
local drops, bandFast, bandSlow, lastOnset, beatEnv = 0, nil, nil, -math.huge, 0
-- the cue map's reader and the player's TimePosition last frame
local cueReader, cuePos = ClubCues.new(warn), nil
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local exclude = {}
local parts, frames = {}, {}

-- a drop starts now: the heads flash where they are, with the strobes, for dropTime (the club signal counts it)
local function startDrop()
	dropUntil = clock + dropTime
	drops += 1
end

-- a peak's burst starts now, for burstHold
local function startPeak()
	peakUntil = clock + burstHold
end

RunService.RenderStepped:Connect(function(dt)
	clock += dt
	local now = workspace:GetServerTimeNow()
	offset = offset or now - clock
	offset += (now - clock - offset) * (1 - math.exp(-dt / resync))
	local t = clock + offset
	local cue = rig:GetAttribute("Cue") or "Music"
	-- the music
	local level = analyzer.RmsLevel
	peak = math.max(level, peak * (1 - fall) ^ dt)
	local beat = peak < quiet and 1 or level / peak
	lvl += (beat - lvl) * (1 - math.exp(-dt / smooth))
	move += (beat - move) * (1 - math.exp(-dt / moveSmooth))
	ledLvl += (beat - ledLvl) * (1 - math.exp(-dt / ledSmooth))
	-- the swell: the raw level smoothed twice, each over half of swellTau, whatever the cue
	local swellEase = 1 - math.exp(-dt / (swellTau / 2))
	settle += (level - settle) * swellEase
	swell += (settle - swell) * swellEase
	-- how far the swell is through the set's range, levelLo to levelHi (0..1): the halo's glow and the bursts' gate
	local swellLift = math.clamp((swell - levelLo) / (levelHi - levelLo), 0, 1)
	-- both drop averages start at the first level heard, so joining mid-set is not a drop
	fast, slow = fast or level, slow or level
	fast += (level - fast) * (1 - math.exp(-dt / dropFast))
	slow += (level - slow) * (1 - math.exp(-dt / dropSlow))
	-- the track's cue map: the reader follows the player under every cue, so a return to "Music" fires nothing it
	-- passed; its cues act under "Music" only, without the detector's settling and cooldowns (those guard its own
	-- guesses; the flashes keep their FlashMaxRate cap)
	local life = ReplicatedStorage:FindFirstChild("ClubLife")
	-- reduce motion, this player's (the player attribute ClubLife's ReduceMotion names)
	local calmName = life and life:GetAttribute("ReduceMotion")
	local calm = calmName ~= nil and Players.LocalPlayer:GetAttribute(calmName) == true
	-- ---- rave hook (begin) ----
	-- The rave (README "ECLIPSE rave"): while ReplicatedStorage.DalbitClub.RaveRig asks for the rig (the rig attribute
	-- ClubLife's Rave_Own names, set on this client only, to a scope), this script leaves it the halo's glow and the
	-- corona (Rave_OwnLoop), or those and the lasers (Rave_OwnAll), and answers the scope it leaves on the rig attribute
	-- Rave_Yield names; under Rave_OwnAll the heads and strobes flash, as on a drop (within
	-- FlashMaxRate), while RaveRig sets the one Rave_Flash names to its level's FlashBoost: a beat flash that the cap holds
	-- back is left out, so the heads never go dark for it, and the flashes it starts (not a drop's or the Strobe cue's)
	-- light the heads and strobes FlashBoost times as bright. While RaveRig sets the rig attributes Rave_AccentAttr and
	-- Rave_AccentLensAttr name (the room's accent, brief 18 item 35), the wash (the heads' wash and lenses, their beams,
	-- the haze, the pars) takes that colour in place of its violet and blue. Unasked and unset, every line below runs as
	-- without this block, except the lasers' lenses, which always follow their beams (the lines marked for item 12).
	local ownName, yieldName = life and life:GetAttribute("Rave_Own"), life and life:GetAttribute("Rave_Yield")
	local flashName = life and life:GetAttribute("Rave_Flash")
	local owns = ownName ~= nil and rig:GetAttribute(ownName) or nil
	local raving = owns ~= nil and owns == life:GetAttribute("Rave_OwnAll")
	local looping = raving or owns ~= nil and owns == life:GetAttribute("Rave_OwnLoop")
	local answer = looping and owns or false
	if yieldName and (rig:GetAttribute(yieldName) or false) ~= answer then
		rig:SetAttribute(yieldName, answer)
	end
	local boostAt = raving and flashName ~= nil and rig:GetAttribute(flashName)
	local raveFlash = type(boostAt) == "number"
	local accentName = life and life:GetAttribute("Rave_AccentAttr")
	local accentLensName = life and life:GetAttribute("Rave_AccentLensAttr")
	local raveAccent = accentName ~= nil and rig:GetAttribute(accentName) or nil
	local raveAccentLens = accentLensName ~= nil and rig:GetAttribute(accentLensName) or nil
	-- the cones (brief 18 items 39 to 42; RaveRig fills ClubRave.bus only while Kit.ClubLife.Rave.Cones.Enabled): while
	-- it answers RaveRig, the heads' levels (but their flashes), their lenses and beams, and the pars' come from the bus,
	-- each head and par white where the bus says so, else the room's colour;
	local cones = looping and raveBus and raveBus.active and raveBus or nil
	-- with them the heads aim where RaveRig aims them at its speed, their cones open as it says; through a special
	-- moment and its ease (ClubRave.moment) the aim is the bus's blend of the way from this script's own scan target to
	-- the bus's, and each head moves by ClubRave.slew (at the bus's speed share of its caps, its speed changing at most
	-- the bus's accel), its speed kept every frame so a moment starts from the head's own motion; with reduce motion
	-- they move at most the CalmSpeed of their speeds
	local calmCap = calm and life and life:GetAttribute("RaveCone_CalmSpeed") or nil
	-- ---- rave hook (end) ----
	local holdDrops, holdPeaks = false, false
	if music and music:GetAttribute("PausedAt") ~= nil then
		-- the staff's pause: the reader is not stepped, so it fires nothing while the track holds and carries on from
		-- the same place on the resume (a seek there re-indexes it, as any seek does)
	elseif music and life and life:GetAttribute("CueLead") then
		local track, pos, lead = music:GetAttribute("Track"), music.TimePosition, life:GetAttribute("CueLead")
		local early, due
		early, due, holdDrops, holdPeaks = ClubCues.step(cueReader, track,
			track and life:GetAttribute("CueMap_" .. track), pos, cuePos, dt * music.PlaybackSpeed, lead,
			life:GetAttribute("SeekJump"), life:GetAttribute("CuePeakWindow"))
		cuePos = pos
		if cue == "Music" then
			-- lead ahead, the ramps: a drop's burst rises until its time, a burst cue's peak starts
			for _, kind in early do
				if kind == "drop" then
					rampUntil = math.max(rampUntil, clock + lead)
				elseif kind == "burst" then
					startPeak()
				end
			end
			-- on the time, the instant looks: a drop starts (its flashes, the wash cut, the count); a break ends them all
			for _, kind in due do
				if kind == "drop" then
					startDrop()
				elseif kind == "break" then
					dropUntil, peakUntil = math.min(dropUntil, clock), math.min(peakUntil, clock)
					rampUntil = math.min(rampUntil, clock)
				end
			end
		end
	end
	-- a drop may start, unless the track's cue map holds drops off, once the slow average has settled (joining mid-set is not a drop)
	-- and after the cooldown
	local settled = clock > dropSlow and clock > dropUntil + dropCool
	if cue == "Music" and not holdDrops and settled and slow > quiet and fast > slow * dropRatio then
		startDrop()
	end
	-- a peak may start, unless the track's cue map holds peaks off (near a burst cue), once the slow average has
	-- settled and BurstCool after the last peak's burst ended
	local peakReady = clock > dropSlow and clock > peakUntil + burstCool
	if cue == "Music" and not holdPeaks and peakReady and fast > slow * burstRatio and swellLift > burstSwell then
		startPeak()
	end
	-- the burst: a drop (or a mapped drop's rise), or a peak (the lasers fire on it)
	local burst = clock < dropUntil or clock < peakUntil or clock < rampUntil
	local down = cue == "Strobe" or (cue == "Music" and clock < dropUntil)
	local ownDown = down -- rave hook
	down = down or raveFlash and (clock - lastFlash >= flashGap or clock - lastFlash < flashOn) -- rave hook
	local raveBoost = raveFlash and not ownDown and boostAt or 1 -- rave hook
	-- the flashes: none with reduce motion on, the heads holding their wash instead
	local strobing = down and not calm
	if strobing and clock - lastFlash >= flashGap then
		lastFlash = clock
	end
	local flashing = strobing and clock - lastFlash < flashOn
	local off, hold = cue == "Off", cue == "Hold"
	local glow = off and 0 or (hold or cue == "Scan") and 1 or lvl
	-- the lasers' fan (moved up from the lasers: the heads' beams and wash open with it): dark under "Off"; under
	-- "Music" full through a burst, else dark; on under the other cues. It rises to full over a flash gap and
	-- falls over laserFade, each a linear ramp shown through a cosine ease, so it never flashes
	local fanOn = cue ~= "Music" or burst
	fan = off and 0 or approach(fan, fanOn and 1 or 0, dt / (fanOn and not calm and flashGap or laserFade))
	-- item 17: the burst's opening, eased as the lasers' fade is
	local open = (1 - math.cos(TURN / 2 * fan)) / 2
	-- the head beams' level: full with the fan (a burst, or a cue other than "Music"), beamSoft while the swell's lift
	-- is over beamSwell (the set's louder passages), else none; it rises to full over a flash gap and otherwise eases
	-- over beamEase, shown through a cosine ease, so it never flashes
	local beamTarget = off and 0 or fanOn and 1 or swellLift > beamSwell and beamSoft or 0
	beamLvl = approach(beamLvl, beamTarget,
		dt / (beamTarget == 1 and beamLvl < 1 and not calm and flashGap or beamEase))
	local shaft = (1 - math.cos(TURN / 2 * beamLvl)) / 2
	-- the wash's breath with the swell (as the halo's glow)
	local breath = off and 0 or hold and 1 or glowMin + (1 - glowMin) * swellLift
	-- the wash's colour: under "Music" a drop's start cuts to the other colour; a burst's start once the colour has
	-- held phraseMin, or phraseMax with neither, crossfades to it over washFade
	phraseAt = phraseAt or t
	local dropping, bursting = clock < dropUntil, burst
	local mixNow = washFrom + (washTo - washFrom) * math.clamp((t - fadeAt) / washFade, 0, 1)
	if cue == "Music" then
		if dropping and not wasDrop and not calm then
			-- cut to the colour the room is not mostly in now
			washTo = mixNow < 1 / 2 and 1 or 0
			washFrom, fadeAt, phraseAt = washTo, -math.huge, t
		elseif (bursting and not wasBurst and t - phraseAt >= phraseMin) or t - phraseAt >= phraseMax then
			washFrom, washTo, fadeAt, phraseAt = mixNow, 1 - washTo, t, t
		end
	end
	wasDrop, wasBurst = dropping, bursting
	local mix = washFrom + (washTo - washFrom) * math.clamp((t - fadeAt) / washFade, 0, 1)
	mix = (1 - math.cos(TURN / 2 * mix)) / 2
	local washColor, lensColor = washA:Lerp(washB, mix), lensA:Lerp(lensB, mix)
	if raveAccent and raveAccentLens then washColor, lensColor = raveAccent, raveAccentLens end -- rave hook
	if washColor ~= washLast then
		-- the glowsticks' one source (StickColor): the wash, a client-local ClubLife attribute, any cue -- stick wash
		clubLife:SetAttribute(clubLife:GetAttribute("StickWashAttribute"), washColor) -- stick wash
		washLast, washSeq = washColor, ColorSequence.new(washColor)
	else
		washSeq = nil
	end
	-- the heads
	local steady = hold or cue == "Scan"
	local energy = off and 0 or steady and 1 or move
	local speed = steady and 1 or speedMin + (1 - speedMin) * move
	local spread = spreadMin + (1 - spreadMin) * energy
	local ease = 1 - math.exp(-dt / headEase)
	table.clear(parts)
	table.clear(frames)
	local headFlash = headFlash * raveBoost -- rave hook
	local openAll = open -- rave hook
	if cones and cones.open then open = cones.open end -- rave hook
	for i, e in heads do
		local washColor, lensColor = washColor, lensColor -- rave hook
		if cones and cones.headWhite[e.index] then washColor, lensColor = white, lensWhite end -- rave hook
		if not hold then
			-- the heads keep scanning through a drop and under "Strobe": they flash where they are
			local phase = TURN * (i - 1) / #heads
			local vip = e.vipLo and t % vipPeriod < vipPeriod / 2
			e.floorY = (vip and e.vipLo.Y or pitMin.Y) + beamClear
			local target = vip and scan(e.vipLo, e.vipHi, t, phase, spread) or scan(pitMin, pitMax, t, phase, spread)
			if cones and cones.aim[e.index] then target, vip, e.floorY = target:Lerp(cones.aim[e.index], cones.blend or 1), false, pitMin.Y + beamClear end -- rave hook
			-- a pit target beyond the light's Range comes in along the floor toward the point under the head,
			-- so its pool always lands (a VIP target is in reach by its box)
			local reach = target - e.origin
			local flat = Vector3.new(reach.X, 0, reach.Z)
			local reachFlat = math.sqrt(math.max(headRange * headRange - reach.Y * reach.Y, 0))
			if not vip and flat.Magnitude > reachFlat then
				target = e.origin + Vector3.new(0, reach.Y, 0) + flat.Unit * reachFlat
			end
			local d = e.panRest:VectorToObjectSpace(target - e.origin)
			local phi = math.atan2(-d.X, -d.Z)
			local theta = math.min(math.atan2(math.sqrt(d.X * d.X + d.Z * d.Z), -d.Y), tiltMax)
			-- the same aim with the pan a half turn round and the tilt mirrored: take the nearer
			local phi2 = wrap(phi + TURN / 2)
			if math.abs(wrap(phi2 - e.phi)) + math.abs(-theta - e.theta) < math.abs(wrap(phi - e.phi)) + math.abs(theta - e.theta) then
				phi, theta = phi2, -theta
			end
			local vp, vt = panSpeed * speed * dt, tiltSpeed * speed * dt
			if cones and cones.speed then vp, vt = panSpeed * cones.speed * dt, tiltSpeed * cones.speed * dt end -- rave hook
			if calmCap then vp, vt = math.min(vp, panSpeed * calmCap * dt), math.min(vt, tiltSpeed * calmCap * dt) end -- rave hook
			local phi0, theta0 = e.phi, e.theta -- rave hook
			e.phi = wrap(e.phi + math.clamp(wrap(phi - e.phi) * ease, -vp, vp))
			e.theta += math.clamp((theta - e.theta) * ease, -vt, vt)
			if cones and cones.accel then -- rave hook
				local dp, dq -- rave hook
				dp, e.panVel = raveSlew(wrap(phi - phi0), e.panVel or 0, panSpeed * cones.speed, cones.accel, dt) -- rave hook
				dq, e.tiltVel = raveSlew(theta - theta0, e.tiltVel or 0, tiltSpeed * cones.speed, cones.accel, dt) -- rave hook
				e.phi, e.theta = wrap(phi0 + dp), theta0 + dq -- rave hook
			elseif dt > 0 then -- rave hook
				e.panVel, e.tiltVel = wrap(e.phi - phi0) / dt, (e.theta - theta0) / dt -- rave hook
			end -- rave hook
		end
		local panCF = e.panRest * CFrame.Angles(0, e.phi, 0)
		local tiltCF = panCF * e.tiltOff * CFrame.Angles(e.theta, 0, 0)
		for _, q in e.panParts do
			table.insert(parts, q[1])
			table.insert(frames, panCF * q[2])
		end
		for _, q in e.tiltParts do
			table.insert(parts, q[1])
			table.insert(frames, tiltCF * q[2])
		end
		-- item 17: at rest a wide, dim wash in the room's colour breathing with the swell, its lens at washLens but for
		-- the two hot cores; opening with the burst to the ClubHead pool on the level; drop flashes white
		local full = headMin + (1 - headMin) * glow
		local rest = washLevel * breath
		local on = off and 0 or strobing and (flashing and headFlash or 0) or rest + (full - rest) * open
		if cones and not strobing and cones.heads[e.index] then on = cones.heads[e.index] end -- rave hook
		local hot = ((1 + math.cos(2 * (TURN * t / coreTurn - e.around))) / 2) ^ coreSharp
		local glint = (washLens + (1 - washLens) * hot) * breath
		local lit = off and 0 or strobing and (flashing and 1 or 0) or glint + (math.min(full, 1) - glint) * open
		if cones and not strobing and cones.heads[e.index] then lit = cones.heads[e.index] end -- rave hook
		local flash = strobing and flashing
		if e.light then
			e.light.Brightness = headBright * on
			e.light.Angle = washAngle + (burstAngle - washAngle) * open
			if cones and cones.openRange then open = cones.openRange end -- rave hook
			e.light.Range = washRange + (headRange - washRange) * open
			if cones and cones.open then open = cones.open end -- rave hook
			e.light.Color = flash and white or washColor
		end
		if e.lens then
			e.lens.Transparency = dim * (1 - lit)
			e.lens.Color = flash and lensWhite or lensColor
		end
	end
	open = openAll -- rave hook
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	-- the heads' beams (item 17): at the beams' level (shaft); each runs along its light's aim to beamClear over the
	-- floor it aims at (at most its Range), as wide as the head's burst cone there, fading out at its end
	local beamsOn = shaft > 0 and not off
	beamsOn = beamsOn or cones ~= nil -- rave hook
	local coneSpread = 2 * math.tan(math.rad(burstAngle) / 2)
	for _, e in heads do
		if e.core and e.glowBeam and e.beamFrom and e.beamTo then
			local washColor, washSeq = washColor, washSeq -- rave hook
			if cones and cones.headWhite[e.index] then washColor, washSeq = white, nil end -- rave hook
			e.core.Enabled, e.glowBeam.Enabled = beamsOn, beamsOn
			if beamsOn then
				local cf = e.lens.CFrame
				local from, aim = cf * e.beamFrom.Position, cf:VectorToWorldSpace(e.aim)
				-- a shaft only runs downward: a head aimed level or up shows none
				local len = aim.Y < 0 and math.clamp((from.Y - e.floorY) / -aim.Y, 0, headRange) or 0
				e.core.Enabled, e.glowBeam.Enabled = len > 0, len > 0
				e.beamTo.Position = e.beamFrom.Position + e.aim * len
				-- a shaft widens with the cone up to beamCapLen, then stops widening and thins as capLen / len, so a long
				-- shallow shaft (a VIP sweep's) fades out instead of reading as a flat panel from below
				local w0 = 2 * lensR * beamCoreW
				local w1 = w0 + coneSpread * math.min(len, beamCapLen)
				e.core.Width0, e.core.Width1 = w0, w1
				e.glowBeam.Width0, e.glowBeam.Width1 = w0 * beamGlowW, w1 * beamGlowW
				-- its level in beamSteps steps: the transparency sequences are rebuilt only when it moves a step
				if cones then shaft = (cones.heads[e.index] or 0) * cones.shaft end -- rave hook
				local thin = math.round(shaft * math.min(1, beamCapLen / math.max(len, beamCapLen)) * beamSteps) / beamSteps
				if thin ~= e.beamLevel then
					e.beamLevel = thin
					e.core.Transparency = NumberSequence.new(1 - (1 - beamT) * thin, 1)
					e.glowBeam.Transparency = NumberSequence.new(1 - (1 - beamGlowT) * thin, 1)
				end
				if e.beamColor ~= washColor then
					local seq = washSeq or ColorSequence.new(washColor)
					e.core.Color, e.glowBeam.Color, e.beamColor = seq, seq, washColor
				end
			end
		end
	end
	-- ---- rave hook (begin) ----
	-- The silhouette haze (brief 18 item 50, README "ECLIPSE rave"; ClubLife's RaveHaze_ values, Kit.ClubLife.Rave.Haze,
	-- read each frame so they tune live): the pit's own emitters run at Base of their build rate, and a field of
	-- emitters over the whole club carries the rest, so the haze in all is Density times the pit's build rate. Every
	-- puff glows at Glow of the haze's brightness with LightEmission Emission, low, so overlapping puffs blend their
	-- colour instead of adding up to white. While RaveRig hands the wash the room's accent, the haze takes the accent
	-- toned Tone of the way from white, and AccentShare of the field drifts in the accent's patches at the full accent:
	-- white and one accent, never two accents. With no accent (Normal) it is the wash's colour, with no patches
	local function h(name)
		return life and life:GetAttribute("RaveHaze_" .. name)
	end
	local hazeOn = h("Density") ~= nil
	local accentShare = hazeOn and raveAccent and h("AccentShare") or 0
	local hazeBuilt = 0
	for _, q in hazes do
		q[2] = q[3] * (hazeOn and h("Base") or 1)
		hazeBuilt += q[3]
	end
	local fieldRate = hazeOn and hazeBuilt * math.max(h("Density") - h("Base"), 0) or 0
	local hazeBright = hazeBright * (hazeOn and h("Glow") or 1)
	local hazeColor = raveAccent and white:Lerp(raveAccent, h("Tone") or 1) or washColor
	local washSeq = nil
	if hazeColor ~= hazeLast then
		hazeLast, washSeq = hazeColor, ColorSequence.new(hazeColor)
	end
	local emission = hazeOn and h("Emission") or nil
	if emission and emission ~= hazeEmission then
		hazeEmission = emission
		for _, q in hazes do
			q[1].LightEmission = emission
		end
	end
	-- the white mist over the rest of the club (17o), steady: at MistShare of its build rate, Glow of its brightness and
	-- LightEmission Emission, so it never stacks to white; with an accent in the haze's colour (one accent only), else
	-- its own white. Written only when one of those changes
	local mistColor = raveAccent and hazeColor or nil
	local mistLook = hazeOn and table.concat({ h("MistShare"), h("Glow"), emission, tostring(mistColor) }, " ") or nil
	if mistLook and mistLook ~= mistLast then
		mistLast = mistLook
		local seq = mistColor and ColorSequence.new(mistColor)
		for _, m in mists do
			m.e.Rate, m.e.Brightness, m.e.LightEmission = m.rate * h("MistShare"), m.bright * h("Glow"), emission
			m.e.Color = seq or m.color
		end
	end
	-- ---- rave hook (end) ----
	-- the wash's haze: on but under "Off", breathing with the swell in the room's colour; a burst lifts its glow and
	-- its puffs by hazeBurst at full
	for _, q in hazes do
		local haze = q[1]
		if off and haze.Enabled then
			haze:Clear()
		end
		haze.Enabled = not off
		haze.Brightness = hazeBright * breath * (1 + hazeBurst * open)
		haze.Rate = q[2] * (1 + hazeBurst * open)
		if washSeq then
			haze.Color = washSeq
		end
	end
	-- ---- rave hook (begin) ----
	-- the field (ClubRave.hazeField): the club's plan (ClubLife's ClubMin..ClubMax, less the vestibule's VestibuleMin..
	-- VestibuleMax) in columns about Cell across, floor to ceiling, densest over the pit and thinning into the room over
	-- Spread studs with no edge; each column a box with a copy of the pit column's emitter, its rate its share of the
	-- field's by weight times plan area. The accent's patches: Patches more, each PatchSize across and as tall as the
	-- pit's column, drifting over it on the shared clock at about PatchDrift times Billow studs a second, each on its
	-- own path; their puffs stay where they rise, so a patch trails a soft billow. The field's and the patches' puffs are
	-- ParticleSize across at Opacity (fading in and out over Fade of their life). Made again when those values change
	local lo, hi = life and life:GetAttribute("ClubMin"), life and life:GetAttribute("ClubMax")
	local shape = hazeOn and hazeBand and lo and hi
		and table.concat({ h("Cell"), h("Spread"), h("Patches"), h("PatchSize") }, " ") or nil
	if shape ~= fieldShape then
		fieldShape, hazeLook = shape, nil
		for _, p in field do
			p.box:Destroy()
		end
		table.clear(field)
		if shape then
			local vlo, vhi = life:GetAttribute("VestibuleMin"), life:GetAttribute("VestibuleMax")
			local cells = hazeField(lo.X, lo.Z, hi.X, hi.Z, { pitMin.X, pitMin.Z, pitMax.X, pitMax.Z }, h("Cell"),
				h("Spread"), vlo and vhi and { vlo.X, vlo.Z, vhi.X, vhi.Z } or nil)
			local sum = 0
			for _, c in cells do
				sum += c[5] * c[3] * c[4]
			end
			local source = hazeBand:FindFirstChildOfClass("ParticleEmitter")
			local function make(name, size, at, share, patch)
				local box = Instance.new("Part")
				box.Name, box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch = name, true, false, false, false
				box.Transparency, box.CastShadow, box.Size, box.CFrame = 1, false, size, CFrame.new(at)
				local e = source:Clone()
				e.Name, e.Rate = name, 0
				e.Parent = box
				box.Parent = wash
				table.insert(field, { box = box, e = e, share = share, patch = patch, color = nil })
			end
			for _, c in cells do
				make("HazeField", Vector3.new(c[3], hi.Y - lo.Y, c[4]), Vector3.new(c[1], (lo.Y + hi.Y) / 2, c[2]),
					c[5] * c[3] * c[4] / sum, false)
			end
			local size = h("PatchSize")
			for _ = 1, h("Patches") do
				make("HazePatch", Vector3.new(size, hazeBand.Size.Y, size), hazeBand.Position, 1 / h("Patches"), true)
			end
		end
	end
	if #field > 0 then
		local look = table.concat({ h("ParticleSize"), h("Opacity"), h("Fade"), h("Emission") }, " ")
		local sizeSeq, fadeSeq = nil, nil
		if look ~= hazeLook then
			hazeLook = look
			local f, t = h("Fade"), 1 - h("Opacity")
			sizeSeq = NumberSequence.new(h("ParticleSize"))
			fadeSeq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(f, t),
				NumberSequenceKeypoint.new(1 - f, t), NumberSequenceKeypoint.new(1, 1) })
		end
		local lift = 1 + hazeBurst * open
		local patchN = h("Patches")
		local mid, half = hazeBand.Position, hazeBand.Size / 2
		local reach = Vector3.new(math.max(half.X - h("PatchSize") / 2, 0), 0, math.max(half.Z - h("PatchSize") / 2, 0))
		-- radians a second along a patch's path: its drift over the column's longer half-width
		local w = h("PatchDrift") * h("Billow") / math.max(reach.X, reach.Z, h("PatchSize"))
		local k = 0
		for _, p in field do
			if off and p.e.Enabled then
				p.e:Clear()
			end
			p.e.Enabled = not off
			p.e.Brightness = hazeBright * breath * lift
			p.e.Rate = fieldRate * (p.patch and accentShare or 1 - accentShare) * p.share * lift
			local color = p.patch and raveAccent or hazeColor
			if p.color ~= color then
				p.color, p.e.Color = color, ColorSequence.new(color)
			end
			if sizeSeq then
				p.e.Size, p.e.Transparency, p.e.LightEmission = sizeSeq, fadeSeq, emission
			end
			if p.patch then
				-- each path a Lissajous figure, the second axis at the golden ratio of the first so it never repeats,
				-- the patches spread a turn apart over their count
				k += 1
				local phase = TURN * k / patchN
				p.box.CFrame = CFrame.new(mid + Vector3.new(reach.X * math.sin(w * t + phase), 0,
					reach.Z * math.sin(w * t * GOLDEN + 2 * phase)))
			end
		end
	end
	-- ---- rave hook (end) ----
	-- the par cans: the room's colour, breathing with the swell
	local breathAll = breath -- rave hook
	for _, q in pars do
		local washColor, lensColor = washColor, lensColor -- rave hook
		if cones and cones.parWhite[q[1]] then washColor, lensColor = white, lensWhite end -- rave hook
		if cones then breath = cones.pars[q[1]] or breathAll end -- rave hook
		q[1].Transparency = dim * (1 - breath)
		q[1].Color = lensColor
		if q[2] then
			q[2].Brightness = parBright * breath
			q[2].Color = washColor
		end
	end
	local strobeBright = strobeBright * raveBoost -- rave hook
	-- the strobes; with reduce motion on, dark, and under "Strobe" a steady glow at ClubLife's CalmFlash
	local glowing = calm and cue == "Strobe" and life and life:GetAttribute("CalmFlash") or 0
	for _, s in strobes do
		local lit = flashing and not off
		if s.light then
			s.light.Brightness = lit and strobeBright or strobeBright * glowing
		end
		s.part.Transparency = lit and 0 or dim * (1 - glowing)
	end
	-- the LED walls: their patterns in turn, LedMode seconds each
	local pattern = ledPatterns[math.floor(t / ledMode) % #ledPatterns + 1]
	-- the walls sit at LedBase and rise toward LedPeak only as the level passes LedKnee (a peak)
	local ledGlow = off and 0 or steady and 1 or ledLvl
	local lift = steady and ledPeak or ledBase + (ledPeak - ledBase) * math.clamp((ledGlow - ledKnee) / (1 - ledKnee), 0, 1)
	for _, w in walls do
		for _, q in w.panels do
			q[1].Transparency = dim * (1 - pattern(t, q[2], q[3], w, ledGlow) * lift)
		end
		if w.light then
			w.light.Brightness = ledBright * ledGlow * lift
		end
	end
	if raving then fanT = nil else -- rave hook
	-- the lasers: the fan from above
	local tr = 1 - (1 - laserT) * (1 - math.cos(TURN / 2 * fan)) / 2
	local fade = tr ~= fanT and NumberSequence.new(tr)
	fanT = tr
	-- the fan sweeps either way of its aim, opens with the music and tilts between laserRise and laserTilt
	-- above level, never down; each beam ends where a ray along it hits, at most laserMax
	local pitch = laserRise + (laserTilt - laserRise) * (1 - math.cos(TURN * t / laserTiltPeriod)) / 2
	table.clear(exclude)
	table.insert(exclude, rig:FindFirstChild("Lasers") or script)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	rays.FilterDescendantsInstances = exclude
	for _, l in lasers do
		local n = #l.targets
		local o = l.origin and l.origin.Position or Vector3.zero
		local from = l.part.CFrame * o
		local safe = from.Y >= laserMinY
		if not hold and safe and fan > 0 then
			local sweep = laserSweep * math.sin(TURN * t / laserPeriod)
			for k, target in l.targets do
				local phi = spread * (laserFan * (k - 1) / math.max(n - 1, 1) - laserFan / 2) + sweep
				local dir = Vector3.new(math.cos(pitch) * math.cos(phi), math.sin(pitch), -math.cos(pitch) * math.sin(phi))
				local hit = workspace:Raycast(from, l.part.CFrame:VectorToWorldSpace(dir) * laserMax, rays)
				target.Position = o + dir * (hit and (hit.Position - from).Magnitude or laserMax)
			end
		end
		for _, b in l.beams do
			b.Enabled = safe and fan > 0
			b.Brightness = headMin + (1 - headMin) * glow
			if fade then
				b.Transparency = fade
			end
		end
		-- the lens follows its beams (brief 19 item 12): lit as far as the fan shows them, at Dim (as the rig's other -- rave hook
		-- LED parts) while they are off; its colour is its beams' (RaveRig's, else the built blue) -- rave hook
		l.part.Transparency = dim * (1 - (safe and fan > 0 and (1 - tr) / (1 - laserT) or 0)) -- rave hook
	end
	end -- rave hook
	-- the north glass: a wave chasing along its lines
	for _, q in lines do
		local on = glow * (1 + math.cos(TURN * (t / glassChase - q[2] / lineCount))) / 2
		q[1].Transparency = dim * (1 - on)
	end
	if not looping then -- rave hook
	-- the halo's glow: from glowMin of full to full as the swell runs from levelLo to levelHi
	local haloGlow = breath
	for _, p in glows do
		p.Transparency = dim * (1 - haloGlow)
	end
	-- the corona: coronaGlow of the halo's glow, its lights scaled the same
	local coronaOn = coronaGlow * haloGlow
	for _, p in coronaGlows do
		p.Transparency = dim * (1 - coronaOn)
	end
	for _, l in coronaLights do
		l.Brightness = coronaBright * coronaOn
	end
	end -- rave hook
	-- the light under the flush door (it streams in with HWA, so it may not be here yet)
	local leak = script.Door.Value
	if leak then
		leak.Transparency = dim * (1 - glow)
		local light = leak:FindFirstChildWhichIsA("Light")
		if light then
			light.Brightness = leakBright * glow
		end
	end
	-- the club signal (Beat waits for the client values in ReplicatedStorage.ClubLife)
	if life and life:GetAttribute("BeatHz") then
		local spec = analyzer:GetSpectrum()
		local band = level
		if #spec > 0 then
			-- the bins are evenly spaced from 0 to SpectrumTopHz: sum the power of those under BeatHz
			local top = math.max(1, math.floor(life:GetAttribute("BeatHz") / (life:GetAttribute("SpectrumTopHz") / #spec)))
			local power = 0
			for i = 1, math.min(top, #spec) do
				power += spec[i] * spec[i]
			end
			band = math.sqrt(power)
		end
		bandFast, bandSlow = bandFast or band, bandSlow or band
		bandFast += (band - bandFast) * (1 - math.exp(-dt / life:GetAttribute("BeatFast")))
		bandSlow += (band - bandSlow) * (1 - math.exp(-dt / life:GetAttribute("BeatSlow")))
		if bandSlow > quiet and bandFast > bandSlow * life:GetAttribute("BeatRatio")
			and clock - lastOnset >= life:GetAttribute("BeatGap") then
			lastOnset, beatEnv = clock, 1
		else
			beatEnv *= math.exp(-dt / life:GetAttribute("BeatDecay"))
		end
	end
	rig:SetAttribute("Swell", swellLift)
	rig:SetAttribute("Beat", beatEnv)
	rig:SetAttribute("Burst", burst)
	rig:SetAttribute("Drop", drops)
end)

-- ---- VIP dance inlay (begin) ----
-- The VIP dance inlay's tiles (the DanceTile parts of the model the ObjectValue VipDance names; they stream in with
-- the lower floor, so they may not be here yet) pulse on the club signal the handler above sets on the rig: each
-- drop's start (Drop counting up) flashes them to VipDanceFlash at once, and each burst's start (Burst turning on)
-- CueLead seconds later, so a burst cue's flash lands on its time and a mapped drop's early rise (its burst starts
-- CueLead ahead) gives way to the drop's own flash on its time; at most FlashMaxRate flashes a second, each
-- falling away over VipDanceDecay seconds (exponentially); between flashes they
-- breathe at VipDanceBase, lifted by VipDanceSwell of the swell (Swell) and VipDanceBeat of the bass beat (Beat). The
-- track's cue map and the loudness detector both act through that signal, so on a track with no map the detector's
-- drops and peaks flash them. Under the cue "Off" they are dark, under "Hold" steady at the top of their breath. While
-- the local player has reduce motion on (the player attribute ClubLife's ReduceMotion names) they glow steady at VipDanceStill instead of pulsing. A
-- glow g shows as Transparency Dim * (1 - g), as the rig's other LED parts. The values come from
-- ReplicatedStorage.ClubLife (Kit.ClubLife.Client); until they are here the tiles stay as built.
do
	local danceRef = script:FindFirstChild("VipDance")
	-- the flash (0..1), this block's clock, its last flash (clock), the Drop count and Burst it last saw, and when a
	-- burst's start is due to flash (clock; nil for none)
	local danceFlash, danceClock, danceLastFlash, danceDrops, danceBurst = 0, 0, -math.huge, nil, nil
	local dancePending = nil
	RunService.RenderStepped:Connect(function(dt)
		danceClock += dt
		local floor = danceRef and danceRef.Value
		local life = ReplicatedStorage:FindFirstChild("ClubLife")
		if not (floor and life and life:GetAttribute("VipDanceBase")) then
			return
		end
		local dropCount, bursting = rig:GetAttribute("Drop") or 0, rig:GetAttribute("Burst") == true
		local dropStarts = danceDrops ~= nil and dropCount > danceDrops
		if danceBurst == false and bursting and not dropStarts then
			dancePending = danceClock + (life:GetAttribute("CueLead") or 0)
		end
		if dropStarts or (dancePending and danceClock >= dancePending) then
			dancePending = nil
			if danceClock - danceLastFlash >= flashGap then
				danceFlash, danceLastFlash = 1, danceClock
			end
		end
		danceDrops, danceBurst = dropCount, bursting
		danceFlash *= math.exp(-dt / life:GetAttribute("VipDanceDecay"))
		local cue = rig:GetAttribute("Cue") or "Music"
		local calmName = life:GetAttribute("ReduceMotion")
		local still = calmName ~= nil and Players.LocalPlayer:GetAttribute(calmName) == true
		local base, swellShare, beatShare =
			life:GetAttribute("VipDanceBase"), life:GetAttribute("VipDanceSwell"), life:GetAttribute("VipDanceBeat")
		local danceGlow
		if cue == "Off" then
			danceGlow = 0
		elseif still then
			danceGlow = life:GetAttribute("VipDanceStill")
		elseif cue == "Hold" then
			danceGlow = base + swellShare + beatShare
		else
			local breath = base + swellShare * (rig:GetAttribute("Swell") or 0) + beatShare * (rig:GetAttribute("Beat") or 0)
			danceGlow = breath + (life:GetAttribute("VipDanceFlash") - breath) * danceFlash
		end
		for _, p in floor:GetChildren() do
			if p:IsA("BasePart") and p.Name == "DanceTile" then
				p.Transparency = dim * (1 - danceGlow)
			end
		end
	end)
end
-- ---- VIP dance inlay (end) ----
]==]; table.insert(ARGS, 19)
FILES[20] = [==[-- Footsteps by floor material (phase 5d, DECISIONS 5d-9; README section 14), on each client, for every player's
-- character and every model tagged NpcTag (6a's NPCs). The footstep is Roblox's own: a player's is the Running sound
-- RbxCharacterSounds makes in its root part on each client (a Sound, or an AudioPlayer under the new character
-- sounds API); RbxCharacterSounds only starts and stops it, so this script sets its Volume and PlaybackSpeed. Every
-- Interval seconds it reads the material under each character (Humanoid.FloorMaterial, or while that reads Air a ray
-- Probe studs past the feet) and, when the material's group (SoundSync.Footsteps.Materials) changes, sets the sound
-- to that group's Volume and Speed times the sound's own, as first seen; a material in no group keeps the sound's
-- own. A tagged NPC has no RbxCharacterSounds, so it gets its own Running AudioPlayer from the engine's footstep file
-- (NpcAsset, NpcVolume, NpcSpeed) on an emitter in its root part (NpcMode, NpcNear, NpcFar), played while it moves
-- faster than NpcMoving over a floor and isn't seated. Nothing it sets replicates. Values: Kit.Sound.Footsteps,
-- published by the server (Ambience).
-- Script (RunContext Client) at ReplicatedStorage.DalbitSound.Footsteps. Mirror of
-- studio/sound/client/Footsteps.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local config = ReplicatedStorage:WaitForChild("SoundSync"):WaitForChild("Footsteps")
local materials = config:WaitForChild("Materials")
local groups = config:WaitForChild("Groups")
local interval = config:GetAttribute("Interval")
local probe = config:GetAttribute("Probe")
local tag = config:GetAttribute("NpcTag")
local moving = config:GetAttribute("NpcMoving")

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

-- per character model: its humanoid, root, footstep sound, the sound's own volume and speed, its group, and whether
-- the sound is this script's (an NPC's)
local states = setmetatable({}, { __mode = "k" })

-- an NPC's own running sound, wired to an emitter in its root part
local function npcSound(root)
	local player = Instance.new("AudioPlayer")
	player.Name = "Running"
	player.Asset = config:GetAttribute("NpcAsset")
	player.Volume = config:GetAttribute("NpcVolume")
	player.PlaybackSpeed = config:GetAttribute("NpcSpeed")
	player.Looping = true
	player.Parent = root
	local e = Instance.new("AudioEmitter")
	e.Name = "RunningEmitter"
	e.DistanceAttenuationMode = Enum.DistanceAttenuationMode[config:GetAttribute("NpcMode")]
	e.DistanceAttenuationBounds = NumberRange.new(config:GetAttribute("NpcNear"), config:GetAttribute("NpcFar"))
	e.Parent = root
	local w = Instance.new("Wire")
	w.SourceInstance = player
	w.TargetInstance = e
	w.Parent = player
	return player
end

local function follow(model, own)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not root then
		return nil
	end
	local c = states[model]
	if not c or c.root ~= root then
		c = { model = model, humanoid = humanoid, root = root, own = own }
		states[model] = c
	end
	if not (c.sound and c.sound.Parent == root) then
		-- RbxCharacterSounds makes a player's after the character spawns, and makes it again on a rebind
		c.sound, c.group = nil, nil
		local s = root:FindFirstChild("Running") or (own and npcSound(root))
		if s then
			c.sound, c.volume, c.speed = s, s.Volume, s.PlaybackSpeed
		end
	end
	return c.sound and c
end

local function floorMaterial(c)
	local m = c.humanoid.FloorMaterial
	if m ~= Enum.Material.Air then
		return m
	end
	params.FilterDescendantsInstances = { c.model }
	local reach = c.humanoid.HipHeight + c.root.Size.Y / 2 + probe
	local hit = workspace:Raycast(c.root.Position, Vector3.new(0, -reach, 0), params)
	return hit and hit.Material
end

local function step(c)
	local m = floorMaterial(c)
	if m then
		local group = materials:GetAttribute(m.Name)
		if group ~= c.group then
			c.group = group
			local g = group and groups:FindFirstChild(group)
			-- no group: the sound's own (a multiple of 1)
			c.sound.Volume = c.volume * (g and g:GetAttribute("Volume") or 1)
			c.sound.PlaybackSpeed = c.speed * (g and g:GetAttribute("Speed") or 1)
		end
	end
	if c.own then
		local v = c.root.AssemblyLinearVelocity
		local walking = m ~= nil and not c.humanoid.Sit and Vector3.new(v.X, 0, v.Z).Magnitude > moving
		if walking and not c.sound.IsPlaying then
			c.sound:Play()
		elseif not walking and c.sound.IsPlaying then
			c.sound:Stop()
		end
	end
end

while true do
	for _, player in Players:GetPlayers() do
		local c = player.Character and follow(player.Character, false)
		if c then
			step(c)
		end
	end
	for _, model in CollectionService:GetTagged(tag) do
		local c = model:IsA("Model") and follow(model, true)
		if c then
			step(c)
		end
	end
	task.wait(interval)
end
]==]; table.insert(ARGS, 20)
FILES[21] = [==[-- Every player hears the same moment of each zone's music (phase 5d, README section 14), on each client: for every
-- AudioPlayer with the playlist tag (ReplicatedStorage.SoundSync's Tag), once it is loaded, a player that is not
-- playing is started when the server clock is inside the track from its TrackStart attribute (this client's copy
-- stops itself at the old track's end, which can come before the new track's attributes arrive, and the server's
-- own IsPlaying never changes at a track change); then its TimePosition is set to the time since TrackStart, when
-- it is more than Tolerance seconds off. While the player carries PausedAt (the staff's pause, phase 5q), this
-- client's copy is stopped and held at PausedAt seconds instead; a resume clears it with a new TrackStart, and the
-- copy plays on from there. The rule is ReplicatedStorage.DalbitSound.Transport's. It runs when a track starts, when
-- the asset changes, on a pause or resume, when this client finishes loading it, when the player stops and when the
-- player streams in, so a late joiner starts mid-track (or holds a paused one). A player the server has stopped is
-- not started: past the track's end the clock is outside the window.
-- While a track plays, the next one's asset (the player's NextAsset attribute, published by the server as it
-- preloads it) is loaded on a silent local player wired to nothing, so the track change finds it loaded; it is
-- dropped once that track has started. Nothing it sets replicates.
-- Script (RunContext Client) at ReplicatedStorage.DalbitSound.MusicSync. Mirror of
-- studio/sound/client/MusicSync.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local config = ReplicatedStorage:WaitForChild("SoundSync")
local Transport = require(script.Parent:WaitForChild("Transport"))

local function state(player): Transport.State
	local paused = player:GetAttribute("PausedAt")
	return {
		start = player:GetAttribute("TrackStart"),
		pausedAt = if type(paused) == "number" then paused else nil,
		now = workspace:GetServerTimeNow(),
		ready = player.IsReady,
		length = player.TimeLength,
		position = player.TimePosition,
		playing = player.IsPlaying,
		tolerance = config:GetAttribute("Tolerance"),
	}
end

local function sync(player)
	local stop, play, seek = Transport.client(state(player))
	if stop then
		-- the seek from where the stopped copy stands
		player:Stop()
		local s = state(player)
		s.playing = false
		stop, play, seek = Transport.client(s)
	end
	if play then
		player:Play()
	end
	if seek then
		player.TimePosition = seek
	end
end

-- players already followed (a player streamed out and in again is tagged afresh)
local followed = setmetatable({}, { __mode = "k" })

local function follow(player)
	if followed[player] then
		return
	end
	followed[player] = true
	local function again()
		sync(player)
	end
	local preload = nil -- the silent player loading NextAsset
	player:GetAttributeChangedSignal("NextAsset"):Connect(function()
		if preload then
			preload:Destroy()
		end
		preload = Instance.new("AudioPlayer")
		preload.Asset = player:GetAttribute("NextAsset") or ""
		preload.Parent = script
	end)
	player:GetAttributeChangedSignal("TrackStart"):Connect(again)
	player:GetAttributeChangedSignal("PausedAt"):Connect(again)
	player:GetPropertyChangedSignal("Asset"):Connect(again)
	player:GetPropertyChangedSignal("IsReady"):Connect(function()
		if preload and player.IsReady and preload.Asset == player.Asset then
			preload:Destroy()
			preload = nil
		end
		sync(player)
	end)
	player:GetPropertyChangedSignal("IsPlaying"):Connect(again)
	sync(player)
end

local tag = config:GetAttribute("Tag")
for _, player in CollectionService:GetTagged(tag) do
	follow(player)
end
CollectionService:GetInstanceAddedSignal(tag):Connect(follow)
]==]; table.insert(ARGS, 21)
FILES[22] = [==[-- The house's NPCs on each client (phase 6a): the host's greeting as a chat bubble. When ReplicatedStorage.
-- DalbitHouse.HostLine fires with the host's head, its line (the attribute HostLine, Kit.Npc.Client: "어서 오세요"
-- over "Welcome to MOONLIGHT") shows over it through TextChatService:DisplayBubble. A head not streamed in arrives as nil
-- and is skipped. The lifts' doors slide in ReplicatedStorage.DalbitLifts.LiftClient.
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.HouseClient. Mirror of studio/npc/client/HouseClient.client.luau
-- in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local house = ReplicatedStorage:WaitForChild("DalbitHouse")
local hostLine = house:WaitForChild("HostLine")

hostLine.OnClientEvent:Connect(function(head)
	local line = house:GetAttribute("HostLine")
	if head and head:IsA("BasePart") and head:IsDescendantOf(workspace) and line then
		local ok, err = pcall(TextChatService.DisplayBubble, TextChatService, head, line)
		if not ok then
			warn("HouseClient: the host's bubble: " .. tostring(err))
		end
	end
end)
]==]; table.insert(ARGS, 22)
FILES[23] = [==[-- A seated player sees no sit prompt (brief 28, the user: "when seated, sit down prompt for other seats should not
-- appear. It looks cluttered and doesn't make sense"). While the local player's Humanoid has a SeatPart (any Seat or
-- VehicleSeat), every seat's sit prompt (the ProximityPrompts tagged with the name ServerScriptService.DalbitNpcs.
-- SeatPrompts publishes on this folder's attribute SitPromptName, Kit.Seats.Name) is hidden for this player only:
-- its MaxActivationDistance set to 0 on this client. SeatPrompts sets that distance once, as it makes the prompt, and
-- only ever changes Enabled, so the local value holds; the prompt's own distance is kept and put back as the player
-- stands (jumps out, is unseated, dies or respawns), when the prompts show again under SeatPrompts' rules. A prompt
-- streamed in or made while the player sits is hidden as it arrives. Every other prompt (a table's menu, the grill,
-- the bill, the lifts' calls) is untouched, and the server refuses a seated player's press as well.
-- Script (RunContext Client) at ReplicatedStorage.DalbitNpcs.SeatClient. Mirror of studio/npc/client/SeatClient.client.luau
-- in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local folder = script.Parent
local player = Players.LocalPlayer

-- Kit.Seats.ClientAttribute: this client cannot read Kit (ServerStorage), so the attribute's name is written here too
local ATTRIBUTE = "SitPromptName"

local name = folder:GetAttribute(ATTRIBUTE)
while not name do
	folder:GetAttributeChangedSignal(ATTRIBUTE):Wait()
	name = folder:GetAttribute(ATTRIBUTE)
end

local seated = false
-- a hidden prompt -> its own MaxActivationDistance. A strong table: a weak-keyed one loses a prompt whose userdata
-- proxy is collected, and its distance would never come back. showAll empties it as the player stands.
local kept = {}

local function hide(prompt: Instance)
	if prompt:IsA("ProximityPrompt") and kept[prompt] == nil then
		kept[prompt] = prompt.MaxActivationDistance
		prompt.MaxActivationDistance = 0
	end
end

local function showAll()
	for prompt, distance in kept do
		prompt.MaxActivationDistance = distance
	end
	table.clear(kept)
end

local function set(on: boolean)
	if on == seated then
		return
	end
	seated = on
	if on then
		for _, prompt in CollectionService:GetTagged(name) do
			hide(prompt)
		end
	else
		showAll()
	end
end

CollectionService:GetInstanceAddedSignal(name):Connect(function(prompt)
	if seated then
		hide(prompt)
	end
end)

local watching = nil -- the current character's SeatPart connection
local function watch(character: Model)
	if watching then
		watching:Disconnect()
		watching = nil
	end
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	watching = humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		set(humanoid.SeatPart ~= nil)
	end)
	set(humanoid.SeatPart ~= nil)
end

player.CharacterAdded:Connect(watch)
player.CharacterRemoving:Connect(function()
	set(false)
end)
if player.Character then
	watch(player.Character)
end
]==]; table.insert(ARGS, 23)
FILES[24] = [==[-- Table detail near the player, on each client (brief 22 items 22 and 25; docs/detail-notes/6b/interfaces.md, "Item
-- 22: TableDetail"). The server keeps every table's setting and food as TableItems entries under
-- Workspace.DalbitFood/Settings/<key> and Tables/<key>, and each grill piece as one slab Part under Grills/<key>; this
-- builds them into Workspace.<Kit.Food.Detail.ClientFolder>/<key>, the client's own.
-- Every Kit.Food.Detail.ScanSeconds it decides what is near (TableDetail.scan: the player's floor, TableItems.floorOf,
-- and within Radius; a near one goes far only past Radius plus Hysteresis): a table whose folders carry a Centre as
-- one, by its folders' Floor and its Centre (a grill table swaps all at once); a table whose folders carry none (a
-- tablet place's) per entry, each by its Pivot's position and the floor of it (kept until the Pivot changes), a new
-- entry decided as it comes. A near entry is built with its recipe's full, a far one with its simple (none when it has
-- none); an entry is rebuilt when its own state swaps or an attribute changes (its recipe's update shows a change on a
-- full model when it can; a new Pivot moves it), and holds no model while Held. A near table's grill pieces
-- get their meat (FoodRecipes.onSlab) on the slab, following it as it turns, the slab hidden here
-- (LocalTransparencyModifier); a far one's show the slab. Every model carries TableKey and ItemId (the entry's name, a
-- slab's name), and TableDetail.live maps it back (entryOf, slabOf; pieces maps a slab to its meat) for FoodClient's
-- clicks and colours.
-- Flair: a build notes the flair slots its recipe asked for with the entry's FlairId (TableDetail.worn); when 6c
-- registers a slot's builder later (TableDetail.flair, after the first scan), every entry whose build asked for that
-- slot is built again, so it wears the flair (a Cup on a glass, a Plate on a plate, the setting's slots alike).
-- The recipes: FoodRecipes', and builder1's SettingRecipes when ReplicatedStorage.DalbitFood has it.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.TableDetailClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/TableDetailClient.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = script.Parent
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local TableDetail = require(folder:WaitForChild("TableDetail"))
local TableItems = require(folder:WaitForChild("TableItems"))
local FoodRecipes = require(folder:WaitForChild("FoodRecipes"))

local D, E = Kit.Food.Detail, Kit.Food.Eat
local A = D.Attr
local PIECE_ID = require(folder:WaitForChild("Grill")).ATTR.Id
local live = TableDetail.live
local player = Players.LocalPlayer

FoodRecipes.register(TableDetail)
do
	local settings = folder:FindFirstChild("SettingRecipes")
	if settings then
		local ok, err = pcall(function()
			require(settings :: ModuleScript).register(TableDetail)
		end)
		if not ok then
			warn("TableDetail: SettingRecipes did not register: " .. tostring(err))
		end
	end
end

local own = workspace:FindFirstChild(D.ClientFolder) or Instance.new("Folder")
own.Name = D.ClientFolder
own.Parent = workspace

local function ownFolder(key: string): Instance
	local f = own:FindFirstChild(key)
	if not f then
		f = Instance.new("Folder")
		f.Name = key
		f.Parent = own
	end
	return f
end

-- the near decisions: the tables judged as one (by key) and the entries of the tables judged per entry (by their
-- record's id), with those tables' keys and the player's point and floor at the last scan
local near: { [string]: boolean } = {}
local nearEntry: { [string]: boolean } = {}
local perEntry: { [string]: boolean } = {}
local lastAt: Vector3?, lastFloor: string? = nil, nil

-- ---------------------------------------------------------------- entries
-- entry -> { entry, key, id, model, dirty, full, pivot, unit, slots (the flair slots its build asked for) }
local records: { [Instance]: any } = {}
local nextId = 0

-- an entry's point and floor for its own decision ({ centre, floor }, TableDetail.scan's unit), kept until its Pivot
-- changes; nil without a Pivot
local function unitOf(rec)
	local pivot = rec.entry:GetAttribute(A.Pivot)
	if typeof(pivot) ~= "CFrame" then
		return nil
	end
	if rec.pivot ~= pivot then
		rec.pivot = pivot
		rec.unit = { centre = pivot.Position, floor = TableItems.floorOf(pivot.Position) }
	end
	return rec.unit
end

-- whether an entry is near now: its own decision at a table judged per entry, else its table's
local function nearOf(rec): boolean
	return if perEntry[rec.key] then nearEntry[rec.id] == true else near[rec.key] == true
end

local function stamp(model: Instance, key: string, id: string)
	model:SetAttribute(A.TableKey, key)
	model:SetAttribute(A.ItemId, id)
end

local function drop(rec)
	if rec.model then
		live.entryOf[rec.model] = nil
		rec.model:Destroy()
		rec.model = nil
	end
end

local function build(rec)
	drop(rec)
	rec.dirty = false
	rec.full = nearOf(rec)
	local entry = rec.entry
	if not entry.Parent then
		return
	end
	local attrs = TableItems.read(entry)
	local def = TableDetail.recipe(attrs[A.Recipe])
	if attrs[A.Held] == true or not def then
		return
	end
	local fn = if rec.full then def.full else def.simple
	if not fn then
		return
	end
	TableDetail.worn() -- clear: what this build asks for is its own
	local ok, model = pcall(fn, ownFolder(rec.key), attrs, entry)
	rec.slots = TableDetail.worn()
	if not ok then
		warn("TableDetail: " .. tostring(attrs[A.Recipe]) .. " at " .. rec.key .. ": " .. tostring(model))
	elseif typeof(model) == "Instance" then
		stamp(model, rec.key, entry.Name)
		live.entryOf[model] = entry
		rec.model = model
	end
end

-- several attributes set together rebuild once
local function later(rec)
	if not rec.dirty then
		rec.dirty = true
		task.defer(function()
			if rec.dirty and records[rec.entry] == rec then
				build(rec)
			end
		end)
	end
end

-- a flair slot's builder registered (6c's, maybe after these were built): every entry whose build asked for it again
TableDetail.onFlair(function(slot: string)
	for _, rec in records do
		if rec.slots and rec.slots[slot] then
			later(rec)
		end
	end
end)

local function changed(rec, name: string)
	local model = rec.model
	if model and name == A.Pivot then
		model:PivotTo(rec.entry:GetAttribute(A.Pivot))
		return
	end
	if model and rec.full and name ~= A.Held and name ~= A.Recipe then
		local def = TableDetail.recipe(rec.entry:GetAttribute(A.Recipe))
		if def and def.update then
			local ok, done = pcall(def.update, model, TableItems.read(rec.entry), name)
			if ok and done then
				return
			end
		end
	end
	later(rec)
end

local function addEntry(entry: Instance, key: string)
	if records[entry] or not entry:IsA("Configuration") then
		return
	end
	nextId += 1
	local rec = { entry = entry, key = key, id = tostring(nextId) }
	records[entry] = rec
	-- an entry of a table judged per entry is decided as it comes, so it is built once
	local unit = perEntry[key] and unitOf(rec)
	if unit and TableDetail.scan({ [rec.id] = unit }, lastAt, lastFloor, {}, D)[rec.id] then
		nearEntry[rec.id] = true
	end
	rec.conn = entry.AttributeChanged:Connect(function(name)
		changed(rec, name)
	end)
	build(rec)
end

local function removeEntry(entry: Instance)
	local rec = records[entry]
	if rec then
		records[entry] = nil
		rec.conn:Disconnect()
		drop(rec)
	end
end

-- ---------------------------------------------------------------- grill pieces
-- slab -> { slab, key, model, conn }
local slabs: { [Instance]: any } = {}

local function slabDrop(rec)
	if rec.model then
		live.slabOf[rec.model] = nil
		rec.model:Destroy()
		rec.model = nil
	end
	if rec.follow then
		rec.follow:Disconnect()
		rec.follow = nil
	end
	live.pieces[rec.slab] = nil
	rec.slab.LocalTransparencyModifier = 0
end

local function slabBuild(rec)
	slabDrop(rec)
	local slab = rec.slab
	if not near[rec.key] or not slab.Parent then
		return
	end
	local ok, model = pcall(FoodRecipes.onSlab, ownFolder(rec.key), slab)
	if not ok then
		warn("TableDetail: the meat on " .. slab.Name .. " at " .. rec.key .. ": " .. tostring(model))
		return
	end
	if model then
		stamp(model, rec.key, slab.Name)
		live.slabOf[model] = slab
		live.pieces[slab] = model
		rec.model = model
		slab.LocalTransparencyModifier = 1
		rec.follow = slab:GetPropertyChangedSignal("CFrame"):Connect(function()
			FoodRecipes.follow(model, slab)
		end)
	end
end

local function addSlab(slab: Instance, key: string)
	if slabs[slab] or not slab:IsA("BasePart") or slab:GetAttribute(PIECE_ID) == nil then
		return
	end
	local rec = { slab = slab, key = key }
	slabs[slab] = rec
	slabBuild(rec)
end

local function removeSlab(slab: Instance)
	local rec = slabs[slab]
	if rec then
		slabs[slab] = nil
		slabDrop(rec)
	end
end

-- ---------------------------------------------------------------- the table folders
-- table folder -> { key, kind ("entries" | "slabs"), conns }
local watched: { [Instance]: any } = {}

local function watch(f: Instance, kind: string)
	if watched[f] then
		return
	end
	local key = f.Name
	local add = if kind == "slabs" then addSlab else addEntry
	local remove = if kind == "slabs" then removeSlab else removeEntry
	local w = { key = key, kind = kind }
	watched[f] = w
	w.conns = {
		f.ChildAdded:Connect(function(c)
			add(c, key)
		end),
		f.ChildRemoved:Connect(remove),
	}
	for _, c in f:GetChildren() do
		add(c, key)
	end
end

local function unwatchGone()
	for f, w in watched do
		if not f:IsDescendantOf(workspace) then
			for _, c in w.conns do
				c:Disconnect()
			end
			watched[f] = nil
		end
	end
	for entry in records do
		if not entry:IsDescendantOf(workspace) then
			removeEntry(entry)
		end
	end
	for slab in slabs do
		if not slab:IsDescendantOf(workspace) then
			removeSlab(slab)
		end
	end
end

-- every table folder now: key -> { centre, floor } from any of its folders that carries them, the keys judged per
-- entry (entry folders and none of the key's folders carrying a Centre), and the folders { folder, kind } (watched once
-- the decision is made, so a new table's entries are built once)
local function tables(): ({ [string]: any }, { [string]: boolean }, { any })
	local out, entryKeys, folders = {}, {}, {}
	local root = workspace:FindFirstChild(E.WorkspaceFolder)
	if not root then
		return out, entryKeys, folders
	end
	for _, pair in { { E.TablesFolder, "entries" }, { Kit.Food.Table.SettingsFolder, "entries" }, { E.GrillsFolder, "slabs" } } do
		local r = root:FindFirstChild(pair[1])
		for _, f in if r then r:GetChildren() else {} do
			table.insert(folders, { f, pair[2] })
			local centre, floor = f:GetAttribute(A.Centre), f:GetAttribute(A.Floor)
			if typeof(centre) == "Vector3" and not out[f.Name] then
				out[f.Name] = { centre = centre, floor = floor }
			end
			if pair[2] == "entries" then
				entryKeys[f.Name] = true
			end
		end
	end
	for key in entryKeys do
		if out[key] then
			entryKeys[key] = nil
		end
	end
	return out, entryKeys, folders
end

-- ---------------------------------------------------------------- the scan
local function scan()
	unwatchGone()
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = workspace.CurrentCamera
	local at = if rootPart then rootPart.Position elseif camera then camera.CFrame.Position else nil
	local floor = at and TableItems.floorOf(at)
	local all, entryKeys, folders = tables()
	local now, swapped = TableDetail.scan(all, at, floor, near, D)
	near, perEntry, lastAt, lastFloor = now, entryKeys, at, floor
	-- (a folder watched just now is built at its table's new state, its per-entry ones decided as they come)
	for _, pair in folders do
		watch(pair[1], pair[2])
	end
	local units = {}
	for _, rec in records do
		local unit = perEntry[rec.key] and unitOf(rec)
		if unit then
			units[rec.id] = unit
		end
	end
	nearEntry = TableDetail.scan(units, at, floor, nearEntry, D)
	-- only an entry whose state swapped is built again
	for _, rec in records do
		if rec.full ~= nearOf(rec) then
			build(rec)
		end
	end
	if #swapped == 0 then
		return
	end
	local swap = {}
	for _, key in swapped do
		swap[key] = true
	end
	for _, rec in slabs do
		if swap[rec.key] and (rec.model ~= nil) ~= (near[rec.key] == true) then
			slabBuild(rec)
		end
	end
end

while true do
	local ok, err = pcall(scan)
	if not ok then
		warn("TableDetail: " .. tostring(err))
	end
	task.wait(D.ScanSeconds)
end
]==]; table.insert(ARGS, 24)
FILES[25] = [==[-- Telling a diner their table and seat, on their own client only (brief 22 items 28, 29 and 32, the user). Reads the
-- Folder the server's Setting keeps under the local Player while their place holds (Kit.Food.Place.DineFolder: Table,
-- Key, Seat, Away, the ObjectValue Place and the numbered Seats with their mats; Setting's header):
--   the first-sit label: on taking a place, a black-glass label in a brass hairline frame (FrameColor), cool-white type,
--     one row "TABLE 12 | SEAT 3" (LabelFormat; "SEAT 3", SeatOnlyFormat, at a table with no number), LabelLift over the near edge of the place's mat, facing the camera,
--     LabelWidth studs wide; it fades in, holds LabelHold and fades out. Again after a SWITCH, over the new place;
--   the lit place: a thin cool-white line (Kit.Display.Led, HairlineWidth) round the place's mat, shown only with the
--     labels (item 34, the user: on all the time it "looks like a bug"): it fades in with the first-sit label, the
--     switch note and a return to the place after being away, holds LabelHold and fades out (the label's Kit fades);
--     never on while the player simply sits;
--   the switch card (items 29 and 38): sitting in another chair of the table that holds no other diner's place shows,
--     at the bottom centre (CardBottom up), SWITCH TO SEAT 5? with SWITCH and KEEP SEAT 3; settling in a seat at
--     another table (the server's offer on Dine: OfferRef, OfferSeat, OfferTable, OfferJoin) shows SWITCH TO TABLE 14,
--     SEAT 2? at an empty table or JOIN TABLE 14, SEAT 2? where others sit, with KEEP TABLE 12, SEAT 3. SWITCH asks the server to move the
--     place there (Remotes.<Remote>, ("switch", seat)); KEEP, or CardTimeout with no choice, leaves it and shows the
--     note. Leaving the chair closes the card;
--   the switch note: the label reading YOUR PLACE IS TABLE 12, SEAT 3 (NoteTableFormat; SwitchFormat at a table with no
--     number) over the chair's place (at another table, its OfferMat), as the place's
--     line shows (the lit place); straight away in a chair where another diner's place is;
--   the way-back disc: while they are away, a small black-glass disc with a brass rim and their seat number, DiscLift
--     over the top of their place's chair, above its back (the chair's far side from the grill);
--   the tablets (item 32): a table tablet's menu prompt (Kit.Food.Table.PromptName) shows only at the table of their
--     place: every other one's MaxActivationDistance is 0 on this client, put back when it is theirs (the server
--     refuses the press too). A tablet place's (the bars', Kit.Food.Table.TabletPlaceTag) is left to the server's
--     seated rule.
-- The world labels draw on a CanvasGroup of the spacing system's px (a chip's height tall), scaled to the label's size
-- in studs; their text goes through HudText. Values: Kit.Food.Place, Kit.Display.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.PlaceClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/PlaceClient.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local folder = script.Parent
local player = Players.LocalPlayer
local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local HudText = require(playerFolder:WaitForChild("HudText"))
local SettingsRules = require(playerFolder:WaitForChild("SettingsRules"))

local P, D, T, E = Kit.Food.Place, Kit.Display, Kit.Food.Table, Kit.Food.Eat
local remote = folder:WaitForChild(Kit.Food.Menu.RemotesName):WaitForChild(P.Remote) :: RemoteEvent

-- ---------------------------------------------------------------- the GUI pieces
local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end
local function pad(inst: Instance, x: number, y: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight, p.PaddingTop, p.PaddingBottom =
		UDim.new(0, x), UDim.new(0, x), UDim.new(0, y), UDim.new(0, y)
	p.Parent = inst
end
-- black glass with the lift displays' brass hairline as its frame
local function brassGlass(inst: GuiObject)
	local edge = HudText.plate(inst :: Frame, "Panel")
	edge.Color = P.FrameColor
	edge.Transparency = 0
end

-- A world label: a BillboardGui on a client Attachment at `at`, `w` by `h` studs, holding a CanvasGroup of design px
-- (`designH` tall, `w` / `h` as wide) scaled to it; returns the canvas, the billboard and the attachment
local function worldLabel(at: Vector3, w: number, h: number, designH: number, name: string)
	local anchor = Instance.new("Attachment")
	anchor.Name = name
	anchor.WorldPosition = at
	anchor.Parent = workspace.Terrain
	local board = Instance.new("BillboardGui")
	board.Name = name
	board.Adornee = anchor
	board.Size = UDim2.fromScale(w, h)
	board.LightInfluence = 0
	board.ResetOnSpawn = false
	board.Parent = player:WaitForChild("PlayerGui")
	local designW = designH * w / h
	local canvas = Instance.new("CanvasGroup")
	canvas.Name = "Canvas"
	canvas.Size = UDim2.fromOffset(designW, designH)
	canvas.BorderSizePixel = 0
	canvas.Parent = board
	local scale = Instance.new("UIScale")
	scale.Parent = canvas
	local function fit()
		scale.Scale = board.AbsoluteSize.X / designW
	end
	board:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	return canvas, board, anchor
end

-- ---------------------------------------------------------------- the dining state
local dine: Folder? = nil
local function seatsOf(): Instance?
	return dine and dine:FindFirstChild(P.SeatsFolder)
end
-- a seat of the place's table: its numbered entry (ObjectValue), or nil
local function entryOf(seat: Instance?): ObjectValue?
	local seats = seatsOf()
	if seat and seats then
		for _, v in seats:GetChildren() do
			if v:IsA("ObjectValue") and v.Value == seat then
				return v
			end
		end
	end
	return nil
end
local function placeSeat(): Instance?
	local ref = dine and dine:FindFirstChild(P.PlaceRef)
	return ref and (ref :: ObjectValue).Value
end
local function seatPart(): Instance?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.SeatPart
end

-- ---------------------------------------------------------------- the label
local label: { board: BillboardGui, anchor: Attachment }? = nil
local function dropLabel()
	if label then
		label.board:Destroy()
		label.anchor:Destroy()
		label = nil
	end
end
-- the label `text` over the near edge of a mat (its centre and size); fades in, holds, fades out
local function showLabelAt(mat: any, size: any, text: string)
	dropLabel()
	if typeof(mat) ~= "CFrame" or typeof(size) ~= "Vector3" then
		return
	end
	local at = (mat * CFrame.new(0, P.LabelLift, size.Z / 2)).Position
	local canvas, board, anchor = worldLabel(at, P.LabelWidth, P.LabelHeight, D.ChipHeight, "DalbitPlaceLabel")
	brassGlass(canvas)
	corner(canvas, UDim.new(0, D.Unit))
	pad(canvas, D.ChipPaddingX, 0)
	local words = HudText.new("TextLabel", canvas, { text = text, size = "Chip", role = "Primary" })
	words.Size = UDim2.fromScale(1, 1)
	words.TextXAlignment = Enum.TextXAlignment.Center
	canvas.GroupTransparency = 1
	local mine = { board = board, anchor = anchor }
	label = mine
	TweenService:Create(canvas, TweenInfo.new(P.LabelFadeIn), { GroupTransparency = 0 }):Play()
	task.delay(P.LabelFadeIn + P.LabelHold, function()
		if label ~= mine then
			return
		end
		TweenService:Create(canvas, TweenInfo.new(P.LabelFadeOut), { GroupTransparency = 1 }):Play()
		task.delay(P.LabelFadeOut, function()
			if label == mine then
				dropLabel()
			end
		end)
	end)
end

-- the label over the mat of `entry`'s seat (a seat of the place's table)
local function showLabel(entry: ObjectValue?, text: string)
	showLabelAt(entry and entry:GetAttribute(P.MatAttribute), entry and entry:GetAttribute(P.MatSizeAttribute), text)
end

-- ---------------------------------------------------------------- the lit place
local lines: { BasePart } = {}
local linesAt: CFrame? = nil -- the mat the lines were drawn round
local glowing = 0 -- counts glows, so only the latest fades the line out
local function dropLines()
	for _, part in lines do
		part:Destroy()
	end
	table.clear(lines)
	linesAt = nil
end
-- the line round the place's mat, hidden until a glow; drawn again only when the place's mat moves
local function drawLines()
	local entry = entryOf(placeSeat())
	local mat, size = entry and entry:GetAttribute(P.MatAttribute), entry and entry:GetAttribute(P.MatSizeAttribute)
	if typeof(mat) ~= "CFrame" or typeof(size) ~= "Vector3" then
		dropLines()
		return
	end
	if linesAt == mat and #lines > 0 then
		return
	end
	dropLines()
	linesAt = mat
	local w = P.HairlineWidth
	local base = mat * CFrame.new(0, P.HairlineLift + w / 2, 0)
	for _, side in { { 0, size.Z / 2, size.X + w, w }, { 0, -size.Z / 2, size.X + w, w },
		{ size.X / 2, 0, w, size.Z + w }, { -size.X / 2, 0, w, size.Z + w } } do
		local part = Instance.new("Part")
		part.Name = "DalbitPlaceLine"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material = Enum.Material.Neon
		part.Color = D.Led
		part.Transparency = 1
		part.Size = Vector3.new(side[3], w, side[4])
		part.CFrame = base * CFrame.new(side[1], 0, side[2])
		part.Parent = workspace
		table.insert(lines, part)
	end
end
-- the line fades in with a label, holds as long and fades out (the label's fades and hold)
local function glow()
	glowing += 1
	local mine = glowing
	for _, part in lines do
		TweenService:Create(part, TweenInfo.new(P.LabelFadeIn), { Transparency = P.HairlineTransparency }):Play()
	end
	task.delay(P.LabelFadeIn + P.LabelHold, function()
		if glowing ~= mine then
			return
		end
		for _, part in lines do
			TweenService:Create(part, TweenInfo.new(P.LabelFadeOut), { Transparency = 1 }):Play()
		end
	end)
end

-- ---------------------------------------------------------------- the way-back disc
local disc: { board: BillboardGui, anchor: Attachment }? = nil
local function dropDisc()
	if disc then
		disc.board:Destroy()
		disc.anchor:Destroy()
		disc = nil
	end
end
-- a point DiscLift over the top of the seat's chair, above its back: the chair's furthest reach from the grill along the
-- place (its mat's axis), a disc's radius in
local function overChair(seat: BasePart): Vector3
	local entry = entryOf(seat)
	local mat = entry and entry:GetAttribute(P.MatAttribute)
	local away = if typeof(mat) == "CFrame" then -mat.LookVector else Vector3.zero
	away = Vector3.new(away.X, 0, away.Z)
	local chair = seat.Parent
	local at, size = seat.CFrame, seat.Size
	if chair and chair:IsA("Model") then
		at, size = chair:GetBoundingBox()
	end
	local top = at.Position.Y + size.Y / 2
	local reach = 0
	if away.Magnitude > 0 then
		away = away.Unit
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local corner = (at * CFrame.new(sx * size.X / 2, 0, sz * size.Z / 2)).Position
				reach = math.max(reach, (corner - seat.Position):Dot(away))
			end
		end
	end
	local back = seat.Position + away * math.max(0, reach - P.DiscSize / 2)
	return Vector3.new(back.X, top + P.DiscLift, back.Z)
end

local function drawDisc()
	dropDisc()
	local seat = placeSeat()
	local n = dine and dine:GetAttribute(P.SeatAttribute)
	if not (dine and dine:GetAttribute(P.AwayAttribute) and seat and seat:IsA("BasePart") and n) then
		return
	end
	local canvas, board, anchor = worldLabel(overChair(seat :: BasePart), P.DiscSize, P.DiscSize, D.ButtonSize,
		"DalbitPlaceDisc")
	brassGlass(canvas)
	corner(canvas, UDim.new(0.5, 0))
	local words = HudText.new("TextLabel", canvas, { text = tostring(n), size = "Title", role = "Primary" })
	words.Size = UDim2.fromScale(1, 1)
	words.TextXAlignment = Enum.TextXAlignment.Center
	disc = { board = board, anchor = anchor }
end

-- ---------------------------------------------------------------- the switch card (item 29)
local gui = Instance.new("ScreenGui")
gui.Name = "DalbitPlaceCard"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = P.DisplayOrder
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local card = Instance.new("Frame")
card.Name = "Card"
card.AnchorPoint = Vector2.new(0.5, 1)
card.Visible = false
HudText.plate(card, "Panel")
corner(card, UDim.new(0, D.CornerRadius))
card.Parent = gui
local cardScale = Instance.new("UIScale")
cardScale.Parent = card
pad(card, D.PanelPadding, D.PanelPadding)
local stack = Instance.new("UIListLayout")
stack.FillDirection = Enum.FillDirection.Vertical
stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
stack.SortOrder = Enum.SortOrder.LayoutOrder
stack.Padding = UDim.new(0, D.SectionGap)
stack.Parent = card
local ask = HudText.new("TextLabel", card, { text = "", size = "Chip", role = "Primary" })
ask.LayoutOrder = 1
ask.TextXAlignment = Enum.TextXAlignment.Center
local row = Instance.new("Frame")
row.Name = "Buttons"
row.BackgroundTransparency = 1
row.LayoutOrder = 2
row.Parent = card
local rowLayout = Instance.new("UIListLayout")
rowLayout.FillDirection = Enum.FillDirection.Horizontal
rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
rowLayout.Padding = UDim.new(0, D.RowGap)
rowLayout.Parent = row
-- a flush pill with a thin ring, lit for the suggested choice
local function chip(order: number, lit: boolean): TextButton
	local button = HudText.new("TextButton", row, { text = "", role = if lit then "Primary" else "Secondary" })
	button.LayoutOrder = order
	button.BackgroundColor3 = D.Button
	button.BackgroundTransparency = D.ButtonTransparency
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	corner(button, UDim.new(0.5, 0))
	pad(button, D.ChipPaddingX, 0)
	HudText.ring(button, if lit then "Lit" else "Rest")
	return button
end
local switchChip = chip(1, true)
local keepChip = chip(2, false)
gui.Parent = player:WaitForChild("PlayerGui")

-- a chip's width for its text, whole Units
local function chipWidth(text: string): number
	return math.ceil((HudText.width(text, "Chip") + 2 * D.ChipPaddingX) / D.Unit) * D.Unit
end
local function placeCard()
	local camera = workspace.CurrentCamera
	local s = SettingsRules.scale(if camera then camera.ViewportSize.Y else D.ReferenceHeight, D)
	cardScale.Scale = s
	card.Position = UDim2.new(0.5, 0, 1, -P.CardBottom * s)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeCard)

local open: { seat: Instance, epoch: number }? = nil
local epoch = 0
local function closeCard()
	open = nil
	card.Visible = false
end
-- the place's table and seat in a format: "%s ... %d" with its table's name, else the seat-only one
local function placeWords(withName: string, seatOnly: string): string?
	local n = dine and dine:GetAttribute(P.SeatAttribute)
	if not n then
		return nil
	end
	local name = dine:GetAttribute(P.TableAttribute)
	return if type(name) == "string" and name ~= "" then string.format(withName, name, n) else string.format(seatOnly, n)
end
-- the offer's seat at another table (item 38), while the player sits on it
local function offerSeat(): Instance?
	local ref = dine and dine:FindFirstChild(P.OfferRef)
	return ref and (ref :: ObjectValue).Value
end
-- the note over the chair's place (YOUR PLACE IS TABLE 12, SEAT 3), and the place's line with it
local function keepNote(chair: Instance)
	local words = placeWords(P.NoteTableFormat, P.SwitchFormat)
	if not words then
		return
	end
	local entry = entryOf(chair)
	if entry then
		showLabel(entry, words)
	elseif dine and chair == offerSeat() then
		showLabelAt(dine:GetAttribute(P.OfferMatAttribute), dine:GetAttribute(P.OfferMatSizeAttribute), words)
	end
	glow()
end
local function keep()
	local o = open
	closeCard()
	if o and seatPart() == o.seat then
		keepNote(o.seat)
	end
end
local function openCard(chair: Instance, words: string, keepWords: string)
	epoch += 1
	local mine = { seat = chair, epoch = epoch }
	open = mine
	HudText.text(ask, words)
	HudText.text(switchChip, P.SwitchText)
	HudText.text(keepChip, keepWords)
	local sw, kw = chipWidth(P.SwitchText), chipWidth(keepWords)
	switchChip.Size = UDim2.fromOffset(sw, D.ChipHeight)
	keepChip.Size = UDim2.fromOffset(kw, D.ChipHeight)
	local inner = math.max(HudText.width(words, "Chip"), sw + D.RowGap + kw)
	inner = math.ceil(inner / D.Unit) * D.Unit
	ask.Size = UDim2.fromOffset(inner, D.LabelHeight)
	row.Size = UDim2.fromOffset(inner, D.ChipHeight)
	card.Size = UDim2.fromOffset(inner + 2 * D.PanelPadding, 2 * D.PanelPadding + D.LabelHeight + D.SectionGap
		+ D.ChipHeight)
	placeCard()
	card.Visible = true
	task.delay(P.CardTimeout, function()
		if open == mine then
			keep()
		end
	end)
end
switchChip.Activated:Connect(function()
	local o = open
	closeCard()
	if o and seatPart() == o.seat then
		remote:FireServer("switch", o.seat)
	end
end)
keepChip.Activated:Connect(keep)

-- ---------------------------------------------------------------- the tablets (item 32)
local kept: { [ProximityPrompt]: number } = {} -- a hidden prompt -> its own MaxActivationDistance
local function placeKeys(): { [string]: boolean }
	local keys = {}
	for _, a in CollectionService:GetTagged(T.TabletPlaceTag) do
		local key = a:GetAttribute(T.TabletPlaceKeyAttribute)
		if type(key) == "string" then
			keys[key] = true
		end
	end
	return keys
end
local function tabletKey(prompt: Instance): string?
	local node = prompt.Parent
	while node and node ~= workspace do
		local key = node:GetAttribute(Kit.Grills.Key)
		if type(key) == "string" then
			return key
		end
		node = node.Parent
	end
	return nil
end
local function tabletsRoot(): Instance?
	local food = workspace:FindFirstChild(E.WorkspaceFolder)
	return food and food:FindFirstChild(T.TabletsFolder)
end
local function sortPrompt(prompt: Instance, mine: string?, places: { [string]: boolean })
	if not (prompt:IsA("ProximityPrompt") and prompt.Name == T.PromptName) then
		return
	end
	local key = tabletKey(prompt)
	local shown = key == nil or key == mine or places[key] == true
	if shown and kept[prompt] ~= nil then
		prompt.MaxActivationDistance = kept[prompt]
		kept[prompt] = nil
	elseif not shown and kept[prompt] == nil then
		kept[prompt] = prompt.MaxActivationDistance
		prompt.MaxActivationDistance = 0
	end
end
local function sortTablets()
	local root = tabletsRoot()
	local mine = dine and dine:GetAttribute(P.KeyAttribute)
	local places = placeKeys()
	if root then
		for _, d in root:GetDescendants() do
			sortPrompt(d, mine, places)
		end
	end
	for prompt in kept do
		if prompt.Parent == nil then
			kept[prompt] = nil
		end
	end
end
local watchedRoot: Instance? = nil
local function watchTablets()
	local root = tabletsRoot()
	if root and root ~= watchedRoot then
		watchedRoot = root
		root.DescendantAdded:Connect(function(d)
			-- a tablet's model is filled after it arrives: sorted once it has its key
			task.defer(sortPrompt, d, dine and dine:GetAttribute(P.KeyAttribute), placeKeys())
		end)
	end
	sortTablets()
end
workspace.DescendantAdded:Connect(function(d)
	if d.Name == T.TabletsFolder or d.Name == E.WorkspaceFolder then
		task.defer(watchTablets)
	end
end)
CollectionService:GetInstanceAddedSignal(T.TabletPlaceTag):Connect(sortTablets)

-- ---------------------------------------------------------------- following the Dine folder and the chair
local shownKey: string? = nil -- the table the first-sit label was shown for
local shownSeat: number? = nil
local function onPlace()
	drawLines()
	drawDisc()
	sortTablets()
	local key, n = dine and dine:GetAttribute(P.KeyAttribute), dine and dine:GetAttribute(P.SeatAttribute)
	if not (key and n) then
		return
	end
	local chair = seatPart()
	if chair and chair == placeSeat() and (key ~= shownKey or n ~= shownSeat) then
		-- a first sit at this table, or a SWITCH: the label over the place, and the place's line with it
		local name = dine:GetAttribute(P.TableAttribute)
		showLabel(entryOf(chair), if type(name) == "string" and name ~= "" then string.format(P.LabelFormat, name, n)
			else string.format(P.SeatOnlyFormat, n))
		glow()
	end
	shownKey, shownSeat = key, n
end
local function onChair()
	local chair = seatPart()
	if open and open.seat ~= chair then
		closeCard()
	end
	if not (chair and dine) then
		return
	end
	local mine = placeSeat()
	local entry = entryOf(chair)
	local n, from = entry and tonumber(entry.Name), dine:GetAttribute(P.SeatAttribute)
	if not (entry and n and from and mine) or chair == mine then
		return
	end
	if entry:GetAttribute(P.HeldAttribute) then
		keepNote(chair) -- another diner's place is there: theirs stays, and the note says where
	else
		openCard(chair, string.format(P.AskFormat, n), string.format(P.KeepFormat, from))
	end
end
-- a seat at another table (item 38): the server's offer, once they have settled in it
local function onOffer()
	local chair = offerSeat()
	local n = dine and dine:GetAttribute(P.OfferSeatAttribute)
	if not (chair and n and seatPart() == chair) or (open and open.seat == chair) then
		return
	end
	if dine:GetAttribute(P.OfferHeldAttribute) then
		keepNote(chair)
		return
	end
	local name = dine:GetAttribute(P.OfferTableAttribute)
	local named = type(name) == "string" and name ~= ""
	local words = if dine:GetAttribute(P.OfferJoinAttribute)
		then (if named then string.format(P.JoinFormat, name, n) else string.format(P.JoinSeatFormat, n))
		else (if named then string.format(P.AskTableFormat, name, n) else string.format(P.AskFormat, n))
	openCard(chair, words, placeWords(P.KeepTableFormat, P.KeepFormat) or "")
end

local function setDine(d: Instance?)
	dine = if d and d:IsA("Folder") then d else nil
	if not dine then
		dropLines()
		dropDisc()
		closeCard()
		shownKey, shownSeat = nil, nil
		sortTablets()
		return
	end
	dine.AttributeChanged:Connect(function(name)
		if name == P.SeatAttribute or name == P.KeyAttribute then
			onPlace()
		elseif name == P.OfferSeatAttribute then
			onOffer()
		elseif name == P.AwayAttribute then
			drawDisc()
			-- back in their own chair after being away: the place's line shows again, once
			if not dine:GetAttribute(P.AwayAttribute) and seatPart() == placeSeat() then
				glow()
			end
		end
	end)
	onPlace()
end
player.ChildAdded:Connect(function(c)
	if c.Name == P.DineFolder then
		setDine(c)
	end
end)
player.ChildRemoved:Connect(function(c)
	if c == dine then
		setDine(nil)
	end
end)

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		-- the server's pass follows the sit within Kit.Food.Table.Tick; the card reads the folder as it stands now
		onChair()
		onPlace()
	end)
end
if player.Character then
	task.spawn(watchCharacter, player.Character)
end
player.CharacterAdded:Connect(watchCharacter)

setDine(player:FindFirstChild(P.DineFolder))
watchTablets()
placeCard()
]==]; table.insert(ARGS, 25)
FILES[26] = [==[-- The MENU panel (phase 6b1, decisions 3, 38, 41 and 67; README section 15 "House UI kit"): where a diner at a table picks
-- what to order, on each client, in the lift HUD's language.
-- It opens when the server sends OpenMenu with a table's key and place (the tablet's prompt at the table; ServerScriptService.
-- DalbitFood.Menu, with where the player sits for a tablet place) and closes when the player leaves the seat they opened
-- it on (a jump, standing, an unseat, another seat, death or a new character), when the server sends it nil (the meal
-- is over: the unsent basket, otherwise kept for that table until the panel opens there again, goes; MenuData.keepOpen,
-- keepEnd), when another edge panel opens (it is one of the edge panels of which one is open at a time: EdgeSlot.panel, by Kit.Display.
-- EdgeOpenAttribute, under its own name, Kit.Food.Menu's EdgeSelf), and when the server sends the key it is open at
-- again (the prompt pressed twice: no edge panel has a close button). It has no disc: it stands centred on the right,
-- clear of the column of discs (SettingsRules.panel, as if a disc stood in the column's place) within the screen's
-- margins and the topbar's inset (IgnoreGuiInset false).
-- One glass plate in the Panel plate role (HudText.plate), PanelPadding inside, its sections SectionGap apart:
--   the title MENU, and the SEND chip at its right while gift orders are on (the server's Gifts); right-aligned on the
--   same row, left of the SEND chip when it shows, in the Secondary role, where the player sits (brief 22 item 28, brief 23
--   answer 11: one ordering menu at every order point): at a grill table their Dine folder's table and seat (Kit.Food.Place,
--   TABLE 12 | SEAT 3, or SEAT 3 at a table with no number), else the place OpenMenu names (its `where`: GLASS BAR | SEAT
--   3, or the name alone); not while a gift is being picked or a note holds the title;
--   the category chips (Kit.Food.Menu's Categories, ChipColumns to a row, or on a screen too short for the grid and
--   MinListRows of the list one row that scrolls across; the chosen one lit): a chip is shown only while
--   its tab has something to list for this table's place and this player (MenuData.tabShown), so a gated tab (AFTER DARK,
--   MenuData.tabs) appears and goes with its player attribute (the local player's GetAttributeChangedSignal);
--   a scrolling list of the chosen category's items (MenuData.visible): a row has the item's glyph (MenuData.glyphs: a
--   vector shape drawn from rotated Frames with UICorner, never an icon), its name over its English line in the Secondary
--   text role, its tag (a small ringed wordmark, the K-pop items' UNBROKEN) after the name, and its count in the basket
--   over MaxPerItem (CountFormat, "2 / 10") between a - chip (while the count is above none) and a + chip;
--   the ORDER bar under its counters' line: YOU and TABLE, the player's and the table's open items with the basket over
--   their caps (OpenPlayerFormat and OpenTableFormat on MenuData.caps, from the open items the server sends with Orders),
--   each lit (the Primary role) at its cap; then ORDER with the basket's count (it sends the basket and empties it;
--   Disabled while empty), CHECK (lit for FlashSeconds after a press; Disabled once the check was asked for) and JOIN
--   (CHECK's size, brief 29: shown at a grill table, Kit.Food.Menu's JoinPlaces, while builder1's JoinModule is there; a
--   press calls its openJoin()), ORDER taking the width they leave. While
--   the open-items caps hold the order (MenuData.held: the basket does not fit, or nothing more fits) ORDER is Disabled
--   and says why (HeldWord<Reason>: WAIT FOR DELIVERY, TABLE FULL). A free refill is an item in the PLATES list;
--   YOUR ORDERS: a line per open order the server has sent (Orders): its first item and +N MORE for its other items'
--   kinds (MenuLayout.orderLine, one row), and its state SENT, CHEF'S PLATE or ON
--   ITS WAY, or in StepState its step's word (POURING, PREPARING or COOKING: the slowest item's, MenuData.step on the
--   server); a line whose state just changed is lit for FlashSeconds, so a ticket that jumps the rail reads at once; once
--   the check was asked for, THANK YOU and 0 WON lead the list.
-- SEND (a gift order, 6c-design 28): the chip turns the list into a pick of one item (each row a PICK chip in place of its
-- count), then of one of the tables the server lists (a TABLE row with its seated count and a SEND chip); the server's
-- GiftResult shows GIFT SENT or why not in the title for NoteSeconds. The chip, lit, cancels. The gift goes over Gift as the
-- table's key and the item's key; the server holds it to the same rules as an order.
-- The basket is held to Kit.Food.Menu's limits here as it is on the server (MaxPerItem, MaxLines, MaxPerOrder, and the
-- open-items caps MaxOpenPerPlayer and MaxOpenPerDiner through MenuData.full); the server checks again. Every text is made through HudText (LabelFont, capitals, a role and size); a chip's ring through
-- HudText.ring in the ring roles. Sizes are px at ReferenceHeight under a UIScale of the HUD scale, every box from
-- MenuLayout's arithmetic (the item list whole rows, the open orders' window whole lines: nothing cut at rest).
-- Values: ReplicatedStorage.DalbitFood.Menu (Kit.Food.Menu, items as JSON); the look: ReplicatedStorage.DalbitDisplay.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.MenuPanel. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MenuPanel.client.luau in the project folder.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local folder = script.Parent
local playerFolder = ReplicatedStorage:WaitForChild("DalbitPlayer")
local config = folder:WaitForChild("Menu")
local remotes = folder:WaitForChild("Remotes")
local display = ReplicatedStorage:WaitForChild("DalbitDisplay")
local MenuData = require(folder:WaitForChild("MenuData"))
local MenuLayout = require(folder:WaitForChild("MenuLayout"))
local EdgeSlot = require(playerFolder:WaitForChild("EdgeSlot"))
local HudText = require(playerFolder:WaitForChild("HudText"))
local PLACE = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit")).Food.Place
local SettingsRules = require(playerFolder:WaitForChild("SettingsRules"))

local function cfg(name: string): any
	return config:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end
-- Kit.Food.Menu read by name: MenuData's vocabulary and the spacing EdgeSlot and SettingsRules read
local V = setmetatable({}, {
	__index = function(_, name)
		return cfg(name)
	end,
})
-- the local player's attributes by name: what an item's or a tab's `unlock` is read against
local function attribute(name: string): any
	return player:GetAttribute(name)
end

local items: { MenuData.Item } = HttpService:JSONDecode(cfg(cfg("ItemsAttribute")))
local categories = MenuData.categories(V)
local EDGE_OPEN: string, PRESENCE: string, SELF: string = look("EdgeOpenAttribute"), look("EdgePresence"), cfg("EdgeSelf")
local STEP_STATE: string = cfg("StepState")
local MAX_ITEM, MAX_LINES, MAX_ORDER = cfg("MaxPerItem"), cfg("MaxLines"), cfg("MaxPerOrder")
local OpenMenu = remotes:WaitForChild(cfg("RemoteOpen")) :: RemoteEvent
local Order = remotes:WaitForChild(cfg("RemoteOrder")) :: RemoteEvent
local Check = remotes:WaitForChild(cfg("RemoteCheck")) :: RemoteEvent
local Orders = remotes:WaitForChild(cfg("RemoteOrders")) :: RemoteEvent
local Gifts = remotes:WaitForChild(cfg("RemoteGifts")) :: RemoteEvent
local Gift = remotes:WaitForChild(cfg("RemoteGift")) :: RemoteEvent
local GiftResult = remotes:WaitForChild(cfg("RemoteGiftResult")) :: RemoteEvent

-- ---------------------------------------------------------------- the look (Kit.Display, Kit.Food.Menu)
local RING_WIDTH: number = look("RingWidth")
local ROUND = UDim.new(0.5, 0) -- a full round: chips
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local labelH: number, chipH: number, chipPadX: number = cfg("LabelHeight"), cfg("ChipHeight"), cfg("ChipPaddingX")
local rowH: number, nameH: number, glyphSize: number = cfg("RowHeight"), cfg("NameHeight"), cfg("GlyphSize")
local ordersH: number = cfg("OrdersHeight")
local referenceH: number, screenMargin: number = cfg("ReferenceHeight"), cfg("ScreenMargin")
local panelW: number = cfg("PanelWidth")
local L = MenuLayout.new(V, HudText.width) -- the panel's boxes (MenuLayout)
local buttonColor, buttonAlpha = look("Button"), look("ButtonTransparency")
local glyphColor, glyphAlpha = look("Led"), look("LedDim") -- a glyph is drawn at rest, as a Secondary text
local glyphWeight: number = cfg("GlyphWeight")

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end
local function padding(inst: Instance, left: number, right: number, top: number, bottom: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft, p.PaddingRight, p.PaddingTop, p.PaddingBottom =
		UDim.new(0, left), UDim.new(0, right), UDim.new(0, top), UDim.new(0, bottom)
	p.Parent = inst
end
local function vertical(parent: Instance, gap: number): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Vertical
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, gap)
	l.Parent = parent
	return l
end
-- a frame with no face
local function frame(parent: Instance, size: UDim2, name: string?): Frame
	local f = Instance.new("Frame")
	f.Name = name or "Frame"
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.Size = size
	f.Parent = parent
	return f
end
-- a ScrollingFrame with no face, its scroll bar drawn only while the content overflows it
local function scroller(parent: Instance, name: string): (ScrollingFrame, UIListLayout)
	local s = Instance.new("ScrollingFrame")
	s.Name = name
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.CanvasSize = UDim2.new()
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.ScrollBarThickness = 0
	s.ScrollBarImageColor3 = look("RingRest")
	s.ScrollBarImageTransparency = look("RingRestTransparency")
	s.Parent = parent
	padding(s, 0, rowGap, 0, 0) -- the scroll bar stands in this margin, never over a chip
	local l = vertical(s, rowGap)
	local function updateBar()
		s.ScrollBarThickness = if l.AbsoluteContentSize.Y > s.AbsoluteSize.Y then RING_WIDTH else 0
	end
	l:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateBar)
	s:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateBar)
	return s, l
end
-- a text across `parent`, in a size and role, aligned to a side
local function label(parent: Instance, text: string, size: string, role: string, side: Enum.TextXAlignment?): TextLabel
	local t = HudText.new("TextLabel", parent, { text = text, size = size, role = role })
	t.Size = UDim2.fromScale(1, 1)
	t.TextXAlignment = side or Enum.TextXAlignment.Left
	t.TextTruncate = Enum.TextTruncate.AtEnd
	return t
end
-- every row, line and note in a scrolling list (not its layout or padding)
local function clearList(s: ScrollingFrame)
	for _, child in s:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

-- A chip: a flush pill button with a thin ring (the settings panel's), in one of three states: "Rest" (Secondary text,
-- Rest ring), "Lit" (Primary, Lit ring: the chosen option) or "Disabled" (Disabled text and ring: nothing to do now).
export type Chip = { button: TextButton, ring: UIStroke, set: (state: string) -> () }
local function chip(parent: Instance, text: string, size: UDim2): Chip
	local button = HudText.new("TextButton", nil, { text = text }) :: TextButton
	button.Size = size
	button.BackgroundColor3 = buttonColor
	button.BackgroundTransparency = buttonAlpha
	button.BorderSizePixel = 0
	corner(button, ROUND)
	padding(button, chipPadX, chipPadX, 0, 0)
	local ring = HudText.ring(button, "Rest")
	button.Parent = parent
	local function set(state: string)
		HudText.ringRole(ring, state)
		HudText.role(button, if state == "Lit" then "Primary" elseif state == "Disabled" then "Disabled" else "Secondary")
	end
	set("Rest")
	return { button = button, ring = ring, set = set }
end

-- ---------------------------------------------------------------- the glyphs
-- A vector shape per name of MenuData.glyphs, drawn in a GlyphSize box from Frames. Each part is { x, y (its centre), w, h
-- (its size), both shares of the box }, rot (degrees), round (UICorner's share of its shorter side; 0.5 a pill or a
-- circle) and ring (an outline GlyphWeight wide instead of a solid). `bar` is GlyphWeight's share of the box. The crescent
-- is two rings offset so they meet at one side (Frames cannot cut a moon out of a disc). A name without a shape gets the
-- plain square.
local bar = glyphWeight / glyphSize
local SQUARE = { { x = 0.5, y = 0.5, w = 0.6, h = 0.6, round = 0.2, ring = true } }
local GLYPHS: { [string]: { any } } = {
	grate = { -- three bars
		{ x = 0.5, y = 0.2, w = 1, h = bar, round = 0.5 },
		{ x = 0.5, y = 0.5, w = 1, h = bar, round = 0.5 },
		{ x = 0.5, y = 0.8, w = 1, h = bar, round = 0.5 },
	},
	board = { -- a serving board: a rounded slab with its hanging hole
		{ x = 0.5, y = 0.5, w = 0.95, h = 0.62, round = 0.25, ring = true },
		{ x = 0.2, y = 0.5, w = 0.14, h = 0.14, round = 0.5, ring = true },
	},
	plate = { -- a plate: a rim and a well
		{ x = 0.5, y = 0.5, w = 0.95, h = 0.95, round = 0.5, ring = true },
		{ x = 0.5, y = 0.5, w = 0.5, h = 0.5, round = 0.5, ring = true },
	},
	glass = { -- a glass and its straw
		{ x = 0.4, y = 0.58, w = 0.5, h = 0.8, round = 0.2, ring = true },
		{ x = 0.72, y = 0.3, w = bar, h = 0.55, round = 0.5, rot = 25 },
	},
	scoop = { -- a scoop: a diamond on a rest
		{ x = 0.5, y = 0.4, w = 0.55, h = 0.55, round = 0.15, rot = 45 },
		{ x = 0.5, y = 0.92, w = 0.5, h = bar, round = 0.5 },
	},
	crescent = { -- a moon: a ring and a smaller one inside it, shifted away from the horn side
		{ x = 0.5, y = 0.5, w = 0.9, h = 0.9, round = 0.5, ring = true },
		{ x = 0.64, y = 0.44, w = 0.7, h = 0.7, round = 0.5, ring = true },
	},
	bottle = { -- a soju bottle: a round-shouldered body, a neck and a cap
		{ x = 0.5, y = 0.68, w = 0.46, h = 0.58, round = 0.3, ring = true },
		{ x = 0.5, y = 0.28, w = 0.2, h = 0.34, round = 0.2, ring = true },
		{ x = 0.5, y = 0.06, w = 0.28, h = bar, round = 0.5 },
	},
	coupe = { -- a champagne coupe: a shallow bowl, a stem and a foot
		{ x = 0.5, y = 0.3, w = 0.9, h = 0.44, round = 0.5, ring = true },
		{ x = 0.5, y = 0.66, w = bar, h = 0.4, round = 0.5 },
		{ x = 0.5, y = 0.93, w = 0.5, h = bar, round = 0.5 },
	},
	lightstick = { -- a fan's lightstick: a lit head on a handle and its guard
		{ x = 0.5, y = 0.2, w = 0.5, h = 0.5, round = 0.5, ring = true },
		{ x = 0.5, y = 0.5, w = 0.5, h = bar, round = 0.5 },
		{ x = 0.5, y = 0.76, w = 0.16, h = 0.46, round = 0.5 },
	},
	pot = { -- a ttukbaegi: a wide bowl under its lid and knob
		{ x = 0.5, y = 0.62, w = 0.85, h = 0.5, round = 0.4, ring = true },
		{ x = 0.5, y = 0.34, w = 0.95, h = bar, round = 0.5 },
		{ x = 0.5, y = 0.22, w = 0.16, h = 0.16, round = 0.5 },
	},
}
local function glyph(parent: Instance, name: string)
	local box = frame(parent, UDim2.fromOffset(glyphSize, glyphSize), "Glyph")
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.Position = UDim2.fromScale(0, 0.5)
	for _, part in GLYPHS[name] or SQUARE do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(part.x, part.y)
		f.Size = UDim2.fromScale(part.w, part.h)
		f.Rotation = part.rot or 0
		f.BorderSizePixel = 0
		if part.ring then
			f.BackgroundTransparency = 1
			local line = Instance.new("UIStroke")
			line.Thickness = glyphWeight
			line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			line.Color = glyphColor
			line.Transparency = glyphAlpha
			line.Parent = f
		else
			f.BackgroundColor3 = glyphColor
			f.BackgroundTransparency = glyphAlpha
		end
		corner(f, UDim.new(part.round, 0))
		f.Parent = box
	end
end
-- a small ringed wordmark (an item's tag), as wide as its text and RowGap either side
local function tagMark(parent: Instance, text: string): Frame
	local f = frame(parent, UDim2.fromOffset(L.tagW(text), labelH), "Tag")
	corner(f, ROUND)
	HudText.ring(f, "Rest")
	label(f, text, "Label", "Secondary", Enum.TextXAlignment.Center)
	return f
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "DalbitMenu"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge panels' GUIs
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(panelW, (MenuLayout.fit(L, V, cfg("ChipColumns"), math.huge)))
panel.Visible = false
HudText.plate(panel, "Panel")
corner(panel, UDim.new(0, cfg("CornerRadius")))
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel

local body = frame(panel, UDim2.fromScale(1, 1), "Body")
padding(body, panelPad, panelPad, panelPad, panelPad)
vertical(body, sectionGap)

-- the title row (the title, where the player sits, and the SEND chip at its right) and the category chips: the chips'
-- rows follow how many are shown (refreshTabs)
local chipCols: number = cfg("ChipColumns")
local head = frame(body, UDim2.new(1, 0, 0, select(2, L.head(chipCols))), "Head")
head.LayoutOrder = 1
vertical(head, rowGap)
local titleRow = frame(head, UDim2.new(1, 0, 0, chipH), "Title")
titleRow.LayoutOrder = 1
local titleText = label(titleRow, cfg("Title"), "Label", "Primary")
local sendChip = chip(titleRow, cfg("SendText"), UDim2.fromOffset(L.sendW, chipH))
sendChip.button.AnchorPoint = Vector2.new(1, 0)
sendChip.button.Position = UDim2.fromScale(1, 0)
sendChip.button.Visible = false
-- where the player sits (brief 22 item 28, brief 23 answer 11), right-aligned
local dineText = label(titleRow, "", "Label", "Secondary", Enum.TextXAlignment.Right)
dineText.AnchorPoint = Vector2.new(1, 0)
-- the chips' grid, or on a short screen one row that scrolls across (MenuLayout.fit; place sets which). The box `grid`
-- is the chips' (MenuLayout's); the scroller in it reaches RING_WIDTH past it all round, padded by as much, so it never
-- clips the chips' rings
local grid = frame(head, UDim2.new(1, 0, 0, chipH), "Categories")
grid.LayoutOrder = 2
local chipScroll = Instance.new("ScrollingFrame")
chipScroll.Name = "Scroll"
chipScroll.BackgroundTransparency = 1
chipScroll.BorderSizePixel = 0
chipScroll.Position = UDim2.fromOffset(-RING_WIDTH, -RING_WIDTH)
chipScroll.Size = UDim2.new(1, 2 * RING_WIDTH, 1, 2 * RING_WIDTH)
chipScroll.CanvasSize = UDim2.new()
chipScroll.ScrollingDirection = Enum.ScrollingDirection.X
chipScroll.ScrollBarThickness = 0
chipScroll.Parent = grid
padding(chipScroll, RING_WIDTH, RING_WIDTH, RING_WIDTH, RING_WIDTH)
local cells = Instance.new("UIGridLayout")
cells.SortOrder = Enum.SortOrder.LayoutOrder
cells.FillDirectionMaxCells = chipCols
cells.CellPadding = UDim2.fromOffset(rowGap, rowGap)
cells.CellSize = UDim2.fromOffset(L.cellW, chipH)
cells.Parent = chipScroll

-- the item list
local list = scroller(body, "Items")
list.LayoutOrder = 2

-- the ORDER bar: the counters' line (YOU at its left, TABLE at its right), then ORDER taking the width CHECK and JOIN
-- leave
local barBox = frame(body, UDim2.new(1, 0, 0, L.barH), "Bar")
barBox.LayoutOrder = 3
vertical(barBox, rowGap)
local countersLine = frame(barBox, UDim2.new(1, 0, 0, labelH), "Counters")
countersLine.LayoutOrder = 1
local youText = label(countersLine, "", "Label", "Secondary")
local tableText = label(countersLine, "", "Label", "Secondary", Enum.TextXAlignment.Right)
youText.Size, tableText.Size = UDim2.new(0, L.counterW, 1, 0), UDim2.new(0, L.counterW, 1, 0)
tableText.AnchorPoint, tableText.Position = Vector2.new(1, 0), UDim2.fromScale(1, 0)
local barFrame = frame(barBox, UDim2.new(1, 0, 0, chipH), "Buttons")
barFrame.LayoutOrder = 2
do
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, rowGap)
	l.Parent = barFrame
end
local orderChip = chip(barFrame, string.format(cfg("OrderFormat"), 0), UDim2.fromOffset(L.orderW(false), chipH))
local checkChip = chip(barFrame, cfg("CheckText"), UDim2.fromOffset(L.buttonW, chipH))
local joinChip = chip(barFrame, cfg("JoinText"), UDim2.fromOffset(L.buttonW, chipH))
orderChip.button.LayoutOrder, checkChip.button.LayoutOrder, joinChip.button.LayoutOrder = 1, 2, 3
joinChip.button.Visible = false
local JOIN_PLACES = string.split(cfg("JoinPlaces"), ",")

-- YOUR ORDERS
local ordersBox = frame(body, UDim2.new(1, 0, 0, L.ordersBoxH), "Orders")
ordersBox.LayoutOrder = 4
vertical(ordersBox, rowGap)
label(frame(ordersBox, UDim2.new(1, 0, 0, labelH), "Heading"), cfg("OrdersHeading"), "Label", "Primary").Parent.LayoutOrder = 1
local orderList = scroller(ordersBox, "Open")
orderList.Size = UDim2.new(1, 0, 0, ordersH)
orderList.LayoutOrder = 2
-- the state stands at the right of an order's line, as wide as the widest state or step word (MenuLayout)
local stateW = L.stateW

-- ---------------------------------------------------------------- the state
-- mode: "Order" (the list is the menu), "GiftItem" (pick the gift's item) or "GiftTable" (pick its table)
local S = {
	tableKey = nil :: string?, -- the table the panel is open at
	place = cfg("DefaultPlace") :: string, -- the place that table serves: its items are the ones listed
	category = categories[1] :: string, -- the chosen category
	mode = "Order",
	giftItem = nil :: string?, -- the item picked for a gift
	giftsOn = false, -- whether the server has gift orders on
	targets = {} :: { { key: string, name: string, seated: number } }, -- the tables a gift may go to
	note = nil :: string?, -- a message holding the title (a gift's result)
	where = nil :: string?, -- where the player sits as OpenMenu named it (MenuLayout.where), for a place with no Dine folder
	noteToken = 0, -- counts notes: an older note's timer does not clear a newer one
}
local kept = MenuData.kept() -- the unsent basket, kept for the sitting at its table (MenuData.keepOpen, keepEnd)
local basket: MenuData.Basket = kept.basket
local ordersAt: { [string]: { any } } = {} -- table key -> its open orders as last sent
local checkedAt: { [string]: boolean } = {} -- table key -> whether its check was asked for
local openAt: { [string]: MenuData.Open } = {} -- table key -> its open items as last sent (MenuData's Open)
local lastState: { [number]: string } = {} -- order id -> the state last shown, to light a change

local rowViews: { [string]: { count: TextLabel, minus: Chip, plus: Chip, group: Frame, pick: Chip } } = {}
local categoryChips: { [string]: Chip } = {}
local shownChips = chipCols -- the category chips shown now (refreshTabs)
local render: () -> () -- the whole panel made again for the state (below)
local place: () -> () -- the panel's size and the list's (below)

-- the open items at the table the panel is open at, nil until the server has sent them
local function openHere(): MenuData.Open?
	return if S.tableKey then openAt[S.tableKey] else nil
end

-- Whether one more of the item `key` fits the basket's limits and the open-items caps.
local function canAdd(key: string): boolean
	local open = openHere()
	return (basket[key] or 0) < MAX_ITEM and MenuData.total(basket) < MAX_ORDER
		and (basket[key] ~= nil or MenuData.lines(basket) < MAX_LINES)
		and (open == nil or MenuData.full(MenuData.total(basket) + 1, open, V) == nil)
end

local function refreshRows()
	for key, view in rowViews do
		local n = basket[key] or 0
		HudText.text(view.count, string.format(cfg("CountFormat"), n, MAX_ITEM))
		HudText.role(view.count, if n > 0 then "Primary" else "Secondary")
		view.minus.button.Visible = n > 0
		view.minus.set("Rest")
		view.plus.set(if canAdd(key) then "Rest" else "Disabled")
		view.group.Visible = S.mode == "Order"
		view.pick.button.Visible = S.mode == "GiftItem"
	end
end

-- the counters (the open items with the basket over their caps, each lit at its cap), and ORDER: the basket's count, or
-- why the caps hold it
local function refreshBar()
	local n = MenuData.total(basket)
	local open = openHere()
	local held = if open then MenuData.held(basket, open, V) else nil
	-- the counters' line keeps its place, empty until the server has sent the open items
	if open then
		local mine, all = MenuData.caps(open.seated, V)
		HudText.text(youText, string.format(cfg("OpenPlayerFormat"), open.player + n, mine))
		HudText.text(tableText, string.format(cfg("OpenTableFormat"), open.table + n, all))
		HudText.role(youText, if open.player + n >= mine then "Primary" else "Secondary")
		HudText.role(tableText, if open.table + n >= all then "Primary" else "Secondary")
	else
		HudText.text(youText, "")
		HudText.text(tableText, "")
	end
	HudText.text(orderChip.button, if held then cfg("HeldWord" .. held) else string.format(cfg("OrderFormat"), n))
	orderChip.set(if n > 0 and not held then "Lit" else "Disabled")
	checkChip.set(if S.tableKey and checkedAt[S.tableKey] then "Disabled" else "Rest")
	-- JOIN at a grill table while builder1's module is there; ORDER takes what CHECK and JOIN leave
	local join = table.find(JOIN_PLACES, S.place) ~= nil and folder:FindFirstChild(cfg("JoinModule")) ~= nil
	joinChip.button.Visible = join
	orderChip.button.Size = UDim2.fromOffset(L.orderW(join), chipH)
end

-- where the player sits, for the title row: at a grill table their Dine folder's table and seat, else OpenMenu's place
local function whereNow(): string?
	local dine = player:FindFirstChild(PLACE.DineFolder)
	local seat = dine and dine:GetAttribute(PLACE.SeatAttribute)
	if seat and table.find(JOIN_PLACES, S.place) then
		return MenuLayout.where(PLACE, dine:GetAttribute(PLACE.TableAttribute), seat)
	end
	return S.where
end

-- the title: a held note, else the mode's words; where the player sits while ordering with no note; the SEND chip while
-- gift orders are on, lit while a gift is being picked
local function refreshTitle()
	local words = S.note
	if not words then
		if S.mode == "GiftItem" then
			words = cfg("GiftTitleItem")
		elseif S.mode == "GiftTable" then
			local item = if S.giftItem then MenuData.find(items, S.giftItem) else nil
			words = string.format(cfg("GiftTitleTable"), if item then item.name else "")
		else
			words = cfg("Title")
		end
	end
	HudText.text(titleText, words :: string)
	sendChip.button.Visible = S.giftsOn
	sendChip.set(if S.mode == "Order" then "Rest" else "Lit")
	local where = if S.mode == "Order" and not S.note then whereNow() else nil
	local titleW, whereW, right = L.title(S.giftsOn, where)
	dineText.Visible = where ~= nil
	if where then
		HudText.text(dineText, where)
		dineText.Size = UDim2.new(0, whereW, 1, 0)
		dineText.Position = UDim2.new(1, -right, 0, 0)
	end
	titleText.Size = UDim2.new(0, titleW, 1, 0)
end
-- the title follows the Dine folder (its seat after a SWITCH, gone when the place ends)
local function watchDine(d: Instance)
	if d.Name == PLACE.DineFolder then
		d.AttributeChanged:Connect(function()
			refreshTitle()
		end)
		refreshTitle()
	end
end
player.ChildAdded:Connect(watchDine)
player.ChildRemoved:Connect(function(d)
	if d.Name == PLACE.DineFolder then
		refreshTitle()
	end
end)
local existingDine = player:FindFirstChild(PLACE.DineFolder)
if existingDine then
	task.defer(watchDine, existingDine)
end

-- a note in the title for NoteSeconds
local function holdNote(words: string)
	S.noteToken += 1
	local token = S.noteToken
	S.note = words
	refreshTitle()
	task.delay(cfg("NoteSeconds"), function()
		if S.noteToken == token then
			S.note = nil
			refreshTitle()
		end
	end)
end

local function change(key: string, by: number)
	if by > 0 and not canAdd(key) then
		return
	end
	local n = (basket[key] or 0) + by
	basket[key] = if n > 0 then n else nil
	refreshRows()
	refreshBar()
end

-- one item's row
local function row(item: MenuData.Item, order: number)
	local f = frame(list, UDim2.new(1, 0, 0, rowH), "Row")
	f.LayoutOrder = order
	glyph(f, item.glyph)
	-- the - and + chips and the count, at the right; while a gift's item is picked a PICK chip stands in their place
	local groupW, countW = L.groupW, L.countW
	local group = frame(f, UDim2.fromOffset(groupW, chipH), "Count")
	group.AnchorPoint = Vector2.new(1, 0.5)
	group.Position = UDim2.fromScale(1, 0.5)
	local minus = chip(group, cfg("MinusText"), UDim2.fromOffset(chipH, chipH))
	local count = HudText.new("TextLabel", group, { text = "0", role = "Secondary" })
	count.Size = UDim2.fromOffset(countW, chipH)
	count.Position = UDim2.fromOffset(chipH + rowGap, 0)
	count.TextXAlignment = Enum.TextXAlignment.Center
	local plus = chip(group, cfg("PlusText"), UDim2.fromOffset(chipH, chipH))
	plus.button.AnchorPoint = Vector2.new(1, 0)
	plus.button.Position = UDim2.fromScale(1, 0)
	minus.button.Activated:Connect(function()
		change(item.key, -1)
	end)
	plus.button.Activated:Connect(function()
		change(item.key, 1)
	end)
	local pick = chip(f, cfg("GiftPickText"), UDim2.fromOffset(groupW, chipH))
	pick.button.AnchorPoint = Vector2.new(1, 0.5)
	pick.button.Position = UDim2.fromScale(1, 0.5)
	pick.button.Activated:Connect(function()
		S.giftItem, S.mode = item.key, "GiftTable"
		render()
	end)
	-- its name over its English line, between the glyph and the chips; the tag follows the name
	local text = frame(f, UDim2.new(0, L.textW, 0, nameH + labelH), "Text")
	text.AnchorPoint = Vector2.new(0, 0.5)
	text.Position = UDim2.new(0, L.textX, 0.5, 0)
	vertical(text, 0)
	local nameLine = frame(text, UDim2.new(1, 0, 0, nameH), "Name")
	nameLine.LayoutOrder = 1
	local tag = if item.tag then tagMark(nameLine, item.tag) else nil
	local nameW, tagX = L.name(item.name, item.tag)
	local name = label(nameLine, item.name, "Chip", "Primary")
	name.Size = UDim2.fromOffset(nameW, nameH)
	if tag then
		tag.AnchorPoint = Vector2.new(0, 0.5)
		tag.Position = UDim2.new(0, tagX, 0.5, 0)
	end
	label(frame(text, UDim2.new(1, 0, 0, labelH), "English"), item.english, "Label", "Secondary").Parent.LayoutOrder = 2
	rowViews[item.key] = { count = count, minus = minus, plus = plus, group = group, pick = pick }
end

-- one table's row in a gift's list: its name over how many sit there, and a SEND chip
local function targetRow(target: { key: string, name: string, seated: number }, order: number)
	local f = frame(list, UDim2.new(1, 0, 0, rowH), "Table")
	f.LayoutOrder = order
	local to = chip(f, cfg("GiftToText"), UDim2.fromOffset(L.toW, chipH))
	to.button.AnchorPoint = Vector2.new(1, 0.5)
	to.button.Position = UDim2.fromScale(1, 0.5)
	to.button.Activated:Connect(function()
		if S.giftItem then
			Gift:FireServer(target.key, S.giftItem)
		end
		S.mode, S.giftItem = "Order", nil
		render()
	end)
	local text = frame(f, UDim2.new(0, L.targetW, 0, nameH + labelH), "Text")
	text.AnchorPoint = Vector2.new(0, 0.5)
	text.Position = UDim2.fromScale(0, 0.5)
	vertical(text, 0)
	label(frame(text, UDim2.new(1, 0, 0, nameH), "Name"), target.name, "Chip", "Primary").Parent.LayoutOrder = 1
	label(frame(text, UDim2.new(1, 0, 0, labelH), "Seated"), string.format(cfg("SeatedFormat"), target.seated), "Label",
		"Secondary").Parent.LayoutOrder = 2
end

-- the chosen category's rows, or the tables of a gift
local function showList()
	clearList(list)
	table.clear(rowViews)
	local function none(words: string)
		local t = HudText.new("TextLabel", list, { text = words, size = "Label", role = "Secondary" })
		t.Size = UDim2.new(1, 0, 0, labelH)
		t.TextXAlignment = Enum.TextXAlignment.Left
	end
	if S.mode == "GiftTable" then
		for i, target in S.targets do
			targetRow(target, i)
		end
		if #S.targets == 0 then
			none(cfg("GiftNoTables"))
		end
	else
		local shown = MenuData.visible(items, S.category, S.place, attribute)
		for i, item in shown do
			row(item, i)
		end
		if #shown == 0 then
			none(cfg("NoItems"))
		end
	end
	list.CanvasPosition = Vector2.zero
	refreshRows()
end

-- Shows the category chips of the tabs that have something to list here for this player (MenuData.tabShown), in rows of
-- ChipColumns (a short last row stands to the left) or one scrolling row (place); the chosen category moves to the first
-- shown when its tab goes.
local function refreshTabs()
	local shownCount, first = 0, nil
	for _, name in categories do
		local shown = MenuData.tabShown(items, name, S.place, attribute)
		categoryChips[name].button.Visible = shown
		if shown then
			shownCount += 1
			first = first or name
		end
	end
	if first and not MenuData.tabShown(items, S.category, S.place, attribute) then
		S.category = first
	end
	for name, c in categoryChips do
		c.set(if name == S.category then "Lit" else "Rest")
	end
	shownChips = shownCount
	place()
end

function render()
	refreshTabs()
	refreshTitle()
	showList()
	refreshBar()
end

for i, name in categories do
	local c = chip(chipScroll, name, UDim2.new())
	c.button.LayoutOrder = i
	c.button.Activated:Connect(function()
		S.category = name
		if S.mode == "GiftTable" then
			S.mode = "GiftItem"
		end
		render()
	end)
	categoryChips[name] = c
end

-- The open orders of the table the panel is open at: the check's words if it was asked for, then a line each, its items
-- then its state; a line whose state just changed is lit for FlashSeconds.
local function showOrders()
	clearList(orderList)
	local key = S.tableKey
	local open = if key then ordersAt[key] else nil
	local lines = 0
	-- a line of words with a state word at its right; returns the words' label
	local function say(text: string, state: string): TextLabel
		lines += 1
		local line = frame(orderList, UDim2.new(1, 0, 0, labelH), "Order")
		line.LayoutOrder = lines
		local words = label(line, text, "Label", "Secondary")
		words.Size = UDim2.new(1, -(stateW + rowGap), 1, 0)
		local st = label(line, state, "Label", "Primary", Enum.TextXAlignment.Right)
		st.Size = UDim2.new(0, stateW, 1, 0)
		st.AnchorPoint = Vector2.new(1, 0)
		st.Position = UDim2.fromScale(1, 0)
		return words
	end
	if key and checkedAt[key] then
		HudText.role(say(cfg("CheckThanks"), cfg("CheckTotal")), "Primary")
	end
	for _, entry in open or {} do
		-- the items in the menu's order, as one row: "2 X NAME, +2 MORE" (MenuLayout.orderLine)
		local parts = {}
		for _, item in items do
			local n = entry.items[item.key]
			if n then
				table.insert(parts, { count = n, name = item.name })
			end
		end
		-- in the step state the order's step's word (its slowest item's), else the state's
		local word = if entry.state == STEP_STATE and entry.step then cfg("Step" .. entry.step) else cfg("State" .. entry.state)
		local words = say(MenuLayout.orderLine(V, parts), word or "")
		if lastState[entry.id] ~= nil and lastState[entry.id] ~= entry.state then
			HudText.role(words, "Primary")
			task.delay(cfg("FlashSeconds"), function()
				if words.Parent then
					HudText.role(words, "Secondary")
				end
			end)
		end
		lastState[entry.id] = entry.state
	end
	if lines == 0 then
		local none = HudText.new("TextLabel", orderList, { text = cfg("NoOrders"), size = "Label", role = "Secondary" })
		none.Size = UDim2.new(1, 0, 0, labelH)
		none.TextXAlignment = Enum.TextXAlignment.Left
	end
end

gui.Parent = player:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------- the layout
function place()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(if camera then camera.ViewportSize.Y else referenceH, V)
	-- the panel's height: the list as many whole rows as fit inside the screen's margins, the chips in their grid or
	-- one scrolling row (MenuLayout.fit)
	local contentH, listH, _, scroll, headH = MenuLayout.fit(L, V, shownChips, screen.Y / s - 2 * screenMargin)
	cells.FillDirectionMaxCells = if scroll then math.max(1, shownChips) else chipCols
	grid.Size = UDim2.new(1, 0, 0, headH - chipH - rowGap) -- under the title row and a RowGap
	chipScroll.CanvasSize = if scroll then UDim2.fromOffset(L.chipsW(shownChips) + 2 * RING_WIDTH, chipH + 2 * RING_WIDTH)
		else UDim2.new()
	head.Size = UDim2.new(1, 0, 0, headH)
	-- SettingsRules.panel stands a panel ButtonGap left of a disc, centred on it within the screen's margins: here the
	-- disc is the column of edge discs (ScreenMargin in from the right, ButtonSize wide) at the screen's middle
	local right, top, h = SettingsRules.panel(screen.X - screenMargin * s, screen.Y / 2, cfg("ButtonSize") * s,
		contentH * s, screen.Y, s, V)
	panel.Position = UDim2.fromOffset(right, top)
	panel.Size = UDim2.fromOffset(panelW, h / s)
	scale.Scale = s
	list.Size = UDim2.new(1, 0, 0, listH)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

-- ---------------------------------------------------------------- unlocks
-- a tab or an item shows only while its player attribute is true: the chips and the list are made again when one changes
do
	local watched: { [string]: boolean } = {}
	local function watch(name: string?)
		if name and not watched[name] then
			watched[name] = true
			player:GetAttributeChangedSignal(name):Connect(function()
				if panel.Visible then
					render()
				end
			end)
		end
	end
	for _, item in items do
		watch(item.unlock)
	end
	for _, tab in MenuData.tabs do
		watch(tab.unlock)
	end
end

-- ---------------------------------------------------------------- open and close
local function showPanel(on: boolean)
	panel.Visible = on
	if on then
		render()
		showOrders()
	else
		S.tableKey, S.mode, S.giftItem, S.note = nil, "Order", nil, nil
	end
end
-- the one edge panel open at a time (EdgeSlot.panel): another panel opening closes it
local edge = EdgeSlot.panel(player, EDGE_OPEN, PRESENCE, SELF, showPanel)

-- the seat the player sat on when the panel opened: leaving it closes the panel (brief 22 item 35)
local openSeat: BasePart? = nil
local function seatNow(): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid and humanoid.SeatPart
end

local function open(key: string, tablePlace: any, where: any)
	MenuData.keepOpen(kept, key)
	S.tableKey, S.mode, S.giftItem, S.note = key, "Order", nil, nil
	S.place = if type(tablePlace) == "string" then tablePlace else cfg("DefaultPlace")
	S.where = if type(where) == "table" then MenuLayout.where(PLACE, where.name, where.seat) else nil
	openSeat = seatNow()
	if edge.isOpen() then
		render()
		showOrders()
	else
		edge.open()
	end
end

-- a key opens the panel at that table (the same key again closes it, keeping the basket); nil (the server: the meal is
-- over) or anything else closes it and drops the kept basket
OpenMenu.OnClientEvent:Connect(function(key: any, tablePlace: any, where: any)
	if type(key) ~= "string" then
		MenuData.keepEnd(kept)
		edge.close()
	elseif edge.isOpen() and key == S.tableKey then
		edge.close()
	else
		open(key, tablePlace, where)
	end
end)

-- Leaving the seat closes the panel at every order point (a jump, standing, an unseat, another seat, death or respawn);
-- the prompt opens it again, with the basket kept.
local function leftSeat()
	if edge.isOpen() and openSeat ~= nil and seatNow() ~= openSeat then
		edge.close()
	end
end
local function watchCharacter(character: Model)
	if edge.isOpen() then
		edge.close() -- a new character: the old one's seat is gone
	end
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid:GetPropertyChangedSignal("SeatPart"):Connect(leftSeat)
	humanoid.Seated:Connect(leftSeat)
	humanoid.Died:Connect(function()
		if edge.isOpen() then
			edge.close()
		end
	end)
end
player.CharacterAdded:Connect(watchCharacter)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end

Orders.OnClientEvent:Connect(function(key: any, orders: any, checked: any, open: any)
	if type(key) == "string" and type(orders) == "table" then
		ordersAt[key] = orders
		checkedAt[key] = checked == true
		openAt[key] = MenuData.open(open)
		if key == S.tableKey then
			showOrders()
			refreshRows()
			refreshBar()
		end
	end
end)

-- whether gift orders are on and the tables to send to; a gift being picked ends when they go off
Gifts.OnClientEvent:Connect(function(on: any, targets: any)
	S.giftsOn = on == true
	S.targets = if type(targets) == "table" then targets else {}
	if not S.giftsOn and S.mode ~= "Order" then
		S.mode, S.giftItem = "Order", nil
	end
	if panel.Visible then
		render()
	end
end)

-- a gift's result: GIFT SENT, or the reason's words (GiftWord<Reason>), else GIFT REFUSED
GiftResult.OnClientEvent:Connect(function(sent: any, reason: any)
	local words = if sent == true then cfg("GiftSent") else (if type(reason) == "string" then cfg("GiftWord" .. reason) else nil)
	holdNote(words or cfg("GiftRefused"))
end)

-- ---------------------------------------------------------------- the bar and SEND
orderChip.button.Activated:Connect(function()
	local open = openHere()
	if S.tableKey and next(basket) ~= nil and not (open and MenuData.held(basket, open, V)) then
		Order:FireServer(S.tableKey, table.clone(basket))
		table.clear(basket)
		refreshRows()
		refreshBar()
	end
end)

-- CHECK: sent to the server, lit for FlashSeconds, then Disabled once the server says it was asked for
checkChip.button.Activated:Connect(function()
	if not S.tableKey or checkedAt[S.tableKey] then
		return
	end
	Check:FireServer(S.tableKey)
	checkChip.set("Lit")
	task.delay(cfg("FlashSeconds"), refreshBar)
end)

-- JOIN: builder1's JOIN MY TABLE (brief 29), through its module's openJoin
joinChip.button.Activated:Connect(function()
	local m = folder:FindFirstChild(cfg("JoinModule"))
	if m and m:IsA("ModuleScript") then
		(require(m) :: any).openJoin()
	end
end)

-- SEND: starts picking a gift's item; lit, it cancels
sendChip.button.Activated:Connect(function()
	S.mode, S.giftItem, S.note = if S.mode == "Order" then "GiftItem" else "Order", nil, nil
	render()
end)
]==]; table.insert(ARGS, 26)
FILES[27] = [==[-- A tablet place's seat MENU prompts, shown to each seat's occupant alone (brief 23 answer 11, DECISIONS b22-f21: one
-- ordering menu at every order point). Every seat of a tablet place carries its own MENU prompt (ServerScriptService.
-- DalbitFood.Food: named Kit.Food.Table.PromptName with the tablet prompt's words and look, parented to the Seat,
-- tagged Kit.Food.Table.SeatPromptTag). On this client each such prompt is hidden (its MaxActivationDistance 0) unless
-- the local player's Humanoid.SeatPart is that prompt's seat; its own distance is kept and put back while they sit
-- there. It changes only the prompts with that tag: the sit prompts (ReplicatedStorage.DalbitNpcs.SeatClient, tagged
-- with Kit.Seats.Name) and the tablets' prompts (under Workspace.DalbitFood/Tablets, PlaceClient) are left alone, and
-- the server refuses a press by anyone but the seat's occupant as well.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.SeatMenuClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/SeatMenuClient.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit"))
local TAG = Kit.Food.Table.SeatPromptTag
local player = Players.LocalPlayer

local mySeat: Instance? = nil
-- a hidden prompt -> its own MaxActivationDistance (a strong table, as SeatClient's: a weak one could lose it)
local kept: { [ProximityPrompt]: number } = {}

local function sort(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	local shown = mySeat ~= nil and prompt.Parent == mySeat
	if shown and kept[prompt] ~= nil then
		prompt.MaxActivationDistance = kept[prompt]
		kept[prompt] = nil
	elseif not shown and kept[prompt] == nil then
		kept[prompt] = prompt.MaxActivationDistance
		prompt.MaxActivationDistance = 0
	end
end

local function sortAll()
	for _, prompt in CollectionService:GetTagged(TAG) do
		sort(prompt)
	end
	for prompt in kept do
		if prompt.Parent == nil then
			kept[prompt] = nil
		end
	end
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(sort)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(prompt)
	kept[prompt :: ProximityPrompt] = nil
end)

local watching: RBXScriptConnection? = nil -- the current character's SeatPart connection
local function watch(character: Model)
	if watching then
		watching:Disconnect()
		watching = nil
	end
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	watching = humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
		mySeat = humanoid.SeatPart
		sortAll()
	end)
	mySeat = humanoid.SeatPart
	sortAll()
end

player.CharacterAdded:Connect(watch)
player.CharacterRemoving:Connect(function()
	mySeat = nil
	sortAll()
end)
if player.Character then
	watch(player.Character)
end
sortAll()
]==]; table.insert(ARGS, 27)
FILES[28] = [==[-- The food loop on each client (phase 6b1, decisions 2, 5, 6, 8, 9, 22, e; brief 22 A1 and A6): the meat's colour as it
-- cooks, the grill's smoke and sizzle, the player's clicks and keys, their gestures, and the toast's cue and clink.
-- Every value is Kit.Food.Eat's, published by ServerScriptService.DalbitFood.Eat on the Configuration
-- ReplicatedStorage.DalbitFood.Eat (Kit.Food.Grill as its GrillJson); the ramp is ReplicatedStorage.DalbitFood.Tones
-- (FoodTone.fromAttributes). It makes no screen text.
-- Colour. Each grill piece is a slab Part under Workspace.DalbitFood/Grills/<GrillKey> carrying Grill.encode's
-- attributes; the server places and turns it, TableDetail (TableDetailClient) builds the meat on a near one, and this
-- colours only what TableDetail built and the slabs: every frame each near piece's meat (TableDetail.live.pieces) has its
-- parts recoloured by their FoodSide (1 or 2) and FoodRole with FoodTone.part at that side's stage (Grill.stage, on the
-- server's clock), in the slab's meat class (MeatClassAttribute; the ramp's first class where it has none); a slab with
-- no meat on it takes its up side's tone, every frame within ColourRange of the camera and every
-- Kit.Food.Detail.ScanSeconds farther off.
-- Smoke and sizzle (client-local). For a grill with pieces near the camera, its table's Smoke ParticleEmitter (tagged
-- SmokeTag, run by the Ambient motion script, which sets its Rate only as it switches it on) runs at SmokeRate x
-- (1 + SmokeLift x Grill.smoke) and the table's sizzle fader (its SizzleRef ObjectValue) at SizzleSeated x
-- (1 + SizzleLift x Grill.sizzle); when its last piece goes both are put back (the fader at SizzleSeated while anyone
-- sits at the table, SizzleRest otherwise, as SeatResponse sets it). A grill with no emitter or fader is skipped.
-- Clicks (Interact.click): a mouse click or a tap on the world, seated at a table and within Reach. A click on a model
-- TableDetail built (or a held copy) finds its TableKey and ItemId and the entry they name (TableItems.find); one on a
-- grill piece's slab or the meat on it (TableDetail.live.slabOf) finds the piece. A raw meat plate places a piece (Grill
-- ("place", key, id)), a piece on the grill flips it, or takes it to the player's plate once both sides are done or it
-- has burnt ("flip", "take"); with an empty hand food on the table (a dish, a taken piece) is picked up with
-- chopsticks, a glass or a bottle is picked up (Act ("pick", key, id)). Holding food or a glass, a click bites or sips; holding a
-- bottle, a click on another diner's glass pours. ToastModifier held with a glass in hand, a click starts the toast;
-- ToastKey does too; DropKey puts the held item back. The server checks every act; the gesture (Grill, Eat, Drink,
-- Pour) plays at once on the player's own Animator, seated or not, at AnimPriority, once.
-- The toast. ToastCue (cueServerTime, centre, members, { anim, clink }): at the cue a player among the members plays
-- the Toast, and every client sounds the clink at the centre (an AudioPlayer wired to an AudioEmitter on a carrier part
-- of its own, rolling off as a table's sizzle, kept Clink_life seconds).
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.FoodClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/FoodClient.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local folder = script.Parent
local config = folder:WaitForChild("Eat") -- Kit.Food.Eat.ConfigName
local tonesConfig = folder:WaitForChild("Tones") -- FoodModels.publishTones
local Grill = require(folder:WaitForChild("Grill"))
local FoodTone = require(folder:WaitForChild("FoodTone"))
local Interact = require(folder:WaitForChild("Interact"))
local TableDetail = require(folder:WaitForChild("TableDetail"))
local TableItems = require(folder:WaitForChild("TableItems"))
local Detail = require(ReplicatedStorage:WaitForChild("DalbitShared"):WaitForChild("Kit")).Food.Detail
local live = TableDetail.live

local function cfg(name: string): any
	return config:GetAttribute(name)
end

local remotes = folder:WaitForChild(cfg("RemotesName"))
local actRemote = remotes:WaitForChild(cfg("RemoteAct")) :: RemoteEvent
local grillRemote = remotes:WaitForChild(cfg("RemoteGrill")) :: RemoteEvent
local toastCue = remotes:WaitForChild(cfg("RemoteToastCue")) :: RemoteEvent

local grillCfg = HttpService:JSONDecode(cfg("GrillJson"))
local tones = FoodTone.fromAttributes(tonesConfig:GetAttributes())
tonesConfig.AttributeChanged:Connect(function()
	tones = FoodTone.fromAttributes(tonesConfig:GetAttributes())
end)

local SIDE, ROLE, MEAT_CLASS = cfg("SideAttribute"), cfg("RoleAttribute"), cfg("MeatClassAttribute")
local KIND, HELD_KIND, HELD_NAME = cfg("KindAttribute"), cfg("HeldKindAttribute"), cfg("HeldName")
local PIECE_ID = Grill.ATTR.Id
local REACH, CLICK_RANGE, COLOUR_RANGE = cfg("Reach"), cfg("ClickRange"), cfg("ColourRange")

local function foodFolder(name: string): Instance?
	local f = workspace:FindFirstChild(cfg("WorkspaceFolder"))
	return f and f:FindFirstChild(name)
end

-- the ramp's first class by name: a piece without a meat class still cooks visibly
local function defaultClass(): string?
	local names = {}
	for name in tones.Classes do
		table.insert(names, name)
	end
	table.sort(names)
	return names[1]
end

-- ---------------------------------------------------------------- colour

local materials: { [string]: Enum.Material } = {}
local function material(name: string): Enum.Material
	local m = materials[name]
	if not m then
		m = (Enum.Material :: any)[name]
		materials[name] = m
	end
	return m
end

-- a piece's coloured parts { part, side, role }, rebuilt when its parts change
type Coloured = { part: BasePart, side: number, role: string }
local partsOf: { [Instance]: { Coloured } } = setmetatable({}, { __mode = "k" }) :: any
local watched: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function colouredParts(model: Model): { Coloured }
	local list = partsOf[model]
	if list then
		return list
	end
	list = {}
	for _, d in model:GetDescendants() do
		local side = d:GetAttribute(SIDE)
		if d:IsA("BasePart") and side then
			table.insert(list, { part = d, side = side, role = d:GetAttribute(ROLE) or "tone" })
		end
	end
	partsOf[model] = list
	if not watched[model] then
		watched[model] = true
		local function stale()
			partsOf[model] = nil
		end
		model.DescendantAdded:Connect(stale)
		model.DescendantRemoving:Connect(stale)
	end
	return list
end

-- the meat class to colour by: the given one when the ramp has it, else the ramp's first
local function classOr(class: string?): string?
	if class and tones.Classes[class] then
		return class
	end
	return defaultClass()
end

-- the slab's up side in its tone
local function colourSlab(slab: BasePart, piece, now: number)
	local class = classOr(slab:GetAttribute(MEAT_CLASS))
	if not class then
		return
	end
	local stage, fraction = Grill.stage(piece, 3 - piece.down, now, grillCfg)
	local colour3, materialName = FoodTone.part(tones, class, "tone", stage, fraction)
	slab.Color = colour3
	if materialName then
		slab.Material = material(materialName)
	end
end

local function colour(model: Model, piece, now: number, class: string?)
	class = class or model:GetAttribute(MEAT_CLASS)
	if not (class and tones.Classes[class]) then
		class = defaultClass()
	end
	if not class then
		return
	end
	local stage, fraction = {}, {}
	for side = 1, 2 do
		stage[side], fraction[side] = Grill.stage(piece, side, now, grillCfg)
	end
	for _, c in colouredParts(model) do
		local s = stage[c.side]
		if s then
			local colour3, materialName, transparency = FoodTone.part(tones, class, c.role, s, fraction[c.side])
			c.part.Color = colour3
			if materialName then
				c.part.Material = material(materialName)
			end
			if transparency then
				c.part.Transparency = transparency
			end
		end
	end
end

-- ---------------------------------------------------------------- smoke and sizzle

local SMOKE_RATE, SMOKE_LIFT, SMOKE_TAG = cfg("SmokeRate"), cfg("SmokeLift"), cfg("SmokeTag")
local SIZZLE_LIFT, SIZZLE_SEATED, SIZZLE_REST = cfg("SizzleLift"), cfg("SizzleSeated"), cfg("SizzleRest")
local GRILL_TAG, GRILL_KEY, SIZZLE_REF = cfg("GrillTag"), cfg("GrillKeyAttribute"), cfg("SizzleRef")

-- a grill's table: its Part (tagged GrillTag), the table Model (the nearest ancestor naming a sizzle fader, else the
-- nearest Model), its smoke emitters, its fader and its seats; found again when its Part leaves (streaming)
type Fixture = { part: BasePart, emitters: { ParticleEmitter }, fader: Instance?, seats: { Seat }, overridden: boolean }
local fixtures: { [string]: Fixture } = {}

local function fixtureOf(key: string): Fixture?
	local f = fixtures[key]
	if f and f.part.Parent then
		return f
	end
	fixtures[key] = nil
	for _, part in CollectionService:GetTagged(GRILL_TAG) do
		if part:GetAttribute(GRILL_KEY) == key and part:IsA("BasePart") then
			local model = part:FindFirstAncestorWhichIsA("Model")
			local node = model
			while node and not node:FindFirstChild(SIZZLE_REF) do
				node = node:FindFirstAncestorWhichIsA("Model")
			end
			model = node or model
			if not model then
				return nil
			end
			local emitters, seats = {}, {}
			for _, d in model:GetDescendants() do
				if d:IsA("ParticleEmitter") and d:HasTag(SMOKE_TAG) then
					table.insert(emitters, d)
				elseif d:IsA("Seat") then
					table.insert(seats, d)
				end
			end
			local ref = model:FindFirstChild(SIZZLE_REF)
			f = {
				part = part,
				emitters = emitters,
				fader = ref and ref:IsA("ObjectValue") and ref.Value or nil,
				seats = seats,
				overridden = false,
			}
			fixtures[key] = f
			return f
		end
	end
	return nil
end

local function occupied(seats: { Seat }): boolean
	for _, s in seats do
		if s.Occupant then
			return true
		end
	end
	return false
end

local function smokeAndSizzle(key: string, pieces, near: boolean, now: number)
	local f = fixtures[key]
	if near and #pieces > 0 then
		f = fixtureOf(key)
		if not f then
			return
		end
		local smoke = Grill.smoke(pieces, now, grillCfg)
		local sizzle = Grill.sizzle(pieces, now, grillCfg)
		for _, e in f.emitters do
			e.Rate = SMOKE_RATE * (1 + SMOKE_LIFT * smoke)
		end
		if f.fader then
			(f.fader :: any).Volume = SIZZLE_SEATED * (1 + SIZZLE_LIFT * sizzle)
		end
		f.overridden = true
	elseif f and f.overridden then
		for _, e in f.emitters do
			e.Rate = SMOKE_RATE
		end
		if f.fader then
			(f.fader :: any).Volume = if occupied(f.seats) then SIZZLE_SEATED else SIZZLE_REST
		end
		f.overridden = false
	end
end

local farDue = 0 -- os.clock() when the slabs past ColourRange are coloured next
RunService.RenderStepped:Connect(function()
	local grills = foodFolder(cfg("GrillsFolder"))
	local camera = workspace.CurrentCamera
	if not grills or not camera then
		return
	end
	local eye = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	local far = os.clock() >= farDue
	if far then
		farDue = os.clock() + Detail.ScanSeconds
	end
	local seen = {}
	for _, grill in grills:GetChildren() do
		-- the pieces near the camera colour every frame, and their grill smokes and sizzles by them
		local pieces, near = {}, false
		for _, slab in grill:GetChildren() do
			if slab:IsA("BasePart") and slab:GetAttribute(PIECE_ID) ~= nil then
				local meat = live.pieces[slab]
				local close = (slab.Position - eye).Magnitude <= COLOUR_RANGE
				local piece = (meat or close or far) and Grill.decode(slab:GetAttributes())
				if piece then
					if close then
						table.insert(pieces, piece)
						near = true
					end
					if meat then
						colour(meat, piece, now, classOr(slab:GetAttribute(MEAT_CLASS)))
					else
						colourSlab(slab, piece, now)
					end
				end
			end
		end
		seen[grill.Name] = true
		smokeAndSizzle(grill.Name, pieces, near, now)
	end
	-- a grill whose folder went: back to rest
	for key, f in fixtures do
		if not seen[key] and f.overridden then
			smokeAndSizzle(key, {}, false, now)
		end
	end
end)

-- ---------------------------------------------------------------- gestures

local FADE, PRIORITY = cfg("AnimFade"), Enum.AnimationPriority[cfg("AnimPriority")]
local tracks: { [number]: AnimationTrack } = {}
local animator: Animator? = nil

local function playId(id: number?)
	local loader = animator
	if not id or id == 0 or not loader then
		return
	end
	local track = tracks[id]
	if not track then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. id
		local ok, loaded = pcall(loader.LoadAnimation, loader, animation)
		if not ok or animator ~= loader then
			return
		end
		track = loaded
		track.Priority = PRIORITY
		track.Looped = false
		tracks[id] = track
	end
	track:Play(FADE)
end

local function playAct(act: string)
	playId(cfg("Anim_" .. act))
end

local function bind(character: Model)
	table.clear(tracks)
	animator = nil
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	animator = humanoid:WaitForChild("Animator") :: Animator
end
player.CharacterAdded:Connect(bind)
player.CharacterRemoving:Connect(function()
	table.clear(tracks)
	animator = nil
end)
if player.Character then
	task.spawn(bind, player.Character)
end

-- ---------------------------------------------------------------- clicks and keys

local gaps = {}
for _, act in Interact.ACTS do
	gaps[act] = cfg("Gaps_" .. act)
end
gaps.grill = cfg("Gaps_grill")
local limiter = Interact.limiter(gaps)

local function held(): string?
	local character = player.Character
	return character and character:GetAttribute(HELD_KIND)
end

local function rootOf(character: Model?): BasePart?
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- what a part under the pointer belongs to: the target Interact.click reads, and where it stands (.at)
local TABLE_KEY, ITEM_ID = Detail.Attr.TableKey, Detail.Attr.ItemId
local function classify(part: Instance, now: number)
	local grills = foodFolder(cfg("GrillsFolder"))
	local slab: Instance? = nil
	local model: Model? = nil
	if part:GetAttribute(PIECE_ID) ~= nil and grills and part.Parent and part.Parent.Parent == grills then
		slab = part
	else
		local node: Instance? = part
		while node and node ~= workspace do
			if node:IsA("Model") and node:GetAttribute(TABLE_KEY) ~= nil then
				model = node
				slab = live.slabOf[node]
				break
			end
			node = node.Parent
		end
	end
	if slab and slab:IsA("BasePart") and slab.Parent then
		local piece = Grill.decode(slab:GetAttributes())
		return { kind = "piece", key = slab.Parent.Name, pieceId = slab:GetAttribute(PIECE_ID),
			pieceState = piece and Grill.state(piece, now, grillCfg), at = slab.Position }
	end
	if not model then
		return nil
	end
	local key, id = model:GetAttribute(TABLE_KEY), model:GetAttribute(ITEM_ID)
	local item = type(key) == "string" and type(id) == "string" and TableItems.find(key, id)
	if not item then
		return nil
	end
	local target = { key = key, id = id, at = model:GetPivot().Position,
		ownHeld = model.Name == HELD_NAME and model.Parent == player.Character }
	local kind = item:GetAttribute(KIND)
	if item:GetAttribute(PIECE_ID) ~= nil then
		target.kind = "food" -- a taken piece on a plate
	elseif kind == "Meat" then
		target.kind = "meat"
	elseif kind == "Glass" then
		target.kind = "glass"
	elseif kind == "Bottle" then
		target.kind = "bottle"
	elseif kind ~= nil then
		target.kind = "food"
	end
	return target
end

local MODIFIER = Enum.KeyCode[cfg("ToastModifier")]

local function send(intent)
	local gap = if intent.remote == "Grill" then "grill" else intent.args[1]
	if not limiter.allow(player, gap, os.clock()) then
		return
	end
	local remote = if intent.remote == "Grill" then grillRemote else actRemote
	remote:FireServer(table.unpack(intent.args))
	if intent.anim then
		playAct(intent.anim)
	end
end

local function click(position: Vector2 | Vector3)
	local character = player.Character
	local camera = workspace.CurrentCamera
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not camera or not humanoid then
		return
	end
	local ray = camera:ScreenPointToRay(position.X, position.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local result = workspace:Raycast(ray.Origin, ray.Direction * CLICK_RANGE, params)
	local now = workspace:GetServerTimeNow()
	local target = result and classify(result.Instance, now)
	local root = rootOf(character)
	local near = target ~= nil and root ~= nil and (target.at - root.Position).Magnitude <= REACH
	local intent = Interact.click({
		seated = humanoid.SeatPart ~= nil,
		near = near,
		held = held(),
		modifier = UserInputService:IsKeyDown(MODIFIER),
	}, target, nil)
	if intent then
		send(intent)
	end
end

local DROP, TOAST = Enum.KeyCode[cfg("DropKey")], Enum.KeyCode[cfg("ToastKey")]
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		click(input.Position)
	elseif input.KeyCode == DROP and held() ~= nil then
		send({ remote = "Act", args = { "drop" } })
	elseif input.KeyCode == TOAST and held() == "Glass" then
		send({ remote = "Act", args = { "toast" } })
	end
end)
-- a tap (not a drag of the camera or the thumbstick) is a click
UserInputService.TouchTap:Connect(function(positions, processed)
	if not processed and positions[1] then
		click(positions[1])
	end
end)

-- ---------------------------------------------------------------- the toast's cue and clink

local function clinkAt(centre: Vector3, id: number?)
	if not id or id == 0 then
		return nil
	end
	local carrier = Instance.new("Part")
	carrier.Name = "ToastClink"
	carrier.Anchored = true
	carrier.CanCollide, carrier.CanTouch, carrier.CanQuery = false, false, false
	carrier.Transparency = 1
	carrier.Size = Vector3.one * cfg("ClinkCarrier")
	carrier.CFrame = CFrame.new(centre)
	local emitter = Instance.new("AudioEmitter")
	emitter.DistanceAttenuationMode = (Enum.DistanceAttenuationMode :: any)[cfg("ClinkMode")]
	emitter.DistanceAttenuationBounds = NumberRange.new(cfg("ClinkNear"), cfg("ClinkFar"))
	emitter.Parent = carrier
	local sound = Instance.new("AudioPlayer")
	sound.Asset = "rbxassetid://" .. id
	sound.Volume = cfg("Clink_volume")
	sound.Parent = carrier
	local wire = Instance.new("Wire")
	wire.SourceInstance, wire.TargetInstance = sound, emitter
	wire.Parent = carrier
	carrier.Parent = workspace
	task.delay(cfg("Clink_life"), function()
		carrier:Destroy()
	end)
	return sound
end

toastCue.OnClientEvent:Connect(function(cue: number, centre: Vector3, members: { Model }, extra)
	extra = extra or {}
	local mine = table.find(members, player.Character) ~= nil
	-- the carrier is made now, ahead of the cue, so the clink's asset has loaded when it plays
	local sound = clinkAt(centre, extra.clink or cfg("Clink_id"))
	task.delay(math.max(0, cue - workspace:GetServerTimeNow()), function()
		if mine then
			playId(extra.anim or cfg("Anim_toast"))
		end
		if sound and sound.Parent then
			sound:Play()
		end
	end)
end)
]==]; table.insert(ARGS, 28)
FILES[29] = [==[-- Photo mode (phase 5q, README section 28), on each client: a free camera for shots, with every screen UI hidden.
-- On and off. Kit.PhotoMode.Key or the PHOTO disc turns it on; the Key again or the overlay's EXIT turns it off, and so
-- do a death, the character leaving or a new one, the player boarding a lift (the LiftAttribute set; it can't start
-- in a car either), the camera taken by another script (its CameraType changed) or a new CurrentCamera.
-- On. It records the camera's FieldOfView, Focus, CFrame, CameraSubject and CameraType, each core UI type's state, and
-- every ScreenGui in PlayerGui that is on; then sets the camera Scriptable, turns the core UI off, and turns those
-- ScreenGuis off (all but its own and Keep's: the teleport's fade and Roblox's touch controls). Each frame it turns off
-- again any ScreenGui that has come on, recording it too. The proximity prompts are off (ProximityPromptService), the
-- mouse in its default behaviour, the character still: its HumanoidRootPart anchored locally (the client owns its
-- character, so everyone sees it hold) and the Humanoid's Jumping state off (which also hides the touch jump button).
-- The LocalPlayer's Attribute is true, which the dance HUD reads to leave its ScreenGui alone.
-- Off. Everything goes back as recorded: the recorded ScreenGuis on, each core UI type, the prompts, the mouse, the
-- root's Anchored, the jump, the attribute; the camera's fields last, CameraType last of them (not when another script
-- took the camera; the subject and CFrame not when the subject has left the game, a respawn's case).
-- The camera. Bound to the render step at Camera plus RenderAfter, after the lift rumble and ECLIPSE's shake, so it is
-- the CFrame drawn; it starts where the camera was, at its FieldOfView clamped to FovMin..FovMax. It flies level along
-- the Humanoid's MoveDirection at Speed: whatever control system runs (WASD and the arrows, a gamepad's left stick, the
-- touch thumbstick) moves the Humanoid relative to the current camera, this one, and MoveDirection carries that as a
-- world direction while the root is anchored. Up and Down, a gamepad's PadUp and PadDown, or the touch UP and DOWN keys
-- fly it straight up and down. A drag on empty screen (mouse, either button, or one finger) or a gamepad's right stick
-- turns it, at rates for LookFov scaled by the FieldOfView, the pitch within PitchMax. Its position stays within Radius
-- of the HumanoidRootPart, read each frame. The wheel, or the overlay's minus and plus, steps the FieldOfView by
-- FovStep; Slower and Faster, or the overlay's keys, step the speed by SpeedStep. No collision.
-- The UI, in the house UI kit's look (Kit.Display), every text through HudText (ReplicatedStorage.DalbitPlayer.HudText:
-- LabelFont, capitals, a text role and size). The PHOTO disc on the right edge, its word in the Secondary role at
-- LabelTextSize as the other discs', its place among the discs this player has from
-- ReplicatedStorage.DalbitPlayer.EdgeSlot, re-placed when the screen changes or a disc comes or goes
-- (Kit.Display.EdgePresence); hidden while photo mode is on; while the player is in a lift car
-- (LiftAttribute set) it stays in place dimmed, its word and its ring Disabled (Kit.Display's text and ring roles), and
-- takes no press until they leave the car. While photo mode is on, one overlay: one plate of Kit.Display's black glass
-- in the Solid plate role, ScreenMargin under the top middle, holding the controls row (EXIT, SPEED and FOV with their
-- minus and plus keys, each key's ring in the Strong ring role,
-- each as wide as its words) over the keyboard's or the touch screen's hint, and on touch UP over DOWN on a plate at
-- the bottom right. Every overlay text is in the Primary role (full Led) at HudText's Control size. A tap on empty
-- screen (moving under TapSlop, within TapTime) shows or hides it; the mouse pointer shows only with it. Sizes are px
-- at ReferenceHeight under a UIScale of the HUD scale (the viewport's height over ReferenceHeight, clamped to
-- MinScale..MaxScale).
-- Values: ReplicatedStorage.DalbitPlayer.PhotoMode (Kit.PhotoMode); the look: ReplicatedStorage.DalbitDisplay.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.PhotoCamera. Mirror of
-- studio/player/client/PhotoCamera.client.luau in the project folder.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local folder = script.Parent
local config = folder:WaitForChild("PhotoMode")
local display = ReplicatedStorage:WaitForChild("DalbitDisplay")
local PhotoRules = require(folder:WaitForChild("PhotoRules"))
local EdgeSlot = require(folder:WaitForChild("EdgeSlot"))
local HudText = require(folder:WaitForChild("HudText"))

local function cfg(name: string): any
	return config:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end
-- the values EdgeSlot reads by name (ScreenMargin, ButtonSize, ButtonGap, RowGap)
local P = setmetatable({}, {
	__index = function(_, name)
		return cfg(name)
	end,
})

local KEY = Enum.KeyCode[cfg("Key")]
local UP, DOWN = Enum.KeyCode[cfg("Up")], Enum.KeyCode[cfg("Down")]
local SLOWER, FASTER = Enum.KeyCode[cfg("Slower")], Enum.KeyCode[cfg("Faster")]
local PAD_UP, PAD_DOWN = Enum.KeyCode[cfg("PadUp")], Enum.KeyCode[cfg("PadDown")]
local ATTRIBUTE, LIFT = cfg("Attribute"), cfg("LiftAttribute")
local PRESENCE = look("EdgePresence")
local RADIUS, PITCH_MAX = cfg("Radius"), math.rad(cfg("PitchMax"))
local STEP_NAME = "PhotoCamera" -- the render step binding's name
local KEEP = {}
for _, name in string.split(cfg("Keep"), ",") do
	KEEP[name] = true
end
-- the camera's fields photo mode records, in the order they are put back: CameraType last, so the camera's own
-- control starts from the recorded CFrame
local CAMERA = { "FieldOfView", "Focus", "CFrame", "CameraSubject", "CameraType" }
-- every core UI type but All
local CORE = {}
for _, t in Enum.CoreGuiType:GetEnumItems() do
	if t ~= Enum.CoreGuiType.All then
		table.insert(CORE, t)
	end
end
local function setCore(t: Enum.CoreGuiType, on: boolean)
	StarterGui:SetCoreGuiEnabled(t, on)
end
local function getCore(t: Enum.CoreGuiType): boolean
	return StarterGui:GetCoreGuiEnabled(t)
end

-- ---------------------------------------------------------------- the look (Kit.Display)
local RING_WIDTH = look("RingWidth")
local KEY_H, GAP, PAD_X, UNIT = cfg("KeyHeight"), cfg("RowGap"), cfg("ChipPaddingX"), cfg("Unit")
local SIZE = "Control" -- HudText's size for every overlay text: Kit.Display.ControlTextSize
local ROLE = "Primary" -- every overlay text, keys at rest too: full Led

-- the width a key or readout needs for the widest of `texts` at SIZE: ChipPaddingX each side, rounded up to Unit,
-- at least `least`
local function widthFor(texts: { string }, least: number): number
	local w = 0
	for _, t in texts do
		w = math.max(w, HudText.width(t, SIZE))
	end
	return math.max(least, math.ceil((w + 2 * PAD_X) / UNIT) * UNIT)
end

local function list(parent: Instance, direction: Enum.FillDirection): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = direction
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Padding = UDim.new(0, GAP)
	l.Parent = parent
	return l
end

-- A flush key: the plate's glass a touch darker (Button), its words through HudText, its ring in the Strong ring role;
-- lit() switches it to Lit.
type Key = { button: TextButton, ring: UIStroke }
local function key(parent: Instance, text: string, width: number, order: number): Key
	local b = HudText.new("TextButton", nil, { text = text, role = ROLE, size = SIZE })
	b.Size = UDim2.fromOffset(width, KEY_H)
	b.LayoutOrder = order
	b.BackgroundColor3 = look("Button")
	b.BackgroundTransparency = look("ButtonTransparency")
	b.BorderSizePixel = 0
	b.Parent = parent
	return { button = b, ring = HudText.ring(b, "Strong") }
end
local function lit(k: Key, on: boolean)
	HudText.ringRole(k.ring, if on then "Lit" else "Strong")
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "PhotoMode"
gui.ResetOnSpawn = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- the PHOTO disc: black glass, a ring, its word through HudText at LabelTextSize (times the HUD scale, as the other
-- discs' words), in the Secondary role at rest as theirs
local disc = HudText.new("TextButton")
disc.Name = "Disc"
disc.AnchorPoint = Vector2.new(1, 0.5)
disc.BackgroundColor3 = look("Glass")
disc.BackgroundTransparency = look("GlassTransparency")
disc.BorderSizePixel = 0
local discWord = HudText.new("TextLabel", disc, { text = cfg("ButtonText"), role = "Secondary", size = "Label" })
discWord.Size = UDim2.fromScale(1, 1)
do
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = disc
end
local discRing = HudText.ring(disc, "Rest")
disc.Parent = gui

-- the disc dimmed and unresponsive in a lift car (its word and its ring Disabled), at rest elsewhere
local function dim()
	local role, ring, responds = PhotoRules.disc(
		player:GetAttribute(LIFT) ~= nil,
		{ role = "Secondary", ring = "Rest" },
		{ role = "Disabled", ring = "Disabled" }
	)
	HudText.role(discWord, role)
	HudText.ringRole(discRing, ring)
	disc.Interactable = responds
end
dim()

-- the overlay: each piece on the black glass plate, at the HUD scale
local overlay = Instance.new("Frame")
overlay.Name = "Overlay"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundTransparency = 1
overlay.Visible = false
overlay.Parent = gui
-- a holder for a plate, padded by RingWidth so the plate's edge line (drawn outside it) lies inside the holder on
-- every side; nothing above it clips
local function holder(name: string, anchor: Vector2): (Frame, UIScale)
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = anchor
	f.AutomaticSize = Enum.AutomaticSize.XY
	f.BackgroundTransparency = 1
	f.ClipsDescendants = false
	f.Parent = overlay
	list(f, Enum.FillDirection.Vertical)
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, RING_WIDTH)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
	pad.Parent = f
	local scale = Instance.new("UIScale")
	scale.Parent = f
	return f, scale
end

-- A plate: Kit.Display's black glass in the Solid plate role, square as the lift HUD's panel, sized to its content
-- with RowGap inside; a press on it is not a tap on empty screen.
local function plate(parent: Instance, name: string, order: number, direction: Enum.FillDirection): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.LayoutOrder = order
	f.Active = true
	f.AutomaticSize = Enum.AutomaticSize.XY
	HudText.plate(f, "Solid")
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, GAP)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
	pad.Parent = f
	list(f, direction)
	f.Parent = parent
	return f
end

-- the top: one plate at the top middle, the controls row over the hint
local top, topScale = holder("Top", Vector2.new(0.5, 0))
local topPlate = plate(top, "Plate", 1, Enum.FillDirection.Vertical)
local bar = Instance.new("Frame")
bar.Name = "Controls"
bar.LayoutOrder = 1
bar.AutomaticSize = Enum.AutomaticSize.XY
bar.BackgroundTransparency = 1
list(bar, Enum.FillDirection.Horizontal)
bar.Parent = topPlate

-- a readout's words: its name and its value
local function readoutText(name: string, value: number): string
	return string.format("%s %g", cfg(name), value)
end
-- the readouts as wide as their widest values; the minus and plus keys square, EXIT as wide as its word
local READOUT_W = widthFor({
	readoutText("SpeedText", cfg("SpeedMax")),
	readoutText("SpeedText", cfg("SpeedMin")),
	readoutText("FovText", cfg("FovMax")),
	readoutText("FovText", cfg("FovMin")),
}, KEY_H)
local STEP_W = widthFor({ cfg("MinusText"), cfg("PlusText") }, KEY_H)
local function readout(order: number): TextLabel
	local t = HudText.new("TextLabel", bar, { role = ROLE, size = SIZE })
	t.LayoutOrder = order
	t.Size = UDim2.fromOffset(READOUT_W, KEY_H)
	return t
end

local exitKey = key(bar, cfg("ExitText"), widthFor({ cfg("ExitText") }, KEY_H), 1)
local speedDown = key(bar, cfg("MinusText"), STEP_W, 2)
local speedText = readout(3)
local speedUp = key(bar, cfg("PlusText"), STEP_W, 4)
local fovDown = key(bar, cfg("MinusText"), STEP_W, 5)
local fovText = readout(6)
local fovUp = key(bar, cfg("PlusText"), STEP_W, 7)

-- the hint: one or two lines (the keyboard's), as wide as its longest
local hint = HudText.new("TextLabel", topPlate, { role = ROLE, size = SIZE, lines = true })
hint.Name = "Hint"
hint.LayoutOrder = 2
hint.Size = UDim2.new()
hint.AutomaticSize = Enum.AutomaticSize.XY

-- on touch: UP over DOWN at the bottom right, as wide as the wider word
local flyPad, padScale = holder("Fly", Vector2.new(1, 1))
local flyPlate = plate(flyPad, "Keys", 1, Enum.FillDirection.Vertical)
local FLY_W = widthFor({ cfg("UpText"), cfg("DownText") }, KEY_H)
local upKey = key(flyPlate, cfg("UpText"), FLY_W, 1)
local downKey = key(flyPlate, cfg("DownText"), FLY_W, 2)

gui.Parent = playerGui

-- ---------------------------------------------------------------- the layout
local function hudScale(): number
	local camera = workspace.CurrentCamera
	local viewH = if camera then camera.ViewportSize.Y else cfg("ReferenceHeight")
	return math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
end

local active = false

local function place()
	local s = hudScale()
	local slot = EdgeSlot.place(look("EdgeButtons"), cfg("EdgeSelf"), EdgeSlot.shown(player, PRESENCE), gui.AbsoluteSize.Y,
		s, P)
	disc.Visible = slot ~= nil and not active
	if slot then
		disc.Size = UDim2.fromOffset(slot.size, slot.size)
		disc.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	end
	HudText.scale(discWord, s)
	local margin = cfg("ScreenMargin") * s
	topScale.Scale, padScale.Scale = s, s
	top.Position = UDim2.new(0.5, 0, 0, margin)
	flyPad.Position = UDim2.new(1, -margin, 1, -margin)
end
EdgeSlot.watch(player, PRESENCE, place)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
local function watchViewport()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
watchViewport()

-- ---------------------------------------------------------------- state
local saved = {} -- the camera's recorded fields
local held = {} -- ScreenGui -> true: the ones photo mode turned off
local coreWas = {} -- CoreGuiType -> on
local promptsWere, mouseWas, iconWas = true, Enum.MouseBehavior.Default, true
local heldRoot: BasePart? = nil -- the root photo mode anchored, and how it was
local anchoredWas = false
local jumper: Humanoid? = nil -- the Humanoid whose jump photo mode turned off, and how it was
local jumpWas = true
local cameraWatch: RBXScriptConnection? = nil
local pos, yaw, pitch, fov, speed = Vector3.zero, 0, 0, 0, 0
local drag = nil -- the press turning the view: { input, mouse, at, moved }
local flying = {} -- InputObject -> 1 or -1: touches holding UP or DOWN

local function skip(g: Instance): boolean
	return g == gui or not g:IsA("ScreenGui") or KEEP[g.Name] == true
end

local function readouts()
	HudText.text(speedText, readoutText("SpeedText", speed))
	HudText.text(fovText, readoutText("FovText", fov))
end

local function showOverlay(on: boolean)
	overlay.Visible = on
	UserInputService.MouseIconEnabled = on
end

-- the living character's Humanoid and its root, or nil
local function bodyOf(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 and humanoid.RootPart then
		return humanoid, humanoid.RootPart
	end
	return nil, nil
end

-- the vertical flight from the keys, a gamepad and the touch keys: 1 up, -1 down, 0 none
local function vertical(): number
	local v = 0
	if not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(UP) then
			v += 1
		end
		if UserInputService:IsKeyDown(DOWN) then
			v -= 1
		end
	end
	if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, PAD_UP) then
		v += 1
	end
	if UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, PAD_DOWN) then
		v -= 1
	end
	for _, d in flying do
		v += d
	end
	return math.clamp(v, -1, 1)
end

-- a gamepad's right stick past the deadzone, or nil
local function rightStick(): Vector3?
	if not UserInputService:GetGamepadConnected(Enum.UserInputType.Gamepad1) then
		return nil
	end
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			return if input.Position.Magnitude > cfg("PadDeadzone") then input.Position else nil
		end
	end
	return nil
end

-- the look's rate for `degrees` per unit at LookFov, at the current FieldOfView
local function rate(degrees: number): number
	return math.rad(degrees) * fov / cfg("LookFov")
end

local leave: (boolean) -> ()
-- photo mode is one of the edge panels, one open at a time (EdgeSlot.panel, set below): turning it on closes another
-- disc's panel, and another disc's panel opening turns it off
local edge: EdgeSlot.Panel

local function frame(dt: number)
	local camera = workspace.CurrentCamera
	local humanoid, root = bodyOf()
	if not (camera and humanoid and root) then
		leave(true)
		return
	end
	local stick = rightStick()
	if stick then
		yaw, pitch = PhotoRules.look(yaw, pitch, stick.X * dt, -stick.Y * dt, rate(cfg("PadLook")), PITCH_MAX)
	end
	local turn = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
	local move = humanoid.MoveDirection
	local dir = Vector3.new(PhotoRules.fly(move.X, move.Z, vertical()))
	local p, c = pos + dir * speed * dt, root.Position
	pos = Vector3.new(PhotoRules.clamp(p.X, p.Y, p.Z, c.X, c.Y, c.Z, RADIUS))
	camera.CFrame = CFrame.new(pos) * turn
	camera.Focus = CFrame.new(pos)
	camera.FieldOfView = fov
	PhotoRules.hold(held, playerGui:GetChildren(), skip)
end

local function enter()
	local camera = workspace.CurrentCamera
	local humanoid, root = bodyOf()
	if active or not (camera and humanoid and root) or player:GetAttribute(LIFT) ~= nil then
		return
	end
	active = true
	saved = PhotoRules.save(camera, CAMERA)
	local cf = camera.CFrame
	local rx, ry = cf:ToEulerAnglesYXZ()
	pos, yaw, pitch = cf.Position, ry, math.clamp(rx, -PITCH_MAX, PITCH_MAX)
	fov = math.clamp(camera.FieldOfView, cfg("FovMin"), cfg("FovMax"))
	speed = cfg("Speed")
	camera.CameraType = Enum.CameraType.Scriptable
	cameraWatch = camera:GetPropertyChangedSignal("CameraType"):Connect(function()
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			leave(false)
		end
	end)
	-- the UI
	coreWas = PhotoRules.coreOff(CORE, getCore, setCore, Enum.CoreGuiType.All)
	PhotoRules.hold(held, playerGui:GetChildren(), skip)
	promptsWere = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	mouseWas, iconWas = UserInputService.MouseBehavior, UserInputService.MouseIconEnabled
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	-- the character
	heldRoot, anchoredWas = root, root.Anchored
	root.Anchored = true
	jumper, jumpWas = humanoid, humanoid:GetStateEnabled(Enum.HumanoidStateType.Jumping)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	player:SetAttribute(ATTRIBUTE, true)
	-- the overlay
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	HudText.text(hint, if touch then cfg("TouchHint") else cfg("KeysHint"))
	flyPad.Visible = UserInputService.TouchEnabled
	readouts()
	place()
	showOverlay(true)
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + cfg("RenderAfter"), frame)
	edge.open()
end

-- photo mode off; restoreCamera false leaves the camera to the script that took it
leave = function(restoreCamera: boolean)
	if not active then
		return
	end
	active = false
	RunService:UnbindFromRenderStep(STEP_NAME)
	if cameraWatch then
		cameraWatch:Disconnect()
		cameraWatch = nil
	end
	drag = nil
	table.clear(flying)
	lit(upKey, false)
	lit(downKey, false)
	PhotoRules.release(held)
	PhotoRules.coreBack(coreWas, setCore)
	ProximityPromptService.Enabled = promptsWere
	UserInputService.MouseBehavior = mouseWas
	showOverlay(false)
	UserInputService.MouseIconEnabled = iconWas
	if heldRoot then
		heldRoot.Anchored = anchoredWas
		heldRoot = nil
	end
	if jumper then
		jumper:SetStateEnabled(Enum.HumanoidStateType.Jumping, jumpWas)
		jumper = nil
	end
	player:SetAttribute(ATTRIBUTE, nil)
	local camera = workspace.CurrentCamera
	if restoreCamera and camera then
		-- a subject that has left the game (a respawn) is not put back, nor the view it was seen in
		local subject = saved.CameraSubject
		if subject and not subject:IsDescendantOf(game) then
			saved.CameraSubject, saved.CFrame, saved.Focus = nil, nil, nil
		end
		PhotoRules.restore(camera, saved, CAMERA)
	end
	place()
	edge.close()
end
edge = EdgeSlot.panel(player, look("EdgeOpenAttribute"), PRESENCE, cfg("EdgeSelf"), function(open: boolean)
	if open then
		enter()
	else
		leave(true)
	end
end)

local function toggle()
	if active then
		leave(true)
	else
		enter()
	end
end

-- ---------------------------------------------------------------- input
disc.Activated:Connect(enter)
exitKey.button.Activated:Connect(function()
	leave(true)
end)
local function stepper(k: Key, by: () -> ())
	k.button.Activated:Connect(function()
		by()
		readouts()
	end)
end
stepper(speedDown, function()
	speed = PhotoRules.step(speed, -cfg("SpeedStep"), cfg("SpeedMin"), cfg("SpeedMax"))
end)
stepper(speedUp, function()
	speed = PhotoRules.step(speed, cfg("SpeedStep"), cfg("SpeedMin"), cfg("SpeedMax"))
end)
stepper(fovDown, function()
	fov = PhotoRules.step(fov, -cfg("FovStep"), cfg("FovMin"), cfg("FovMax"))
end)
stepper(fovUp, function()
	fov = PhotoRules.step(fov, cfg("FovStep"), cfg("FovMin"), cfg("FovMax"))
end)
-- UP and DOWN fly while a touch (or the mouse) holds them, lit meanwhile
for _, entry in { { k = upKey, d = 1 }, { k = downKey, d = -1 } } do
	entry.k.button.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if active and (t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1) then
			flying[input] = entry.d
			lit(entry.k, true)
		end
	end)
end
local function released(input: InputObject)
	if flying[input] then
		local d = flying[input]
		flying[input] = nil
		local still = false
		for _, other in flying do
			still = still or other == d
		end
		if not still then
			lit(if d > 0 then upKey else downKey, false)
		end
	end
end

local function isPress(t: Enum.UserInputType): boolean
	return t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.Touch
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == KEY then
		toggle()
	elseif not active then
		return
	elseif input.KeyCode == SLOWER or input.KeyCode == FASTER then
		local by = if input.KeyCode == FASTER then cfg("SpeedStep") else -cfg("SpeedStep")
		speed = PhotoRules.step(speed, by, cfg("SpeedMin"), cfg("SpeedMax"))
		readouts()
	elseif isPress(input.UserInputType) and not drag then
		local mouse = input.UserInputType ~= Enum.UserInputType.Touch
		drag = { input = input, mouse = mouse, at = os.clock(), moved = 0 }
		if mouse then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		end
	end
end)

UserInputService.InputChanged:Connect(function(input, processed)
	if not active then
		return
	end
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseWheel and not processed then
		local by = if input.Position.Z > 0 then -cfg("FovStep") else cfg("FovStep") -- wheel up narrows the view
		fov = PhotoRules.step(fov, by, cfg("FovMin"), cfg("FovMax"))
		readouts()
	elseif drag and ((drag.mouse and t == Enum.UserInputType.MouseMovement) or input == drag.input) then
		local d = input.Delta
		drag.moved += d.Magnitude
		local k = rate(cfg(if drag.mouse then "MouseLook" else "TouchLook"))
		yaw, pitch = PhotoRules.look(yaw, pitch, d.X, d.Y, k, PITCH_MAX)
	end
end)

UserInputService.InputEnded:Connect(function(input)
	released(input)
	if not (active and drag) then
		return
	end
	local ends = if drag.mouse then input.UserInputType == drag.input.UserInputType else input == drag.input
	if ends then
		local tap = PhotoRules.isTap(drag.moved, os.clock() - drag.at, cfg("TapSlop"), cfg("TapTime"))
		if drag.mouse then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		drag = nil
		if tap then
			showOverlay(not overlay.Visible)
		end
	end
end)

-- ---------------------------------------------------------------- what ends it
player:GetAttributeChangedSignal(LIFT):Connect(function()
	if player:GetAttribute(LIFT) ~= nil then
		leave(true)
	end
	dim()
end)
local function watchCharacter(character: Model)
	leave(true)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(function()
		leave(true)
	end)
end
player.CharacterAdded:Connect(watchCharacter)
player.CharacterRemoving:Connect(function()
	leave(true)
end)
if player.Character then
	task.spawn(watchCharacter, player.Character)
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	leave(false)
	watchViewport()
end)
]==]; table.insert(ARGS, 29)
FILES[30] = [==[-- The EVENTS dialog (phase 5q, brief 18 §5 item 19; README section 30), on each client, for every player: what the
-- server's event is doing, when the next event nights fall, and how this server stands.
-- The disc. EVENTS on the right edge, black glass with a ring, its word through HudText in the Secondary role at
-- LabelTextSize times the HUD scale (HudText.scale) as the other discs' (Primary while the panel is open). Its place is
-- ReplicatedStorage.DalbitPlayer.EdgeSlot's: EdgeSlot.place puts Kit.Events.EdgeSelf (Kit.Display.EdgeButtons'
-- Events, the top of the column) among the discs present by Kit.Display.EdgePresence (EdgeSlot.shown), at AnchorPoint
-- (1, 0.5), Position (1, -inset, 0.5, -rise) and the slot's size; re-placed on every rescale (the screen or the
-- viewport changing) and, through EdgeSlot.watch, whenever a disc comes or goes. EVENTS itself is always present. Its
-- ring (EventsRules.ring), in Kit.Display's ring roles: Lit while the panel is open; while an event is on (SkySync's
-- Event) Lit and breathing, its transparency easing from RingLitTransparency to PulseDepth and back over PulsePeriod on
-- a sine (a looping tween, so it never flickers), or Lit and still with the player's reduce motion on (Kit.Settings'
-- ReduceMotion attribute); Rest otherwise.
-- The panel. The disc toggles it (an edge disc's panel has no close key), and it is one of the edge panels of which
-- one is open at a time (EdgeSlot.panel, by Kit.Display.EdgeOpenAttribute): another disc's panel opening closes it. One
-- glass plate in the Panel plate role (HudText.plate: Glass, its GlassEdge line; CornerRadius), PanelWidth wide, its
-- right edge ButtonGap left of the disc and centred on it within the screen's margins (SettingsRules.panel, as the
-- settings panel's), scrolling when the screen is shorter than it; its scroll bar is drawn only then, so it never
-- stands as a second line inside the panel's right edge. In it, PanelPadding inside, sections apart by SectionGap with
-- an edge line across (the STAFF panel's rule): the title EVENTS; EVENT, its heading naming the state on its right (ON
-- or OFF), and while on STARTED BY (AUTOMATIC or STAFF) over when it ends (ENDS AT DAWN or UNTIL STAFF END IT, a value
-- alone on its row); SCHEDULE, its heading naming the cadence (EVERY 3 NIGHTS), then one row per event night (its
-- number, and TONIGHT, TOMORROW or IN n NIGHTS; EventsRules.schedule) once the night count has arrived; SERVER:
-- PLAYERS, TIME (from Lighting.ClockTime, which SkyCycle sets), WEATHER (CLEAR or RAIN by RainLevel) and CROWD
-- (Kit.Npc.Crowd's Level). Headings and the title Primary, a row's label Secondary, every value Primary (a heading's
-- on its right too). No label is made without words. Every text through HudText (LabelFont, capitals, a role and
-- size). While open it updates every Refresh seconds and at once when SkySync's Event, EventLocked or night count
-- changes.
-- The schedule is this server's own night count, which the server keeps by the sky's own dusks and publishes on
-- SkySync (Kit.Atmosphere.EventNights' CountAttribute, the nights the sky has entered, and DarkAttribute): "tonight" is
-- the night under way while dark, the next one by day (EventsRules.tonight), so a plain staff hold freezes the schedule,
-- a staff event's own hold runs it on the clock (the server counts the clock's nights beneath it), and a jump forward
-- through a dusk moves it on, as it does the event nights themselves.
-- Sizes are px at ReferenceHeight under a UIScale of the HUD scale (the viewport's height over ReferenceHeight, clamped
-- to MinScale..MaxScale).
-- Values: ReplicatedStorage.DalbitPlayer.Events (Kit.Events); the look: ReplicatedStorage.DalbitDisplay.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.EventsHud. Mirror of
-- studio/player/client/EventsHud.client.luau in the project folder.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local folder = script.Parent
local config = folder:WaitForChild("Events")
local display = ReplicatedStorage:WaitForChild("DalbitDisplay")
local skyFolder = ReplicatedStorage:WaitForChild("DalbitSky")
local sync = ReplicatedStorage:WaitForChild("SkySync")
local EventsRules = require(folder:WaitForChild("EventsRules"))
local EdgeSlot = require(folder:WaitForChild("EdgeSlot"))
local HudText = require(folder:WaitForChild("HudText"))
local SettingsRules = require(folder:WaitForChild("SettingsRules"))
local rainLevel = require(skyFolder:WaitForChild("RainLevel"))

local function cfg(name: string): any
	return config:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end
-- Kit.Events read by name: EventsRules' words and formats, and the spacing EdgeSlot (ScreenMargin, ButtonSize,
-- ButtonGap, RowGap) and SettingsRules read
local V = setmetatable({}, {
	__index = function(_, name)
		return cfg(name)
	end,
})

local EVENT, LOCK = cfg("EventAttribute"), cfg("LockAttribute")
local COUNT_ATTR, DARK = cfg("CountAttribute"), cfg("DarkAttribute")
local REDUCE = cfg("ReduceMotion")
local COUNT: number = cfg("ScheduleCount")
local EDGE: string, PRESENCE: string, SELF: string = look("EdgeButtons"), look("EdgePresence"), cfg("EdgeSelf")
local EDGE_OPEN: string = look("EdgeOpenAttribute")

-- ---------------------------------------------------------------- the look (Kit.Display)
local RING_WIDTH: number = look("RingWidth")
local ROUND = UDim.new(0.5, 0) -- a full round: the disc
local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local labelH: number = cfg("LabelHeight")

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "DalbitEvents"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge discs' GUIs
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- the EVENTS disc
local disc = HudText.new("TextButton") :: TextButton
disc.Name = "Disc"
disc.AnchorPoint = Vector2.new(1, 0.5)
disc.BackgroundColor3 = look("Glass")
disc.BackgroundTransparency = look("GlassTransparency")
disc.BorderSizePixel = 0
corner(disc, ROUND)
local discWord = HudText.new("TextLabel", disc, { text = cfg("ButtonText"), role = "Secondary", size = "Label" })
discWord.Size = UDim2.fromScale(1, 1)
local discRing = HudText.ring(disc, "Rest")
disc.Parent = gui

-- the panel beside it, at the HUD scale
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(cfg("PanelWidth"), 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.Visible = false
HudText.plate(panel, "Panel")
corner(panel, UDim.new(0, cfg("CornerRadius")))
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Size = UDim2.fromScale(1, 0)
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = 0 -- RingWidth only while the screen cuts the panel short (place)
list.ScrollBarImageColor3 = look("RingRest")
list.ScrollBarImageTransparency = look("RingRestTransparency")
list.Parent = panel
do
	local pad = Instance.new("UIPadding")
	local p = UDim.new(0, panelPad)
	pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
	pad.Parent = list
end
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Vertical
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- A section: its rows RowGap apart.
local function section(): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, rowGap)
	l.Parent = f
	f.Parent = list
	return f
end

-- The SectionGap between two sections, with an edge line across its middle.
local function rule()
	local g = Instance.new("Frame")
	g.BackgroundTransparency = 1
	g.Size = UDim2.new(1, 0, 0, sectionGap)
	g.LayoutOrder = nextOrder()
	g.Parent = list
	local r = Instance.new("Frame")
	r.AnchorPoint = Vector2.new(0, 0.5)
	r.Position = UDim2.fromScale(0, 0.5)
	r.Size = UDim2.new(1, 0, 0, RING_WIDTH)
	r.BackgroundColor3 = look("GlassEdge")
	r.BackgroundTransparency = look("GlassEdgeTransparency")
	r.BorderSizePixel = 0
	r.Parent = g
end

-- A row of `parent`, LabelHeight tall.
local function row(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, labelH)
	f.LayoutOrder = nextOrder()
	f.Parent = parent
	return f
end
-- A label across row `f`, aligned to its left or right side, at LabelTextSize in `role`, with `text`.
local function label(f: Frame, side: Enum.TextXAlignment, role: string, text: string): TextLabel
	local t = HudText.new("TextLabel", f, { text = text, size = "Label", role = role })
	t.Size = UDim2.fromScale(1, 1)
	t.TextXAlignment = side
	return t
end
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
-- a heading or a fact: its words at the left in `role`, and its value (Primary) at the right with `value`'s words
local function line(parent: Instance, text: string, role: string, value: string): (Frame, TextLabel)
	local f = row(parent)
	label(f, LEFT, role, text)
	return f, label(f, RIGHT, "Primary", value)
end

-- the title
label(row(list), LEFT, "Primary", cfg("Title"))

-- the EVENT, SCHEDULE and SERVER values as they stand now
local function status()
	return EventsRules.status(sync:GetAttribute(EVENT) == true, sync:GetAttribute(LOCK) == true, V)
end
local function scheduled(): { { night: string, when: string } }?
	local nightCount = sync:GetAttribute(COUNT_ATTR)
	if type(nightCount) ~= "number" then
		return nil
	end
	return EventsRules.schedule(nightCount, sync:GetAttribute(DARK) == true, cfg("Cadence"), COUNT, V)
end

-- EVENT: the state on the heading; STARTED BY over when it ends (a value alone on its row), both only while on
rule()
local eventBox = section()
local first = status()
-- while off, the two rows hold the event night's own words, hidden until an event is on (refresh)
local whileOn = EventsRules.status(true, true, V)
local _, eventState = line(eventBox, cfg("EventHeading"), "Primary", first.state)
local sourceRow, sourceValue = line(eventBox, cfg("SourceLabel"), "Secondary", first.source or whileOn.source)
local endsRow = row(eventBox)
local endsValue = label(endsRow, RIGHT, "Primary", first.ends or whileOn.ends)

-- SCHEDULE: the cadence on the heading; one row per event night, made with its words once the night count arrives
rule()
local scheduleBox = section()
line(scheduleBox, cfg("ScheduleHeading"), "Primary", string.format(cfg("Every"), cfg("Cadence")))
local nights, whens = {}, {}

-- SERVER: the players, the time, the weather and the crowd as they stand now
local function crowdLevel(): any -- Kit.Npc.Crowd's attribute (written by the server), nil while absent
	local f = ReplicatedStorage:FindFirstChild(cfg("CrowdFolder"))
	local c = f and f:FindFirstChild(cfg("CrowdName"))
	return c and c:GetAttribute(cfg("CrowdAttribute"))
end
local function players(): string
	return string.format(cfg("PlayersFormat"), #Players:GetPlayers())
end
local function clock(): string
	return EventsRules.clock(Lighting.ClockTime, V)
end
local function weather(): string
	return EventsRules.weather(rainLevel(sync, workspace:GetServerTimeNow()), V)
end
local function crowd(): string
	return EventsRules.crowd(crowdLevel(), cfg("CrowdLevels"), cfg("CrowdDefault"))
end
rule()
local serverBox = section()
label(row(serverBox), LEFT, "Primary", cfg("ServerHeading"))
local _, playersValue = line(serverBox, cfg("PlayersLabel"), "Secondary", players())
local _, timeValue = line(serverBox, cfg("TimeLabel"), "Secondary", clock())
local _, weatherValue = line(serverBox, cfg("WeatherLabel"), "Secondary", weather())
local _, crowdValue = line(serverBox, cfg("CrowdLabel"), "Secondary", crowd())

gui.Parent = player:WaitForChild("PlayerGui")

-- ---------------------------------------------------------------- the words

local function refresh()
	local now = status()
	HudText.text(eventState, now.state)
	sourceRow.Visible, endsRow.Visible = now.source ~= nil, now.ends ~= nil
	if now.source then
		HudText.text(sourceValue, now.source)
	end
	if now.ends then
		HudText.text(endsValue, now.ends)
	end
	local rows = scheduled()
	if rows then
		for i, r in rows do
			if nights[i] then
				HudText.text(nights[i], r.night)
				HudText.text(whens[i], r.when)
			else
				local f = row(scheduleBox)
				nights[i] = label(f, LEFT, "Secondary", r.night)
				whens[i] = label(f, RIGHT, "Primary", r.when)
			end
		end
	end
	HudText.text(playersValue, players())
	HudText.text(timeValue, clock())
	HudText.text(weatherValue, weather())
	HudText.text(crowdValue, crowd())
end
refresh()

-- ---------------------------------------------------------------- the ring
local open = false
local pulse: Tween? = nil
local ringShown: string? = nil
local BREATH = TweenInfo.new(cfg("PulsePeriod") / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)

-- the ring's state (EventsRules.ring): Rest and Lit are Kit.Display's ring roles; Pulse is Lit, breathing to
-- PulseDepth (Kit.Events' own depth, between the Lit and Rest roles' transparencies)
local function ring()
	local state = EventsRules.ring(open, sync:GetAttribute(EVENT) == true, player:GetAttribute(REDUCE) == true)
	if state == ringShown then
		return
	end
	ringShown = state
	if pulse then
		pulse:Cancel()
		pulse = nil
	end
	HudText.ringRole(discRing, if state == "Rest" then "Rest" else "Lit")
	if state == "Pulse" then
		pulse = TweenService:Create(discRing, BREATH, { Transparency = cfg("PulseDepth") })
		pulse:Play()
	end
end
ring()

-- ---------------------------------------------------------------- the layout
local function place()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(if camera then camera.ViewportSize.Y else cfg("ReferenceHeight"), V)
	local slot = EdgeSlot.place(EDGE, SELF, EdgeSlot.shown(player, PRESENCE), screen.Y, s, V)
	disc.Visible = slot ~= nil
	if not slot then
		return
	end
	disc.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	disc.Size = UDim2.fromOffset(slot.size, slot.size)
	HudText.scale(discWord, s)
	-- the list as tall as its content and its padding, at most the screen less its margins; the scroll bar only when
	-- that cuts it short
	local right, centre = screen.X - slot.inset, screen.Y / 2 - slot.rise
	local content = layout.AbsoluteContentSize.Y + 2 * panelPad * s
	local pRight, top, h, cut = SettingsRules.panel(right, centre, slot.size, content, screen.Y, s, V)
	panel.Position = UDim2.fromOffset(pRight, top)
	scale.Scale = s
	list.Size = UDim2.new(1, 0, 0, h / s)
	list.ScrollBarThickness = if cut then RING_WIDTH else 0
end
EdgeSlot.watch(player, PRESENCE, place)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(place)
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

-- ---------------------------------------------------------------- open and close
-- shows or hides the panel and lights the disc (EdgeSlot.panel calls it on each change of its state)
local function showPanel(on: boolean)
	open = on
	if on then
		refresh()
	end
	panel.Visible = on
	HudText.role(discWord, if on then "Primary" else "Secondary")
	ring()
end
-- the one edge panel open at a time (EdgeSlot.panel): the disc toggles it, another disc's panel closes it
local edge = EdgeSlot.panel(player, EDGE_OPEN, PRESENCE, SELF, showPanel)
disc.Activated:Connect(edge.toggle)

-- the event's state and the night count at once; the ring with the event and with reduce motion
for _, name in { EVENT, LOCK, COUNT_ATTR, DARK } do
	sync:GetAttributeChangedSignal(name):Connect(function()
		ring()
		if open then
			refresh()
		end
	end)
end
player:GetAttributeChangedSignal(REDUCE):Connect(ring)

-- the clock, the players, the weather and the crowd while open
task.spawn(function()
	while gui.Parent do
		task.wait(cfg("Refresh"))
		if open then
			refresh()
		end
	end
end)
]==]; table.insert(ARGS, 30)
FILES[31] = [==[-- Sprint on the local player's character: while LeftShift or RightShift is held, or the touch disc is on, the
-- Humanoid's WalkSpeed is the base times SprintScale (Kit.Player.SprintScale, published by the server script on
-- ReplicatedStorage.DalbitPlayer.Config). The base is the WalkSpeed the Humanoid has at spawn. It yields to other
-- systems: a Shift the chat or a TextBox took is ignored, sprint doesn't start (or ends) while seated, and the release
-- restores the base only if WalkSpeed is still the value sprint set, so a lift, seat or cutscene that set its own keeps
-- it. Bound again on each spawn; its connections last one character. NPCs are untouched: only the LocalPlayer's
-- character.
-- The touch disc (phase 5q, README section 29): on a touch screen whose last input was a touch, a disc in the house UI
-- kit's look (ReplicatedStorage.DalbitDisplay, Kit.Display: black glass, a ring lit while on, its word SprintLabel
-- through HudText, Primary while on and Secondary at rest)
-- stands SprintDiscGap of the jump button's size left of Roblox's jump button (PlayerGui.TouchGui's JumpButton),
-- centred on it, SprintDiscShare of its size across; with no jump button to measure, where Roblox's small-screen one
-- stands (SprintJumpSize, SprintJumpRight, SprintJumpBottom). A tap turns sprint on or off as a held Shift does, by
-- the same start and stop and the same seated rule; a respawn turns it off. Hidden on keyboards, mice and gamepads.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.Sprint. Mirror of
-- studio/player/client/Sprint.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local config = script.Parent:WaitForChild("Config")
local function cfg(name: string): any
	return config:GetAttribute(name)
end
local scale: number = cfg("SprintScale")

local KEYS = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift }
local TOUCH = "Touch" -- the touch disc's entry among the held keys while it is on
local toggleTouch: (() -> ())? = nil -- the bound character's toggle, nil between characters
local showTouch: (boolean) -> () -- lights the disc's ring (set below)

local connections = {}
local function unbind()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	toggleTouch = nil
	showTouch(false)
end

local function bind(character: Model)
	unbind()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local base = humanoid.WalkSpeed
	local sprinting: number? = nil -- the WalkSpeed sprint set, as the Humanoid reads it back; nil when not sprinting
	local down = {}

	local function start()
		-- only from the base: a WalkSpeed another system set isn't sprint's to scale
		if sprinting or humanoid.SeatPart or humanoid.WalkSpeed ~= base then
			return
		end
		humanoid.WalkSpeed = base * scale
		sprinting = humanoid.WalkSpeed
	end
	local function stop()
		if sprinting and humanoid.WalkSpeed == sprinting then
			humanoid.WalkSpeed = base
		end
		sprinting = nil
	end
	local function clear()
		table.clear(down)
		stop()
		showTouch(false)
	end
	toggleTouch = function()
		if down[TOUCH] then
			down[TOUCH] = nil
			if next(down) == nil then
				stop()
			end
		else
			down[TOUCH] = true
			start()
		end
		showTouch(down[TOUCH] == true)
	end

	table.insert(connections, UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and table.find(KEYS, input.KeyCode) then
			down[input.KeyCode] = true
			start()
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if down[input.KeyCode] then
			down[input.KeyCode] = nil
			if next(down) == nil then
				stop()
			end
		end
	end))
	table.insert(connections, UserInputService.WindowFocusReleased:Connect(clear))
	table.insert(connections, humanoid.Seated:Connect(function(active)
		if active then
			stop()
		elseif next(down) ~= nil then
			start()
		end
	end))
	table.insert(connections, humanoid.Died:Connect(clear))
end

-- ---------------------------------------------------------------- the touch disc
local look = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local HudText = require(script.Parent:WaitForChild("HudText"))
local function kit(name: string): any
	return look:GetAttribute(name)
end
local gui = Instance.new("ScreenGui")
gui.Name = "SprintTouch"
gui.ResetOnSpawn = false
gui.ScreenInsets = Enum.ScreenInsets.None -- screen px; the jump button is placed from AbsolutePositions
gui.Enabled = false
-- its word through HudText, scaled to the disc (sized from the jump button in screen px, not the spacing system)
local disc = HudText.new("TextButton", nil, { text = cfg("SprintLabel"), scaled = true })
disc.Name = "Sprint"
disc.AnchorPoint = Vector2.new(1, 0.5)
disc.BackgroundColor3 = kit("Glass")
disc.BackgroundTransparency = kit("GlassTransparency")
disc.BorderSizePixel = 0
local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(0.5, 0)
round.Parent = disc
local textPad = Instance.new("UIPadding") -- the word clear of the round edge
local inset = UDim.new(1 - cfg("SprintDiscShare"), 0)
textPad.PaddingLeft, textPad.PaddingRight, textPad.PaddingTop, textPad.PaddingBottom = inset, inset, inset, inset
textPad.Parent = disc
local ring = Instance.new("UIStroke")
ring.Thickness = kit("RingWidth")
ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
ring.Parent = disc
disc.Parent = gui
showTouch = function(on: boolean)
	ring.Color = if on then kit("RingLit") else kit("Ring")
	ring.Transparency = if on then 0 else kit("RingTransparency")
	HudText.role(disc, if on then "Primary" else "Secondary")
end
showTouch(false)
disc.Activated:Connect(function()
	if toggleTouch then
		toggleTouch()
	end
end)

-- the jump button, once the touch controls have made it
local function jumpButton(): GuiObject?
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local touch = playerGui and playerGui:FindFirstChild("TouchGui")
	local button = touch and touch:FindFirstChild("JumpButton", true)
	return if button and button:IsA("GuiObject") then button else nil
end

-- beside the jump button: left of it by SprintDiscGap of its size, centred on it
local watchedJump: GuiObject? = nil
local function place()
	local jump = jumpButton()
	local size, right, middle
	if jump then
		size = jump.AbsoluteSize.Y
		local at = jump.AbsolutePosition - gui.AbsolutePosition
		right, middle = at.X, at.Y + size / 2
		if jump ~= watchedJump then
			watchedJump = jump
			jump:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
			jump:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
		end
	else
		local screen = gui.AbsoluteSize
		size = cfg("SprintJumpSize")
		right = screen.X - cfg("SprintJumpRight") - size
		middle = screen.Y - cfg("SprintJumpBottom") - size / 2
	end
	local d = size * cfg("SprintDiscShare")
	disc.Size = UDim2.fromOffset(d, d)
	disc.Position = UDim2.fromOffset(right - size * cfg("SprintDiscGap"), middle)
end

-- shown on a touch screen while the last input is a touch
local function visible()
	local touching = UserInputService.TouchEnabled and UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	if touching then
		place()
	end
	gui.Enabled = touching
end
UserInputService.LastInputTypeChanged:Connect(visible)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(visible)
gui.Parent = player:WaitForChild("PlayerGui")
gui.Parent.DescendantAdded:Connect(function(inst)
	if inst.Name == "JumpButton" then
		visible()
	end
end)
visible()

player.CharacterAdded:Connect(bind)
player.CharacterRemoving:Connect(unbind)
if player.Character then
	task.spawn(bind, player.Character)
end
]==]; table.insert(ARGS, 31)
FILES[32] = [==[-- The player's settings panel (phase 5q, README section 29), on each client: a gear disc on the screen's right edge
-- opens a panel to its left: the heading SETTINGS, a slider per volume (MUSIC, AMBIENCE, EFFECTS: drag or tap anywhere
-- along it, by mouse or touch, snapping to Step; its LED fill and its percent, as "100%", show the value) and a chip
-- per switch (REDUCE MOTION, lit while on). The gear toggles the panel and its ring lights while it is open.
-- Place: the edge discs' form (ButtonSize), at its step among the right-edge discs this player has (Kit.Display.
-- EdgeButtons, the column centred on the edge's middle, the discs present by Kit.Display.EdgePresence; EdgeSlot.place):
-- first in the list, so lowest in the column, clear of the lift HUD on the left. The panel stands beside it, centred
-- on it inside the screen's margins, and scrolls when the screen is shorter than it, so on a phone every control stays
-- in reach. Everything at the house HUDs' scale (its share of
-- ReferenceHeight by the viewport's height).
-- Values and sizes: ReplicatedStorage.DalbitPlayer.Config.Settings (Kit.Settings.Client); the look:
-- ReplicatedStorage.DalbitDisplay (Kit.Display): black glass, LED type, flush buttons with thin rings, the active
-- option lit; every word through ReplicatedStorage.DalbitPlayer.HudText (LabelFont, capitals, a text role); the gear
-- a ring and its square-ended teeth (SettingsRules.gear). Spacing: Kit.Display's spacing system (copied into
-- Kit.Settings.Client).
-- State: the server sets the player attributes Prefix .. name once it has loaded them; until then the gear is in the
-- Secondary role and it doesn't open. Then a change applies here at once (the attribute set locally, which the Mixer, LiftClient,
-- ClubShake and ClubRig read) and goes to the server through the RemoteEvent Remote, at most once each ChangeGap
-- seconds per setting and always ending on the last value. The panel is the truth for its own settings from then
-- on: an attribute the server sets to an older value on its way to the latest is set back locally.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.Settings. Mirror of
-- studio/player/client/Settings.client.luau in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local folder = script.Parent
local SettingsRules = require(folder:WaitForChild("SettingsRules"))
local HudText = require(folder:WaitForChild("HudText"))
local EdgeSlot = require(folder:WaitForChild("EdgeSlot"))
local settings = folder:WaitForChild("Config"):WaitForChild("Settings")
local look = ReplicatedStorage:WaitForChild("DalbitDisplay") -- Kit.Display, the house UI kit
local function cfg(name: string): any
	return settings:GetAttribute(name)
end
local function kit(name: string): any
	return look:GetAttribute(name)
end
local P = setmetatable({}, { -- the sizes, read by name for SettingsRules' and EdgeSlot's layout
	__index = function(_, name)
		return cfg(name)
	end,
})

local player = Players.LocalPlayer
local rules = SettingsRules.fromConfig(cfg)
local PREFIX: string = cfg("Prefix")
local remote = folder:WaitForChild(cfg("Remote")) :: RemoteEvent
local gap: number = cfg("ChangeGap")

local glass, glassAlpha = kit("Glass"), kit("GlassTransparency")
local ringColor, ringAlpha, ringLit = kit("Ring"), kit("RingTransparency"), kit("RingLit")
local edgeColor, edgeAlpha = kit("GlassEdge"), kit("GlassEdgeTransparency")
local buttonColor, buttonAlpha = kit("Button"), kit("ButtonTransparency")
local stroke: number = kit("RingWidth")
local ROUND = UDim.new(0.5, 0) -- a full round: discs, pills and rails

local panelPad: number, sectionGap: number, rowGap: number = cfg("PanelPadding"), cfg("SectionGap"), cfg("RowGap")
local labelH: number = cfg("LabelHeight")
local chipH: number, chipPadX: number = cfg("ChipHeight"), cfg("ChipPaddingX")
local hitH: number, railH: number = cfg("SliderHitHeight"), cfg("RailHeight")


-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "DalbitSettings"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- the screen under the topbar, as the other edge discs' GUIs
gui.DisplayOrder = cfg("DisplayOrder")
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(inst: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = inst
end

local function line(inst: GuiObject, color: Color3, transparency: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = stroke
	s.Transparency = transparency
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

-- the gear disc: black glass, a ring, the gear (SettingsRules.gear) drawn ButtonSize across at the HUD scale (its own
-- UIScale, as the disc is placed in screen px), in the Secondary role until the server's values arrive, then Primary
local gear = HudText.new("TextButton", nil) :: TextButton
gear.Name = "Gear"
gear.AnchorPoint = Vector2.new(1, 0.5)
gear.BackgroundColor3 = glass
gear.BackgroundTransparency = glassAlpha
gear.BorderSizePixel = 0
corner(gear, ROUND)
local gearRing = line(gear, ringColor, ringAlpha)
gear.Parent = gui
local gearArt = Instance.new("Frame")
gearArt.AnchorPoint = Vector2.new(0.5, 0.5)
gearArt.Position = UDim2.fromScale(0.5, 0.5)
gearArt.Size = UDim2.fromOffset(cfg("ButtonSize"), cfg("ButtonSize"))
gearArt.BackgroundTransparency = 1
gearArt.Parent = gear
local gearScale = Instance.new("UIScale")
gearScale.Parent = gearArt
local gearParts = {} -- the gear's ring stroke and its teeth, recoloured by its role
do
	local weight: number = kit("GlyphWeight")
	local art = SettingsRules.gear(cfg("ButtonSize") * cfg("GearShare"), weight, cfg("GearTeeth"),
		weight * cfg("GearToothWidth"), cfg("GearToothShare"))
	local hub = Instance.new("Frame")
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromScale(0.5, 0.5)
	-- the stroke drawn on the border's middle: the frame's edge on the ring's middle
	hub.Size = UDim2.fromOffset(2 * art.ring, 2 * art.ring)
	hub.BackgroundTransparency = 1
	corner(hub, ROUND)
	local s = Instance.new("UIStroke")
	s.Thickness = weight
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = hub
	hub.Parent = gearArt
	table.insert(gearParts, s)
	for _, b in art.bars do
		local tooth = Instance.new("Frame")
		tooth.AnchorPoint = Vector2.new(0.5, 0.5)
		tooth.Position = UDim2.new(0.5, b.x, 0.5, b.y)
		tooth.Size = UDim2.fromOffset(b.length, b.width)
		tooth.Rotation = b.rotation
		tooth.BorderSizePixel = 0
		tooth.Parent = gearArt
		table.insert(gearParts, tooth)
	end
end
-- the gear in text role `role`'s colour and transparency (a glyph reads as text)
local function gearRole(role: string)
	local colour, alpha = kit("Text" .. role), kit("Text" .. role .. "Transparency")
	for _, part in gearParts do
		if part:IsA("UIStroke") then
			part.Color, part.Transparency = colour, alpha
		else
			part.BackgroundColor3, part.BackgroundTransparency = colour, alpha
		end
	end
end
gearRole("Secondary")

-- the panel, under the gear, at the HUD scale
local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Size = UDim2.fromOffset(cfg("PanelWidth"), 0)
panel.AutomaticSize = Enum.AutomaticSize.Y
panel.BackgroundColor3 = glass
panel.BackgroundTransparency = glassAlpha
panel.BorderSizePixel = 0
panel.Visible = false
corner(panel, UDim.new(0, cfg("CornerRadius")))
line(panel, edgeColor, edgeAlpha)
panel.Parent = gui
local scale = Instance.new("UIScale")
scale.Parent = panel

local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.Size = UDim2.fromScale(1, 0)
list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.ScrollingDirection = Enum.ScrollingDirection.Y
list.ScrollBarThickness = 0 -- place() shows it when the panel is cut short
list.ScrollBarImageColor3 = ringColor
list.ScrollBarImageTransparency = ringAlpha
list.Parent = panel
local pad = Instance.new("UIPadding")
local p = UDim.new(0, panelPad)
pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = p, p, p, p
pad.Parent = list
local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Vertical
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, sectionGap)
layout.Parent = list

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

local function section(): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.LayoutOrder = nextOrder()
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, rowGap)
	l.Parent = f
	f.Parent = list
	return f
end

local heading = HudText.new("TextLabel", list, { text = cfg("Title"), size = "Label" })
heading.Size = UDim2.new(1, 0, 0, labelH)
heading.TextXAlignment = Enum.TextXAlignment.Left
heading.LayoutOrder = nextOrder()

-- ---------------------------------------------------------------- the state
local want = {} -- a setting's value here: what the panel shows and the attribute holds
local ready = false -- the server's values have arrived
local shows = {} -- a setting's name -> its control's show(value)
local sentAt, trailing = {}, {} -- per setting: when it was last sent, and whether a send waits for the gap

local function send(name: string)
	if trailing[name] then
		return
	end
	local due = SettingsRules.wait(sentAt[name] or -math.huge, os.clock(), gap)
	if due == 0 then
		sentAt[name] = os.clock()
		remote:FireServer(name, want[name])
		return
	end
	trailing[name] = true
	task.delay(due, function()
		trailing[name] = false
		send(name)
	end)
end

-- a setting changes here: shown, applied locally at once, and sent
local function set(name: string, v: any)
	if not ready or want[name] == v then
		return
	end
	want[name] = v
	shows[name](v)
	player:SetAttribute(PREFIX .. name, v)
	send(name)
end

-- ---------------------------------------------------------------- the controls
local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

-- A volume: its label and percent over a glass rail with a ring and an LED fill, in a SliderHitHeight touch area.
local function slider(name: string)
	local box = section()
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, labelH)
	row.Parent = box
	-- the label at the left and the percent at the right, each across the row
	local l = HudText.new("TextLabel", row, { text = SettingsRules.label(name), size = "Label", role = "Secondary" })
	l.Size = UDim2.fromScale(1, 1)
	l.TextXAlignment = Enum.TextXAlignment.Left
	local readout = HudText.new("TextLabel", row, { size = "Label" })
	readout.Size = UDim2.fromScale(1, 1)
	readout.TextXAlignment = Enum.TextXAlignment.Right

	local track = HudText.new("TextButton", nil) :: TextButton
	track.BackgroundTransparency = 1
	track.Size = UDim2.new(1, 0, 0, hitH)
	track.LayoutOrder = 1
	track.Parent = box
	local rail = Instance.new("Frame")
	rail.AnchorPoint = Vector2.new(0, 0.5)
	rail.Position = UDim2.fromScale(0, 0.5)
	rail.Size = UDim2.new(1, 0, 0, railH)
	rail.BackgroundColor3 = buttonColor
	rail.BackgroundTransparency = buttonAlpha
	rail.BorderSizePixel = 0
	corner(rail, ROUND)
	line(rail, ringColor, ringAlpha)
	rail.Parent = track
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = kit("Led")
	fill.BorderSizePixel = 0
	corner(fill, ROUND)
	fill.Parent = rail

	shows[name] = function(v: number)
		fill.Size = UDim2.fromScale(SettingsRules.share(rules, v), 1)
		HudText.text(readout, string.format("%d%%", SettingsRules.percent(rules, v)))
	end

	local dragging: InputObject? = nil -- the touch or the mouse button dragging it
	local function dragTo(x: number)
		set(name, SettingsRules.fromPointer(rules, x, rail.AbsolutePosition.X, rail.AbsoluteSize.X))
	end
	track.InputBegan:Connect(function(input)
		if isPointer(input) then
			dragging = input
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input == dragging or (dragging.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement) then
			dragTo(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == dragging or (dragging and input.UserInputType == dragging.UserInputType
			and input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = nil
		end
	end)
end

-- A switch: a full-width pill chip with its label, lit (RingLit, Primary) while on, at rest (Ring, Secondary) while
-- off.
local function toggle(name: string)
	local box = section()
	local chip = HudText.new("TextButton", nil, { text = SettingsRules.label(name) }) :: TextButton
	chip.Size = UDim2.new(1, 0, 0, chipH)
	chip.BackgroundColor3 = buttonColor
	chip.BackgroundTransparency = buttonAlpha
	chip.BorderSizePixel = 0
	corner(chip, ROUND)
	local cpad = Instance.new("UIPadding")
	cpad.PaddingLeft, cpad.PaddingRight = UDim.new(0, chipPadX), UDim.new(0, chipPadX)
	cpad.Parent = chip
	local ring = line(chip, ringColor, ringAlpha)
	chip.Parent = box
	shows[name] = function(on: boolean)
		ring.Color = if on then ringLit else ringColor
		ring.Transparency = if on then 0 else ringAlpha
		HudText.role(chip, if on then "Primary" else "Secondary")
	end
	chip.Activated:Connect(function()
		set(name, not want[name])
	end)
end

for _, name in rules.order do
	want[name] = rules.defaults[name]
	if rules.kinds[name] == "number" then
		slider(name)
	else
		toggle(name)
	end
	shows[name](want[name])
end

-- ---------------------------------------------------------------- open and close
local function show(open: boolean)
	panel.Visible = open
	gearRing.Color = if open then ringLit else ringColor
	gearRing.Transparency = if open then 0 else ringAlpha
end
-- the one edge panel open at a time (EdgeSlot.panel): the gear toggles it, another disc's panel closes it
local edge = EdgeSlot.panel(player, kit("EdgeOpenAttribute"), kit("EdgePresence"), cfg("EdgeSelf"), show)
gear.Activated:Connect(function()
	if ready then
		edge.toggle()
	end
end)

-- ---------------------------------------------------------------- the layout
local EDGE: string, PRESENCE: string, SELF: string = kit("EdgeButtons"), kit("EdgePresence"), cfg("EdgeSelf")

local function place()
	local camera = workspace.CurrentCamera
	local screen = gui.AbsoluteSize
	local s = SettingsRules.scale(camera and camera.ViewportSize.Y or cfg("ReferenceHeight"), P)
	local slot = EdgeSlot.place(EDGE, SELF, EdgeSlot.shown(player, PRESENCE), screen.Y, s, P) :: EdgeSlot.Slot
	local right, centre, size = screen.X - slot.inset, screen.Y / 2 - slot.rise, slot.size
	gear.Position = UDim2.fromOffset(right, centre)
	gear.Size = UDim2.fromOffset(size, size)
	gearScale.Scale = s
	-- the list as tall as its content and its padding, at most the screen less its margins
	local content = layout.AbsoluteContentSize.Y + 2 * panelPad * s
	local pRight, top, h, cut = SettingsRules.panel(right, centre, size, content, screen.Y, s, P)
	panel.Position = UDim2.fromOffset(pRight, top)
	scale.Scale = s
	list.Size = UDim2.new(1, 0, 0, h / s)
	list.ScrollBarThickness = if cut then stroke else 0
end
EdgeSlot.watch(player, PRESENCE, place)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(place)
local function watchCamera()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	end
	place()
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchCamera)
watchCamera()

-- ---------------------------------------------------------------- the server's values
local function arrived(): boolean
	for name, kind in rules.kinds do
		if type(player:GetAttribute(PREFIX .. name)) ~= kind then
			return false
		end
	end
	return true
end

local function follow(name: string)
	local v = player:GetAttribute(PREFIX .. name)
	if not ready then
		if arrived() then
			ready = true
			for n in rules.kinds do
				want[n] = player:GetAttribute(PREFIX .. n)
				shows[n](want[n])
			end
			gearRole("Primary")
		end
	elseif v ~= want[name] then
		-- the server on its way to this panel's latest, or a stray: the panel's value stands
		player:SetAttribute(PREFIX .. name, want[name])
	end
end
for name in rules.kinds do
	player:GetAttributeChangedSignal(PREFIX .. name):Connect(function()
		follow(name)
	end)
end
for name in rules.kinds do
	follow(name)
end
]==]; table.insert(ARGS, 32)
FILES[33] = [==[-- The player's volumes (phase 5q, README section 29), on each client: every sound the player hears runs through its
-- group's local fader, set to the player's setting for that group (the attribute Prefix .. group, Setting_Music and so
-- on; the panel sets it locally at once and the server keeps it). The new audio API takes no SoundGroups, so the
-- groups are local AudioFaders at the end of each chain (MixerGraph): for every Wire into an AudioEmitter or an
-- AudioDeviceOutput, its source's group fader goes between them, made here, fed from the source by a local Wire, and
-- the Wire is re-pointed from it. A client's change to a replicated Wire stays on this client (properties replicate
-- from the server only) and holds until the server sets that property again, which nothing does after the build; a
-- model that streams out and in comes back as fresh Wires, taken here again as they arrive. The fader sits after
-- every server and room fader (Playlists sets each track's Volume on its player; MusicRooms, the walla, the rain and
-- the sizzle set theirs), so the mix's own values are never touched, and after the player, so ClubRig's analyzer,
-- wired off the set's player, follows the music at any volume.
-- The groups (Config.Settings, Kit.Settings): a player tagged MusicTag is MusicGroup; one in a model with a Humanoid (a
-- character's sounds, an NPC's footsteps) CharacterGroup; one whose asset has an attribute Asset<id> in
-- Settings.Groups that group (the playlists' tracks, and the effects: the sizzle, the kitchen, the lift dings, the
-- doors, the cars' hum and chime); anything else DefaultGroup (the walla, rain, wind, the street, the garden, the
-- taxis). Chains that start elsewhere (voice chat's microphones, the listener) are left alone. Every legacy Sound
-- (the classic character sounds) with no SoundGroup goes in a local SoundGroup at LegacyGroup's volume.
-- It follows Workspace and SoundService as instances arrive (streamed carriers, the clients' own taxis, street cars and
-- NPC footsteps), and a Wire whose ends change. Nothing it makes or sets replicates.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.Mixer. Mirror of
-- studio/player/client/Mixer.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local folder = script.Parent
local MixerGraph = require(folder:WaitForChild("MixerGraph"))
local SettingsRules = require(folder:WaitForChild("SettingsRules"))
local settings = folder:WaitForChild("Config"):WaitForChild("Settings")
local groups = settings:WaitForChild("Groups")
local function cfg(name: string): any
	return settings:GetAttribute(name)
end

local player = Players.LocalPlayer
local rules = SettingsRules.fromConfig(cfg)
local PREFIX: string = cfg("Prefix")
local MAP = {
	MusicGroup = cfg("MusicGroup"),
	CharacterGroup = cfg("CharacterGroup"),
	DefaultGroup = cfg("DefaultGroup"),
}
local MUSIC_TAG: string = cfg("MusicTag")
local LEGACY: string = cfg("LegacyGroup")

local OUTPUTS = { AudioEmitter = true, AudioDeviceOutput = true }
local SOURCES = { AudioListener = true, AudioDeviceInput = true } -- chains that start elsewhere than a player

-- in a model with a Humanoid, at any depth: a character's or an NPC's
local function inCharacter(inst: Instance): boolean
	local m = inst:FindFirstAncestorWhichIsA("Model")
	while m do
		if m:FindFirstChildOfClass("Humanoid") then
			return true
		end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return false
end

local graph = MixerGraph.new({
	kind = function(inst: Instance): string
		local class = inst.ClassName
		if class == "AudioPlayer" then
			return "player"
		elseif OUTPUTS[class] then
			return "output"
		elseif not SOURCES[class] and string.sub(class, 1, #"Audio") == "Audio" then
			return "node"
		end
		return "other"
	end,
	source = function(w: Wire): Instance?
		return w.SourceInstance
	end,
	target = function(w: Wire): Instance?
		return w.TargetInstance
	end,
	setSource = function(w: Wire, inst: Instance)
		w.SourceInstance = inst
	end,
	classify = function(p: AudioPlayer): string
		local id = string.match(p.Asset, "^rbxassetid://(%d+)$")
		return MixerGraph.classify({
			tagged = CollectionService:HasTag(p, MUSIC_TAG),
			character = inCharacter(p),
			assetGroup = id and groups:GetAttribute("Asset" .. id),
		}, MAP)
	end,
	fader = function(source: Instance, group: string)
		local f = Instance.new("AudioFader")
		f.Name = "Mixer" .. group
		f.Parent = source
		local w = Instance.new("Wire")
		w.SourceInstance = source
		w.TargetInstance = f
		w.Parent = f
		return f, w
	end,
	volume = function(f: AudioFader, v: number)
		f.Volume = v
	end,
})

-- the legacy Sounds' group
local legacy = Instance.new("SoundGroup")
legacy.Name = "Mixer" .. LEGACY
legacy.Parent = SoundService

-- waiting Wires are tried again once, after the arrivals of the moment
local retryDue = false
local function retrySoon()
	if not retryDue then
		retryDue = true
		task.defer(function()
			retryDue = false
			graph:retry()
		end)
	end
end

local watched = setmetatable({}, { __mode = "k" }) -- Wires whose ends are followed
local function consider(w: Wire)
	graph:consider(w)
	retrySoon()
end

local function take(inst: Instance)
	local class = inst.ClassName
	if class == "Wire" then
		local w = inst :: Wire
		if not watched[w] then
			watched[w] = true
			w:GetPropertyChangedSignal("SourceInstance"):Connect(function()
				consider(w)
			end)
			w:GetPropertyChangedSignal("TargetInstance"):Connect(function()
				consider(w)
			end)
		end
		consider(w)
	elseif class == "Sound" then
		local s = inst :: Sound
		if not s.SoundGroup then
			s.SoundGroup = legacy
		end
	end
end

-- the group volumes: the player's settings, the defaults until they arrive
local function apply(name: string)
	local v = player:GetAttribute(PREFIX .. name)
	if type(v) ~= "number" then
		v = rules.defaults[name]
	end
	graph:setVolume(name, v)
	if name == LEGACY then
		legacy.Volume = v
	end
end
for name, kind in rules.kinds do
	if kind == "number" then
		player:GetAttributeChangedSignal(PREFIX .. name):Connect(function()
			apply(name)
		end)
		apply(name)
	end
end

for _, root in { workspace, SoundService } do
	root.DescendantAdded:Connect(take)
	for _, inst in root:GetDescendants() do
		take(inst)
	end
end
]==]; table.insert(ARGS, 33)
FILES[34] = [==[-- The emote wheel (phase 5q): a radial menu of the non-dance emotes, the 6a gestures a player can use and Roblox's
-- default ones, opened by a small on-screen button (touch, mouse) or Kit.Emotes.Key and drawn from the values
-- ServerScriptService.DalbitPlayer.Emotes publishes on ReplicatedStorage.DalbitPlayer.Emotes (Kit.Emotes: the List and
-- Groups as JSON; only the List's entries on a Groups page). Every dance, the paired Jumpstyle and the glowsticks are
-- the DANCE panel's (DanceHud), not the wheel's (brief 18 item 34).
-- Wheel. A black glass disc, centred, with a hub and a ring of slice chips round it, in the lift HUD's design language:
-- every colour, transparency, font and line width is an attribute of ReplicatedStorage.DalbitDisplay (Kit.Display).
-- The glass and its edge are Glass and GlassEdge; a chip is a flush Button with a Ring; its English name goes through
-- HudText (studio/player/client/HudText.luau: LabelFont, capitals), in the Secondary role while unlit; the slice the
-- pointer is on, and the emote playing, are ringed in RingLit with their name in the Primary role. One group of at most
-- MaxSlices slices shows at a time; the hub, which shows the group's name and its place in the order (Primary), steps
-- to the next. A press or tap anywhere in a
-- slice's wedge (studio/player/Wheel.luau picks it by angle) plays that emote and closes the wheel; pressing the one
-- playing stops it; a press outside the wheel, the button or the key again closes it. Hover lights a slice under the
-- mouse. Gamepads reach the button and the hub through Roblox's GUI selection.
-- Button. A black glass disc at the right edge, at its place in Kit.Display.EdgeButtons among the discs the player has
-- (EdgeSlot: above SETTINGS, STAFF when present, and DANCE), sized and scaled with the viewport as the dance HUD's, its word at
-- the spacing system's LabelTextSize as the other discs' are; lit while the wheel is open.
-- Playing. On the local character's Animator, so it replicates as the player's own: a custom emote (a Kit.Npc.Anim id)
-- or a default one (an Animation under the Animate script's StringValue of its name, one picked when it has several;
-- skipped when there is none) is loaded once and played at Priority, looped as the List says, so every emote ends the
-- same way (Humanoid:PlayEmote only knows the HumanoidDescription's emotes, so the default ones are not played by it).
-- One emote at a time. It ends when the character's
-- flat root speed is over StopSpeed, when its Humanoid enters a StopStates state, when it finishes, or at respawn.
-- Script (RunContext Client) at ReplicatedStorage.DalbitPlayer.EmoteWheel. Mirror of studio/player/client/EmoteWheel.client.luau
-- in the project folder.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local folder = script.Parent
local emotes = folder:WaitForChild("Emotes")
local display = ReplicatedStorage:WaitForChild("DalbitDisplay")
local Wheel = require(folder:WaitForChild("Wheel"))
local EdgeSlot = require(folder:WaitForChild("EdgeSlot"))
local HudText = require(folder:WaitForChild("HudText"))
local EmotePages = require(folder:WaitForChild("EmotePages"))

local function cfg(name: string): any
	return emotes:GetAttribute(name)
end
local function look(name: string): any
	return display:GetAttribute(name)
end

-- ---------------------------------------------------------------- the pages
-- one page per group that has slices, in the Groups' order (the DANCE panel's tabs are not pages: EmotePages)
local pages = {}
for _, page in EmotePages.split(HttpService:JSONDecode(cfg("List")), HttpService:JSONDecode(cfg("Groups"))) do
	if #page.slices > 0 then
		table.insert(pages, page)
	end
end
if #pages == 0 then
	return
end

-- ---------------------------------------------------------------- the look (Kit.Display)
local LABEL_PAD = cfg("LabelPad")

local function round(inst: Instance)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = inst
end

-- a text line through HudText (`opts` its HudText.new options), placed in shares of its parent
local function text(parent: Instance, y: number, h: number, x: number, w: number, opts: { [string]: any }): TextLabel
	local t = HudText.new("TextLabel", nil, opts)
	t.Position = UDim2.fromScale(x, y)
	t.Size = UDim2.fromScale(w, h)
	t.Parent = parent
	return t
end

-- A round chip in the shared look: a disc of the given face (a class: a TextButton takes presses, a Frame lets them
-- through to the wheel), a ring in the Rest ring role, and its one name line, LabelShare of its height, starting top of
-- its height, scaled to that line unless `size` names a HudText size. lit() switches the ring to Lit.
type Chip = { disc: GuiObject, ring: UIStroke, texts: { TextLabel } }
local function chip(class: string, face: Color3, faceTransparency: number, top: number, size: string?): Chip
	local disc = if class == "TextButton" then HudText.new("TextButton") else Instance.new(class)
	disc.BackgroundColor3 = face
	disc.BackgroundTransparency = faceTransparency
	disc.BorderSizePixel = 0
	round(disc)
	local opts = if size then { size = size } else { scaled = true }
	local name = text(disc, top, cfg("LabelShare"), LABEL_PAD, 1 - 2 * LABEL_PAD, opts)
	return { disc = disc, ring = HudText.ring(disc, "Rest"), texts = { name } }
end

local function setName(c: Chip, name: string)
	HudText.text(c.texts[1], name)
end

local function lit(c: Chip, on: boolean)
	HudText.ringRole(c.ring, if on then "Lit" else "Rest")
	for _, t in c.texts do
		HudText.role(t, if on then "Primary" else "Secondary")
	end
end

-- ---------------------------------------------------------------- the GUI
local gui = Instance.new("ScreenGui")
gui.Name = "EmoteWheel"
gui.ResetOnSpawn = false
gui.DisplayOrder = cfg("DisplayOrder")
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

-- a full-screen sheet under the wheel: it takes the pointer's hover, press and tap, and a press outside the wheel
local sheet = HudText.new("TextButton")
sheet.Name = "Sheet"
sheet.Size = UDim2.fromScale(1, 1)
sheet.BackgroundTransparency = 1
sheet.Visible = false
sheet.ZIndex = 1
sheet.Parent = gui

-- the wheel's disc: square, WheelHeight of the screen's height each way
local disc = Instance.new("Frame")
disc.Name = "Wheel"
disc.AnchorPoint = Vector2.new(0.5, 0.5)
disc.Position = UDim2.fromScale(0.5, 0.5)
disc.SizeConstraint = Enum.SizeConstraint.RelativeYY
disc.Size = UDim2.fromScale(cfg("WheelHeight"), cfg("WheelHeight"))
HudText.plate(disc, "Panel")
disc.Visible = false
disc.ZIndex = 2
round(disc)
disc.Parent = gui

local function place(c: Chip, share: number, dx: number, dy: number, ring: number)
	c.disc.AnchorPoint = Vector2.new(0.5, 0.5)
	c.disc.Position = UDim2.fromScale(0.5 + ring * dx, 0.5 + ring * dy)
	c.disc.Size = UDim2.fromScale(share, share)
	c.disc.Parent = disc
end

-- a lone name line is centred in its chip
local CENTRED = (1 - cfg("LabelShare")) / 2

local chips: { Chip } = {}
for i = 1, cfg("MaxSlices") do
	local c = chip("Frame", look("Button"), look("ButtonTransparency"), CENTRED)
	c.disc.ZIndex = 2
	lit(c, false)
	chips[i] = c
end

-- the hub: the group's name over its place in the order, the two lines centred together
local hubTop = (1 - cfg("LabelShare") - cfg("HubPageGap") - cfg("HubPageShare")) / 2
local hub = chip("TextButton", look("Button"), look("ButtonTransparency"), hubTop)
hub.disc.Name = "Hub"
hub.disc.ZIndex = 3
local hubPage = text(
	hub.disc,
	hubTop + cfg("LabelShare") + cfg("HubPageGap"),
	cfg("HubPageShare"),
	cfg("HubPagePad"),
	1 - 2 * cfg("HubPagePad"),
	{ scaled = true }
)
place(hub, cfg("HubShare"), 0, 0, 0)
lit(hub, false)

-- the on-screen button
local button = chip("TextButton", look("Glass"), look("GlassTransparency"), CENTRED, "Label")
button.disc.Name = "Button"
button.disc.AnchorPoint = Vector2.new(1, 0.5)
button.disc.ZIndex = 3
setName(button, cfg("ButtonLabel"))
lit(button, false)
button.disc.Parent = gui

-- the button's place among the right-edge discs: EdgeSlot puts it at its position in Kit.Display.EdgeButtons among the
-- discs present (Kit.Display.EdgePresence), on the screen under the topbar's inset at the HUD scale, its word at
-- LabelTextSize at that scale (the other discs' UIScale); re-placed when a disc comes or goes and when the viewport
-- does
local EDGE, PRESENCE, SELF = look("EdgeButtons"), look("EdgePresence"), cfg("EdgeSelf")
local SPACING = {
	ScreenMargin = cfg("ScreenMargin"),
	ButtonSize = cfg("ButtonSize"),
	ButtonGap = cfg("ButtonGap"),
	RowGap = cfg("RowGap"),
}
local function rescale()
	local camera = workspace.CurrentCamera
	local viewH = if camera then camera.ViewportSize.Y else cfg("ReferenceHeight")
	local s = math.clamp(viewH / cfg("ReferenceHeight"), cfg("MinScale"), cfg("MaxScale"))
	local slot = EdgeSlot.place(EDGE, SELF, EdgeSlot.shown(player, PRESENCE), gui.AbsoluteSize.Y, s, SPACING)
	button.disc.Visible = slot ~= nil
	if slot then
		button.disc.Size = UDim2.fromOffset(slot.size, slot.size)
		button.disc.Position = UDim2.new(1, -slot.inset, 0.5, -slot.rise)
	end
	HudText.scale(button.texts[1], s)
end
EdgeSlot.watch(player, PRESENCE, rescale)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

gui.Parent = player:WaitForChild("PlayerGui")
rescale() -- the screen height is known once the gui is parented

-- ---------------------------------------------------------------- playing
local PRIORITY = Enum.AnimationPriority[cfg("Priority")]
local FADE = cfg("FadeTime")
local STOP_SPEED = cfg("StopSpeed")
local STOP_STATES = {}
for _, name in string.split(cfg("StopStates"), ",") do
	STOP_STATES[Enum.HumanoidStateType[name]] = true
end

local pageIndex = 1
local page = pages[1]
local hovered: number? = nil
local playing = nil -- the slice playing, or nil
local current: AnimationTrack? = nil -- its track
local humanoid: Humanoid? = nil
local animator: Animator? = nil
local root: BasePart? = nil
local tracks: { [string]: AnimationTrack } = {} -- the emotes loaded on this character, by AnimationId
local connections = {}

local function refresh()
	for i, c in chips do
		local slice = page.slices[i]
		lit(c, slice ~= nil and (i == hovered or slice == playing))
	end
end

-- ends the emote
local function stopEmote()
	local track = current
	current, playing = nil, nil
	if track then
		track:Stop(FADE)
	end
	refresh()
end

-- the Animation a slice plays: a custom emote's (a Kit.Npc.Anim id), or a default emote's, one of the Animation
-- children of the StringValue named for it in the character's Animate script (none, or no Animate script: nil)
local function animationOf(slice, character: Model): Animation?
	if slice.id then
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. slice.id
		return animation
	end
	local animate = character:FindFirstChild("Animate")
	local entry = animate and animate:FindFirstChild(slice.emote)
	local options = {}
	if entry then
		for _, child in entry:GetChildren() do
			if child:IsA("Animation") then
				table.insert(options, child)
			end
		end
	end
	return options[math.random(#options)]
end

-- the track a slice plays on, loaded on first use (once per animation id) and looped as the List says
local function trackOf(slice, character: Model, loader: Animator): AnimationTrack?
	local animation = animationOf(slice, character)
	if not animation then
		return nil
	end
	local track = tracks[animation.AnimationId]
	if not track then
		track = loader:LoadAnimation(animation)
		track.Priority = PRIORITY
		tracks[animation.AnimationId] = track
	end
	track.Looped = slice.loop
	return track
end

local latest = nil -- the newest play call's token: an older call that yielded (LoadAnimation) in between gives up

-- plays a slice
local function play(slice)
	stopEmote()
	local who, loader = humanoid, animator
	local character = who and who.Parent
	-- no emote while seated, jumping, falling or dead: the states that end one
	if not who or not loader or not character or STOP_STATES[who:GetState()] then
		return
	end
	local token = {}
	latest = token
	local track = trackOf(slice, character, loader)
	if not track or latest ~= token or humanoid ~= who then
		return
	end
	track:Play(FADE)
	current, playing = track, slice
	track.Stopped:Once(function()
		if current == track then
			stopEmote()
		end
	end)
	refresh()
end

local function unbind()
	latest = nil
	stopEmote()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	table.clear(tracks)
	humanoid, animator, root = nil, nil, nil
end

local function bind(character: Model)
	unbind()
	local who = character:WaitForChild("Humanoid") :: Humanoid
	animator = who:WaitForChild("Animator") :: Animator
	root = character:WaitForChild("HumanoidRootPart") :: BasePart
	humanoid = who
	table.insert(connections, who.StateChanged:Connect(function(_, state)
		if STOP_STATES[state] then
			stopEmote()
		end
	end))
	table.insert(connections, RunService.Heartbeat:Connect(function()
		local part = root
		if current and part then
			local v = part.AssemblyLinearVelocity
			if Vector2.new(v.X, v.Z).Magnitude > STOP_SPEED then
				stopEmote()
			end
		end
	end))
end

-- ---------------------------------------------------------------- the wheel
local function showPage()
	page = pages[pageIndex]
	local n = #page.slices
	setName(hub, page.group.name)
	HudText.text(hubPage, pageIndex .. "/" .. #pages)
	for i, c in chips do
		local slice = page.slices[i]
		c.disc.Visible = slice ~= nil
		if slice then
			local dx, dy = Wheel.direction(i, n)
			place(c, cfg("ChipShare"), dx, dy, cfg("RingShare"))
			setName(c, slice.name)
		end
	end
	hovered = nil
	refresh()
end

local function setOpen(open: boolean)
	sheet.Visible = open
	disc.Visible = open
	lit(button, open)
	if open then
		showPage()
	end
end
-- the one edge panel open at a time (EdgeSlot.panel): the button and the key toggle the wheel, another disc's panel
-- closes it
local edge = EdgeSlot.panel(player, look("EdgeOpenAttribute"), PRESENCE, SELF, setOpen)

-- whether a pointer position (screen pixels, the GUI's own space) is on the round hub, or in the open button's rectangle
local function onHub(position: Vector3): boolean
	local d = hub.disc
	local centre = d.AbsolutePosition + d.AbsoluteSize / 2
	return (Vector2.new(position.X, position.Y) - centre).Magnitude <= d.AbsoluteSize.X / 2
end

local function onButton(position: Vector3): boolean
	local d = button.disc
	local at, size = d.AbsolutePosition, d.AbsoluteSize
	return position.X >= at.X and position.X <= at.X + size.X and position.Y >= at.Y and position.Y <= at.Y + size.Y
end

-- the slice under a pointer position, in screen pixels (the GUI's own space, below the topbar's inset)
local function sliceAt(position: Vector3): number?
	local size = disc.AbsoluteSize.X
	local centre = disc.AbsolutePosition + disc.AbsoluteSize / 2
	local offset = (Vector2.new(position.X, position.Y) - centre) / size
	return Wheel.index(offset.X, offset.Y, #page.slices, cfg("HubShare") / 2, 0.5)
end

sheet.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local i = sliceAt(input.Position)
		if i ~= hovered then
			hovered = i
			refresh()
		end
	end
end)
-- a press on the sheet is outside the hub (the hub takes its own): a slice's wedge plays it, anywhere else closes
sheet.InputBegan:Connect(function(input)
	local kind = input.UserInputType
	if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
		return
	end
	-- the hub and the open button take their own presses (a page step; a toggle): the sheet, behind them, leaves them be
	if onHub(input.Position) or onButton(input.Position) then
		return
	end
	local i = sliceAt(input.Position)
	local slice = i and page.slices[i]
	edge.close()
	if slice then
		if slice == playing then
			stopEmote()
		else
			task.spawn(play, slice)
		end
	end
end)

local hubButton, openButton = hub.disc :: TextButton, button.disc :: TextButton
hubButton.Activated:Connect(function()
	pageIndex = pageIndex % #pages + 1
	showPage()
end)
-- over the hub the sheet gets no hover, so the hub clears the slice and lights itself
hubButton.MouseEnter:Connect(function()
	hovered = nil
	refresh()
	lit(hub, true)
end)
hubButton.MouseLeave:Connect(function()
	lit(hub, false)
end)
openButton.Activated:Connect(edge.toggle)

local KEY = Enum.KeyCode[cfg("Key")]
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == KEY then
		edge.toggle()
	end
end)

player.CharacterAdded:Connect(bind)
player.CharacterRemoving:Connect(function()
	unbind()
	edge.close()
end)
if player.Character then
	task.spawn(bind, player.Character)
end
]==]; table.insert(ARGS, 34)
-- Offline check that the E3 transformation and E9 inverse are exact on the repo's client scripts. tests/run_patch.sh
-- prepends FILES and ARGS (the scripts' sources) and runs this under luau.
local BEGIN, FINISH = "-- ARRIVALLAG BEGIN (temporary)\n", "-- ARRIVALLAG END\n"
local PROLOGUE = BEGIN .. "local p = 1\n" .. FINISH
local EPILOGUE = "\n-- ARRIVALLAG TAIL\nif __AL then __AL.loaded(script) end\n"
local function esc(s)
	return (string.gsub(s, "%p", "%%%0"))
end
local ORIGINAL_RS, SUBSTITUTE = 'game:GetService("RunService")', "__ALRS"
local function patch(src)
	local body, count = string.gsub(src, esc(ORIGINAL_RS), SUBSTITUTE)
	return PROLOGUE .. body .. EPILOGUE, count
end
local function restore(src)
	local a, b = string.find(src, esc(BEGIN) .. ".-" .. esc(FINISH))
	local tail = string.find(src, EPILOGUE, 1, true)
	assert(a == 1 and tail, "markers")
	local body = string.sub(src, b + 1, tail - 1)
	return (string.gsub(body, "__ALRS", 'game:GetService("RunService")'))
end
local ok, bad = 0, 0
for _, i in ARGS do
	local src = FILES[i]
	local p = patch(src)
	if restore(p) == src then
		ok += 1
	else
		bad += 1
		print("MISMATCH", i)
	end
end
print("roundtrip ok", ok, "bad", bad)
