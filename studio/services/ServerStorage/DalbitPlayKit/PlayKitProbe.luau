--!strict
-- The Probe tool, server half (brief 70 item 2, tool 2): named, read-only probes in place of hand-written reads, each a
-- one-line execute_luau returning one compact JSON string (PlayKitJson). They read only (nothing to undo) and need no
-- open run, but run in Play (PlayKitGuard.assertPlay). Paths are dotted from game ("Workspace.Dalbit.Building");
-- a missing segment returns {"path":...,"missing":"<path to the first missing segment>"} and never throws. The client
-- half, PlayKitProbeClient, has the same entries plus gui (PlayKit.stageClient first).
-- In the Server data model:
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitProbe).attrs("Workspace.Dalbit.Building")
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitProbe).prompt("Workspace.Dalbit.Building")
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitProbe).music()
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitProbe).lift()
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitProbe).cueLog()
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitProbe).kit("Food.Eat.Reach")
--
--   PlayKitProbe.attrs(path, opts?) -> string   { path, class, attrs }: the instance's attributes
--   PlayKitProbe.prompt(path, opts?) -> string  { path, prompts, total, offset, limit, next? }: the ProximityPrompts at and
--                                  under path, each with enabled, action, object, max (MaxActivationDistance), hold, the
--                                  distance to the first player's character and inRange; opts.offset and opts.limit page
--   PlayKitProbe.music(opts?) -> string  { tracks }: each playing-zone music player with zone, track, asset, playing, the
--                                  time position t1 and t2 sampled 0.5 s apart in the one call, and advancing
--   PlayKitProbe.lift(id?, opts?) -> string  { cars, total, ... }: the lift car states (attributes); id a car's name
--                                  ("Lift1") or number (1)
--   PlayKitProbe.cueLog(opts?) -> string  { rigs }: each show rig's venue, current cue and the club's signals (drop, beat,
--                                  swell, burst); the club keeps no cue history, so this is the state now
--   PlayKitProbe.kit(path, opts?) -> string  { path, value } for a scalar or Vector3 at the dotted path in the published
--                                  Kit ("Food.Eat.Reach"); for a table { path, keys, total, ... } its sorted keys
-- opts: offset and limit page a list (PlayKitProbeRules.page), maxChars raises the reply's length limit (PlayKitJson).
-- Test: the rules are tests/playkit_probe_rules.luau's; this glue is proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitProbe. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitProbe.luau.

local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitProbeRead = require("./PlayKitProbeRead")

export type Options = PlayKitProbeRead.Options

local PlayKitProbe = {}

local function reply(out: { [string]: any }, opts: Options?): string
	return PlayKitJson.encode(out, { maxChars = if opts ~= nil then opts.maxChars else nil })
end

function PlayKitProbe.attrs(path: string, opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.attrs(path), opts)
end

function PlayKitProbe.prompt(path: string, opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.prompts(path, opts), opts)
end

function PlayKitProbe.music(opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.music(), opts)
end

function PlayKitProbe.lift(id: (string | number)?, opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.lift(id, opts), opts)
end

function PlayKitProbe.cueLog(opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.cueLog(), opts)
end

function PlayKitProbe.kit(path: string, opts: Options?): string
	PlayKitGuard.assertPlay()
	return reply(PlayKitProbeRead.kit(path, opts), opts)
end

return table.freeze(PlayKitProbe)
