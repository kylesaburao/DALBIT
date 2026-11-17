--!strict
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/stadium_render_fixtures.luau kit studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulProduction.luau studio/context/SeoulProductionSound.luau studio/club/client/StadiumHeads.luau studio/club/client/LaserFan.luau studio/club/client/StadiumRig.luau studio/context/seoul_production_fixtures.py studio/club/client/StadiumCones.luau studio/club/client/StadiumHaze.luau studio/club/client/VenuePlans.luau studio/club/client/BeamLimit.luau studio/club/client/StadiumLaserStops.luau studio/context/seoul_production_compounds.py studio/club/client/BeamCast.luau studio/club/client/LaserSystem.luau studio/context/seoul_production_rig.py studio/club/client/StadiumStrips.luau studio/club/client/ClubRigLed.luau studio/club/client/RigWatch.luau studio/club/client/StadiumFixtures.luau studio/club/client/DjLight.luau studio/club/client/StadiumDjLights.luau studio/club/client/StadiumStrobes.luau studio/club/client/RigStadiumSetup.luau studio/club/client/RigStadium.luau studio/club/client/RigSession.luau studio/club/client/StadiumRings.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
-- Offline test of the session's other fixtures on the real stadium rig: the drum washes, haze cabinets and sensors' lenses, the forced scene,
-- the bars' strobe lights and the DJ front lights. StadiumRenderKit builds the world.
-- It checks:
--   the drum washes and haze cabinets (StadiumFixtures over the session): built off; a frame with a row lights every wash in
--     the frame's wash colour at its breath and runs every cabinet at the frame's energy in the toned accent; BASELINE and
--     reduce motion hold the washes at the floor, reduce motion the cabinets at Base; a wash or cabinet streaming out goes
--     back as built and is rebound; no music, and stop, restore every value; each sensor's and monitor's lens (the Sensors
--     model beside the rig) takes the wash colour at the level with no floor, steady under reduce motion, dim under a dark cue
--     and with no music, as built on release, and one streaming out goes back and is rebound;
--   the forced scene: the rig's attribute (the venue's Show.ForceScene) reaches the frame's input as a SceneId, a bad
--     value warns once and plays the plan, and clearing it returns to the plan.
--   the bars' strobe lights (StadiumStrobes over the session; own flashes on a drop under any bus strobe and on a level's beat
--     where it is nil, spaced with the room's: strobesOwn below): every bar's lens has one SurfaceLight, Kit.Light.ClubStrobe's,
--     built off; on while bus.strobe is true, off on false and, with no drop or beat flash, on nil (reduce motion, BASELINE, the Strobes switch off);
--     written only on a change; a staff dark cue holds them off, STROBE BURST follows its lit and stays off under reduce
--     motion, LASER SWEEP leaves the bus's; a light streaming out goes off, one streaming in mid-flash takes the flash, its
--     lens arriving first or itself; off with no music and on release; no light bound warns once;
--   the DJ front lights (StadiumDjLights over a stub counter): the light's name is a Kit.Light key; absent warns once and
--     writes nothing; bound, each frame's Brightness and Color are DjBrightness times ClubRave.dj's level, the accent while
--     it takes it, else white, as ClubRave.dj moves; a frame with no level or a cleared bus, a light leaving, and the
--     scope's clean each put it back as built (it maps to no stand, so it plays); a dark cue holds it at Brightness 0, written once, over no level and for a
--     light streaming in, and cleared it plays again, or stands as built with no level; through the session, a dark cue
--     darkens it, a held cue doesn't, cleared it plays and no music clears the dark;
--   the DJ front lights by the stage (the venue Configuration's DjSet and DjStand, a light on each of the plan's stands):
--     none published, every light plays; published, the stand playing plays, its set's others are dark and the other
--     set's stand at the venue's Djs.IdleFront share of built, in white, written on a change alone; the role passing and a
--     change of set move them; with no level or a cleared bus the stand playing stands as built and the others keep
--     their parts; ShowStands (MixShowStands, MixVenues.Stage's stands, as VenueHoldWire writes them) lights both of a
--     player DJ's stands, the set's others dark, with or without music, and cleared DjStand plays alone; a dark cue,
--     a light leaving and release as before; a stage that isn't two
--     numbers warns once and every light plays; no idle share warns and the other set stands as built; a light on no
--     part warns and plays;
local MixShowStands = require("../../services/ReplicatedStorage/DalbitMix/MixShowStands")
local MixVenues = require("../../services/ReplicatedStorage/DalbitMix/MixVenues")
local StadiumRenderKit = require("./StadiumRenderKit")
local StadiumRenderSession = require("./StadiumRenderSession")

local K = StadiumRenderKit.new(...)
local check = K.check

StadiumRenderSession.add(K)
StadiumRenderSession.addLeds(K)
K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)

-- ---------------------------------------------------------------- the drum washes and haze cabinets (the session's)
do
	local HZ = K.Kit.ClubLife.Rave.Haze
	local keys = K.SeoulRoom.keys(K.SeoulShowPlan)
	type Wash = { lens: any, light: any, transparency: number, colour: any }
	type Cabinet = { e: any, rate: number, colour: any, brightness: number, emission: number }
	local washes: { Wash } = {}
	for _, key in keys.washes do
		local lens = K.models[key]:FindFirstChild(K.R.Lens)
		local light: any = nil
		for _, child in lens:GetChildren() do
			light = if child:IsA("SpotLight") then child else light
		end
		table.insert(washes, { lens = lens, light = light, transparency = lens.Transparency, colour = lens.Color })
	end
	local cabinets: { Cabinet } = {}
	for _, key in keys.cabinets do
		for _, d in K.models[key]:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				table.insert(cabinets, {
					e = d,
					rate = d.Rate,
					colour = d.Color,
					brightness = d.Brightness,
					emission = d.LightEmission,
				})
			end
		end
	end
	local function washBuilt(w: Wash): boolean
		return w.lens.Transparency == w.transparency
			and rawequal(w.lens.Color, w.colour)
			and w.light.Enabled == false
			and w.light.Brightness == K.Kit.Light.ClubPar.Brightness
			and w.light.Range == K.Kit.Light.ClubPar.Range
	end
	local function cabinetBuilt(c: Cabinet): boolean
		return c.e.Enabled == false
			and c.e.Rate == c.rate
			and rawequal(c.e.Color, c.colour)
			and c.e.Brightness == c.brightness
			and c.e.LightEmission == c.emission
	end
	local function allBuilt(): boolean
		for _, w in washes do
			if not washBuilt(w) then
				return false
			end
		end
		for _, c in cabinets do
			if not cabinetBuilt(c) then
				return false
			end
		end
		return true
	end
	local function washesAt(breath: number): boolean
		for _, w in washes do
			if
				not K.near(w.lens.Transparency, K.D.LED_DIM * (1 - breath))
				or not K.near(w.light.Brightness, K.Kit.Light.ClubPar.Brightness * breath)
				or w.light.Range ~= K.venue.Beams.WashRange
				or not w.light.Enabled
			then
				return false
			end
		end
		return true
	end
	local function washesIn(c: StadiumRenderKit.Vec3): boolean
		for _, w in washes do
			if not K.near(w.light.Color.R, c.x) or not K.near(w.lens.Color.B, c.z) then
				return false
			end
		end
		return true
	end
	local function cabinetsAt(rate: number, breath: number): boolean
		for _, c in cabinets do
			if
				not c.e.Enabled
				or not K.near(c.e.Rate, rate)
				or not K.near(c.e.Brightness, c.brightness * HZ.Glow * breath)
				or c.e.LightEmission ~= HZ.Emission
			then
				return false
			end
		end
		return true
	end
	check(#washes == 24 and #cabinets == 8, `the washes and cabinets are found ({#washes}, {#cabinets})`)
	check(K.BuildNames.Rig.Haze == K.SeoulNames.Rows.HazeEmitter, "the cabinets' emitter name is SeoulNames'")
	check(allBuilt(), "before the session every wash and cabinet is off, as built")
	-- the sensors' and monitors' lenses, under their own model beside the rig
	local sensorLenses: { { part: any, t: number, c: any } } = {}
	for _, d in K.sensorsModel:GetDescendants() do
		if d.Name == K.BuildNames.Rig.Lens and d:IsA("BasePart") then
			table.insert(sensorLenses, { part = d, t = d.Transparency, c = d.Color })
		end
	end
	check(#sensorLenses == 36, `the 12 sensors' and 24 monitors' lenses are found ({#sensorLenses})`)
	local function sensorsAt(t: number, colour: StadiumRenderKit.Vec3?): boolean
		for _, s in sensorLenses do
			if not K.near(s.part.Transparency, t) then
				return false
			end
			if colour ~= nil and not K.near(s.part.Color.B, colour.z) then
				return false
			end
		end
		return true
	end
	local function sensorsBuilt(): boolean
		for _, s in sensorLenses do
			if s.part.Transparency ~= s.t or not rawequal(s.part.Color, s.c) then
				return false
			end
		end
		return true
	end

	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
	K.Mock.clearWarnings()
	local session = K.startSession(K.venue, K.handle)
	local floor = K.D.HALO_GLOW_MIN
	local RATE = HZ.Burst / K.D.HAZE_LIFE

	-- a frame with a row: a long frame at a low energy eases the level to full over its own peak
	K.frame = K.roomFrame(1, 0, K.ACCENT_A)
	K.frame.energy = 0.25
	K.render:Fire(100)
	check(washesAt(1), "a row at the track's peak energy lights every wash at full")
	check(washesIn(K.VIOLET), "the washes take the frame's wash colour")
	check(sensorsAt(0, K.VIOLET), "at the track's peak the sensors' lenses stand full in the wash colour")
	K.cueCalls.over = { dark = true, lit = false }
	K.render:Fire(1 / 60)
	check(allBuilt(), "a dark cue leaves every wash and cabinet off, as built")
	check(sensorsAt(K.D.LED_DIM), "a dark cue holds the sensors' lenses dim, not at their lit built look")
	check(rawequal(sensorLenses[1].part.Color, sensorLenses[1].c), "dim in their built Color")
	K.cueCalls.over = nil
	K.render:Fire(100)
	check(washesAt(1), "the dark cue over, the washes light again")
	check(sensorsAt(0, K.VIOLET), "the dark cue over, the sensors' lenses light again")
	K.cueCalls.over = { dark = false, hold = true, lit = false }
	K.frame = K.roomFrame(1, 0, K.ACCENT_A)
	K.frame.energy = 0.1
	local heldRate = cabinets[1].e.Rate
	K.render:Fire(1 / 60)
	check(washesAt(1) and cabinets[1].e.Rate == heldRate, "a held cue leaves the washes and cabinets as they stand")
	K.cueCalls.over = nil
	K.frame = K.roomFrame(1, 0, K.ACCENT_A)
	K.frame.energy = 0.25
	K.render:Fire(100)
	check(cabinetsAt(RATE * 0.25, 1), "the cabinets run at the frame's energy")
	-- the toned accent: white toned HZ.Tone toward the accent, in the mock's one ColorSequence
	local white = K.Kit.LightColorLed
	local toned = cabinets[1].e.Color
	local want = white.R + (K.VIOLET.x - white.R) * HZ.Tone
	check(K.near(toned.Color.R, want), "the cabinets take the accent toned toward white")
	K.frame = K.roomFrame(1, 0, K.ACCENT_B)
	K.frame.energy = 0.25
	K.render:Fire(1 / 60)
	check(washesIn(K.RED), "an accent change repaints the washes")
	check(not rawequal(cabinets[1].e.Color, toned), "an accent change repaints the cabinets")

	-- the strips' level: at a low energy, over its peak, it passes the knee, as the wall's own pattern shows on BASELINE
	local low = K.aimAll(0, 0, 1) :: any
	low.energy = 0.25
	K.frame = low
	K.render:Fire(100)
	local eased = 0
	for _, l in K.strips do
		eased = math.max(eased, 1 - l.part.Transparency / K.D.LED_DIM)
	end
	check(eased > K.D.LED_BASE, `a low energy at its peak passes the knee: the strips rise over their base ({eased})`)
	-- BASELINE: steady low, whatever the level; the cabinets still follow the energy
	check(washesAt(floor), "BASELINE holds every wash at the floor")
	check(cabinetsAt(RATE * 0.25, floor), "BASELINE's cabinets follow the frame's energy")

	-- reduce motion: steady low with a row too, the cabinets at Base of their rate
	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
	K.frame = K.roomFrame(1, 0, K.ACCENT_A)
	K.frame.energy = 0.25
	K.render:Fire(100)
	check(washesAt(floor), "reduce motion holds every wash at the floor")
	check(
		sensorsAt(K.D.LED_DIM * (1 - K.FixturePose.level(floor, K.STEPS))),
		"reduce motion holds the sensors' lenses steady"
	)
	check(cabinetsAt(RATE * HZ.Base, floor), "reduce motion holds the cabinets at Base of their rate")
	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
	K.render:Fire(100)

	-- streaming: a lens and an emitter leave and come back
	local w1, c1 = washes[1], cabinets[1]
	K.removing:Fire(w1.lens)
	K.removing:Fire(c1.e)
	check(washBuilt(w1) and cabinetBuilt(c1), "a wash and a cabinet streaming out go back as built")
	K.render:Fire(1 / 60)
	check(washBuilt(w1) and cabinetBuilt(c1), "a wash and a cabinet streamed out aren't written")
	K.added:Fire(w1.lens)
	K.added:Fire(c1.e)
	K.render:Fire(100)
	check(washesAt(1) and c1.e.Enabled, "a wash and a cabinet streaming back are rebound")
	check(w1.light.Enabled, "the wash's light comes back with its lens")
	-- a quiet frame after a loud one: the lenses sink with the level, under the washes' floor
	do
		K.frame = K.roomFrame(1, 0, K.ACCENT_A)
		K.frame.energy = 0
		K.render:Fire(100)
		check(sensorsAt(K.D.LED_DIM), "a silent scene's level sinks the sensors' lenses to dim, no floor")
		check(washesAt(floor), "where the washes keep their floor")
		K.frame = K.roomFrame(1, 0, K.ACCENT_A)
		K.frame.energy = 0.25
		K.render:Fire(100)
		-- a lens streaming out goes back, and one streaming in is written on the next frame though nothing else changed
		local s1 = sensorLenses[1]
		K.sensorsModel.DescendantRemoving:Fire(s1.part)
		check(s1.part.Transparency == s1.t, "a sensor's lens streaming out goes back as built")
		K.render:Fire(1 / 60)
		check(s1.part.Transparency == s1.t, "a lens streamed out isn't written")
		K.sensorsModel.DescendantAdded:Fire(s1.part)
		K.render:Fire(1 / 60)
		check(K.near(s1.part.Transparency, 0), "a sensor's lens streaming back is rebound and written at once")
	end

	-- the forced scene: the rig's attribute through to the input, a bad one warned once, cleared back to the plan
	local FORCE = K.venue.Show.ForceScene
	local SCENE = K.ShowNames.SceneId.Hammer
	K.rigModel:SetAttribute(FORCE, SCENE)
	K.render:Fire(1 / 60)
	check(K.inputs[#K.inputs].scene == SCENE, "the rig's forced scene reaches the frame's input")
	K.rigModel:SetAttribute(FORCE, "no such scene")
	K.render:Fire(1 / 60)
	K.render:Fire(1 / 60)
	check(K.inputs[#K.inputs].scene == nil, "a forced value naming no scene plays the plan")
	check(
		K.warnedWith("forced scene") == 1,
		`a forced value naming no scene warns once ({K.warnedWith("forced scene")})`
	)
	K.rigModel:SetAttribute(FORCE, nil)
	K.render:Fire(1 / 60)
	check(K.inputs[#K.inputs].scene == nil, "clearing the attribute returns to the plan")

	-- no music, then stop: every value as built
	K.tagRemoved:Fire(K.music)
	K.render:Fire(1 / 60)
	check(allBuilt(), "no music leaves every wash and cabinet as built")
	check(sensorsAt(K.D.LED_DIM), "no music holds the sensors' lenses dim")
	K.tagAdded:Fire(K.music)
	K.render:Fire(100)
	check(washesAt(1), "the music back, the washes light again")
	session.scope:clean()
	session.release()
	check(allBuilt(), "stop restores every wash and cabinet")
	check(sensorsBuilt(), "stop puts the sensors' lenses as built")
	check(K.warnedWith("StadiumFixtures") == 0, `the washes and cabinets warn nothing ({K.Mock.warnings[1]})`)

	-- each family's own switch off leaves it as built
	K.Mock.clearWarnings()
	local offShow2: any = table.clone(K.venue.Show)
	offShow2.Families = table.clone(K.venue.Show.Families)
	offShow2.Families.Wash, offShow2.Families.Haze = false, false
	local offVenue2: any = table.clone(K.venue)
	offVenue2.Show = offShow2
	local off2 = K.startSession(offVenue2, K.handle)
	K.frame = K.roomFrame(1, 0, K.ACCENT_A)
	K.render:Fire(100)
	check(allBuilt(), "Wash and Haze off leave every wash and cabinet as built")
	check(K.warnedWith("StadiumFixtures") == 0, "Wash and Haze off warn nothing of them")
	off2.scope:clean()
	off2.release()
end

-- ---------------------------------------------------------------- the bars' strobe lights (the session's)
do
	local StadiumStrobes = K.modules.StadiumStrobes
	local spec = K.Kit.Light.ClubStrobe
	local lights: { any } = {}
	local builtRight = true
	for _, l in K.bars do
		local found: any = nil
		local count = 0
		for _, child in l.part:GetChildren() do
			if child:IsA(spec.class) then
				found, count = child, count + 1
			end
		end
		builtRight = builtRight
			and count == 1
			and K.Kit.Light[found.Name] == spec
			and found.Brightness == spec.Brightness
			and found.Enabled == false
		table.insert(lights, found)
	end
	check(#lights == 24 and builtRight, `every bar's lens has one Kit.Light.ClubStrobe, built off ({#lights})`)
	local function allOn(on: boolean): boolean
		for _, light in lights do
			if light.Enabled ~= on then
				return false
			end
		end
		return true
	end
	local function strobeFrame(strength: number): any
		local out = K.roomFrame(1, 0, K.ACCENT_A)
		out.room.strobe = strength
		return out
	end

	-- the rule alone
	local litRule = StadiumStrobes.lit
	check(litRule(true, nil, false) == true, "lit: the bus's true")
	check(litRule(false, nil, false) == false and litRule(nil, nil, false) == false, "lit: off on false and on nil")
	check(litRule(true, { dark = true, lit = false }, false) == false, "lit: a dark cue holds them off through a flash")
	check(litRule(false, { hold = true, lit = true }, false) == true, "lit: a burst's lit flashes them")
	check(litRule(true, { hold = true, lit = false }, false) == false, "lit: a burst's unlit holds them off")
	check(
		litRule(nil, { hold = true, lit = true }, true) == false,
		"lit: a burst's steady lit under reduce motion is off"
	)
	check(litRule(true, { dark = false, hold = false }, false) == true, "lit: a cue with no lit leaves the bus's")

	-- through the session
	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
	K.Mock.clearWarnings()
	K.frame = strobeFrame(0)
	local session = K.startSession(K.venue, K.handle)
	K.render:Fire(1 / 60)
	check(K.warnedWith("StadiumStrobes") == 0, `every light bound: no warning ({K.Mock.warnings[1]})`)
	check(K.bus.strobe == false and allOn(false), "a row with no strobe: bus.strobe false, the lights off")
	K.frame = strobeFrame(0.5)
	K.render:Fire(1 / 60)
	check(K.bus.strobe == true and allOn(true), "the room's strobe: bus.strobe true, every light on")
	-- what a frame writes shows on a light moved by hand: nothing moves it back while the state holds
	local moved = lights[1]
	moved.Enabled = false
	K.render:Fire(1 / 60)
	check(moved.Enabled == false, "an unchanged frame writes no light")
	moved.Enabled = true
	K.frame = strobeFrame(0)
	K.render:Fire(1 / 60)
	check(allOn(false), "the flash over: every light off")
	moved.Enabled = true
	K.render:Fire(1 / 60)
	check(moved.Enabled == true, "an unchanged frame writes no light, off too")
	moved.Enabled = false

	-- nil: BASELINE, no room, reduce motion. A new flash comes a bar's gap after its last (each bar's own limit)
	local gap = 1 / K.venue.Show.Flash.MaxRate
	K.frame = strobeFrame(0.5)
	K.render:Fire(gap)
	check(allOn(true), "lit again, a gap on")
	K.frame = strobeFrame(0.5)
	K.frame.row = nil
	K.render:Fire(1 / 60)
	check(K.bus.strobe == nil and allOn(false), "BASELINE: bus.strobe nil, the lights off")
	K.frame = strobeFrame(0.5)
	K.render:Fire(gap)
	check(allOn(true), "a row again: lit")
	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
	K.render:Fire(1 / 60)
	check(K.bus.strobe == nil and allOn(false), "reduce motion: bus.strobe nil, the lights off")
	K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
	K.render:Fire(gap)
	check(allOn(true), "reduce motion off: lit again, a gap on")

	-- a staff cue on top
	K.cueCalls.over = { dark = true, hold = false, lit = false }
	K.render:Fire(1 / 60)
	check(K.bus.strobe == true and allOn(false), "a dark cue holds the lights off through the room's flash")
	K.cueCalls.over = { dark = false, hold = true, lit = true }
	K.frame = strobeFrame(0)
	K.render:Fire(1 / 60)
	check(K.bus.strobe == false and allOn(false), "STROBE BURST's lit inside each bar's gap: each bar waits")
	K.render:Fire(gap)
	check(K.bus.strobe == false and allOn(true), "STROBE BURST's lit lights them, a gap on, with no room flash")
	K.cueCalls.over = { dark = false, hold = true, lit = false }
	K.frame = strobeFrame(0.5)
	K.render:Fire(1 / 60)
	check(allOn(false), "STROBE BURST's gate closed: off through the room's flash")
	K.cueCalls.over = { dark = false, hold = false, lit = nil }
	K.render:Fire(gap)
	check(allOn(true), "LASER SWEEP leaves the bus's")
	K.cueCalls.over = nil

	-- streaming, mid-flash
	check(allOn(true), "mid-flash")
	local out = lights[2]
	K.removing:Fire(out)
	check(out.Enabled == false, "a light streaming out goes off")
	K.render:Fire(1 / 60)
	check(out.Enabled == false, "a light streamed out isn't written")
	K.added:Fire(out)
	check(out.Enabled == true, "a light streaming in mid-flash takes the flash")
	local lensOut2 = K.bars[3].part
	local lensLight = lights[3]
	K.removing:Fire(lensOut2)
	check(lensLight.Enabled == false, "a lens streaming out takes its light off")
	K.added:Fire(lensOut2)
	check(lensLight.Enabled == true, "a lens streaming in mid-flash gives its light the flash")

	-- no music, then back
	K.tagRemoved:Fire(K.music)
	K.render:Fire(1 / 60)
	check(allOn(false), "no music: every light off")
	K.tagAdded:Fire(K.music)
	K.render:Fire(1 / K.venue.Show.Flash.MaxRate)
	check(allOn(true), "music back past each bar's gap, mid-flash: lit again")

	-- stop
	session.scope:clean()
	session.release()
	check(allOn(false) and K.bus.strobe == nil, "release: every light off, the bus cleared")

	-- the Strobes switch off: nil on the bus, whatever the room says
	local offVenue3: any = table.clone(K.venue)
	offVenue3.Show = table.clone(K.venue.Show)
	offVenue3.Show.Families = table.clone(K.venue.Show.Families)
	offVenue3.Show.Families.Strobes = false
	local off3 = K.startSession(offVenue3, K.handle)
	K.frame = strobeFrame(0.5)
	K.render:Fire(1 / 60)
	check(K.bus.strobe == nil and allOn(false), "the Strobes switch off: bus.strobe nil, the lights off")
	off3.scope:clean()
	off3.release()

	-- no light bound warns once, at the first write
	K.Mock.clearWarnings()
	local bareRig = K.Mock.new("Model")
	bareRig.DescendantAdded, bareRig.DescendantRemoving = K.signal(), K.signal()
	local noBars = StadiumStrobes.new({
		venueId = K.venue.Id,
		bars = K.FX.bars,
		watch = K.RigWatch.new(bareRig, K.Scope.new()),
		warn = K.record,
		emitters = K.modules["Show/FlashGuard"].emitters(),
		maxRate = K.venue.Show.Flash.MaxRate,
		flashOn = K.Kit.ClubLife.Show.Flash.OnSeconds,
	})
	StadiumStrobes.write(noBars, true, true)
	StadiumStrobes.write(noBars, false, false)
	check(K.warnedWith("StadiumStrobes") == 1, `no light bound warns once ({#K.Mock.warnings})`)
	check(StadiumStrobes.count(noBars) == 0, "a rig with no bar binds no light")
end

-- a plain part at a DJ stand of the plan's (the set's index in Spots.Sets, the stand's), where its front light's
-- counter facet stands: the stand's own bearing about the floor's centre, in world X and Z (Kit.world: Z = -plan y)
local function standPart(set: number, stand: number): any
	local p = K.SeoulShowPlan.Production.Spots.Sets[set].Stands[stand]
	return {
		Position = { X = p.x, Y = 0, Z = -p.y },
		IsA = function(_: any, class: string): boolean
			return class == "BasePart"
		end,
	}
end

-- the DJ front lights over a stub counter
do
	local DjLights = K.modules.StadiumDjLights
	local name = K.StadiumRigNames.DjFrontLight
	check(K.Kit.Light[name] ~= nil, "the DJ front light's name is a Kit.Light key")
	local P = K.ClubRave.params(K.Kit.ClubLife.Client)
	local C = P.cones
	local root, home, rig, stub = K.Mock.new("Model"), K.Mock.new("Model"), K.Mock.new("Model"), K.Mock.new("Model")
	root.ChildAdded = K.signal()
	home.Parent = root
	rig.Parent = home
	stub.Name = K.StadiumRigNames.StadiumSection
	stub.DescendantAdded, stub.DescendantRemoving = K.signal(), K.signal()
	stub.Parent = root
	local built, builtColor = 7, K.Mock.load("return Color3", "Color3", {}).new(0.1, 0.2, 0.3)
	local state: any = {
		level = K.ClubRave.RAVE,
		beatsToDrop = 0,
		dropAge = math.huge,
		section = "",
		b = 0.25,
		dir = 1,
		accent = K.ClubRave.RED,
	}
	local levels: any = { deps = { params = P }, level = K.ClubRave.RAVE, headCues = { state = state } }
	local bus: any = { heads = { 1 }, headWhite = {} }
	local said: { string } = {}
	local djScope = K.Scope.new()
	-- the stage's sources with none published: every light plays, quietly
	local stageConfig = K.Mock.new("Configuration")
	stageConfig.Name = "StubStage"
	stageConfig.AttributeChanged = K.signal()
	stageConfig.Parent = K.replicated
	local stage = { plan = K.SeoulShowPlan, config = stageConfig.Name, idle = K.Kit.ShowVenues.hanmadang.Djs.IdleFront }
	local dj = DjLights.start(rig, levels, bus, djScope, "stub", function(m: string)
		table.insert(said, m)
	end, stage)
	K.render:Fire(1 / 60)
	K.render:Fire(1 / 60)
	check(#said == 1 and string.find(said[1], "StadiumDjLights", 1, true) ~= nil, "no DJ front light warns once")
	-- a plain stub: the mock's IsA knows only a class's own name, and a SurfaceLight is a Light in Roblox; on a part at
	-- the main set's first stand
	local light: any = {
		Name = name,
		Brightness = built,
		Color = builtColor,
		Parent = standPart(1, 1),
		IsA = function(_: any, class: string): boolean
			return class == "Light"
		end,
	}
	stub.DescendantAdded:Fire(light)
	K.render:Fire(1 / 60)
	local level, accented = K.ClubRave.dj(state, P)
	check(accented == false, "far from a drop the light doesn't take the accent")
	check(light.Brightness == C.DjBrightness * level, "the light is DjBrightness times ClubRave.dj's level")
	check(light.Color == K.Kit.LightColorLed, "the light is white off the accent")
	local first = light.Brightness
	state.b = 0.9
	state.dropAge = 0
	K.render:Fire(1 / 60)
	level, accented = K.ClubRave.dj(state, P)
	check(accented == true and light.Brightness == C.DjBrightness * level, "the light follows ClubRave.dj's level")
	check(light.Brightness ~= first, "the level moved the light")
	check(light.Color == P.RedLight, "the light takes the state's accent from a drop")
	levels.level = nil
	K.render:Fire(1 / 60)
	check(light.Brightness == built and light.Color == builtColor, "no level puts the light back as built")
	levels.level = K.ClubRave.RAVE
	K.render:Fire(1 / 60)
	check(light.Brightness ~= built, "a level lights it again")
	bus.heads = {}
	K.render:Fire(1 / 60)
	check(light.Brightness == built, "no music (a cleared bus) puts the light back as built")
	bus.heads = { 1 }
	K.render:Fire(1 / 60)
	stub.DescendantRemoving:Fire(light)
	check(light.Brightness == built, "a light streaming out goes back as built")
	K.render:Fire(1 / 60)
	check(light.Brightness == built, "a light streamed out isn't written")
	stub.DescendantAdded:Fire(light)
	K.render:Fire(1 / 60)
	check(light.Brightness ~= built, "a light streaming back is rebound")
	-- a staff dark cue: dark over every state, written once; cleared, it plays this call
	local NO_LIGHT = 0
	local playing = light.Brightness
	check(playing > NO_LIGHT, "a playing light gives light")
	DjLights.dark(dj, true)
	check(light.Brightness == NO_LIGHT, "a dark cue darkens the light at once")
	K.render:Fire(1 / 60)
	check(light.Brightness == NO_LIGHT, "under a dark cue a frame doesn't play the light")
	local UNWRITTEN = -1
	light.Brightness = UNWRITTEN
	DjLights.dark(dj, true)
	K.render:Fire(1 / 60)
	check(light.Brightness == UNWRITTEN, "the dark is written only on a change")
	light.Brightness = NO_LIGHT
	levels.level = nil
	K.render:Fire(1 / 60)
	check(light.Brightness == NO_LIGHT, "a dark cue holds it dark with no level, where it'd stand as built")
	DjLights.dark(dj, false)
	check(light.Brightness == built and light.Color == builtColor, "cleared with no level, it stands as built")
	levels.level = K.ClubRave.RAVE
	DjLights.dark(dj, true)
	stub.DescendantRemoving:Fire(light)
	check(light.Brightness == built, "leaving under a dark cue, it goes back as built")
	stub.DescendantAdded:Fire(light)
	check(light.Brightness == NO_LIGHT, "streaming in under a dark cue, it's dark")
	DjLights.dark(dj, false)
	level = K.ClubRave.dj(state, P)
	check(light.Brightness == C.DjBrightness * level, "cleared, the light plays ClubRave.dj's level again")
	check(light.Color == P.RedLight, "cleared, the light plays the state's accent again")
	DjLights.dark(dj, true)
	djScope:clean()
	check(light.Brightness == built and light.Color == builtColor, "release restores built Brightness and Color")
	K.render:Fire(1 / 60)
	check(light.Brightness == built, "released, the light isn't written")
	check(#said == 1, "the warning stays one")
	local noLevels = K.Scope.new()
	check(
		DjLights.start(rig, nil, bus, noLevels, "stub", function() end, stage) == nil,
		"no head levels gives no handle"
	)
	noLevels:clean()
end

-- the DJ front lights by the stage: the stand playing plays, its set's others dark, the other set's low and white
do
	local DjLights = K.modules.StadiumDjLights
	local name = K.StadiumRigNames.DjFrontLight
	local ATTR = K.Kit.ShowVenueAttr
	local SETS = K.SeoulShowPlan.Production.Spots.Sets
	local IDLE = K.Kit.ShowVenues.hanmadang.Djs.IdleFront
	local P = K.ClubRave.params(K.Kit.ClubLife.Client)
	local C = P.cones
	local NO_LIGHT, UNWRITTEN, DT = 0, -1, 1 / 60
	local root, home, rig, stub = K.Mock.new("Model"), K.Mock.new("Model"), K.Mock.new("Model"), K.Mock.new("Model")
	root.ChildAdded = K.signal()
	home.Parent = root
	rig.Parent = home
	stub.Name = K.StadiumRigNames.StadiumSection
	stub.DescendantAdded, stub.DescendantRemoving = K.signal(), K.signal()
	stub.Parent = root
	local built, builtColor = 7, K.Mock.load("return Color3", "Color3", {}).new(0.1, 0.2, 0.3)
	local state: any = {
		level = K.ClubRave.RAVE,
		beatsToDrop = 0,
		dropAge = math.huge,
		section = "",
		b = 0.25,
		dir = 1,
		accent = K.ClubRave.RED,
	}
	local levels: any = { deps = { params = P }, level = K.ClubRave.RAVE, headCues = { state = state } }
	local bus: any = { heads = { 1 }, headWhite = {} }
	local config = K.Mock.new("Configuration")
	config.Name = "StageStub"
	config.AttributeChanged = K.signal()
	config.Parent = K.replicated
	local function publish(set: any, stand: any)
		config:SetAttribute(ATTR.DjStand, stand)
		config.AttributeChanged:Fire(ATTR.DjStand)
		config:SetAttribute(ATTR.DjSet, set)
		config.AttributeChanged:Fire(ATTR.DjSet)
	end
	local said: { string } = {}
	local scope = K.Scope.new()
	local dj = DjLights.start(rig, levels, bus, scope, "stage", function(m: string)
		table.insert(said, m)
	end, { plan = K.SeoulShowPlan, config = config.Name, idle = IDLE })
	-- a light on every stand of both sets, lights[set index][stand]
	local lights: { { any } } = {}
	for si, set in SETS do
		lights[si] = {}
		for i in set.Stands do
			local light: any = {
				Name = name,
				Brightness = built,
				Color = builtColor,
				Parent = standPart(si, i),
				IsA = function(_: any, class: string): boolean
					return class == "Light"
				end,
			}
			lights[si][i] = light
			stub.DescendantAdded:Fire(light)
		end
	end
	local playing = C.DjBrightness * K.ClubRave.dj(state, P)
	-- whether every light stands as want(set index, stand) says: "play", "dark", "idle" or "built"
	local function standsAs(want: (number, number) -> string): boolean
		for si, row in lights do
			for i, light in row do
				local w = want(si, i)
				local okay = if w == "play"
					then light.Brightness == playing and light.Color == K.Kit.LightColorLed
					elseif w == "dark" then light.Brightness == NO_LIGHT
					elseif w == "idle" then light.Brightness == built * IDLE and light.Color == K.Kit.LightColorLed
					else light.Brightness == built and light.Color == builtColor
				if not okay then
					return false
				end
			end
		end
		return true
	end
	local function atStage(setIndex: number, stand: number): (number, number) -> string
		return function(si: number, i: number): string
			if si ~= setIndex then
				return "idle"
			end
			return if i == stand then "play" else "dark"
		end
	end
	K.render:Fire(DT)
	check(playing > NO_LIGHT and IDLE > 0 and IDLE < 1, "the test's light plays, and the idle share is a share")
	check(
		standsAs(function()
			return "play"
		end),
		"no stage published: every light plays, as before the stage"
	)
	publish(SETS[1].Set, 1)
	K.render:Fire(DT)
	check(standsAs(atStage(1, 1)), "the stand playing plays, its set's others dark, the other set's low and white")
	lights[2][1].Brightness = UNWRITTEN
	K.render:Fire(DT)
	check(lights[2][1].Brightness == UNWRITTEN, "an idle light is written on its change alone")
	lights[2][1].Brightness = built * IDLE
	publish(SETS[1].Set, 2)
	K.render:Fire(DT)
	check(standsAs(atStage(1, 2)), "the role passes back to back: the next stand plays, the last goes dark")
	publish(SETS[2].Set, 1)
	K.render:Fire(DT)
	check(standsAs(atStage(2, 1)), "the stage at the other set: its first stand plays, the first set stands ready")
	DjLights.dark(dj, true)
	check(
		standsAs(function()
			return "dark"
		end),
		"a dark cue holds every light dark"
	)
	DjLights.dark(dj, false)
	check(standsAs(atStage(2, 1)), "cleared, each light takes its part again")
	-- with no head state the stand playing stands as built, and every other light keeps its part
	local function unlit(want: (number, number) -> string): (number, number) -> string
		return function(si: number, i: number): string
			local w = want(si, i)
			return if w == "play" then "built" else w
		end
	end
	levels.level = nil
	K.render:Fire(DT)
	check(standsAs(unlit(atStage(2, 1))), "no level: the stand playing as built, the others keep their parts")
	levels.level = K.ClubRave.RAVE
	K.render:Fire(DT)
	check(standsAs(atStage(2, 1)), "a level gives each its part again")
	stub.DescendantRemoving:Fire(lights[1][1])
	check(
		lights[1][1].Brightness == built and lights[1][1].Color == builtColor,
		"an idle light leaving goes back as built"
	)
	stub.DescendantAdded:Fire(lights[1][1])
	K.render:Fire(DT)
	check(standsAs(atStage(2, 1)), "streaming back, it takes its part")
	check(#said == 0, "no warning: " .. table.concat(said, "; "))
	publish("main", 1)
	K.render:Fire(DT)
	check(
		standsAs(function()
			return "play"
		end),
		"a stage that isn't two numbers: every light plays"
	)
	check(#said == 1 and string.find(said[1], "two numbers", 1, true) ~= nil, "warned once")
	publish(SETS[1].Set, 1)
	K.render:Fire(DT)
	check(standsAs(atStage(1, 1)), "a stage again: each its part")
	-- a player DJ holds the main set: the stands of MixVenues.Stage play, the set's others dark (as VenueHoldWire writes them)
	local Stage = MixVenues.Stage
	local function atStands(setIndex: number, stands: { number }): (number, number) -> string
		return function(si: number, i: number): string
			if si ~= setIndex then
				return "idle"
			end
			return if table.find(stands, i) ~= nil then "play" else "dark"
		end
	end
	local function showStands(value: string?)
		config:SetAttribute(MixShowStands.Attr, value)
		config.AttributeChanged:Fire(MixShowStands.Attr)
	end
	publish(SETS[Stage.Set].Set, Stage.Stands[1])
	showStands(MixShowStands.encode(Stage.Stands))
	K.render:Fire(DT)
	check(standsAs(atStands(Stage.Set, Stage.Stands)), "held: both of the player's stands play, the set's others dark")
	-- the rig with no music on air (no deck lit): RigStadium's rest clears the heads and the dark cue
	local heads = table.clone(bus.heads)
	table.clear(bus.heads)
	DjLights.dark(dj, false)
	K.render:Fire(DT)
	check(
		standsAs(unlit(atStands(Stage.Set, Stage.Stands))),
		"held with no music: the player's stands as built, the set's others still dark"
	)
	table.move(heads, 1, #heads, 1, bus.heads)
	K.render:Fire(DT)
	check(standsAs(atStands(Stage.Set, Stage.Stands)), "the music back: both play again")
	showStands(nil)
	K.render:Fire(DT)
	check(standsAs(atStage(Stage.Set, Stage.Stands[1])), "released: the stand playing alone, by DjStand")
	publish(SETS[1].Set, 1)
	K.render:Fire(DT)
	scope:clean()
	check(
		standsAs(function()
			return "built"
		end),
		"release puts every light back as built"
	)
	config:Destroy()

	-- no idle share and a light on no part: each warned once; the idle set stands as built, the light with no part plays
	local bare: any = {
		Name = name,
		Brightness = built,
		Color = builtColor,
		IsA = function(_: any, class: string): boolean
			return class == "Light"
		end,
	}
	local idleLight: any = {
		Name = name,
		Brightness = built,
		Color = builtColor,
		Parent = standPart(2, 1),
		IsA = function(_: any, class: string): boolean
			return class == "Light"
		end,
	}
	local noIdle = K.Mock.new("Configuration")
	noIdle.Name = "NoIdleStub"
	noIdle.AttributeChanged = K.signal()
	noIdle:SetAttribute(ATTR.DjSet, SETS[1].Set)
	noIdle:SetAttribute(ATTR.DjStand, 1)
	noIdle.Parent = K.replicated
	local warned: { string } = {}
	local other = K.Scope.new()
	DjLights.start(rig, levels, bus, other, "stage", function(m: string)
		table.insert(warned, m)
	end, { plan = K.SeoulShowPlan, config = noIdle.Name, idle = nil })
	stub.DescendantAdded:Fire(bare)
	stub.DescendantAdded:Fire(idleLight)
	K.render:Fire(DT)
	K.render:Fire(DT)
	check(bare.Brightness == playing, "a light on no part plays")
	check(
		idleLight.Brightness == built and idleLight.Color == builtColor,
		"with no idle share the other set stands as built"
	)
	check(#warned == 2, `two warnings, once each ({table.concat(warned, "; ")})`)
	other:clean()
	noIdle:Destroy()
end

-- the DJ front lights' dark cue through the session's frame, on the real head levels
do
	local NO_LIGHT, DT = 0, 1 / 60
	local name = K.StadiumRigNames.DjFrontLight
	local built = K.Kit.Light[name].Brightness
	local realWrite = K.levelsSeen.write
	K.levelsSeen.write = function(
		h: any,
		target: any,
		key: any,
		t: number,
		swell: number,
		calm: boolean,
		event: boolean
	)
		h.grids[K.TRACK] = { cues = {}, anchor = 0, beatLen = 0.5 }
		realWrite(h, target, key, t, swell, calm, event)
	end
	-- a plain stub: the mock's IsA knows only a class's own name, and a SurfaceLight is a Light in Roblox
	local light: any = {
		Name = name,
		Brightness = built,
		Color = K.Kit.LightColorLed,
		IsA = function(_: any, class: string): boolean
			return class == "Light"
		end,
	}
	local session = K.startSession(K.venue, K.handle)
	K.stadiumSection.DescendantAdded:Fire(light)
	K.cueCalls.over = nil
	K.render:Fire(DT)
	K.render:Fire(DT)
	check(light.Brightness > NO_LIGHT, "through the session, the light plays")
	K.cueCalls.over = { dark = true, hold = false, lit = false }
	K.render:Fire(DT)
	check(light.Brightness == NO_LIGHT, "through the session, a dark cue darkens the light")
	K.render:Fire(DT)
	check(light.Brightness == NO_LIGHT, "through the session, a dark cue holds it dark")
	K.cueCalls.over = { dark = false, hold = true, lit = true }
	K.render:Fire(DT)
	check(light.Brightness > NO_LIGHT, "through the session, a held cue leaves it playing")
	K.cueCalls.over = { dark = true, hold = false, lit = false }
	K.render:Fire(DT)
	K.cueCalls.over = nil
	K.render:Fire(DT)
	check(light.Brightness > NO_LIGHT, "through the session, the dark cue cleared, it plays again")
	K.cueCalls.over = { dark = true, hold = false, lit = false }
	K.render:Fire(DT)
	check(light.Brightness == NO_LIGHT, "through the session, dark again")
	K.tagRemoved:Fire(K.music)
	K.render:Fire(DT)
	check(light.Brightness == built, "no music clears the dark: as built")
	K.tagAdded:Fire(K.music)
	K.cueCalls.over = nil
	K.render:Fire(DT)
	K.render:Fire(DT)
	check(light.Brightness > NO_LIGHT, "the music back, it plays")
	session.scope:clean()
	session.release()
	check(light.Brightness == built, "stop puts the light back as built")
	K.levelsSeen.write = realWrite
end

do
	-- the strobe lights' own flashes, alone and with the room's, through the real session and head levels
	local function strobesOwn()
		local DROP_AT, DT = 20, 1 / 60
		local DROP_SECONDS, FLASH_ON = K.Kit.Detail.DROP_TIME, K.Kit.ClubLife.Show.Flash.OnSeconds
		local MAX_RATE = K.venue.Show.Flash.MaxRate
		local GAP = 1 / MAX_RATE
		local EPS = 1e-6
		local SLOW_BEAT = 0.5
		local cues = { { t = DROP_AT, kind = K.ClubRave.CUE.DROP, peak = false } }
		-- the session's levels run this grid and hard set; the track is otherwise unknown to them
		local grid = { cues = cues, anchor = 0, beatLen = SLOW_BEAT }
		local hard = false
		local realWrite = K.levelsSeen.write
		K.levelsSeen.write = function(
			h: any,
			target: any,
			key: any,
			t: number,
			swell: number,
			calm: boolean,
			event: boolean
		)
			h.grids[K.TRACK] = grid
			h.deps.hard = if hard then { [K.TRACK] = true } else {}
			realWrite(h, target, key, t, swell, calm, event)
		end
		local lights: { any } = {}
		for _, l in K.bars do
			for _, child in l.part:GetChildren() do
				if child:IsA(K.Kit.Light.ClubStrobe.class) then
					table.insert(lights, child)
				end
			end
		end
		check(#lights > 0, "strobes' own: the bars' lights found")
		local function allAre(on: boolean): boolean
			for _, light in lights do
				if light.Enabled ~= on then
					return false
				end
			end
			return true
		end
		local BASELINE: any = { heads = {}, headCount = 0, room = nil, row = nil, accent = K.ACCENT_A, energy = 0 }
		-- runs the session from song time from to upto on the frame shown, its room's strobe strength at t from roomAt when
		-- given: { starts, seconds lit each, mixed lights seen }
		local function run(
			v: any,
			from: number,
			upto: number,
			shown: any,
			dt: number?,
			roomAt: ((number) -> number)?
		): any
			local step = if dt ~= nil then dt else DT
			local session = K.startSession(v, K.handle)
			local starts, spans, mixed = {}, {}, false
			local t, was, began = from, false, 0
			while t < upto do
				K.music.TimePosition = t
				if roomAt ~= nil then
					shown.room.strobe = roomAt(t)
				end
				K.frame = shown
				K.render:Fire(step)
				local on = allAre(true)
				mixed = mixed or (not on and not allAre(false))
				if on and not was then
					table.insert(starts, t)
					began = t
				elseif was and not on then
					table.insert(spans, t - began)
				end
				was = on
				t += step
			end
			session.scope:clean()
			session.release()
			check(allAre(false), "strobes' own: the session's stop leaves every light off")
			return { starts = starts, spans = spans, mixed = mixed }
		end
		local function closest(starts: { number }): number
			local least = math.huge
			for i = 2, #starts do
				least = math.min(least, starts[i] - starts[i - 1])
			end
			return least
		end
		local function longest(spans: { number }): number
			local most = 0
			for _, span in spans do
				most = math.max(most, span)
			end
			return most
		end
		-- the most flash starts inside any one second
		local function busiest(starts: { number }): number
			local most = 0
			for i, at in starts do
				local inside = 0
				for j = i, #starts do
					-- EPS: frame times summed over a second land a float's width either side of the window's end
					inside += if starts[j] < at + 1 - EPS then 1 else 0
				end
				most = math.max(most, inside)
			end
			return most
		end
		K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
		K.forceBoost = nil

		-- the rule alone: the bus's true lights them, and otherwise the own flash shows but for calm and any staff cue
		local litRule = K.modules.StadiumStrobes.lit
		check(litRule(nil, nil, false, true) == true, "lit: nil on the bus shows the own flash")
		check(litRule(nil, nil, false, false) == false, "lit: nil on the bus and no flash is off")
		check(litRule(false, nil, false, true) == true, "lit: the bus's false leaves a drop's own flash standing")
		check(litRule(false, nil, false, false) == false, "lit: the bus's false and no own flash is off")
		check(litRule(false, nil, true, true) == false, "lit: calm holds the own flash off under a row")
		check(litRule(false, {}, false, true) == false, "lit: a cue with no lit holds the own flash off under a row")
		check(litRule(true, nil, false, false) == true, "lit: the bus's true wins with no own flash")
		check(litRule(nil, nil, true, true) == false, "lit: calm holds the own flash off")
		check(litRule(nil, { lit = false }, false, true) == false, "lit: a dark cue holds the own flash off")
		check(litRule(nil, {}, false, true) == false, "lit: a cue with no lit holds the own flash off")

		-- a drop at Club, where no level's beat flash joins: flashes from its time through its drop seconds, then none
		local club = run(K.venue, DROP_AT - 2, DROP_AT + DROP_SECONDS + 2, BASELINE)
		check(#club.starts > 0 and not club.mixed, `a drop at Club flashes every light together ({#club.starts})`)
		check(
			club.starts[1] >= DROP_AT - EPS and club.starts[1] < DROP_AT + DT + EPS,
			`the first flash stands on the drop's time ({club.starts[1]})`
		)
		local lastClub = club.starts[#club.starts]
		check(
			lastClub < DROP_AT + DROP_SECONDS and lastClub > DROP_AT + DROP_SECONDS - 2 * GAP,
			`the flashes run the whole drop time and stop there ({lastClub})`
		)
		check(
			#club.starts >= math.floor(DROP_SECONDS / (GAP + DT)) and #club.starts <= DROP_SECONDS * MAX_RATE + 1,
			`a drop strobes at about the cap ({#club.starts} flashes in {DROP_SECONDS} s)`
		)
		check(longest(club.spans) <= FLASH_ON + DT + EPS, `each flash holds its flash-on time ({longest(club.spans)})`)

		-- at Rave past the drop's time: the level's flash keys alone, one each FlashEvery beats through FlashBeats
		hard = true
		local L = K.Kit.ClubLife.Rave.Levels.Rave
		local pastDrop = DROP_AT + DROP_SECONDS
		local flashesEnd = DROP_AT + L.FlashBeats * SLOW_BEAT
		local rave = run(K.venue, pastDrop, flashesEnd + 2, BASELINE)
		local expected = {}
		local beat = DROP_SECONDS / SLOW_BEAT
		while beat < L.FlashBeats do
			if beat % L.FlashEvery == 0 then
				table.insert(expected, DROP_AT + beat * SLOW_BEAT)
			end
			beat += 1
		end
		check(
			#expected > 0 and #rave.starts == #expected,
			`one flash a flash key at Rave ({#rave.starts} of {#expected})`
		)
		local onKeys = true
		for i, at in expected do
			onKeys = onKeys and rave.starts[i] ~= nil and math.abs(rave.starts[i] - at) <= DT + EPS
		end
		check(onKeys, "each flash stands on its flash key's beat")
		check(
			longest(rave.spans) <= FLASH_ON + DT + EPS,
			`a beat flash holds its flash-on time ({longest(rave.spans)})`
		)

		-- the rate: keys far faster than the cap (the grid's beat shorter than the gap), at three frame rates
		grid.beatLen = GAP / 4
		for _, step in { 1 / 240, 1 / 60, 1 / 25 } do
			local fast = run(K.venue, DROP_AT - 1, DROP_AT + DROP_SECONDS + 4, BASELINE, step)
			check(
				#fast.starts > 1 and closest(fast.starts) >= GAP - EPS,
				`flashes at least the gap apart ({closest(fast.starts)})`
			)
			check(busiest(fast.starts) <= MAX_RATE + 1, `at most the flash rate in any second ({busiest(fast.starts)})`)
		end
		grid.beatLen = SLOW_BEAT

		-- a drop under a row (the bus's false): its flashes run its drop seconds from its time, then stop
		local noFlash = K.roomFrame(1, 0, K.ACCENT_A)
		local underRow = run(K.venue, DROP_AT - 2, DROP_AT + DROP_SECONDS + 2, noFlash)
		check(K.bus.strobe == nil, "and the stop clears the bus")
		check(
			#underRow.starts > 0 and underRow.starts[1] >= DROP_AT - EPS and underRow.starts[1] < DROP_AT + DT + EPS,
			`a drop under a row flashes from its time ({underRow.starts[1]})`
		)
		local lastRow = underRow.starts[#underRow.starts]
		check(
			lastRow < DROP_AT + DROP_SECONDS and lastRow > DROP_AT + DROP_SECONDS - 2 * GAP,
			`a drop under a row flashes its whole drop time and stops there ({lastRow})`
		)
		check(
			#underRow.starts >= math.floor(DROP_SECONDS / (GAP + DT)) and #underRow.starts <= DROP_SECONDS * MAX_RATE,
			`a drop under a row strobes at about the cap ({#underRow.starts} flashes in {DROP_SECONDS} s)`
		)
		check(
			longest(underRow.spans) <= FLASH_ON + DT + EPS,
			`each holds its flash-on time ({longest(underRow.spans)})`
		)

		-- past the drop's time the level's flash keys are wanted (rave, above) and the bus's false still blocks them
		check(
			#run(K.venue, pastDrop, flashesEnd + 2, noFlash).starts == 0,
			"the bus's false blocks a level's flash keys"
		)

		-- room flashes over a drop, off the own flashes' cycle at each phase: the lights' every start, whichever lit them,
		-- stands at least the gap from the last, at three frame rates
		local ROOM_EVERY, ROOM_ON = 3 * GAP + 0.02, FLASH_ON
		for _, step in { 1 / 240, 1 / 60, 1 / 25 } do
			for _, phase in { 0, 0.2, 0.4, 0.6, 0.8 } do
				local first = DROP_AT - 1 + phase * GAP
				local both = run(
					K.venue,
					DROP_AT - 1,
					DROP_AT + DROP_SECONDS + 1,
					K.roomFrame(1, 0, K.ACCENT_A),
					step,
					function(t)
						return if t >= first and (t - first) % ROOM_EVERY < ROOM_ON then 0.5 else 0
					end
				)
				check(
					#both.starts > DROP_SECONDS * (MAX_RATE / 2) and closest(both.starts) >= GAP - EPS,
					`room and own flashes at least the gap apart ({closest(both.starts)} at phase {phase}, step {step})`
				)
				check(
					busiest(both.starts) <= MAX_RATE,
					`room and own at most the flash rate in any second ({busiest(both.starts)} at phase {phase}, step {step})`
				)
			end
		end

		-- a room flash held past the gap through a drop ends when the room's does; the own flashes go on from its start
		local heldFrom, heldFor = DROP_AT + 0.5, 4 * GAP
		local longFlash = run(K.venue, DROP_AT, DROP_AT + DROP_SECONDS, K.roomFrame(1, 0, K.ACCENT_A), DT, function(t)
			return if t >= heldFrom and t < heldFrom + heldFor then 0.5 else 0
		end)
		check(
			longest(longFlash.spans) <= heldFor + FLASH_ON + 2 * DT + EPS,
			`a held room flash doesn't stick on through the drop ({longest(longFlash.spans)})`
		)

		-- a room flash away from any drop lights as it does with none about
		local alone = run(K.venue, DROP_AT - 2, DROP_AT - 1, K.roomFrame(1, 0, K.ACCENT_A), DT, function(t)
			return if t >= DROP_AT - 1.5 and t < DROP_AT - 1.5 + ROOM_ON then 0.5 else 0
		end)
		check(
			#alone.starts == 1 and math.abs(alone.starts[1] - (DROP_AT - 1.5)) <= DT + EPS,
			`a room flash off a drop stands on its time ({alone.starts[1]})`
		)
		local flashing = K.roomFrame(1, 0, K.ACCENT_A)
		flashing.room.strobe = 0.5
		local held = run(K.venue, DROP_AT - 2, DROP_AT - 1, flashing)
		check(#held.starts == 1 and #held.spans == 0, "the bus's true holds them on, off any drop")

		-- reduce motion, a staff cue and the Strobes switch
		K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
		check(#run(K.venue, DROP_AT, DROP_AT + 1, BASELINE).starts == 0, "reduce motion: no flash through a drop")
		K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
		K.cueCalls.over = { dark = true, hold = false, lit = false }
		check(#run(K.venue, DROP_AT, DROP_AT + 1, BASELINE).starts == 0, "a dark cue: no flash through a drop")
		K.cueCalls.over = { dark = false, hold = false, lit = nil }
		check(#run(K.venue, DROP_AT, DROP_AT + 1, BASELINE).starts == 0, "a cue with no lit: no flash through a drop")
		K.cueCalls.over = nil
		local switchedOff = table.clone(K.venue)
		switchedOff.Show = table.clone(K.venue.Show)
		switchedOff.Show.Families = table.clone(K.venue.Show.Families)
		switchedOff.Show.Families.Strobes = false
		check(
			#run(switchedOff, DROP_AT, DROP_AT + 1, BASELINE).starts == 0,
			"the Strobes switch off: no flash through a drop"
		)

		-- the same under a row
		K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, true)
		check(#run(K.venue, DROP_AT, DROP_AT + 1, noFlash).starts == 0, "reduce motion under a row: no flash")
		K.localPlayer:SetAttribute(K.Kit.House.ReduceMotion, false)
		K.cueCalls.over = { dark = true, hold = false, lit = false }
		check(#run(K.venue, DROP_AT, DROP_AT + 1, noFlash).starts == 0, "a dark cue under a row: no flash")
		K.cueCalls.over = { dark = false, hold = false, lit = nil }
		check(#run(K.venue, DROP_AT, DROP_AT + 1, noFlash).starts == 0, "a cue with no lit under a row: no flash")
		K.cueCalls.over = nil
		check(
			#run(switchedOff, DROP_AT, DROP_AT + 1, noFlash).starts == 0,
			"the Strobes switch off under a row: no flash"
		)

		-- writes only on a change: a light moved by hand stays through a frame that keeps the state
		local session = K.startSession(K.venue, K.handle)
		K.frame = BASELINE
		K.music.TimePosition = DROP_AT - 2
		K.render:Fire(DT)
		lights[1].Enabled = true
		K.render:Fire(DT)
		check(lights[1].Enabled == true, "an unchanged off frame writes no light")
		lights[1].Enabled = false
		session.scope:clean()
		session.release()
		hard = false
		K.levelsSeen.write = realWrite
	end
	strobesOwn()
end
K.finish()
