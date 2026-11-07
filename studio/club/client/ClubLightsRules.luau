--!strict
-- ECLIPSE's LIGHTS cues (README "ECLIPSE LIGHTS", b4 features design item 1): the pure half, so ClubLightsRig shows the
-- cue ClubLights publishes on each client and the offline test (studio/club/tests/clublights.luau) drives it. Values in,
-- a cue name out: two clocks come in, server time (now and the cue's At and Until) for the fixed lengths and the
-- give-up, and track time (the set's TimePosition, its cue map's drop times, CueLead) for BLACKOUT DROP's end.
--   ClubLightsRules.newLatch() -> Latch
--       what one client has settled about the cue it shows: its At, BLACKOUT DROP's drop (and the track it is in) and
--       whether it has handed the rig back, LASER SWEEP's end; made again for each new At
--   ClubLightsRules.nextDrop(cues, pos, lead, margin) -> number?
--       the first drop cue whose lead (lead + margin before it) is still ahead of pos, or nil: a drop already inside
--       its lead is left to the music, and BLACKOUT DROP waits for the one after it
--   ClubLightsRules.sweepEnd(at, untilAt, bpm, barBeats, cfg) -> number
--       LASER SWEEP's end: cfg.SweepBars bars of barBeats at the track's bpm after at, else (no tempo) untilAt
--   ClubLightsRules.step(latch, cue, now, track, cfg) -> (rigCue, kind)
--       this frame: the rig's Cue to show (ClubLightsNames.RigCue: Music while no cue needs another) and the LIGHTS
--       kind running (nil once it is over, or for AUTO, CONFETTI, FOG BLAST or no cue). BLACKOUT DROP: Off from its At
--       until track pos reaches its drop's time less lead and
--       cfg.DropMargin (the drop then fires everything at once under Music), or its Until with no drop (the give-up);
--       a new track settles its drop again; once handed back it stays handed back. STROBE BURST: Strobe until Until.
--       LASER SWEEP: Music, to sweepEnd.
--   ClubLightsRules.confetti(seen, at, now, cfg) -> boolean
--       whether to fire CONFETTI's burst for ConfettiAt `at` (its own channel, beside the running cue): a new at (not
--       `seen`, the last one this client took) within cfg.ConfettiWindow after it
--   ClubLightsRules.fog(at, now, cfg) -> number?
--       FOG BLAST's puff for FogAt `at` (its own channel, beside the running cue): the seconds left while now is before
--       at + cfg.FogSeconds, else nil (no FogAt, or the puff over); a later FogAt starts the puff again from it
-- Flashes: STROBE BURST is ClubRig's own Strobe cue, which keeps the flash cap (Kit.Detail.FLASH_CAP_RATE) and shows
-- reduce motion's steady glow instead; BLACKOUT DROP's drop is ClubRig's own drop. Nothing here flashes.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubLightsRules. Mirror of studio/club/client/ClubLightsRules.luau in
-- the project folder.
local ClubCues = require("./ClubCues")
local ClubLightsNames = require("./ClubLightsNames")
local ClubLightsConfig = require("./ClubLightsConfig")

local K = ClubLightsNames.Kind
local CUE = ClubLightsNames.RigCue
local SECONDS_PER_MINUTE = 60

type Config = ClubLightsConfig.Config

-- the cue ClubLights publishes (ClubLightsNames.Attr), as read: nil where an attribute is unset
export type Published = { kind: string?, at: number?, untilAt: number? }
-- the set's track now: its key, TimePosition, cue map's cues, CueLead, tempo (BPM, nil without one) and bar
export type Track = { key: string?, pos: number, cues: { ClubCues.Cue }, lead: number, bpm: number?, barBeats: number }
export type Latch = { at: number?, track: string?, drop: number?, done: boolean, ends: number? }

local ClubLightsRules = {}

function ClubLightsRules.newLatch(): Latch
	return { at = nil, track = nil, drop = nil, done = false, ends = nil }
end

function ClubLightsRules.nextDrop(cues: { ClubCues.Cue }, pos: number, lead: number, margin: number): number?
	for _, c in cues do
		if c.kind == ClubCues.KIND.drop and c.t - lead - margin > pos then
			return c.t
		end
	end
	return nil
end

function ClubLightsRules.sweepEnd(at: number, untilAt: number, bpm: number?, barBeats: number, cfg: Config): number
	if bpm ~= nil and bpm > 0 then
		return at + cfg.SweepBars * barBeats * SECONDS_PER_MINUTE / bpm
	end
	return untilAt
end

-- BLACKOUT DROP this frame: whether the rig stays dark
local function blackout(l: Latch, untilAt: number, now: number, track: Track?, cfg: Config): boolean
	if l.done or now >= untilAt then
		l.done = true
		return false
	end
	if track ~= nil and (l.drop == nil or l.track ~= track.key) then
		l.track = track.key
		l.drop = ClubLightsRules.nextDrop(track.cues, track.pos, track.lead, cfg.DropMargin)
	end
	local drop = l.drop
	if track ~= nil and drop ~= nil and track.pos >= drop - track.lead - cfg.DropMargin then
		l.done = true
		return false
	end
	return true
end

-- a kind's rig cue and whether it runs, this frame, past its first
local function running(
	l: Latch,
	kind: string,
	at: number,
	untilAt: number,
	now: number,
	track: Track?,
	cfg: Config
): (string, boolean)
	if kind == K.Blackout then
		local dark = blackout(l, untilAt, now, track, cfg)
		return if dark then CUE.Off else CUE.Music, dark
	elseif kind == K.Sweep then
		local settled = l.ends
		local ends = if settled ~= nil
			then settled
			else ClubLightsRules.sweepEnd(
				at,
				untilAt,
				if track ~= nil then track.bpm else nil,
				if track ~= nil then track.barBeats else 0,
				cfg
			)
		l.ends = ends
		return CUE.Music, now < ends
	elseif kind == K.Strobe then
		local on = now < untilAt
		return if on then CUE.Strobe else CUE.Music, on
	end
	return CUE.Music, false
end

function ClubLightsRules.step(l: Latch, p: Published, now: number, track: Track?, cfg: Config): (string, string?)
	local kind, at, untilAt = p.kind, p.at, p.untilAt
	if kind == nil or at == nil or untilAt == nil or kind == K.Auto then
		l.at, l.track, l.drop, l.done, l.ends = nil, nil, nil, false, nil
		return CUE.Music, nil
	end
	if at ~= l.at then
		l.at, l.track, l.drop, l.done, l.ends = at, nil, nil, false, nil
	end
	local cue, on = running(l, kind, at, untilAt, now, track, cfg)
	return cue, if on then kind else nil
end

function ClubLightsRules.confetti(seen: number?, at: number?, now: number, cfg: Config): boolean
	return at ~= nil and at ~= seen and now - at < cfg.ConfettiWindow
end

function ClubLightsRules.fog(at: number?, now: number, cfg: Config): number?
	if at == nil then
		return nil
	end
	local left = at + cfg.FogSeconds - now
	return if left > 0 then left else nil
end

return table.freeze(ClubLightsRules)
