--!strict
-- The PlayKit's sky cue (brief 70 item 2): jump the sky to a cue from the Server, as docs/ops/release-check.md does by
-- hand. A Studio test player has a negative UserId, so the sky panel's client Request is ignored for it; the kit sets the
-- cue on ReplicatedStorage.SkySync itself, and the sky's server applies it as it does a staff jump.
-- In the Server data model, after PlayKit.open() (an undo record needs a run):
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitSky).sky("Night")
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitSky).skyReady()
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitSky).cues()
--
--   PlayKitSky.sky(cue, opts?) -> string   sets SkySync's Cue attribute to `cue` and, when that changes the cue, waits (a frame at
--                                  a time, at most PlayKitNames.CueApplyWaitS) until SkySync's CueAt is at or after the
--                                  server time it set the cue, so a skyReady() after it reads the new CueAt; never waits
--                                  out the ease: JSON { cue, target, ease, changed, applied }. applied is whether the
--                                  server stamped CueAt in time (true at once when the cue did not change). target is the cue's ClockTime
--                                  (SkySync.Keys.<cue>; none for the cycle cue), ease the seconds the look takes to ease
--                                  (SkySync's Ease), changed false when the cue was already in force (the sky then does
--                                  not restart the ease). Errors on an unknown cue, naming the valid ones. The old Cue is
--                                  recorded for undo (PlayKit.close() puts it back)
--   PlayKitSky.skyReady(opts?) -> string   JSON { cue, ready, clock, target, left }: ready once SkySync's Ease seconds have
--                                  passed since its CueAt (the server time the sky applied the cue; the same clock,
--                                  GetServerTimeNow); left the seconds still to go (0 when ready). clock is this data
--                                  model's Lighting.ClockTime, target the cue's: the Server's Lighting does not ease (each
--                                  client's SkyCycle eases its own), so ready reads the time, and clock matches target on
--                                  a client (the Client data model's Lighting.ClockTime) once ready
--   PlayKitSky.cues(opts?) -> string       JSON { cues }: the valid cues, the keys of SkySync.Keys sorted then the cycle cue
--                                  (SkySync.Cues)
-- Every entry calls PlayKitGuard.assertPlay first; opts.maxChars is passed to PlayKitJson. Test: the rules are
-- tests/playkit_sky_go_rules.luau's; this glue is proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitSky. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitSky.luau.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkyNames = require(ReplicatedStorage.DalbitSky.SkyNames)
local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitNames = require("./PlayKitNames")
local PlayKitSkyRules = require("./PlayKitSkyRules")
local PlayKitUndo = require("./PlayKitUndo")

export type Options = { maxChars: number? }

-- the names of SkySync's children and attributes the kit reads (Kit.Atmosphere: Keys, Cues, Client.Ease; a key's
-- ClockTime), which SkyNames does not hold
local NAMES = table.freeze({
	Keys = "Keys",
	Cues = "Cues",
	CycleKey = "cycle",
	Ease = "Ease",
	ClockTime = "ClockTime",
})

local PlayKitSky = {}
PlayKitSky.NAMES = NAMES

local function reply(out: { [string]: any }, opts: Options?): string
	return PlayKitJson.encode(out, { maxChars = if opts ~= nil then opts.maxChars else nil })
end

local function skySync(): Instance
	local sync = ReplicatedStorage:FindFirstChild(SkyNames.Inst.SkySync)
	if sync == nil then
		error("PlayKitSky: no ReplicatedStorage." .. SkyNames.Inst.SkySync .. "; the sky has not started", 3)
	end
	return sync
end

local function validCues(sync: Instance): { string }
	local keys = sync:FindFirstChild(NAMES.Keys)
	local names: { string } = {}
	if keys ~= nil then
		for _, key in keys:GetChildren() do
			table.insert(names, key.Name)
		end
	end
	local cues = sync:FindFirstChild(NAMES.Cues)
	local cycle = if cues ~= nil then cues:GetAttribute(NAMES.CycleKey) else nil
	return PlayKitSkyRules.cues(names, if type(cycle) == "string" then cycle else "")
end

-- the cue's ClockTime, nil for the cycle cue (no key of that name)
local function targetOf(sync: Instance, cue: string): number?
	local keys = sync:FindFirstChild(NAMES.Keys)
	local key = if keys ~= nil then keys:FindFirstChild(cue) else nil
	local time = if key ~= nil then key:GetAttribute(NAMES.ClockTime) else nil
	return if type(time) == "number" then time else nil
end

local function easeOf(sync: Instance): number
	local ease = sync:GetAttribute(NAMES.Ease)
	if type(ease) ~= "number" then
		error("PlayKitSky: SkySync has no numeric " .. NAMES.Ease, 3)
	end
	return ease
end

function PlayKitSky.sky(cue: string, opts: Options?): string
	PlayKitGuard.assertPlay()
	local sync = skySync()
	local why = PlayKitSkyRules.check(cue, validCues(sync))
	if why ~= nil then
		error("PlayKitSky.sky: " .. why, 2)
	end
	local changed = sync:GetAttribute(SkyNames.Attr.Cue) ~= cue
	PlayKitUndo.record(PlayKitNames.UndoKind.Attribute, { target = sync, field = SkyNames.Attr.Cue })
	local setAt = workspace:GetServerTimeNow()
	sync:SetAttribute(SkyNames.Attr.Cue, cue)
	local applied = not changed
	if changed then
		local deadline = os.clock() + PlayKitNames.CueApplyWaitS
		repeat
			local cueAt = sync:GetAttribute(SkyNames.Attr.CueAt)
			applied = PlayKitSkyRules.applied(if type(cueAt) == "number" then cueAt else nil, setAt)
			if not applied then
				task.wait()
			end
		until applied or os.clock() >= deadline
	end
	return reply(
		{ cue = cue, target = targetOf(sync, cue), ease = easeOf(sync), changed = changed, applied = applied },
		opts
	)
end

function PlayKitSky.skyReady(opts: Options?): string
	PlayKitGuard.assertPlay()
	local sync = skySync()
	local cue = sync:GetAttribute(SkyNames.Attr.Cue)
	local cueAt = sync:GetAttribute(SkyNames.Attr.CueAt)
	local ease = easeOf(sync)
	local at: number? = if type(cueAt) == "number" then cueAt else nil
	local now = workspace:GetServerTimeNow()
	local ready = PlayKitSkyRules.ready(now, at, ease)
	local left = if ready or at == nil then 0 else ease - (now - at)
	return reply({
		cue = cue,
		ready = ready,
		clock = Lighting.ClockTime,
		target = if type(cue) == "string" then targetOf(sync, cue) else nil,
		left = left,
	}, opts)
end

function PlayKitSky.cues(opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply({ cues = validCues(skySync()) }, opts)
end

return table.freeze(PlayKitSky)
