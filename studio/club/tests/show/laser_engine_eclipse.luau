--!strict
-- Offline checks for the laser engine on ECLIPSE (studio/club/client/Show/Laser/LaserEngine.luau and its parts): the
-- same per-venue checks laser_engine.luau runs on the stadium (fixtures/laserenginevenue.luau: the beam limits and, on
-- ECLIPSE's sampled tracks, the clearance, the still limit, high energy, calm sections, the groove, builds, drops, bar
-- lines and the determinism recompile), on the shared setup's ECLIPSE rig (fixtures/laserengine.luau).
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_engine_eclipse.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and the Roblox stubs' host in as `...`. It prints one line per check, INFO lines with
-- the measurements, and the totals; it exits with an error when a check fails.
local kitSrc, stubsSrc = ...
local LaserEngineSetup = require("./fixtures/laserengine")
local LaserEngineVenue = require("./fixtures/laserenginevenue")

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local S = LaserEngineSetup(kitSrc, stubsSrc)
LaserEngineVenue(S, S.VENUES[2], check)

for reason, n in S.warned do
	print(`INFO warned {n}x: {reason}`)
end
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`{failed} tests failed`)
end
