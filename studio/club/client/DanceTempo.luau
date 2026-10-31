-- The dances' tempo (brief 18 item 16): every dance plays at the playing ECLIPSE track's tempo, its beat 0 on the
-- track's beat grid. Shared by the server's crowd (ClubDance) and each client's own dancing (the player's moves).
--   DanceTempo.base(name)                       -- the animation's authored tempo in BPM (60 * beats / period, from
--                                               -- DanceBeats), or nil when DanceBeats has no entry for it
--   DanceTempo.speed(name, bpm)                 -- the playback speed that puts it at bpm: bpm / base, halved or
--                                               -- doubled until it lies in Kit.ClubLife.TempoFold {min, max}, so a
--                                               -- move plays at half or double time rather than far off its authored
--                                               -- rate; 1 when bpm or base is nil
--   DanceTempo.track(player)                    -- the playing track's key (the AudioPlayer's Track) and its seconds
--                                               -- (Transport.at: from TrackStart on the server clock, or PausedAt);
--                                               -- nil with no track, the key alone with no start
--   DanceTempo.offset(name, bpm, seconds, downbeat) -- the TimePosition (authored seconds of the loop) to set at
--                                               -- `seconds` into the track so that the loop's beat 0 (its phase)
--                                               -- falls on the track's beats, counted from downbeat; 0 for a name
--                                               -- DanceBeats lacks
--   DanceTempo.downbeat(cueMap)                 -- the map's first cue time (ClubCues.parse; cues land on
--                                               -- downbeats), 0 (the track's start) for an empty map
--   DanceTempo.use(deps)                        -- offline only (the tests): { beats = DanceBeats, cues = ClubCues,
--                                               -- transport = Transport, fold = { min, max }, now = () -> server time }
-- At speed s the loop's beats run at base * s BPM, which is bpm times a power of two, so each of its beats lands on a
-- beat of the track (half or double time included) once its phase is on one.
-- In the place its values come from the modules beside it (DanceBeats, ClubCues), ReplicatedStorage.DalbitSound's
-- Transport and ReplicatedStorage.ClubLife's TempoFoldMin and TempoFoldMax (Kit.ClubLife.TempoFold, published by
-- ClubLife), read on first use.
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceTempo. Mirror of studio/club/client/DanceTempo.luau in the project
-- folder.
local DanceTempo = {}

local SECONDS_A_MINUTE = 60 -- a BPM's minute

export type Beats = { [string]: { period: number, beats: number, phase: number } }
export type Deps = {
	beats: Beats,
	cues: { parse: (string?) -> ({ { t: number, kind: string } }, { string }) },
	transport: { at: (number, number?, number) -> number },
	fold: { number },
	now: () -> number,
}

local deps: Deps? = nil

function DanceTempo.use(d: Deps)
	deps = d
end

local function get(): Deps
	if not deps then
		local ReplicatedStorage = game:GetService("ReplicatedStorage")
		local life = ReplicatedStorage:WaitForChild("ClubLife")
		deps = {
			beats = require(script.Parent:WaitForChild("DanceBeats")),
			cues = require(script.Parent:WaitForChild("ClubCues")),
			transport = require(ReplicatedStorage:WaitForChild("DalbitSound"):WaitForChild("Transport")),
			fold = { life:GetAttribute("TempoFoldMin"), life:GetAttribute("TempoFoldMax") },
			now = function()
				return workspace:GetServerTimeNow()
			end,
		}
	end
	return deps :: Deps
end

function DanceTempo.base(name: string): number?
	local b = get().beats[name]
	return if b then SECONDS_A_MINUTE * b.beats / b.period else nil
end

function DanceTempo.speed(name: string, bpm: number?): number
	local base = DanceTempo.base(name)
	if not (bpm and base) then
		return 1
	end
	local fold = get().fold
	local s = bpm / base
	while s > fold[2] do
		s /= 2
	end
	while s < fold[1] do
		s *= 2
	end
	return s
end

function DanceTempo.track(player: Instance): (string?, number?)
	local key = player:GetAttribute("Track")
	if type(key) ~= "string" then
		return nil, nil
	end
	local start, paused = player:GetAttribute("TrackStart"), player:GetAttribute("PausedAt")
	if type(paused) ~= "number" then
		paused = nil
	end
	if type(start) ~= "number" and not paused then
		return key, nil
	end
	local d = get()
	return key, d.transport.at(if type(start) == "number" then start else 0, paused, d.now())
end

function DanceTempo.offset(name: string, bpm: number?, seconds: number, downbeat: number): number
	local b = get().beats[name]
	if not b then
		return 0
	end
	return ((seconds - downbeat) * DanceTempo.speed(name, bpm) + b.phase) % b.period
end

function DanceTempo.downbeat(cueMap: string?): number
	local cues = get().cues.parse(cueMap)
	return if cues[1] then cues[1].t else 0
end

return DanceTempo
