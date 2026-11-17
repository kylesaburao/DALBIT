--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_leds.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau studio/club/client/StadiumRings.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of the session's LED strips, bars, reveals and underside lines on the real stadium rig, the room's fields on the venue's bus and the
-- staff's LIGHTS cues over them. StadiumRenderKit builds the world.
-- It checks:
--   the LED strips and bars (StadiumStrips, StepTint and ClubRigLed over the session, its fixtures SeoulRoom's): the part
--     attributes' names are SeoulNames'; a stubbed frame's arch moves every strip's and bar's Transparency by its level and
--     gives every part the frame's accent, whatever the arch's shares, an accent change repaints, an unchanged step writes no
--     Color, the room's strobe strength shows Kit's white for its frame (a reveal too) and no room shows the built colour; a BASELINE frame runs
--     the wall's own pattern in the accent; reduce motion holds every part at LedPeak in the accent; a tagged model outside the rig and a tagged part alone are taken, another venue's aren't, with a
--     rig that holds no run; a part or a whole run streaming out goes back as built and is rebound when it returns; bad
--     attributes and a fixture with no part warn once; no music, and stop, restore Transparency and Color; LedWalls
--     off leaves every part as built;
--   the room's fields on the venue's bus (RoomBus through the session): a frame's bus.led holds the arch's levels, its
--     bus.wash its wash and its bus.strobe its strength, under reduce motion all nil whatever the heads' level, at any
--     other level and with no levels at all written, nil with no room, no music and at stop; bus.vip stays nil, and neither
--     RoomLed nor RoomVip warns of the Glass, Leak and Vip the stadium lacks;
--   the rings' underside lines (the real Frame's RingLines chunk, every Neon part of the Frame not in Columns, on the
--     nearest side strip's sample by UndersideMap): the chunk names are the generator's; a frame's level and share move
--     and tint them with that strip, all of allLit's checks above and below hold for them; the chunk or one line streaming
--     out and back goes back as built and is rebound; the column-corner strips never change; on a small stand-in rig, a
--     Frame arriving late, a line arriving before any strip, a nearer strip moving it and a strip leaving keeping it; no
--     line warns once;
--   UndersideMap alone: the nearest strip, an order of arrival changing nothing, a strip back again ignored, a line gone;
--   the platform reveals (the real Stadium section's rows, its Reveal models streaming as the section's children): named by
--     SeoulRoom.keys, every part moves, tints and restores with the strips above, and a model streaming out and back goes
--     back as built and is rebound; the strips' level is the frame's energy over its peak, so a low energy passes the knee;
--   the staff's LIGHTS cues (a stubbed StadiumLightsCues; their decisions studio/club/tests/show/stadium_lights.luau): render's
--     over.dark holds every head and laser beam dark with the head moving on; a dark
--     cue leaves the washes and cabinets as built, a strips cue holds every strip, bar and reveal full or dark, and each comes
--     back on the next frame; no music clears the cue and stop stops it; through a whole STROBE BURST on the real rules, over a
--     frame whose heads and lasers pulse, no head, cone, laser, wash or cabinet changes (the same frames do without the cue)
--     and the strips' flashes a second stay at or under the venue's Show.Flash.MaxRate;
--   the ring runs' patterns (StadiumLedPatterns over StadiumLedSeams, their shapes studio/club/tests/show/stadium_led_patterns.luau):
--     on a logged track a frame with no room row shows the patterns' levels on the rig's runs, not one unison level,
--     reduce motion holds them at LedPeak, a flat room row (the runs' means alike) leaves the runs to the patterns while
--     the bars and reveals keep its level, a row whose runs differ in the same bar keeps that decision, and such a row's
--     levels win at the next bar; StadiumStrips.write shows the patterns'
--     levels on the walls they hold and the room's on the rest, and lifts only the room's on a hit, each wall by its own strip's hit (a strip refused keeps its level);
local StadiumRenderKit = require("./StadiumRenderKit")
local StadiumRenderSession = require("./StadiumRenderSession")

local K = StadiumRenderKit.new(...)
local check = K.check

StadiumRenderSession.add(K)
StadiumRenderSession.addLeds(K)
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)

check(K.SN.ShowDomain == K.SeoulNames.Attr.ShowDomain, "StadiumStrips' ShowDomain is SeoulNames'")
check(K.SN.ShowSample == K.SeoulNames.Attr.ShowSample, "StadiumStrips' ShowSample is SeoulNames'")
check(#K.rigRuns == #K.SeoulPlan.Production.ArchDomains, `every rig run is tagged ({#K.rigRuns})`)

check(#K.strips > 0 and type(K.strips[1].built) == "number", `the rig's strips ({#K.strips})`)
check(#K.bars == 24 and type(K.bars[1].built) == "number", `the rig's bars' lenses ({#K.bars})`)
check(K.StadiumRigNames.StadiumSection == K.SeoulNames.Models.Stadium, "StadiumRigNames' StadiumSection is SeoulNames'")
local revealRows = 0
for _ in K.REVEALS.samples do
	revealRows += 1
end
-- one reveal row per DJ set (seoul_stadium_dims.DJ_SETS), each naming a Stadium section model
check(
	#K.revealModels == revealRows and revealRows == 2,
	`every reveal row names a Stadium section model ({#K.revealModels} of {revealRows})`
)
-- the two sets' parts, each set dims.DJ_SET_FACETS facets times stage.SEGMENT_ROWS rows, the generator's
-- (seoul_stadium_djgear._check_reveals)
check(#K.reveals == 48, `the reveals' parts ({#K.reveals})`)
check(K.lineChunk ~= nil and #K.lineParts > 0, `the Frame's chunk holds the rings' underside lines ({#K.lineParts})`)
check(#K.lineChunk:GetChildren() == #K.lineParts, "every part of the chunk is a Neon line")
check(K.otherNeon == 0, `the Frame's only other Neon parts are in Columns ({K.otherNeon})`)
check(#K.cornerParts > 0, `the Frame's column-corner strips ({#K.cornerParts})`)
-- every ring piece's side strip has a line: no ring's lines fall to another ring's strips. A sample a PA carrier breaks
-- in two has its line at the nearer half, so this counts samples, not parts
local samplesUsed: { [string]: boolean } = {}
for _, l in K.lines do
	local strip = K.lineStrip[l.part]
	samplesUsed[`{strip.key}:{strip.col}`] = true
end
local samplesAll: { [string]: boolean } = {}
for _, l in K.strips do
	samplesAll[`{l.key}:{l.col}`] = true
end
local usedCount, sampleCount = 0, 0
for _ in samplesUsed do
	usedCount += 1
end
for _ in samplesAll do
	sampleCount += 1
end
check(usedCount == sampleCount, `every side strip's sample has a line nearest it ({usedCount} of {sampleCount})`)
local builtStrips = K.litAtBuilt(K.allLit)
check(builtStrips, "before the session every strip and bar is as built")
local leds = K.startSession(K.venue, K.handle)
check(
	K.warnedWith("RoomLed") == 0,
	`the LED writer warns nothing of the stadium's missing Glass and Leak ({K.Mock.warnings[1]})`
)
check(
	K.warnedWith("RoomVip") == 0,
	`the VIP writer warns nothing of the stadium's missing inlay ({K.Mock.warnings[1]})`
)
check(K.warnedWith("no module turns") == 0, "the family check warns nothing: every stadium family has its module")

do
	-- a frame's arch moves every strip and bar by level, and the accent colours every one whatever its share
	K.music.TimePosition = 20
	K.frame = K.roomFrame(1, 0.5, K.ACCENT_A)
	K.render:Fire(1 / 60)
	check(K.showsLevels(K.strips, 1), "a frame's arch moves every strip's Transparency by its level")
	check(K.showsLevels(K.bars, 1), "a frame's arch moves every bar's Lens Transparency by its level")
	check(K.showsLevels(K.reveals, 1), "a frame's arch moves every reveal part's Transparency by its level")
	check(K.showsLevels(K.lines, 1), "a frame's arch moves every underside line by its nearest strip's sample")
	check(K.busHoldsArch(1), "the frame's arch levels are on the venue's bus.led")
	check(K.bus.strobe == false, "a frame with a row and no strobe gives the venue's bus.strobe false")
	check(K.bus.vip == nil, "the stadium's bus.vip stays nil: it has no inlay")
	local withNeighbour = true
	for _, l in K.lines do
		withNeighbour = withNeighbour and K.near(l.part.Transparency, K.lineStrip[l.part].part.Transparency)
	end
	check(withNeighbour, "every underside line's Transparency is its neighbour strip's")
	check(K.showsTint(K.strips, 1, K.VIOLET), "the strips take the accent, whatever the shares")
	check(K.showsTint(K.bars, 1, K.VIOLET), "the bars take the accent")
	check(K.showsTint(K.reveals, 1, K.VIOLET), "the reveals take the accent")
	check(K.showsTint(K.lines, 1, K.VIOLET), "the underside lines take the accent")
	K.frame = K.roomFrame(0.5, 0.5, K.ACCENT_A)
	K.render:Fire(1 / 60)
	check(K.showsLevels(K.allLit, 0.5), "the next frame's levels move them again")
	-- an unchanged step writes no Color: a marker left in the Color stays
	local mark = K.lerpable({ R = 9, G = 9, B = 9 })
	local marked = K.strips[1]
	marked.part.Color = mark
	K.render:Fire(1 / 60)
	check(rawequal(marked.part.Color, mark), "an unchanged step writes no Color")
	marked.part.Color = K.lerpable(marked.colour)
	K.frame = K.roomFrame(0.5, 0.5, K.ACCENT_B)
	K.render:Fire(1 / 60)
	check(K.showsTint(K.strips, 1, K.RED), "an accent change repaints the strips")
	check(K.showsTint(K.bars, 1, K.RED), "an accent change repaints the bars")
	check(K.showsTint(K.lines, 1, K.RED), "an accent change repaints the underside lines")
	K.frame = K.roomFrame(0.5, 0, K.ACCENT_A)
	K.render:Fire(1 / 60)
	check(K.showsTint(K.bars, 1, K.VIOLET), "a frame with no share takes the accent as well")
	local flashFrame = K.roomFrame(0.5, 0, K.ACCENT_A)
	flashFrame.room.strobe = 0.5
	K.frame = flashFrame
	K.render:Fire(1 / 60)
	check(K.showsTint(K.allLit, 1, K.WHITE), "the room's strobe strength: every part goes Kit's white on the hit")
	check(K.bus.strobe == true, "the room's strobe strength gives the venue's bus.strobe true")
	check(K.showsTint(K.reveals, 1, K.WHITE), "a reveal goes white on the hit, not its built colour")
	K.frame = K.roomFrame(0.5, 0, K.ACCENT_A)
	K.render:Fire(1 / 60)
	check(K.showsTint(K.allLit, 1, K.VIOLET), "the hit over: the accent again")
	K.frame = K.aimAll(0, 0, 1) :: any
	K.render:Fire(1 / 60)
	check(K.showsTint(K.allLit, 0, K.VIOLET), "no room: the built colour")
	check(K.busClear(), "no room: no room field on the venue's bus")
end
-- BASELINE: a room but no row, the wall's own pattern and lift in the accent, moving with the song
local baseline = K.aimAll(0, 0, 1) :: any
baseline.energy = 1
baseline.room = { arch = {}, lasers = {}, hasArch = false, hasLasers = false, hasWash = false, strobe = 0 }
K.frame = baseline
-- a long frame eases the level all the way, so the wall's lift is at its peak
K.render:Fire(100)
local TURN = 2 * math.pi
local function showsWave(t: number): boolean
	for _, l in K.allLit do
		local cols = K.FX.led.LedWalls[K.keyIndex[l.key]].cols
		local wave = (1 + math.cos(TURN * (t / K.D.LED_WAVE - l.col / cols))) / 2
		if not K.near(l.part.Transparency, K.ledT(wave * K.D.LED_PEAK)) then
			return false
		end
	end
	return true
end
-- inside the wave's window (the patterns' second, LED_MODE seconds each)
local T1, T2 = K.D.LED_MODE * 1.25, K.D.LED_MODE * 1.25 + K.D.LED_WAVE * 0.3
K.music.TimePosition = T1
K.render:Fire(1 / 60)
check(showsWave(T1), "a BASELINE frame runs the wall's own pattern and lift on every strip and bar")
local firstT = K.strips[1].part.Transparency
K.music.TimePosition = T2
K.render:Fire(T2 - T1)
check(showsWave(T2) and not K.near(firstT, K.strips[1].part.Transparency), "BASELINE moves them with the song")
check(K.showsTint(K.allLit, 1, K.VIOLET), "BASELINE shows the accent")

-- reduce motion: every part steady at LedPeak, in the accent, whatever the frame or the song's time
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
local held = true
for _, f in { baseline, K.roomFrame(1, 1, K.ACCENT_A) } do
	K.frame = f
	for _, t in { T1, T2, K.D.LED_MODE * 2.5 } do
		K.music.TimePosition = t
		K.render:Fire(1 / 60)
		for _, l in K.allLit do
			held = held and K.near(l.part.Transparency, K.ledT(K.D.LED_PEAK))
		end
	end
end
check(held, "reduce motion holds every strip and bar steady at LedPeak")
check(K.showsTint(K.allLit, 1, K.VIOLET), "reduce motion shows the accent")
local function staffCueChecks()
	-- reduce motion clears the room's fields, at any level the heads report; they come back at every other level
	local levelOf = K.levelsSeen.level
	K.levelsSeen.level = function(): string?
		return K.ClubRave.RAVE
	end
	K.frame = K.washedFrame()
	K.render:Fire(1 / 60)
	check(K.busClear(), "reduce motion leaves wash, LED and strobe off the bus, whatever the heads' level")
	local calmHeld = true
	for _, l in K.allLit do
		calmHeld = calmHeld and K.near(l.part.Transparency, K.ledT(K.D.LED_PEAK))
	end
	check(calmHeld, "reduce motion holds the strips at LedPeak with the bus clear")
	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
	K.render:Fire(1 / 60)
	check(K.busWritten(), "at the heads' Rave the wash, LED and strobe are on the venue's bus")
	check(K.showsLevels(K.allLit, 1), "at the heads' Rave the strips show the bus's levels")
	K.levelsSeen.level = levelOf
	K.render:Fire(1 / 60)
	check(K.busWritten(), "with no heads' level (Club) they are on the venue's bus")

	-- a part streaming out goes back as built and is rebound when it returns
	local out1, run1 = K.strips[1], K.rigRuns[1]
	for _, l in K.strips do
		if l.part:IsDescendantOf(run1) then
			out1 = l
			break
		end
	end
	K.frame = K.roomFrame(1, 1, K.ACCENT_A)
	K.render:Fire(1 / 60)
	run1.DescendantRemoving:Fire(out1.part)
	check(K.litAtBuilt({ out1 }), "a strip part streaming out goes back as built")
	K.render:Fire(1 / 60)
	check(K.litAtBuilt({ out1 }), "a part streamed out isn't written")
	run1.DescendantAdded:Fire(out1.part)
	K.render:Fire(1 / 60)
	check(K.showsLevels({ out1 }, 1), "a strip part streaming back is rebound")
	-- a whole run
	K.fixtureRemoved:Fire(run1)
	check(
		K.litAtBuilt({ out1 }) and K.live(run1.DescendantAdded) == 0,
		"a run streaming out goes back as built, its signals off"
	)
	K.render:Fire(1 / 60)
	K.fixtureAdded:Fire(run1)
	K.render:Fire(1 / 60)
	check(K.showsLevels({ out1 }, 1) and K.live(run1.DescendantAdded) == 1, "a run streaming back is bound again")
	-- a bar's lens
	local lensOut = K.bars[1]
	K.removing:Fire(lensOut.part)
	check(K.litAtBuilt({ lensOut }), "a bar's lens streaming out goes back as built")
	K.render:Fire(1 / 60)
	check(K.litAtBuilt({ lensOut }), "a lens streamed out isn't written")
	K.added:Fire(lensOut.part)
	K.render:Fire(1 / 60)
	check(K.showsLevels({ lensOut }, 1), "a bar's lens streaming back is rebound")
	-- a Reveal model streams whole, as a child of the section
	do
		local m = K.revealModels[1]
		local out: { StadiumRenderKit.Lit } = {}
		for _, l in K.reveals do
			if l.part:IsDescendantOf(m) then
				table.insert(out, l)
			end
		end
		K.stadiumRemoved:Fire(m)
		check(K.litAtBuilt(out), "a reveal model streaming out goes back as built")
		K.render:Fire(1 / 60)
		check(K.litAtBuilt(out), "a reveal model streamed out isn't written")
		check(K.live(m.DescendantAdded) == 0, "a reveal model streamed out keeps no connection")
		K.stadiumAdded:Fire(m)
		K.render:Fire(1 / 60)
		check(K.showsLevels(out, 1), "a reveal model streaming back is rebound")
	end
	-- an underside line alone, its whole chunk, and a line while its side strip is away
	do
		local one = K.lines[1]
		K.frameModel.DescendantRemoving:Fire(one.part)
		check(K.litAtBuilt({ one }), "an underside line streaming out goes back as built")
		K.render:Fire(1 / 60)
		check(K.litAtBuilt({ one }), "an underside line streamed out isn't written")
		K.frameModel.DescendantAdded:Fire(one.part)
		K.render:Fire(1 / 60)
		check(K.showsLevels({ one }, 1), "an underside line streaming back is rebound on its sample")
		K.frameModel.DescendantRemoving:Fire(K.lineChunk)
		for _, l in K.lines do
			K.frameModel.DescendantRemoving:Fire(l.part)
		end
		check(K.litAtBuilt(K.lines), "the underside chunk streaming out goes back as built")
		K.render:Fire(1 / 60)
		check(K.litAtBuilt(K.lines), "the underside chunk streamed out isn't written")
		K.frameModel.DescendantAdded:Fire(K.lineChunk)
		for _, l in K.lines do
			K.frameModel.DescendantAdded:Fire(l.part)
		end
		K.render:Fire(1 / 60)
		check(K.showsLevels(K.lines, 1), "the underside chunk streaming back is rebound on the same samples")
		local away = K.lineStrip[one.part]
		away.part.Parent.DescendantRemoving:Fire(away.part)
		K.render:Fire(1 / 60)
		check(K.showsLevels({ one }, 1), "a line keeps its sample while its side strip is away")
		away.part.Parent.DescendantAdded:Fire(away.part)
		K.render:Fire(1 / 60)
		check(K.showsLevels({ one, away }, 1), "the side strip back, both move together")
	end
	check(K.cornersAtBuilt(), "the column-corner strips never change while the show runs")
	-- no music: every part as built, with the rig
	K.tagRemoved:Fire(K.music)
	K.render:Fire(1 / 60)
	check(K.litAtBuilt(K.allLit), "no music leaves every strip and bar as built")
	K.tagAdded:Fire(K.music)
	K.render:Fire(1 / 60)
	check(K.showsLevels(K.allLit, 1), "the music back, they move again")
	check(K.cueCalls.clear >= 1, "no music clears the staff's cue")
	-- a staff cue's strips: full or dark in place of the room's levels, the room's again the next frame
	local function allAt(t: number): boolean
		for _, l in K.allLit do
			if not K.near(l.part.Transparency, t) then
				return false
			end
		end
		return true
	end
	K.cueCalls.over = { dark = false, lit = true }
	K.render:Fire(1 / 60)
	check(allAt(K.ledT(K.D.LED_PEAK)), "a cue's lit holds every strip, bar and reveal full")
	local beforeCueTint = K.frame
	local cueFlash = K.roomFrame(0.5, 0, K.ACCENT_A)
	cueFlash.room.strobe = 0.5
	K.frame = cueFlash
	K.render:Fire(1 / 60)
	check(
		allAt(K.ledT(K.D.LED_PEAK)) and K.showsTint(K.allLit, 1, K.VIOLET),
		"a cue's lit holds the accent through the room's flash"
	)
	K.frame = beforeCueTint
	K.cueCalls.over = { dark = false, lit = false }
	K.render:Fire(1 / 60)
	check(allAt(K.ledT(0)), "a cue's unlit holds every strip, bar and reveal dark")
	K.cueCalls.over = nil
	K.render:Fire(1 / 60)
	check(K.showsLevels(K.allLit, 1), "the cue over, the room's levels again")
	do
		-- every head, cone, laser and wash light's level now
		local function levelsNow(): { any }
			local out: { any } = {}
			local function take(root: any)
				for _, d in root:GetDescendants() do
					if d.ClassName == "Beam" or d.ClassName == "SpotLight" then
						table.insert(out, d.Enabled)
						table.insert(out, d.Brightness)
						table.insert(out, d.Transparency or false)
					end
				end
			end
			take(K.rigModel)
			local drawnCones = K.Mock.workspace:FindFirstChild(K.StadiumRigNames.ConesFolder)
			if drawnCones ~= nil then
				take(drawnCones)
			end
			return out
		end
		local function changes(a: { any }, b: { any }): number
			local n = 0
			for i, v in a do
				n += if v ~= b[i] then 1 else 0
			end
			return n
		end
		-- a frame with the room's levels whose heads stand at level, and the lasers' engine frame at level
		local function pulsing(level: number): any
			local f = K.roomFrame(1, 0, K.ACCENT_A)
			local aimed: any = K.aimAll(0, 0, level)
			f.heads, f.headCount = aimed.heads, aimed.headCount
			return f
		end
		local pulseUp, pulseDown = pulsing(1), pulsing(0.25)
		local engineUp, engineDown = K.builtFrame(1), K.builtFrame(0.25)
		K.frame, K.engineNow = pulseUp, engineUp
		K.render:Fire(1 / 60)
		local was = levelsNow()
		K.frame, K.engineNow = pulseDown, engineDown
		K.render:Fire(1 / 60)
		check(changes(was, levelsNow()) > 0, "with no cue the frames' pulse changes the heads' and lasers' levels")

		local cap = K.venue.Show.Flash.MaxRate
		local cueAt = 2000
		local span = K.ClubLightsConfig.Span[K.ClubLightsNames.Kind.Strobe]
		local cueAttrs: { [string]: any } = {
			[K.ClubLightsNames.Attr.Kind] = K.ClubLightsNames.Kind.Strobe,
			[K.ClubLightsNames.Attr.At] = cueAt,
			[K.ClubLightsNames.Attr.Until] = cueAt + span,
		}
		local function cueRead(name: string): unknown
			return cueAttrs[name]
		end
		local rules = K.StadiumLightsRules.new({
			flashGap = 1 / cap,
			flashOn = K.Kit.ClubLife.Show.Flash.OnSeconds,
			warn = function() end,
		})
		K.StadiumLightsRules.read(rules, cueRead)
		local heldLevels = levelsNow()
		local levelChanges, flashCount, litBefore = 0, 0, false
		local burstFrames = 240
		for i = 0, burstFrames - 1 do
			local now = cueAt + span * i / burstFrames
			K.frame = if i % 2 == 0 then pulseUp else pulseDown
			K.engineNow = if i % 2 == 0 then engineUp else engineDown
			K.cueCalls.over = K.StadiumLightsRules.step(rules, K.TRACK, 20, false, now, cueRead)
			K.render:Fire(span / burstFrames)
			local levels = levelsNow()
			levelChanges += changes(heldLevels, levels)
			heldLevels = levels
			local litNow = K.near(K.strips[1].part.Transparency, K.ledT(K.D.LED_PEAK))
			flashCount += if litNow and not litBefore then 1 else 0
			litBefore = litNow
		end
		K.cueCalls.over, K.engineNow = nil, nil
		check(levelChanges == 0, `a STROBE BURST changes no head, cone or laser level ({levelChanges})`)
		check(flashCount > 0 and flashCount / span <= cap, `the strips flash within the cap ({flashCount} in {span} s)`)
		K.frame = K.roomFrame(1, 1, K.ACCENT_A)
		K.render:Fire(1 / 60)
		check(K.showsLevels(K.allLit, 1), "the burst over, the room's levels again")
	end
end
staffCueChecks()
-- the tower lines and the stadium wall's runs (its Stadium.Show.Runs and the towers' collar band, Towers.WallLineDomains,
-- present only while the Towers section publishes it) have no parts in this rig, so their fixtures are all StadiumStrips
-- says
local towerLines = K.SeoulPlan.Towers.WallLineDomains
local towerLineCount = if towerLines ~= nil then #towerLines else 0
local TOWER_GAP = `{#K.SeoulShowPlan.Towers.ArchDomains + #K.SeoulPlan.Stadium.Show.Runs + towerLineCount} of `
local noWarn = true
for _, message in K.Mock.warnings do
	local towerGap = string.find(message, TOWER_GAP, 1, true) ~= nil
		and string.find(message, "LED fixtures have no part yet", 1, true) ~= nil
	noWarn = noWarn and (towerGap or string.find(message, "StadiumStrips", 1, true) == nil)
end
check(noWarn, `the rig's runs and bars warn nothing ({K.Mock.warnings[1]})`)

-- stop: Transparency and Color as built, nothing left connected
local cueStops = K.cueCalls.stop
K.frame = K.washedFrame()
K.render:Fire(1 / 60)
check(K.busWritten(), "before stop the room's fields are on the venue's bus")
K.tagRemoved:Fire(K.music)
K.render:Fire(1 / 60)
check(K.busClear(), "no music clears the room's fields")
K.tagAdded:Fire(K.music)
K.render:Fire(1 / 60)
check(K.busWritten(), "the music back, the room's fields again")
leds.scope:clean()
leds.release()
check(K.busClear(), "stop clears the room's fields")
check(K.cueCalls.stop == cueStops + 1, "stop stops the staff's cues")
check(K.litAtBuilt(K.allLit), "stop restores every strip's and bar's Transparency and Color")
check(K.cornersAtBuilt(), "the column-corner strips are as built after stop")
check(
	K.live(K.frameModel.DescendantAdded) == 0 and K.live(K.frameModel.DescendantRemoving) == 0,
	"stop disconnects the Frame's signals"
)
check(K.live(K.fixtureAdded) == 0 and K.live(K.fixtureRemoved) == 0, "stop disconnects the fixture tag")
local runsOff = true
for _, run in K.rigRuns do
	runsOff = runsOff and K.live(run.DescendantAdded) == 0 and K.live(run.DescendantRemoving) == 0
end
check(
	runsOff and K.live(K.added) == 0 and K.live(K.removing) == 0,
	"stop disconnects every run's and the rig's signals"
)
check(K.live(K.stadiumAdded) == 0 and K.live(K.stadiumRemoved) == 0, "stop disconnects the Stadium section's signals")

-- runs anywhere: a tagged model outside the rig and a tagged part alone, on a rig that holds none of them
local function outsidePart(parent: any, domain: any, sample: any): any
	local part = K.Mock.new("Part")
	part.Name = "Part"
	part.Transparency = 0
	part.Color = K.lerpable(K.Kit.LightColorLed)
	part:SetAttribute(K.SN.ShowDomain, domain)
	part:SetAttribute(K.SN.ShowSample, sample)
	part.Parent = parent
	return part
end
local WALL1 = K.FX.led.LedWalls[1]
local function tower(venueId: string): any
	local m = K.Mock.new("Model")
	m.Name = "TowerRun"
	m:AddTag(K.VenueNames.Tag.Fixture)
	m:SetAttribute(K.VenueNames.Attr.Venue, venueId)
	K.runSignals(m)
	m.Parent = K.Mock.workspace
	return m
end
local emptyRig = K.Mock.new("Model")
emptyRig.DescendantAdded, emptyRig.DescendantRemoving = K.signal(), K.signal()
local towerRun = tower(K.venue.Id)
local towerPart = outsidePart(towerRun, WALL1.domainId, 1)
local foreign = tower("elsewhere")
local foreignPart = outsidePart(foreign, WALL1.domainId, 1)
local linePart = outsidePart(K.Mock.workspace, WALL1.domainId, 2)
linePart:AddTag(K.VenueNames.Tag.Fixture)
linePart:SetAttribute(K.VenueNames.Attr.Venue, K.venue.Id)
K.Mock.clearWarnings()
local towerScope = K.Scope.new()
local look = {
	dim = K.D.LED_DIM,
	ledMode = K.D.LED_MODE,
	ledWave = K.D.LED_WAVE,
	ledBright = K.Kit.Light.ClubLedWall.Brightness,
	ledBase = K.D.LED_BASE,
	ledPeak = K.D.LED_PEAK,
	ledKnee = K.D.LED_KNEE,
}
local function stripsOver(rigOf: any, walls: { any }, barsOf: any): any
	return K.StadiumStrips.new({
		venueId = K.venue.Id,
		rig = rigOf,
		walls = walls,
		bars = barsOf,
		look = look,
		accents = { [K.ACCENT_A] = K.Kit.LightColorUv, [K.ACCENT_B] = K.Kit.ClubLife.Rave.RedLight },
		colorSteps = K.venue.Rave.ColorSteps,
		watch = K.RigWatch.new(rigOf, towerScope),
		scope = towerScope,
		warn = K.record,
	})
end
-- the rig's run fixtures: these strips bind no bars
local runWalls = table.clone(K.FX.led.LedWalls)
table.remove(runWalls, K.keyIndex[K.REVEALS.key])
table.remove(runWalls, K.keyIndex[K.BAR_KEY])
local towerStrips = stripsOver(emptyRig, runWalls, nil)
local levels: { [string]: { number } } = {}
local function fullLevels(on: number)
	for _, f in K.FX.led.LedWalls do
		levels[f.key] = table.create(f.cols, on)
	end
end
fullLevels(1)
local parts0, runs0 = K.StadiumStrips.counts(towerStrips)
check(runs0 == #K.rigRuns + 2, `every tagged run of the venue is held, wherever it stands ({runs0})`)
K.StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
check(
	parts0 == #K.strips + 2 and towerPart.Transparency == 0,
	"a tagged model outside the rig and a tagged part are bound"
)
check(K.near(linePart.Transparency, 0) and foreignPart.Transparency == 0, "another venue's run is left alone")
fullLevels(0.5)
K.StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
check(K.near(towerPart.Transparency, K.ledT(0.5)), "a tagged model outside the rig moves with its domain's level")
check(K.near(linePart.Transparency, K.ledT(0.5)), "a tagged part alone moves with its domain's level")
check(K.near(K.strips[1].part.Transparency, K.ledT(0.5)), "the rig's runs bind with no rig to look under")
check(foreignPart.Transparency == 0, "another venue's part stays as built")
-- each strip's hit (VenueLevel.strips, by wall key) at v
local function hitsAt(v: number): { [string]: number }
	local hits: { [string]: number } = {}
	for _, f in K.FX.led.LedWalls do
		hits[f.key] = v
	end
	return hits
end
-- a hit lifts the strips: the room's levels held at least LED_PEAK times the hit, and a louder level kept
fullLevels(0)
K.StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0, hitsAt(1))
check(K.near(towerPart.Transparency, K.ledT(K.D.LED_PEAK)), "a hit lifts a dark panel to LED_PEAK")
fullLevels(0)
K.StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0, hitsAt(0))
check(K.near(towerPart.Transparency, K.ledT(0)), "with the hit gone it's the room's level again")
-- each strip its own hit: a wall whose limiter refused keeps its level while another lifts
fullLevels(0)
local refused = hitsAt(1)
refused[WALL1.key] = 0
K.StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0, refused)
check(K.near(towerPart.Transparency, K.ledT(0)), "a strip refused its hit keeps its level")
check(levels[K.FX.led.LedWalls[2].key][1] == K.D.LED_PEAK, "the strip beside it lifts to LED_PEAK")
fullLevels(0.9)
K.StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0, hitsAt(1))
check(K.near(towerPart.Transparency, K.ledT(0.9)), "a level over LED_PEAK stays its own")
fullLevels(0.5)
local late = tower(K.venue.Id)
local latePart = outsidePart(late, WALL1.domainId, 3)
K.fixtureAdded:Fire(late)
local arrived = outsidePart(late, WALL1.domainId, 4)
late.DescendantAdded:Fire(arrived)
K.StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
check(
	K.near(latePart.Transparency, K.ledT(0.5)) and K.near(arrived.Transparency, K.ledT(0.5)),
	"a run tagged later and a part arriving in it are taken"
)
-- a sample broken in two parts: each its own panel, both lit as one
local half = outsidePart(late, WALL1.domainId, 4)
late.DescendantAdded:Fire(half)
K.StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
check(
	K.near(arrived.Transparency, K.ledT(0.5)) and K.near(half.Transparency, K.ledT(0.5)),
	"both parts of one sample light as that sample"
)
late.DescendantRemoving:Fire(half)
half.Parent = nil
check(
	#K.Mock.warnings == 1 and string.find(K.Mock.warnings[1], TOWER_GAP, 1, true) ~= nil,
	`good runs warn only of the tower lines' fixtures with no part yet ({K.Mock.warnings[1]})`
)

-- a tower-line domain (Towers.ArchDomains): a Fixture-tagged model outside the rig, parts named Part
local TOWER_ID = K.SeoulShowPlan.Towers.ArchDomains[1].id
local TOWER_FX = nil
for _, f in K.FX.led.LedWalls do
	if f.domainId == TOWER_ID then
		TOWER_FX = f
	end
end
check(TOWER_FX ~= nil, "SeoulRoom.fixtures covers a tower-line domain")
if TOWER_FX ~= nil then
	local lineRun = tower(K.venue.Id)
	local linePieces = outsidePart(lineRun, TOWER_FX.domainId, 1)
	K.fixtureAdded:Fire(lineRun)
	fullLevels(0.5)
	K.StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
	check(K.near(linePieces.Transparency, K.ledT(0.5)), "a tower-line part moves with its domain's level")
	local base = linePieces.Color
	K.StadiumStrips.write(towerStrips, nil, 1, K.ACCENT_A, 0, false, 0)
	check(
		K.near(linePieces.Color.R, K.VIOLET.x) and K.near(linePieces.Color.B, K.VIOLET.z),
		"a tower-line part takes the accent at a full share"
	)
	check(
		not K.near(base.R, linePieces.Color.R) or not K.near(base.B, linePieces.Color.B),
		"the tint changed its Color"
	)
end

-- bad attributes warn once and crash nothing
K.Mock.clearWarnings()
local bad = tower(K.venue.Id)
local badParts = {
	outsidePart(bad, WALL1.domainId, WALL1.cols + 1),
	outsidePart(bad, WALL1.domainId, 0),
	outsidePart(bad, WALL1.domainId, "one"),
	outsidePart(bad, "no.such.domain", 1),
	outsidePart(bad, "no.other.domain", 1),
}
K.fixtureAdded:Fire(bad)
K.StadiumStrips.write(towerStrips, levels, nil, nil, 0, false, 0)
local badStay = true
for _, part in badParts do
	badStay = badStay and part.Transparency == 0
end
check(badStay, "a part with bad attributes stays as built")
check(
	K.warnedWith("outside its domain") == 1,
	`a sample outside its domain warns once ({K.warnedWith("outside its domain")})`
)
check(K.warnedWith("bad ShowDomain") == 1, `a bad attribute warns once ({K.warnedWith("bad ShowDomain")})`)
check(K.warnedWith("no LED fixture") == 1, `a domain with no fixture warns once ({K.warnedWith("no LED fixture")})`)
towerScope:clean()
K.StadiumStrips.rest(towerStrips)
check(towerPart.Transparency == 0 and K.strips[1].part.Transparency == K.strips[1].built, "rest puts them all back")

-- the underside lines on a small stand-in: a Frame arriving late, lines arriving before and after strips
do
	K.Mock.clearWarnings()
	local home = K.Mock.new("Model")
	home.ChildAdded = K.signal()
	local standIn = K.Mock.new("Model")
	standIn.DescendantAdded, standIn.DescendantRemoving = K.signal(), K.signal()
	standIn.Parent = home
	local underScope = K.Scope.new()
	local underStrips = K.StadiumStrips.new({
		venueId = K.venue.Id,
		rig = standIn,
		walls = runWalls,
		look = look,
		accents = { [K.ACCENT_A] = K.Kit.LightColorUv, [K.ACCENT_B] = K.Kit.ClubLife.Rave.RedLight },
		colorSteps = K.venue.Rave.ColorSteps,
		watch = K.RigWatch.new(standIn, underScope),
		scope = underScope,
		underside = true,
		warn = K.record,
	})
	K.StadiumStrips.write(underStrips, levels, nil, nil, 0, false, 0)
	K.StadiumStrips.write(underStrips, levels, nil, nil, 0, false, 0)
	check(K.warnedWith("no ring underside line") == 1, "no underside line warns once, at the first write")
	local steel = K.Mock.new("Model")
	steel.Name = K.StadiumRigNames.FrameModel
	K.runSignals(steel)
	steel.Parent = home
	home.ChildAdded:Fire(steel)
	check(K.live(steel.DescendantAdded) == 1, "a Frame arriving late is watched")
	local function chunkOf(name: string): any
		local m = K.Mock.new("Model")
		m.Name = name
		m.Parent = steel
		return m
	end
	-- the only thing StadiumStrips reads of these parts' place
	local function frameAt(x: number): any
		return { Position = { X = x, Y = 0, Z = 0 } }
	end
	local function linePartAt(chunk: any, x: number): any
		local part = K.Mock.new("Part")
		part.Transparency = 0
		part.Color = K.lerpable(K.Kit.LightColorLed)
		part.CFrame = frameAt(x)
		part.Parent = chunk
		steel.DescendantAdded:Fire(part)
		return part
	end
	local function runStripAt(col: number, x: number): any
		local run = tower(K.venue.Id)
		run.Parent = standIn
		local part = outsidePart(run, WALL1.domainId, col)
		part.CFrame = frameAt(x)
		K.fixtureAdded:Fire(run)
		return part
	end
	local function levelled(col: number): { [string]: { number } }
		local out = table.clone(levels)
		local row = table.create(WALL1.cols, 0)
		row[col] = 1
		out[WALL1.key] = row
		return out
	end
	local early = linePartAt(chunkOf(K.StadiumRigNames.RingLinesChunk), 10)
	local overflow = linePartAt(chunkOf(K.StadiumRigNames.RingLinesChunk .. K.StadiumRigNames.ChunkSep .. "2"), 10)
	local columnNeon = linePartAt(chunkOf(K.COLUMNS_CHUNK :: string), 10)
	K.StadiumStrips.write(underStrips, levelled(1), nil, nil, 0, false, 0)
	check(early.Transparency == 0 and overflow.Transparency == 0, "a line with no strip yet stays as built")
	local far = runStripAt(1, 100)
	K.StadiumStrips.write(underStrips, levelled(1), nil, nil, 0, false, 0)
	check(K.near(early.Transparency, K.ledT(1)), "a side strip binding takes a waiting line")
	check(K.near(overflow.Transparency, K.ledT(1)), "an overflow chunk's line is taken the same")
	local nearer = runStripAt(2, 12)
	K.StadiumStrips.write(underStrips, levelled(2), nil, nil, 0, false, 0)
	check(K.near(early.Transparency, K.ledT(1)), "a nearer strip binding moves the line to its sample")
	K.StadiumStrips.write(underStrips, levelled(1), nil, nil, 0, false, 0)
	check(K.near(early.Transparency, K.ledT(0)), "the line no longer follows the far strip")
	check(columnNeon.Transparency == 0, "a Neon part in another chunk of the Frame stays as built")
	local late2 = linePartAt(early.Parent, 11)
	K.StadiumStrips.write(underStrips, levelled(2), nil, nil, 0, false, 0)
	check(K.near(late2.Transparency, K.ledT(1)), "a line arriving late takes its nearest strip at once")
	steel.DescendantRemoving:Fire(early)
	check(early.Transparency == 0, "a line leaving goes back as built")
	local parts1 = select(1, K.StadiumStrips.counts(underStrips))
	underScope:clean()
	K.StadiumStrips.rest(underStrips)
	check(overflow.Transparency == 0 and late2.Transparency == 0, "rest puts the lines back")
	check(
		parts1 > 0 and K.live(steel.DescendantAdded) == 0 and K.live(home.ChildAdded) == 0,
		"the scope disconnects the Frame's signals"
	)
	far.Parent:Destroy()
	nearer.Parent:Destroy()
end

-- UndersideMap alone
do
	local seated: { [string]: string? } = {}
	local function moved(line: string, key: string, col: number)
		seated[line] = `{key}{col}`
	end
	local a = K.UndersideMap.new(moved)
	K.UndersideMap.addSide(a, "w", 1, 0, 0)
	K.UndersideMap.addSide(a, "w", 2, 10, 0)
	K.UndersideMap.addSide(a, "v", 1, 0, 20)
	K.UndersideMap.addLine(a, "l", 8, 1)
	check(seated.l == "w2", "a line takes its nearest strip, horizontally")
	local b = K.UndersideMap.new(moved)
	K.UndersideMap.addLine(b, "m", 8, 1)
	check(seated.m == nil, "a line with no strip has no sample")
	K.UndersideMap.addSide(b, "v", 1, 0, 20)
	check(seated.m == "v1", "the first strip takes it")
	K.UndersideMap.addSide(b, "w", 1, 0, 0)
	check(seated.m == "w1", "a nearer one seated it")
	seated.m = nil
	K.UndersideMap.addSide(b, "w", 2, 10, 0)
	check(seated.m == "w2", "and the nearest of all holds it, whatever the order")
	seated.m = nil
	local held = #b.sides
	K.UndersideMap.addSide(b, "w", 2, 10, 0)
	check(seated.m == nil and #b.sides == held, "a sample seen at that place is ignored, streaming back")
	K.UndersideMap.removeLine(b, "m")
	K.UndersideMap.addSide(b, "x", 1, 8, 1)
	check(seated.m == nil and K.UndersideMap.lineCount(b) == 0, "a line gone hears nothing")
	-- a sample broken in two: each half a side at its own place, whatever the order
	local arrivals = {
		{ { "w", 1, 0, 0 }, { "w", 1, 10, 0 }, { "v", 1, 8, 0 } },
		{ { "w", 1, 10, 0 }, { "w", 1, 0, 0 }, { "v", 1, 8, 0 } },
		{ { "v", 1, 8, 0 }, { "w", 1, 0, 0 }, { "w", 1, 10, 0 } },
		{ { "v", 1, 8, 0 }, { "w", 1, 10, 0 }, { "w", 1, 0, 0 } },
	}
	for n, order in arrivals do
		local onHalves: { [string]: string? } = {}
		local c = K.UndersideMap.new(function(line: string, key: string, col: number)
			onHalves[line] = `{key}{col}`
		end)
		K.UndersideMap.addLine(c, "far", 10, 1)
		K.UndersideMap.addLine(c, "near", 1, 1)
		K.UndersideMap.addLine(c, "other", 7.5, 0)
		for _, side in order do
			K.UndersideMap.addSide(c, side[1] :: string, side[2] :: number, side[3] :: number, side[4] :: number)
		end
		K.UndersideMap.addLine(c, "late", 10, 1)
		check(
			onHalves.far == "w1" and onHalves.near == "w1" and onHalves.other == "v1" and onHalves.late == "w1",
			`a line takes its nearest half of a broken sample, in any order ({n})`
		)
	end
	local told = 0
	local d = K.UndersideMap.new(function()
		told += 1
	end)
	K.UndersideMap.addLine(d, "l", 9, 0)
	K.UndersideMap.addSide(d, "w", 1, 0, 0)
	K.UndersideMap.addSide(d, "w", 1, 10, 0)
	check(told == 1, "a line moving between a sample's halves isn't a change")
end

-- a fixture with no part warns once, at the first write
K.Mock.clearWarnings()
local lonelyWalls = table.clone(runWalls)
table.insert(lonelyWalls, { domainId = "no.parts", key = "no.parts", cols = 1, rows = 1 })
local lonely = stripsOver(emptyRig, lonelyWalls, nil)
K.StadiumStrips.write(lonely, nil, nil, nil, 0, false, 0)
K.StadiumStrips.write(lonely, nil, nil, nil, 0, false, 0)
check(K.warnedWith("have no part yet") == 1, `a fixture with no part warns once ({K.warnedWith("have no part yet")})`)
towerScope:clean()
K.StadiumStrips.rest(lonely)
for _, m in { towerRun, foreign, late, bad, linePart } do
	m:Destroy()
end

-- LedWalls off: the session writes none of them and takes no fixtures
K.Mock.clearWarnings()
local offVenue: any = table.clone(K.venue)
local offShow: any = table.clone(K.venue.Show)
offShow.Families = table.clone(K.venue.Show.Families)
offShow.Families.LedWalls = false
offVenue.Show = offShow
local offSession = K.startSession(offVenue, K.handle)
check(K.live(K.fixtureAdded) == 0, "LedWalls off watches no fixture tag")
K.frame = K.roomFrame(1, 1, K.ACCENT_A)
K.render:Fire(1 / 60)
check(K.litAtBuilt(K.allLit), "LedWalls off leaves every strip and bar as built")
check(K.warnedWith("StadiumStrips") == 0, "LedWalls off warns nothing of the strips")
check(K.bus.led == nil and K.bus.strobe == false, "LedWalls off leaves bus.led nil; the other room fields still write")
offSession.scope:clean()
offSession.release()

-- a venue with no published Rave has no head levels: the room's fields are at Club, and off under reduce motion
K.Mock.clearWarnings()
local noRave: any = table.clone(K.venue)
noRave.Rave = table.clone(K.venue.Rave)
local noRaveSession = K.startSession(noRave, K.handle)
check(K.warnedWith("no published values") == 1, "a venue's Rave with no published values warns once")
K.frame = K.washedFrame()
K.render:Fire(1 / 60)
check(K.busWritten(), "with no head levels the room's fields are on the venue's bus")
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
K.render:Fire(1 / 60)
check(K.busClear(), "with no head levels reduce motion clears them")
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
noRaveSession.scope:clean()
noRaveSession.release()

-- the ring runs' patterns (StadiumLedPatterns, brief 57) on a logged track: a frame with no room row shows the patterns'
-- own levels on the rig's runs, not one level for all; reduce motion holds them at LedPeak, a flat room row leaves the
-- runs to the patterns, and a shaped room row's levels win
do
	local TrackData = require("../client/Show/TrackData")
	local Seams, Patterns = K.modules.StadiumLedSeams, K.modules.StadiumLedPatterns
	local plan = K.SeoulShowPlan.Production
	local function reference(): any
		return Patterns.new({
			rows = plan.ArchDomains,
			sectorPrefix = plan.Names.Zone.SectorPrefix,
			values = K.Kit.StadiumLedPatterns,
			maxRate = K.venue.Show.Flash.MaxRate,
			allowFlash = function(): boolean
				return true
			end,
			warn = K.record,
		})
	end
	-- a time in a groove's alternation, mid step, on the first logged track that has one
	local ref = reference()
	local seams = Seams.steps(TrackData, K.Kit.LaserEngine.Sections, function() end)
	local key: string?, at = nil, 0
	local MID_LOW, MID_HIGH, SCAN = 0.3, 0.7, 0.5
	for k, analysis in TrackData do
		local t = 0
		while key == nil and t < analysis.duration do
			local now = Seams.stepAt(seams, k, t)
			if
				now ~= nil
				and now.step == Seams.Step.Groove
				and Patterns.patternOf(ref, now) == Patterns.Pattern.Alternate
				and now.beat % 1 > MID_LOW
				and now.beat % 1 < MID_HIGH
			then
				key, at = k, t
			end
			t += SCAN
		end
		if key ~= nil then
			break
		end
	end
	check(key ~= nil, "a logged track plays a groove's alternation")
	local handle = table.clone(K.handle)
	handle.tracks = { [K.TRACK] = TrackData[key :: string] }
	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
	-- the earlier sessions' stand-in track has no logged analysis, and their room-row frames warn of it too
	local ringWarnsBefore = K.warnedWith("ring LEDs")
	local ringSession = K.startSession(K.venue, handle)
	K.frame = baseline
	K.music.TimePosition = at
	K.render:Fire(1 / 60)
	local want = Patterns.frame(ref, Seams.stepAt(seams, key, at), 1 / 60, 0)
	local matches, lit, unlit = true, 0, 0
	for _, l in K.strips do
		local level = want[l.key][l.col]
		matches = matches and K.near(l.part.Transparency, K.ledT(level))
		lit += if level > 0 then 1 else 0
		unlit += if level > 0 then 0 else 1
	end
	check(matches, "with no room row the rig's runs show the ring patterns' levels")
	check(lit > 0 and unlit > 0, `the runs aren't one unison level ({lit} lit, {unlit} unlit)`)
	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
	K.render:Fire(1 / 60)
	local ringHeld = true
	for _, l in K.strips do
		ringHeld = ringHeld and K.near(l.part.Transparency, K.ledT(K.D.LED_PEAK))
	end
	check(ringHeld, "reduce motion holds the ring runs at LedPeak, no pattern")
	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
	-- a flat room row (every sample at one level, as a row at or under the arch's floor gives): the ring runs show the
	-- patterns, not one unison level, and the bars and reveals keep the room's level. A long frame: the last beat's hit
	-- has eased off
	K.frame = K.roomFrame(0, 1, K.ACCENT_A)
	K.render:Fire(100)
	local flatMatches, flatLit, flatUnlit = true, 0, 0
	for _, l in K.strips do
		local level = want[l.key][l.col]
		flatMatches = flatMatches and K.near(l.part.Transparency, K.ledT(level))
		flatLit += if level > 0 then 1 else 0
		flatUnlit += if level > 0 then 0 else 1
	end
	check(K.bus.led ~= nil, "the flat row is on the bus")
	check(flatMatches and flatLit > 0 and flatUnlit > 0, "a flat room row leaves the ring runs to the patterns")
	check(K.showsLevels(K.bars, 0) and K.showsLevels(K.reveals, 0), "the bars and reveals keep a flat row's level")
	-- a shaped row later in the same bar: the bar's decision holds, the runs keep the patterns
	K.frame = K.roomFrame(1, 1, K.ACCENT_A)
	K.render:Fire(1 / 60)
	local latched = true
	for _, l in K.strips do
		latched = latched and K.near(l.part.Transparency, K.ledT(want[l.key][l.col]))
	end
	check(latched, "a shaped row within the flat row's bar leaves the runs to the patterns until the bar ends")
	-- the next bar's first frame decides again; a long frame: the last beat's hit has eased off, so the room's levels
	-- show as they are
	local now = Seams.stepAt(seams, key, at)
	K.music.TimePosition = at + K.Kit.LaserEngine.Sections.BarBeats / (now :: any).bps
	K.render:Fire(100)
	check(K.showsLevels(K.strips, 1), "a shaped room row's levels win over the ring patterns at the next bar")
	check(K.warnedWith("ring LEDs") == ringWarnsBefore, "a logged track warns nothing of the ring LEDs")
	ringSession.scope:clean()
	ringSession.release()
end

-- StadiumStrips.write: the ring patterns' levels show on the walls they hold and the room's on the rest; a hit lifts the
-- room's, never the patterns'
do
	local WALL2 = runWalls[2]
	local key, ringLevels = WALL1.key, {}
	ringLevels[key] = table.create(WALL1.cols, 0)
	levels[key] = table.create(WALL1.cols, 0.9)
	levels[WALL2.key] = table.create(WALL2.cols, 0.9)
	local ringScope = K.Scope.new()
	local ringRun = tower(K.venue.Id)
	local ringPart = outsidePart(ringRun, WALL1.domainId, 1)
	local roomPart = outsidePart(ringRun, WALL2.domainId, 1)
	local ringStrips = K.StadiumStrips.new({
		venueId = K.venue.Id,
		rig = emptyRig,
		walls = runWalls,
		look = look,
		accents = {},
		colorSteps = K.venue.Rave.ColorSteps,
		watch = K.RigWatch.new(emptyRig, ringScope),
		scope = ringScope,
		warn = K.record,
	})
	K.StadiumStrips.write(ringStrips, levels, nil, nil, 0, false, 0, nil, ringLevels)
	check(K.near(ringPart.Transparency, K.ledT(0)), "the ring patterns' levels show on the walls they hold")
	check(K.near(roomPart.Transparency, K.ledT(0.9)), "the room's levels show on the walls the patterns leave")
	check(levels[key][1] == 0.9, "the room's own lists are left as RoomLed filled them")
	K.StadiumStrips.write(ringStrips, levels, nil, nil, 0, false, 0, hitsAt(1), ringLevels)
	check(K.near(ringPart.Transparency, K.ledT(0)), "a hit never lifts the patterns' levels")
	check(
		K.near(roomPart.Transparency, K.ledT(math.max(0.9, K.D.LED_PEAK))),
		"a hit lifts the room's levels beside the patterns'"
	)
	K.StadiumStrips.write(ringStrips, levels, nil, nil, 0, false, 0, nil, nil)
	check(K.near(ringPart.Transparency, K.ledT(0.9)), "with no patterns the room's levels show on every wall")
	K.StadiumStrips.write(ringStrips, nil, nil, nil, 0, false, 0, hitsAt(1), ringLevels)
	check(K.near(ringPart.Transparency, K.ledT(0)), "with no room levels the patterns' show, unlifted by a hit")
	ringScope:clean()
	K.StadiumStrips.rest(ringStrips)
	ringRun:Destroy()
end

K.finish()
