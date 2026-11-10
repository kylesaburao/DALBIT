--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_engine.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau studio/club/client/StadiumRings.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test that the stadium's lasers show only the laser engine's frames (brief 51), through RigStadium's session
-- over a fake show handle on the real stadium rig, StadiumLasers stubbed to hand the suite's engine frame (K.engineNow).
-- StadiumRenderKit builds the world. It checks:
--   a room frame carrying lit laser rays (the room's own laser frames) lights no beam while the engine gives no frame;
--   the engine's frame lights every beam along its direction, in a room's cue and on BASELINE (no room row) alike, with the
--     room's laser rays still there;
--   a staff cue's dark holds every beam off, and the engine's frame is back on the next frame.
local StadiumRenderKit = require("./StadiumRenderKit")
local StadiumRenderSession = require("./StadiumRenderSession")

local K = StadiumRenderKit.new(...)
local check = K.check

StadiumRenderSession.add(K)
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
local session = K.startSession(K.venue, K.handle)

-- every beam of every laser lit (or every one dark)
local function allBeams(on: boolean): boolean
	for _, key in K.laserKeys do
		for _, b in K.laserBeams(key) do
			if b.Enabled ~= on then
				return false
			end
		end
	end
	return true
end
-- every lit beam's end on its engine direction (the frame's built lines)
local function alongEngine(): boolean
	for _, key in K.laserKeys do
		for k = 1, K.BEAMS do
			local o, now = K.laserEnd(key, k)
			local d = (now - o).Unit
			local want = K.builtDir(key, k)
			if (d - want).Magnitude > 1e-6 then
				return false
			end
		end
	end
	return true
end

-- a room frame whose laser rays are lit: the room's own laser frames, which the stadium no longer draws
local frame: any = K.aimAll(K.REST.pan, K.REST.tilt, 1)
frame.row = {}
local rays = {}
for k = 1, K.BEAMS do
	rays[k] = { x = 0, y = 0.5, intensity = 1, role = K.RoomNames.ColourRole.Accent, valid = true }
end
local roomLasers = {}
for _, key in K.laserKeys do
	table.insert(roomLasers, { projectorId = key, rays = rays, width = 1, brightness = 1 })
end
frame.room = { lasers = roomLasers, hasLasers = true, strobe = 0 }
K.frame, K.engineNow = frame, nil
K.render:Fire(1 / 60)
check(allBeams(false), "a room frame's lit laser rays light no beam while the engine gives no frame")

K.engineNow = K.builtFrame(1)
K.render:Fire(1 / 60)
check(
	allBeams(true) and alongEngine(),
	"the engine's frame lights every beam along its direction, over the room's rays"
)

frame.row, frame.room = nil, nil
K.render:Fire(1 / 60)
check(allBeams(true) and alongEngine(), "on BASELINE (no room row) the engine's frame still draws every beam")

K.cueCalls.over = { dark = true, hold = false, lit = false }
K.render:Fire(1 / 60)
check(allBeams(false), "a staff cue's dark holds every beam off")
K.cueCalls.over = nil
K.render:Fire(1 / 60)
check(allBeams(true), "the engine's frame is back on the next frame")

K.engineNow = nil
session.scope:clean()
K.finish()
