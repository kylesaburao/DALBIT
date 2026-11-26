--!strict
-- The offline flags-on harness for ECLIPSE's no-pattern stretch after a seek back into it (brief 85 round 2; the round-2
-- Play's coord.eclipse_no_pattern, which met ECLIPSE's music mid-track and sought it to 0): the harness of
-- coord_harness_eclipse.luau (CoordHarnessEclipseWorld) on the recipe's no-pattern track (PlayKitRecipeCoordData's
-- eclipse noPattern: a track opening the slot holds no pattern in, to its toS), its frames read into the recipe sampler's
-- shape (CoordHarnessEclipseRead.samples) and judged by PlayKitRecipeCoordJudge.noPattern, the list the Play recipe
-- applies. Each check names the failure it catches:
--   - (precondition) entering the zone one bar into the track's first pattern (toS), the rig shows a pattern;
--   - the join itself, every frame of that bar: a rig attribute naming another pattern between frames of one (a stale
--     frame: the slot's whole-track laser scan, CoordResolve.laserFires, run on the session's first prepare, left in the
--     frame the rig reads), or a lit head turning further in one frame than its manifest caps allow (pan and tilt
--     velocity), from the frame after ClubRig's hand-over from its own scan to the slot's heads (the session's second
--     frame);
--   - after the seek to 0 in that same session, a rig attribute naming a pattern in 0 to toS (no_pattern), or a lit head
--     held one direction throughout (heads_move): the resolver's held frame (a pattern's last frame) shown off the
--     track's runs;
--   - (control, must pass) the same stretch played from 0 in a fresh session, with no pattern shown before it.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_harness_eclipse_entry.luau studio/build/Plan.luau kit studio/build/Build/ClubRig.client.luau studio/build/Build/ClubRig.client.luau studio/club/client/RaveRig.client.luau studio/club/client/RaveRigState.luau studio/club/client/RaveRigBeat.luau studio/club/client/RaveRigCones.luau studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/club/client/LaserAims.luau studio/club/client/RaveRigLoop.luau studio/club/client/RaveRigHaze.luau studio/club/client/DjLight.luau studio/club/client/RaveRigDj.luau studio/club/client/RigSight.luau studio/club/client/RigSession.luau studio/club/client/RigClub.luau studio/club/client/RaveRigVenue.luau studio/club/client/ClubAir.luau studio/club/client/PlayerOnAir.luau studio/club/client/ClubRigNames.luau studio/club/client/ClubRigBus.luau studio/club/client/ClubRigConfig.luau studio/club/client/ClubRigFixtures.luau studio/club/client/ClubRigState.luau studio/club/client/ClubRigLevels.luau studio/club/client/ClubRigHook.luau studio/club/client/ClubRigDrops.luau studio/club/client/ClubRigLook.luau studio/club/client/ClubRigHeads.luau studio/club/client/ClubRigHaze.luau studio/club/client/ClubRigPars.luau studio/club/client/ClubRigLed.luau studio/club/client/ClubRigLasers.luau studio/club/client/ClubRigHalo.luau studio/club/client/ClubRigInlay.luau studio/club/client/CoordVenue.luau studio/club/client/LandingRig.luau studio/club/client/LaserFan.luau studio/club/client/EclipseLaserStops.luau studio/club/client/EclipseLasers.luau studio/club/client/StadiumLasers.luau studio/club/client/StadiumLightsCues.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigWatch.luau studio/club/client/StadiumHeads.luau studio/club/client/StadiumCones.luau studio/club/client/StadiumFixtures.luau studio/club/client/StadiumRings.luau studio/club/client/StadiumStrips.luau studio/club/client/StadiumStrobes.luau studio/club/client/ClubBeatPlace.luau studio/club/client/VenueHere.luau
-- The runner passes rave.sh's sources (ClubRig's twice: today's as RaveSuite's base) and the harness's extra modules
-- (CoordHarnessEclipseWorld.EXTRAS) in as `...`. It prints one line per check with its evidence, then the totals; it
-- exits with an error when a check fails.
local Data = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordData")
local Judge = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordJudge")
local Read = require("./CoordHarnessEclipseRead")
local Rules = require("../../../services/ServerStorage/DalbitPlayKit/PlayKitRecipeCoordRules")
local World = require("./CoordHarnessEclipseWorld")

local h = World.new(...)
local Kit = h.Kit
local quiet = Data.Venues[Kit.ShowVenues.eclipse.Id].noPattern
local dt = h.mock.DT
-- the entry: one bar into the track's first pattern, played for one bar
local barS = Kit.ClubLife.BarBeats * quiet.beatS
local entryS = quiet.toS + barS

local passed, failed = 0, 0
local function line(ok: boolean, name: string, evidence: string)
	print(string.format("%s %s: %s", if ok then "PASS" else "FAIL", name, evidence))
	if ok then
		passed += 1
	else
		failed += 1
	end
end

-- one recipe Sample per frame with the rig's attributes and every lit head's direction (Read.samples writes no
-- heading, the recipe client's directions do), so heads_move reads each head's turn
local function headed(shots: { Read.Shot }): { Rules.Sample }
	local out: { Rules.Sample } = {}
	for _, s in shots do
		local heading: { [string]: { number } } = {}
		local chars = s.chars[Read.Fam.Heads]
		for k, d in s.headAims do
			if string.sub(chars, k, k) ~= Read.Char.Dark then
				heading[tostring(k)] = { d.X, d.Y, d.Z }
			end
		end
		local sample: any = {
			t = s.t,
			at = s.t,
			pattern = s.attrs.pattern,
			stage = s.attrs.stage,
			lead = s.attrs.lead,
			variant = s.attrs.variant,
			reduce = false,
			fixtures = s.chars,
			peaks = "",
			aims = {},
			heading = heading,
			lights = 0,
			pools = 0,
			cones = 0,
			owned = 0,
		}
		table.insert(out, sample)
	end
	return out
end

-- the stretch's frames from 0 to toS in world's session, judged as the recipe judges them
local function stretch(world: World.World, census: Read.Census, label: string)
	local shots = Read.run(h, world, 0, math.ceil(quiet.toS / dt), census)
	local _, recipeCensus = Read.samples(census, shots, false)
	for _, it in Judge.noPattern(quiet, headed(shots), recipeCensus) do
		line(it.verdict.status == Rules.Status.Pass, label .. " " .. it.check, it.verdict.evidence)
	end
end

local entered = World.world(h, { track = quiet.track, calm = false })
local census = Read.census(entered, Kit)
local before = Read.run(h, entered, math.floor(entryS / dt), math.ceil((entryS + barS) / dt), census)
local shown = before[#before].attrs.pattern
line(
	shown ~= nil,
	"precondition: entering mid-track",
	string.format("%s at %.3f s shows pattern %s", quiet.track, entryS + barS, tostring(shown))
)

-- the join: the patterns the bar's frames name, in turn (repeats as one), each once: no frame names another pattern
-- between frames of one (a stale frame's A, B, A); the bar may cross a run line (RISER into BURST)
local NONE = "none"
local order: { string } = {}
local named: { [string]: boolean } = {}
local back: string? = nil
for _, s in before do
	local name = s.attrs.pattern or NONE
	if order[#order] ~= name then
		if named[name] and back == nil then
			back = string.format("frame +%d (%.3f s)", s.frame - before[1].frame, s.t)
		end
		named[name] = true
		table.insert(order, name)
	end
end
line(
	back == nil,
	"the join: no frame names another pattern between frames of one",
	table.concat(order, ", ") .. (if back ~= nil then "; back at " .. back else "")
)

-- the join: a lit head turns at most its caps' worth in a frame (pan and tilt each at its manifest velocity), from the
-- frame after ClubRig's hand-over
-- the shot of the hand-over: ClubRig takes the slot's heads from its own scan on the session's second frame (+1)
local HAND_OVER = 2
local capTurn = 0
for _, fixture in h.manifest.fixtures do
	capTurn = math.max(capTurn, (fixture.limits.panVelocity + fixture.limits.tiltVelocity) * dt)
end
local worst, worstAt, worstHead = 0, 0, 0
for i = HAND_OVER + 1, #before do
	local a, b = before[i - 1], before[i]
	local ca, cb = a.chars[Read.Fam.Heads], b.chars[Read.Fam.Heads]
	for k, d in b.headAims do
		local was = a.headAims[k]
		if was ~= nil and string.sub(ca, k, k) ~= Read.Char.Dark and string.sub(cb, k, k) ~= Read.Char.Dark then
			local turn = math.acos(math.clamp(was.X * d.X + was.Y * d.Y + was.Z * d.Z, -1, 1))
			if turn > worst then
				worst, worstAt, worstHead = turn, b.frame - before[1].frame, k
			end
		end
	end
end
line(
	worst <= capTurn,
	"the join: lit heads turn within their caps",
	string.format(
		"the most %.2f deg (head %d at frame +%d), the caps' %.2f deg a frame",
		math.deg(worst),
		worstHead,
		worstAt,
		math.deg(capTurn)
	)
)
stretch(entered, census, "after the seek to 0:")

local fresh = World.world(h, { track = quiet.track, calm = false })
stretch(fresh, Read.census(fresh, Kit), "control, a fresh session from 0:")

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 then
	error("coord_harness_eclipse_entry: " .. failed .. " checks failed")
end
