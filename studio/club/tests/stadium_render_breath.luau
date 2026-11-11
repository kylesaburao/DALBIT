--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_breath.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau studio/club/client/StadiumRings.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of the stadium wall's runs in the session (brief 56 items 53, 57 and 69): white only and the breath between
-- shows, on the real stadium rig with stand-in fork-line parts (a Fixture-tagged model outside the rig). StadiumRenderKit
-- builds the world; the sky's lit rule is the real SkyLit, the event VenueEvent's stand-in (K.eventOn).
-- It checks:
--   RigStadiumSetup.stadiumRunsOf: exactly the plan's Stadium.Show.Runs ids and its Towers.WallLineDomains ids when the
--     Towers section publishes the towers' collar band (seoul_stadium_wall_line_runs.tower_roles; else the Stadium's
--     runs carry it), none of the rig's;
--   StadiumStrips.breathLevel: Low at 0, High at half a Period, a quarter halfway, never more than Steps + 1 levels a breath;
--   white only: by day a stadium run follows the show's level and keeps its built colour under the accent, the rig's strips
--     tint;
--   the breath: from dusk with no event the stadium runs breathe on the shared clock (crest and floor) while the rig's strips
--     follow the show; an unchanged step writes no Transparency; a part arriving while held takes the level at once; reduce
--     motion holds Low; a staff cue holds them with the strips and the breath returns after it; an event on gives them back
--     to the show; no music at dusk breathes them while the rig rests as built;
--     day and stop put them back as built; nothing warns of SkyLit.
local StadiumRenderKit = require("./StadiumRenderKit")
local StadiumRenderSession = require("./StadiumRenderSession")

local K = StadiumRenderKit.new(...)
local check = K.check

StadiumRenderSession.add(K)
StadiumRenderSession.addLeds(K)
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)

local B = K.Kit.StadiumBreath
local Strips = K.StadiumStrips
local SUN = K.Kit.Atmosphere.Sun
local NOON = (SUN.rise + SUN.set) / 2
local DUSK = K.Kit.Atmosphere.DayNight.kinds.GardenUplight
local CREST = B.Period / 2

-- the stadium runs: the plan's Stadium.Show.Runs and the towers' collar band (Towers.WallLineDomains, present only while
-- the Towers section publishes it), by rule from the shared plan's rows
local runs = K.modules.RigStadiumSetup.stadiumRunsOf(K.SeoulShowPlan)
local expected: { [string]: boolean } = {}
for _, row in K.SeoulPlan.Stadium.Show.Runs do
	expected[row.Run] = true
end
local towerLines = K.SeoulPlan.Towers.WallLineDomains
if towerLines ~= nil then
	for _, row in towerLines do
		expected[row.id] = true
	end
end
local same, count = runs ~= nil, 0
for id in expected do
	same = same and runs[id] == true
end
for id in runs or {} do
	count += 1
	same = same and expected[id] == true
end
check(same and count > 0, `stadiumRunsOf is exactly the plan's Stadium.Show.Runs and Towers.WallLineDomains ({count})`)

-- the breath's level
check(Strips.breathLevel(0, B) == B.Low, "the breath starts at its floor")
check(Strips.breathLevel(CREST, B) == B.High, "half a period on it is at its crest")
check(K.near(Strips.breathLevel(B.Period / 4, B), (B.Low + B.High) / 2), "a quarter period on it is halfway")
local seen: { [number]: boolean } = {}
local levels = 0
for i = 0, 999 do
	local v = Strips.breathLevel(B.Period * i / 1000, B)
	if not seen[v] then
		seen[v] = true
		levels += 1
	end
end
check(levels <= B.Steps + 1, `a breath steps through at most Steps + 1 levels ({levels})`)

-- stand-in fork-line parts, on the first stadium run's wall
local FORK = K.SeoulPlan.Stadium.Show.Runs[1].Run
local forkRun = K.Mock.new("Model")
forkRun.Name = "ForkRun"
forkRun:AddTag(K.VenueNames.Tag.Fixture)
forkRun:SetAttribute(K.VenueNames.Attr.Venue, K.venue.Id)
K.runSignals(forkRun)
forkRun.Parent = K.Mock.workspace
local function forkPart(sample: number): any
	local part = K.Mock.new("Part")
	part.Name = "Part"
	part.Transparency = 0
	part.Color = K.lerpable(K.Kit.LightColorLed)
	part:SetAttribute(K.SN.ShowDomain, FORK)
	part:SetAttribute(K.SN.ShowSample, sample)
	part.Parent = forkRun
	return part
end
local forks = { K.litOf(forkPart(1), FORK, 1), K.litOf(forkPart(2), FORK, 2) }
-- whether every part shows level, a share of its built light
local function breathes(list: { StadiumRenderKit.Lit }, level: number): boolean
	for _, l in list do
		if not K.near(l.part.Transparency, l.built + (1 - l.built) * (1 - level)) then
			return false
		end
	end
	return true
end

local session = K.startSession(K.venue, K.handle)
K.music.TimePosition = 20
K.frame = K.roomFrame(1, 0.5, K.ACCENT_A)
K.render:Fire(1 / 60)
check(K.showsLevels(forks, 1), "by day a stadium run follows the show's level")
check(K.showsTint(forks, 0, K.VIOLET), "a stadium run keeps its built Tower white under the accent")
check(K.showsTint(K.strips, 1, K.VIOLET), "the rig's strips take the accent")

-- from dusk with no event: the breath
K.lighting.ClockTime = DUSK
K.Mock.workspace.DistributedGameTime = CREST
K.render:Fire(1 / 60)
check(breathes(forks, B.High), "from dusk with no event the stadium runs are at the breath's crest")
check(K.showsLevels(K.strips, 1), "the rig's strips still follow the show")
check(K.showsTint(forks, 0, K.VIOLET), "a breathing run keeps its built colour")
local mark = -1
forks[1].part.Transparency = mark
K.render:Fire(1 / 60)
check(forks[1].part.Transparency == mark, "an unchanged step writes no Transparency")
K.Mock.workspace.DistributedGameTime = 0
K.render:Fire(1 / 60)
check(breathes(forks, B.Low), "the breath falls to its floor")
local late = K.litOf(forkPart(3), FORK, 3)
forkRun.DescendantAdded:Fire(late.part)
check(breathes({ late }, B.Low), "a part arriving while the run breathes takes the level at once")
table.insert(forks, late)
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
K.Mock.workspace.DistributedGameTime = CREST
K.render:Fire(1 / 60)
check(breathes(forks, B.Low), "reduce motion holds the breath at its floor")
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)

-- a staff cue beats the breath: its unlit holds the runs dark with the rig's strips, and the breath comes back after it
K.cueCalls.over = { dark = false, lit = false }
K.render:Fire(1 / 60)
check(
	K.near(forks[1].part.Transparency, K.ledT(0)) and K.near(K.strips[1].part.Transparency, K.ledT(0)),
	"a staff cue's unlit holds the stadium runs dark with the rig's strips"
)
K.cueCalls.over = nil
K.render:Fire(1 / 60)
check(breathes(forks, B.High), "the cue over, the stadium runs breathe again")

-- an event is a show: the runs follow it again
K.eventOn = true
K.render:Fire(1 / 60)
check(K.showsLevels(forks, 1), "with the event on the stadium runs follow the show")
K.eventOn = false

-- no music at dusk: the runs breathe, the rig rests as built
K.tagRemoved:Fire(K.music)
K.render:Fire(1 / 60)
check(breathes(forks, B.High), "no music at dusk: the stadium runs breathe")
check(K.litAtBuilt(K.strips), "no music: the rig's strips rest as built")
K.lighting.ClockTime = NOON
K.render:Fire(1 / 60)
check(K.litAtBuilt(forks), "by day the stadium runs are back as built")

-- stop while breathing: back as built
K.lighting.ClockTime = DUSK
K.render:Fire(1 / 60)
check(breathes(forks, B.High), "dusk again: they breathe")
session.scope:clean()
session.release()
check(K.litAtBuilt(forks), "stop puts the stadium runs back as built")
check(K.warnedWith("SkyLit") == 0, "nothing warns of the sky's lit rule")

K.finish()
