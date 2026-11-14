--!strict
-- An NPC body's base track on a client (brief 61 item 242): the walk, run, idle or sit each client plays under the
-- body's slots, picked as the server's NpcBody.animate picks it, from what replicates (the root's flat speed, the
-- Humanoid's Sit and HipHeight) and the Walk slot's loop. Pure: the gait (NpcGait.gait) and the track loads are passed
-- in, so the offline test drives it with stand-in tracks.
--   NpcAnimBase.new(deps) -> Base             -- a body playing no base track yet
--   NpcAnimBase.step(base, acting, sitting, speed, heightScale, walkId?) -- each frame: none while acting (a live Act
--                                             -- record), Sit while sitting, else gait(speed, heightScale, hasRun,
--                                             -- cfg)'s track; the walk is walkId's loop (the Walk slot's record; nil:
--                                             -- cfg.Default's Walk). A new track (or a new walk loop while walking)
--                                             -- takes over at cfg.Fade; the playing one's speed is set to the gait's
--                                             -- rate when it differs by more than cfg.Drive.Rate (NpcDrive.rate's rule)
--   NpcAnimBase.playing(base) -> string?      -- the base track's name (NpcGait.Track), nil with none
-- deps: gait, names (NpcGait.Track), cfg (Kit.Npc: Default ids, Fade, Drive.Rate and the gait's values), load(id, name)
-- (the body's looped track for id at the base track's priority, nil when it does not load: the caller warns). Each id
-- is asked for once: a failed load is not tried again, and a body with no Run plays the walk at every speed.
-- ModuleScript at ReplicatedStorage.DalbitNpcs.NpcAnimBase. Tested by studio/npc/tests/npcanimrun.luau.

local NpcAnimBase = {}

export type Names = { Walk: string, Run: string, Idle: string, Sit: string }

export type Cfg = {
	Default: { [string]: number },
	Fade: number,
	Drive: { Rate: number, [string]: any },
	[string]: any,
}

export type Deps = {
	gait: (speed: number, heightScale: number, hasRun: boolean, cfg: Cfg) -> (string, number),
	names: Names,
	cfg: Cfg,
	load: (id: number, name: string) -> AnimationTrack?,
}

export type Base = {
	deps: Deps,
	name: string?, -- the playing base track's name and the track
	track: AnimationTrack?,
	loaded: { [number]: AnimationTrack }, -- by animation id
	failed: { [number]: boolean }, -- the ids that did not load
}

function NpcAnimBase.new(deps: Deps): Base
	return { deps = deps, name = nil, track = nil, loaded = {}, failed = {} }
end

-- the track for name (the walk: walkId's loop, else the default walk); nil with no id or a failed load
local function trackFor(base: Base, name: string, walkId: number?): AnimationTrack?
	local deps = base.deps
	local id = if name == deps.names.Walk and walkId ~= nil then walkId else deps.cfg.Default[name]
	if id == nil or id == 0 then
		return nil
	end
	local known: AnimationTrack? = base.loaded[id]
	if known ~= nil or base.failed[id] then
		return known
	end
	local track = deps.load(id, name)
	if track ~= nil then
		base.loaded[id] = track
	else
		base.failed[id] = true
	end
	return track
end

function NpcAnimBase.step(
	base: Base,
	acting: boolean,
	sitting: boolean,
	speed: number,
	heightScale: number,
	walkId: number?
)
	local deps = base.deps
	local names, cfg = deps.names, deps.cfg
	local name: string?, rate = nil, 1
	if sitting and not acting then
		name = names.Sit
	elseif not acting then
		name, rate = deps.gait(speed, heightScale, trackFor(base, names.Run, nil) ~= nil, cfg)
	end
	local track = if name ~= nil then trackFor(base, name, walkId) else nil
	if track ~= base.track then
		local old = base.track
		if old ~= nil then
			old:Stop(cfg.Fade)
		end
		if track ~= nil then
			track:Play(cfg.Fade)
		end
		base.track = track
	end
	base.name = name
	if track ~= nil and math.abs(rate - track.Speed) > cfg.Drive.Rate then
		track:AdjustSpeed(rate)
	end
end

function NpcAnimBase.playing(base: Base): string?
	return base.name
end

return table.freeze(NpcAnimBase)
