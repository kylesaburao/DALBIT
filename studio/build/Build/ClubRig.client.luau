-- ECLIPSE light rig motion (phase 5c1), on each client, driven by the club's music: the moving heads scan
-- the dance pit and the VIP ledge and flash in place on drops; the strobes fire straight down on drops; the
-- club fills with one colour at a time (the wash, item 17); the LED wall and the console's LED face run their
-- patterns, the
-- lasers fire on bursts and sweep and spread their fan, the north glass's lines chase and the light under the
-- flush door pulses, all with the music's level; the halo's glow lines breathe with the set's swell, and the
-- corona with the halo's glow.
-- The music: an AudioAnalyzer wired off the set's AudioPlayer (ObjectValue Music) reads its level before
-- distance and muffling. The level over its running peak (falling by
-- PeakFall per second; full while the level stays under Quiet, no music) is smoothed over LevelSmooth
-- seconds into `lvl` (0..1), which sets every light's brightness; over MotionSmooth seconds into `move`,
-- which sets the heads' and the lasers' speed and spread (so the motion follows the set's energy, not each
-- beat); and over LedSmooth seconds into the LED walls' level, which lifts them from LedBase toward LedPeak only
-- on peaks (over LedKnee). A drop: the level's DropFast average jumps over its DropSlow average by DropRatio (once the
-- script has run DropSlow seconds); then for DropTime seconds (and not again for DropCooldown) the heads
-- flash where they are scanning, with the strobes. A burst (`burst`, the club-wide signal): a drop, or a peak,
-- where the fast average is over the slow one by BurstRatio while the swell's lift (`swellLift`) is over
-- BurstSwell (the set's louder half; once the script has run DropSlow seconds); a peak holds for BurstHold
-- seconds, and no new peak starts until BurstCool seconds after that. Flashes come at most FlashMaxRate a
-- second (the user's cap for the strobes and the heads), each FlashOn seconds long.
-- The halo's glow (the parts named Glow in the rig's Halo model) follows the swell: the raw level smoothed
-- twice in turn, each over half of SwellTau seconds (from LevelLo, so joining mid-set swells in), so it
-- turns smoothly even when the level steps on a beat; as the swell runs from LevelLo to LevelHi the glow
-- rises from GlowMin of full to full. The corona (the rig's Corona model: its Glow parts and its lights)
-- glows at CoronaGlow of the halo's glow, its lights at CoronaBrightness scaled the same.
-- The lasers fire on bursts only: under "Music" the fan is dark at idle (no music) and between bursts, and
-- full through a burst; it rises over a flash gap (1 / FlashMaxRate, never a flash) and eases out over
-- LaserFade once the burst ends. While it is fully dark its
-- beams are disabled and nothing is raycast.
-- The wash (item 17): one colour fills the club at a time, WashA (violet) or WashB (blue). At rest the haze over the
-- pit (the Wash model's emitter Haze) glows in it, breathing with the swell as the halo's glow does; the heads open
-- wide (WashAngle) and dim (WashLevel of HeadBrightness), their light dying out at WashRange (the pit floor), so
-- heads and shoulders take a rim from above and the floor stays dark; the lenses glow at WashLens, two hot cores
-- across the halo at full, going round it every CoreTurn seconds. As the lasers' fan opens on a burst (the club's
-- burst signal) the heads close to their ClubHead cone (BurstAngle, HeadRange, HeadBrightness on the level) and
-- their beams open: each lens's Core and Glow beams run along its aim to BeamClear over the floor it aims at (the
-- pit's, or the VIP ledge's on a VIP turn), as wide as the head's cone, fading out there, so no shaft reaches eye
-- level; they fade back with the fan. Drop flashes stay white. Under "Music" the colour changes on a drop's start
-- (a cut), on a burst's start once it has held PhraseMin seconds, or after PhraseMax (a crossfade over WashFade
-- seconds); the other cues hold it. The par cans (Pars) glow and shine in the room's colour, breathing with the swell.
-- Cues: the rig model's Cue attribute (a string; phase 6 sets it on the server for DJ or staff control):
--   "Music"  (default, or unset) the above;
--   "Scan"   the heads scan at full speed and spread, steady; no drop flashes; the halo's glow (and the
--            corona's) and the haze on the swell; the lasers and the head beams on;
--   "Strobe" the heads flash in place with the strobes at FlashMaxRate, continuously; the lasers and the
--            head beams on;
--   "Hold"   the heads and lasers stop where they are; every light, the halo's glow and the corona, the haze,
--            the lasers and the head beams steady at full; the colour holds;
--   "Off"    every rig light, panel, line (the halo's glow and the corona too), beam and the haze dark.
-- Cue maps (docs/detail-notes/eclipse-cues/README.md): while the set plays a track with a cue map (ReplicatedStorage.
-- ClubLife's CueMap_<key> for the player's Track attribute), ReplicatedStorage.DalbitClub.ClubCues reads it against the
-- player's TimePosition, skipping whatever a seek or a track change passes (SeekJump); while the player carries PausedAt
-- (the staff's pause) the reader is not stepped, and on the resume it carries on from where it stopped. Under
-- "Music" what ramps starts CueLead seconds ahead of a cue, so the lasers' fan is open enough to read on its time, and
-- what is instant lands on the time itself: a drop cue's burst (the lasers, the heads' opening and beams) rises from
-- CueLead ahead and its flashes, wash cut and count come on the time; a burst cue starts a peak's burst CueLead ahead; a break cue ends
-- the drop and the burst on its time (the rig has no look of its own for falling energy); a build cue does nothing.
-- The detector then starts no drop of its own, and no peak within CuePeakWindow of a burst cue's time (so the two never
-- double; elsewhere its peaks run), while the level, the motion, the swell and the Beat still follow the music. A track with no map (or
-- before those values are here) keeps the detector.
-- Reduce motion: while the local player's reduce motion setting is on (the player attribute that
-- ReplicatedStorage.ClubLife's ReduceMotion names; Kit.Settings), nothing flashes: the heads hold their wash through a drop and under "Strobe", the
-- strobes stay dark, and under "Strobe" glow steadily at ClubLife's CalmFlash of their brightness; the lasers' fan and
-- the head beams rise over LaserFade and BeamEase instead of a flash gap; a drop crossfades the wash's colour instead
-- of cutting it. Read each frame, so it follows the setting at once.
-- Motion runs on a frame-time clock that drifts toward workspace:GetServerTimeNow() over ClockResync seconds,
-- so every player sees about the same scan and a clock re-sync never steps it; the heads ease toward their
-- targets (HeadEase) under a speed cap per frame (dt), taking whichever of the two equivalent pan and tilt
-- pairs (pan a half turn round, tilt mirrored) is nearer, so a target passing under a head never whips the
-- yoke round. The VIP heads (the ones nearest the VIP ledge in plan, each with the part of the ledge it can
-- light as its VipLo and VipHi attributes) sweep that part for half of each VipPeriod, always in reach; a pit
-- scan target beyond a head's Range (HeadRange) comes in along the floor
-- toward the point under it, so every pool lands. The lasers tilt between LaserRise and LaserTilt above level (never down: no
-- beam toward the crowd), and each beam ends where a ray along it hits (characters and the lasers excluded), at most
-- LaserMax; an emitter whose lens stands under LaserMinY stays dark. Parts are anchored: the heads move by CFrame
-- from their rest pose (the Pan and Tilt models' Pivot attributes), which is what the server keeps.
-- The club signal, for the club's other client scripts (ClubShake, Hina's drop hands-up): each frame the rig model
-- gets the attributes Swell (swellLift, 0..1), Burst (the burst), Drop (+1 on each drop's start) and Beat (0..1, a
-- bass-pulse envelope: 1 on an onset of the low band, the spectrum's bins under BeatHz, falling over BeatDecay; an
-- onset is the band's BeatFast average over its BeatSlow average by BeatRatio, at most one each BeatGap seconds;
-- the band is the RMS level when the analyzer gives no spectrum). The Beat values (and SpectrumTopHz) come from
-- ReplicatedStorage.ClubLife (Kit.ClubLife.Client), not from this script's build attributes, so tuning them needs
-- no rebuild and leaves the Building's snapshot as it is; until they are here Beat stays 0.
-- Nothing it sets replicates. Values are attributes the build wrote on this script (Kit.Detail, Kit.Light,
-- the colours, and the pit and VIP boxes in world space). Template (RunContext Client, disabled): Build
-- clones it into the Eclipse zone's Rig model. Mirror of studio/build/Build/ClubRig.client.luau in the
-- project folder.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

-- the names: the club's (ReplicatedStorage.DalbitClub.ClubNames) and the build's (BuildNames.Rig, from
-- ReplicatedStorage.DalbitShared.BuildNames)
type ClubNames = typeof(require(ReplicatedStorage.DalbitClub.ClubNames))
type BuildNames = typeof(require(ReplicatedStorage.DalbitShared.BuildNames))
local ClubNames, BuildNames
do
	-- the names this script needs before it has the names: the club's module folder (ClubNames.Inst.DalbitClub) and
	-- its names module, and the clients' shared folder (PlaceNames.Shared) and the build's names module in it
	local CLUB, CLUB_NAMES, SHARED, BUILD_NAMES = "DalbitClub", "ClubNames", "DalbitShared", "BuildNames"
	ClubNames = require(ReplicatedStorage:WaitForChild(CLUB):WaitForChild(CLUB_NAMES)) :: ClubNames
	BuildNames = require(ReplicatedStorage:WaitForChild(SHARED):WaitForChild(BUILD_NAMES)) :: BuildNames
end

local ClubCues = require(ReplicatedStorage:WaitForChild(ClubNames.Inst.DalbitClub):WaitForChild("ClubCues"))
local raveBus = require(ReplicatedStorage:WaitForChild(ClubNames.Inst.DalbitClub):WaitForChild("ClubRave")).bus -- rave hook
local raveSlew = require(ReplicatedStorage:WaitForChild(ClubNames.Inst.DalbitClub):WaitForChild("ClubRave")).slew -- rave hook

local TURN = 2 * math.pi -- a full turn, in radians
local GOLDEN = (1 + math.sqrt(5)) / 2 -- the golden ratio: the haze patches' second axis, so a path never repeats -- rave hook
local ROLE, LED = raveBus.ROLE, raveBus.LED -- rave hook
-- the room's families on the bus (RaveBus): a warning said once per reason (rules "No silent failures") -- rave hook
local said = {} -- rave hook
local function warnOnce(reason) -- rave hook
	if said[reason] == nil then -- rave hook
		said[reason] = true -- rave hook
		warn("ClubRig: " .. reason) -- rave hook
	end -- rave hook
end -- rave hook
local rig = script.Parent
local function a(name)
	return script:GetAttribute(name)
end
local function rad(name)
	return math.rad(a(name))
end

local panSpeed, tiltSpeed, speedMin = rad("PanSpeed"), rad("TiltSpeed"), a("SpeedMin")
local tiltMax, scanPeriod, scanRatio, spreadMin = rad("TiltMax"), a("ScanPeriod"), a("ScanRatio"), a("SpreadMin")
local vipPeriod, headMin, headFlash, headBright = a("VipPeriod"), a("HeadMin"), a("HeadFlash"), a("HeadBrightness")
local white, lensWhite = a("White"), a("LensWhite")
local washA, washB, lensA, lensB = a("WashA"), a("WashB"), a("LensA"), a("LensB")
local washAngle, washRange, washLevel, washLens = a("WashAngle"), a("WashRange"), a("WashLevel"), a("WashLens")
local burstAngle, coreTurn, coreSharp = a("BurstAngle"), a("CoreTurn"), a("CoreSharp")
local phraseMin, phraseMax, washFade = a("PhraseMin"), a("PhraseMax"), a("WashFade")
local beamT, beamGlowT, beamGlowW, beamClear = a("BeamT"), a("BeamGlowT"), a("BeamGlowW"), a("BeamClear")
local lensR, hazeBright, beamCoreW, hazeBurst = a("LensR"), a("HazeBrightness"), a("BeamCoreW"), a("HazeBurst")
local beamSoft, beamSwell, beamEase = a("BeamSoft"), a("BeamSwell"), a("BeamEase")
local parBright = a("ParBrightness")
local beamCapLen, beamSteps = a("BeamCapLength"), a("BeamFadeSteps")
local flashGap, flashOn, strobeBright = 1 / a("FlashMaxRate"), a("FlashOn"), a("StrobeBrightness")
local smooth, fall, quiet = a("LevelSmooth"), a("PeakFall"), a("Quiet")
local dropFast, dropSlow, dropRatio = a("DropFast"), a("DropSlow"), a("DropRatio")
local dropTime, dropCool = a("DropTime"), a("DropCooldown")
local dim, ledMode, ledWave, ledBright = a("Dim"), a("LedMode"), a("LedWave"), a("LedBrightness")
local laserFan, laserTilt, laserTiltPeriod = rad("LaserFan"), rad("LaserTilt"), a("LaserTiltPeriod")
local laserRise = rad("LaserRise")
local laserMax, laserMinY = a("LaserMax"), a("LaserMinY")
local laserSweep, laserPeriod = rad("LaserSweep"), a("LaserPeriod")
local moveSmooth, ledSmooth, headEase, resync = a("MotionSmooth"), a("LedSmooth"), a("HeadEase"), a("ClockResync")
local ledBase, ledPeak, ledKnee, headRange = a("LedBase"), a("LedPeak"), a("LedKnee"), a("HeadRange")
local glassChase, leakBright = a("GlassChase"), a("LeakBrightness")
local glowMin, levelLo, levelHi, swellTau = a("GlowMin"), a("LevelLo"), a("LevelHi"), a("SwellTau")
local coronaGlow, coronaBright = a("CoronaGlow"), a("CoronaBrightness")
local laserFade, laserT = a("LaserFade"), a("LaserT")
local burstRatio, burstSwell, burstHold, burstCool = a("BurstRatio"), a("BurstSwell"), a("BurstHold"), a("BurstCool")
local pitMin, pitMax = a("PitMin"), a("PitMax")
-- a bus colour role (RaveBus.ROLE) as this script's light and lens colours: White its white, Blue the wash's blue, -- rave hook
-- Accent the accent given (nil with none), Wash the wash's own given; an unknown role is nil, with a warning -- rave hook
local function roleColor(role, own, ownLens, accent, accentLens) -- rave hook
	if role == ROLE.White then -- rave hook
		return white, lensWhite -- rave hook
	elseif role == ROLE.Blue then -- rave hook
		return washB, lensB -- rave hook
	elseif role == ROLE.Accent then -- rave hook
		return accent, accentLens -- rave hook
	elseif role == ROLE.Wash then -- rave hook
		return own, ownLens -- rave hook
	end -- rave hook
	warnOnce("an unknown colour role on the bus keeps the room's own colour (" .. tostring(role) .. ")") -- rave hook
	return nil, nil -- rave hook
end -- rave hook

-- the heads: per head its parts' offsets from the Pan and Tilt pivots, its lens and light
local heads = {}
for _, h in rig.Heads:GetChildren() do
	local pan = h:FindFirstChild("Pan")
	local tilt = pan and pan:FindFirstChild("Tilt")
	if tilt then
		local panRest, tiltRest = pan:GetAttribute("Pivot"), tilt:GetAttribute("Pivot")
		local e = {
			index = tonumber(h.Name:match("%d+")) or #heads + 1, panRest = panRest,
			tiltOff = panRest:ToObjectSpace(tiltRest), origin = tiltRest.Position, panParts = {}, tiltParts = {},
			lens = tilt:FindFirstChild("Lens"), phi = 0, theta = 0, vipLo = h:GetAttribute("VipLo"),
			vipHi = h:GetAttribute("VipHi"),
		}
		e.light = e.lens and e.lens:FindFirstChildOfClass("SpotLight")
		-- its burst beams (item 17): the lens's Origin and End attachments, the Core and Glow beams
		if e.lens then
			e.beamFrom, e.beamTo = e.lens:FindFirstChild("Origin"), e.lens:FindFirstChild("End")
			e.core, e.glowBeam = e.lens:FindFirstChild("Core"), e.lens:FindFirstChild("Glow")
			-- the shaft runs along the light's own face, in the lens's frame
			e.aim = Vector3.FromNormalId(e.light and e.light.Face or Enum.NormalId.Right)
		end
		for _, p in pan:GetDescendants() do
			if p:IsA("BasePart") then
				if p:IsDescendantOf(tilt) then
					table.insert(e.tiltParts, { p, tiltRest:ToObjectSpace(p.CFrame) })
				else
					table.insert(e.panParts, { p, panRest:ToObjectSpace(p.CFrame) })
				end
			end
		end
		table.insert(heads, e)
	end
end
table.sort(heads, function(p, q)
	return p.index < q.index
end)
-- the floods (Kit.Detail.HALO_FLOODS: the last ClubLife RaveCone_Floods heads by number) leave the show while -- rave hook
-- Kit.ClubLife.Rave.Cones.Enabled is off: dark (no light, no beams, the lens unlit at Dim) and still -- rave hook
local clubLife = ReplicatedStorage:WaitForChild(ClubNames.Inst.ClubLife) -- rave hook
local floods = not clubLife:GetAttribute("RaveCone_Enabled") and clubLife:GetAttribute("RaveCone_Floods") or 0 -- rave hook
for _ = 1, math.min(floods, #heads) do -- rave hook
	local e = table.remove(heads) -- rave hook
	if e.light then e.light.Enabled = false end -- rave hook
	if e.core and e.glowBeam then e.core.Enabled, e.glowBeam.Enabled = false, false end -- rave hook
	if e.lens then e.lens.Transparency = dim end -- rave hook
end -- rave hook
-- each head's plan angle round the heads' middle (the halo's centre), for the wash's hot cores; its beams end
-- over the pit floor until it aims elsewhere
do
	local mid = Vector3.zero
	for _, e in heads do
		mid += e.origin / #heads
	end
	for _, e in heads do
		e.around = math.atan2(mid.Z - e.origin.Z, e.origin.X - mid.X)
		e.floorY = pitMin.Y + beamClear
	end
end

local function lensesOf(container)
	local out = {}
	if container then
		for _, m in container:GetChildren() do
			local lens = m:FindFirstChild("Lens")
			if lens then
				table.insert(out, { part = lens, light = lens:FindFirstChildWhichIsA("Light"), beams = {}, targets = {} })
			end
		end
	end
	return out
end
local strobes = lensesOf(rig:FindFirstChild("Strobes"))
local lasers = lensesOf(rig:FindFirstChild("Lasers"))
for _, l in lasers do
	for _, c in l.part:GetChildren() do
		if c:IsA("Beam") then
			table.insert(l.beams, c)
		elseif c:IsA("Attachment") and c:GetAttribute("Index") then
			l.targets[c:GetAttribute("Index")] = c
		elseif c:IsA("Attachment") and c.Name == "Origin" then
			l.origin = c
		end
	end
end

-- LED walls: their panels with column and row
local walls = {}
for _, name in { "LedWall", "LedFace" } do
	local m = rig:FindFirstChild(name)
	if m then
		local w = { cols = m:GetAttribute("Cols"), rows = m:GetAttribute("Rows"), panels = {},
			light = m:FindFirstChild("LedBacking") and m.LedBacking:FindFirstChildWhichIsA("Light") }
		w.key = name -- rave hook
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") and p:GetAttribute("Col") then
				table.insert(w.panels, { p, p:GetAttribute("Col"), p:GetAttribute("Row") })
			end
		end
		table.insert(walls, w)
	end
end

local lines, lineCount = {}, 1
local glass = rig:FindFirstChild("GlassLines")
if glass then
	for _, p in glass:GetChildren() do
		if p:IsA("BasePart") and p:GetAttribute("Order") then
			table.insert(lines, { p, p:GetAttribute("Order") })
			lineCount = math.max(lineCount, p:GetAttribute("Order"))
		end
	end
end

-- the halo's glow lines
local glows = {}
local halo = rig:FindFirstChild("Halo")
if halo then
	for _, p in halo:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Glow" then
			table.insert(glows, p)
		end
	end
end

-- the corona's glow pieces and lights
local coronaGlows, coronaLights = {}, {}
local corona = rig:FindFirstChild("Corona")
if corona then
	for _, p in corona:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Glow" then
			table.insert(coronaGlows, p)
		elseif p:IsA("Light") then
			table.insert(coronaLights, p)
		end
	end
end

-- the wash's haze (item 17): every emitter named Haze in the Wash model (the column over the pit and its rings) with
-- its build rate, filled at once so joining mid-set needs no wait (the white mist, Mist, runs by itself)
local hazes = {}
local wash = rig:FindFirstChild("Wash")
-- the silhouette haze (brief 18 item 50): each emitter's build rate kept (q[3]) beside the rate it runs at; the column -- rave hook
-- over the pit (the tallest haze box), which the accent's patches drift through; the field's emitters and the patches, -- rave hook
-- made on the first frame with its values and again when its shape changes; the colour and look they last took -- rave hook
local hazeField = require(ReplicatedStorage:WaitForChild(ClubNames.Inst.DalbitClub):WaitForChild("ClubRave")).hazeField -- rave hook
local hazeBand, field, fieldShape, hazeLast, hazeLook, hazeEmission = nil, {}, nil, nil, nil, nil -- rave hook
-- the white mist's emitters (Mist, 17o) with their build rate, brightness and colour, and the look they last took -- rave hook
local mists, mistLast = {}, nil -- rave hook
if wash then
	for _, e in wash:GetDescendants() do
		if e:IsA("ParticleEmitter") and e.Name == "Mist" then table.insert(mists, { e = e, rate = e.Rate, bright = e.Brightness, color = e.Color }) end -- rave hook
		if e:IsA("ParticleEmitter") and e.Name == "Haze" then
			table.insert(hazes, { e, e.Rate })
			hazes[#hazes][3] = e.Rate -- rave hook
			local box = e.Parent -- rave hook
			if box:IsA("BasePart") and not (hazeBand and hazeBand.Size.Y >= box.Size.Y) then hazeBand = box end -- rave hook
			e.Enabled = true
			e:Emit(math.round(e.Rate * e.Lifetime.Max))
		end
	end
end
-- the wash's par cans (item 17): each lens and its light
local pars = {}
for _, m in (rig:FindFirstChild("Pars") or script):GetChildren() do
	local lens = m:FindFirstChild("Lens")
	if lens then
		table.insert(pars, { lens, lens:FindFirstChildOfClass("SpotLight") })
	end
end

local analyzer = Instance.new("AudioAnalyzer")
analyzer.SpectrumEnabled = true -- the Beat's low band
analyzer.Parent = script
-- the set's AudioPlayer: its level, and its Track and TimePosition for the cue maps
local music = script.Music.Value
local wire = Instance.new("Wire")
wire.SourceInstance = music
wire.TargetInstance = analyzer
wire.Parent = script

-- An angle wrapped into -half turn .. half turn.
local function wrap(x)
	return (x + TURN / 2) % TURN - TURN / 2
end

-- x moved toward target by at most step.
local function approach(x, target, step)
	return x + math.clamp(target - x, -step, step)
end

-- A head's scan target at time t in the box lo..hi (world), spread across `spread` of its half-size.
local function scan(lo, hi, t, phase, spread)
	local c, h = (lo + hi) / 2, (hi - lo) / 2
	return Vector3.new(c.X + h.X * spread * math.sin(TURN * t / scanPeriod + phase), lo.Y,
		c.Z + h.Z * spread * math.sin(TURN * t / (scanPeriod * scanRatio) + phase))
end

-- the LED wall patterns: how on (0..1) the panel at column col, row row of wall w is at time t
local ledPatterns = {
	function(t, col, row, w, glow) -- level bars, each column rising and falling in its own phase
		return (row - 1) / w.rows < glow * (1 + math.sin(TURN * t / ledWave + col)) / 2 and 1 or 0
	end,
	function(t, col, _, w, glow) -- a wave crossing the wall
		return glow * (1 + math.cos(TURN * (t / ledWave - col / w.cols))) / 2
	end,
	function(_, _, _, _, glow) -- the whole wall breathing with the music
		return glow
	end,
}

local peak, lvl, move, ledLvl, fast, slow = 0, 1, 1, 1, nil, nil
-- the lasers' fan: 0 (dark, the build's rest) .. 1 (full), and the beams' transparency it last set
local fan, fanT = 0, nil
local settle, swell = levelLo, levelLo
local clock, offset, lastFlash, dropUntil = 0, nil, -math.huge, -math.huge
-- the wash's colour (item 17): washFrom to washTo (0 = washA .. 1 = washB) from fadeAt (t) over washFade; the
-- phrase's start (t); last frame's drop and burst; the colour and fade the beams and haze last took
local washFrom, washTo, fadeAt, phraseAt, wasDrop, wasBurst = 0, 0, -math.huge, nil, false, false
local washSeq, washLast = nil, nil
-- the head beams' level (0 .. 1), apart from the fan: they also show, softer, through the set's louder passages
local beamLvl = 0
-- a peak's burst runs until peakUntil; a mapped drop's burst rises ahead of it until rampUntil
local peakUntil, rampUntil = -math.huge, -math.huge
-- the club signal: drops so far; the low band's fast and slow averages, the last onset (clock) and the envelope
local drops, bandFast, bandSlow, lastOnset, beatEnv = 0, nil, nil, -math.huge, 0
-- the cue map's reader and the player's TimePosition last frame
local cueReader, cuePos = ClubCues.new(warn), nil
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local exclude = {}
local parts, frames = {}, {}
-- the bus's LED levels: the wall being drawn's levels, and its own pattern and lift for a panel the bus leaves out -- rave hook
local ledLevels, ledOwn, ledOwnLift = nil, nil, 1 -- rave hook
local function ledFromBus(t, col, row, w, glow) -- rave hook
	local g = ledLevels[(row - 1) * w.cols + col] -- rave hook
	if g ~= nil then -- rave hook
		return g -- rave hook
	end -- rave hook
	return ledOwn(t, col, row, w, glow) * ledOwnLift -- rave hook
end -- rave hook
-- the bus's VIP tile levels this frame (the handler below sets them for the inlay's), nil for the inlay's own -- rave hook
local vipLevels = nil -- rave hook

-- a drop starts now: the heads flash where they are, with the strobes, for dropTime (the club signal counts it)
local function startDrop()
	dropUntil = clock + dropTime
	drops += 1
end

-- a peak's burst starts now, for burstHold
local function startPeak()
	peakUntil = clock + burstHold
end

RunService.RenderStepped:Connect(function(dt)
	clock += dt
	local now = workspace:GetServerTimeNow()
	offset = offset or now - clock
	offset += (now - clock - offset) * (1 - math.exp(-dt / resync))
	local t = clock + offset
	local cue = rig:GetAttribute(BuildNames.Rig.Cue) or BuildNames.Rig.CueDefault
	-- the music
	local level = analyzer.RmsLevel
	peak = math.max(level, peak * (1 - fall) ^ dt)
	local beat = peak < quiet and 1 or level / peak
	lvl += (beat - lvl) * (1 - math.exp(-dt / smooth))
	move += (beat - move) * (1 - math.exp(-dt / moveSmooth))
	ledLvl += (beat - ledLvl) * (1 - math.exp(-dt / ledSmooth))
	-- the swell: the raw level smoothed twice, each over half of swellTau, whatever the cue
	local swellEase = 1 - math.exp(-dt / (swellTau / 2))
	settle += (level - settle) * swellEase
	swell += (settle - swell) * swellEase
	-- how far the swell is through the set's range, levelLo to levelHi (0..1): the halo's glow and the bursts' gate
	local swellLift = math.clamp((swell - levelLo) / (levelHi - levelLo), 0, 1)
	-- both drop averages start at the first level heard, so joining mid-set is not a drop
	fast, slow = fast or level, slow or level
	fast += (level - fast) * (1 - math.exp(-dt / dropFast))
	slow += (level - slow) * (1 - math.exp(-dt / dropSlow))
	-- the track's cue map: the reader follows the player under every cue, so a return to "Music" fires nothing it
	-- passed; its cues act under "Music" only, without the detector's settling and cooldowns (those guard its own
	-- guesses; the flashes keep their FlashMaxRate cap)
	local life = ReplicatedStorage:FindFirstChild(ClubNames.Inst.ClubLife)
	-- reduce motion, this player's (the player attribute ClubLife's ReduceMotion names)
	local calmName = life and life:GetAttribute(ClubNames.Config.ReduceMotion)
	local calm = calmName ~= nil and Players.LocalPlayer:GetAttribute(calmName) == true
	-- ---- rave hook (begin) ----
	-- The rave (README "ECLIPSE rave"): while ReplicatedStorage.DalbitClub.RaveRig asks for the rig (the rig attribute
	-- ClubLife's Rave_Own names, set on this client only, to a scope), this script leaves it the halo's glow and the
	-- corona (Rave_OwnLoop), or those and the lasers (Rave_OwnAll), and answers the scope it leaves on the rig attribute
	-- Rave_Yield names; under Rave_OwnAll the heads and strobes flash, as on a drop (within
	-- FlashMaxRate), while RaveRig sets the one Rave_Flash names to its level's FlashBoost: a beat flash that the cap holds
	-- back is left out, so the heads never go dark for it, and the flashes it starts (not a drop's or the Strobe cue's)
	-- light the heads and strobes FlashBoost times as bright. While RaveRig sets the rig attributes Rave_AccentAttr and
	-- Rave_AccentLensAttr name (the room's accent, brief 18 item 35), the wash (the heads' wash and lenses, their beams,
	-- the haze, the pars) takes that colour in place of its violet and blue. Unasked and unset, every line below runs as
	-- without this block, except the lasers' lenses, which always follow their beams (the lines marked for item 12).
	local ownName, yieldName = life and life:GetAttribute("Rave_Own"), life and life:GetAttribute("Rave_Yield")
	local flashName = life and life:GetAttribute("Rave_Flash")
	local owns = ownName ~= nil and rig:GetAttribute(ownName) or nil
	local raving = owns ~= nil and owns == life:GetAttribute("Rave_OwnAll")
	local looping = raving or owns ~= nil and owns == life:GetAttribute("Rave_OwnLoop")
	local answer = looping and owns or false
	if yieldName and (rig:GetAttribute(yieldName) or false) ~= answer then
		rig:SetAttribute(yieldName, answer)
	end
	local boostAt = raving and flashName ~= nil and rig:GetAttribute(flashName)
	local raveFlash = type(boostAt) == "number"
	local accentName = life and life:GetAttribute("Rave_AccentAttr")
	local accentLensName = life and life:GetAttribute("Rave_AccentLensAttr")
	local raveAccent = accentName ~= nil and rig:GetAttribute(accentName) or nil
	local raveAccentLens = accentLensName ~= nil and rig:GetAttribute(accentLensName) or nil
	-- the cones (brief 18 items 39 to 42; RaveRig fills ClubRave.bus only while Kit.ClubLife.Rave.Cones.Enabled): while
	-- it answers RaveRig, the heads' levels (but their flashes), their lenses and beams, and the pars' come from the bus,
	-- each head and par white where the bus says so, else the room's colour;
	local cones = looping and raveBus and raveBus.active and raveBus or nil
	-- with them the heads aim where RaveRig aims them at its speed, their cones open as it says; through a special
	-- moment and its ease (ClubRave.moment) the aim is the bus's blend of the way from this script's own scan target to
	-- the bus's, and each head moves by ClubRave.slew (at the bus's speed share of its caps, its speed changing at most
	-- the bus's accel), its speed kept every frame so a moment starts from the head's own motion; with reduce motion
	-- they move at most the CalmSpeed of their speeds
	local calmCap = calm and life and life:GetAttribute("RaveCone_CalmSpeed") or nil
	-- while the bus carries headDown (under Kit.ClubLife.Show.Heads, RaveRig's timing of the heads' own drop and beat
	-- flashes on their own cues), the heads flash on it and on the "Strobe" cue, in place of this script's own drops
	-- and RaveRig's beat flashes: a beat flash (the bus's headBoost set) that the cap holds back is left out, and lights
	-- the heads headBoost times as bright; the strobes and the wash cut keep this script's drops and RaveRig's beat
	-- flashes, and the heads and strobes share one FlashMaxRate gate
	-- the room's families (RaveBus: strobe, wash, led, vip, haze), each in place of this script's own while it is set,
	-- read with the cones and with reduce motion off (reduce motion hands the room back as without this block)
	local room = if cones ~= nil and not calm then cones else nil
	vipLevels = if room ~= nil then room.vip else nil
	-- ---- rave hook (end) ----
	local holdDrops, holdPeaks = false, false
	if music and music:GetAttribute("PausedAt") ~= nil then
		-- the staff's pause: the reader is not stepped, so it fires nothing while the track holds and carries on from
		-- the same place on the resume (a seek there re-indexes it, as any seek does)
	elseif music and life and life:GetAttribute(ClubNames.Config.CueLead) then
		local track, pos, lead =
			music:GetAttribute("Track"), music.TimePosition, life:GetAttribute(ClubNames.Config.CueLead)
		local early, due
		early, due, holdDrops, holdPeaks = ClubCues.step(
			cueReader,
			track,
			track and life:GetAttribute("CueMap_" .. track),
			pos,
			cuePos,
			dt * music.PlaybackSpeed,
			lead,
			life:GetAttribute(ClubNames.Config.SeekJump),
			life:GetAttribute("CuePeakWindow")
		)
		cuePos = pos
		if cue == BuildNames.Rig.CueDefault then
			-- lead ahead, the ramps: a drop's burst rises until its time, a burst cue's peak starts
			for _, kind in early do
				if kind == "drop" then
					rampUntil = math.max(rampUntil, clock + lead)
				elseif kind == "burst" then
					startPeak()
				end
			end
			-- on the time, the instant looks: a drop starts (its flashes, the wash cut, the count); a break ends them all
			for _, kind in due do
				if kind == "drop" then
					startDrop()
				elseif kind == "break" then
					dropUntil, peakUntil = math.min(dropUntil, clock), math.min(peakUntil, clock)
					rampUntil = math.min(rampUntil, clock)
				end
			end
		end
	end
	-- a drop may start, unless the track's cue map holds drops off, once the slow average has settled (joining mid-set is not a drop)
	-- and after the cooldown
	local settled = clock > dropSlow and clock > dropUntil + dropCool
	if cue == BuildNames.Rig.CueDefault and not holdDrops and settled and slow > quiet and fast > slow * dropRatio then
		startDrop()
	end
	-- a peak may start, unless the track's cue map holds peaks off (near a burst cue), once the slow average has
	-- settled and BurstCool after the last peak's burst ended
	local peakReady = clock > dropSlow and clock > peakUntil + burstCool
	if
		cue == BuildNames.Rig.CueDefault
		and not holdPeaks
		and peakReady
		and fast > slow * burstRatio
		and swellLift > burstSwell
	then
		startPeak()
	end
	-- the burst: a drop (or a mapped drop's rise), or a peak (the lasers fire on it)
	local burst = clock < dropUntil or clock < peakUntil or clock < rampUntil
	local down = cue == ClubNames.Cue.Strobe or (cue == BuildNames.Rig.CueDefault and clock < dropUntil)
	local ownDown = down -- rave hook
	local raveDown = raveFlash and (clock - lastFlash >= flashGap or clock - lastFlash < flashOn) -- rave hook
	down = down or raveDown -- rave hook
	local raveBoost = raveFlash and not ownDown and boostAt or 1 -- rave hook
	local busDown, headsDown, headBoost = cones and cones.headDown, down, raveBoost -- rave hook
	if busDown ~= nil then -- rave hook
		local busBeat = cones.headBoost -- rave hook
		local held = busBeat ~= nil and clock - lastFlash < flashGap and clock - lastFlash >= flashOn -- rave hook
		headsDown = cue == ClubNames.Cue.Strobe or busDown and not held -- rave hook
		headBoost = if busBeat ~= nil and cue ~= ClubNames.Cue.Strobe then busBeat else 1 -- rave hook
	end -- rave hook
	if room ~= nil and room.strobe ~= nil then -- rave hook
		down = cue == ClubNames.Cue.Strobe or room.strobe -- rave hook
	end -- rave hook
	-- the flashes: none with reduce motion on, the heads holding their wash instead
	local strobing = down and not calm
	if strobing and clock - lastFlash >= flashGap then
		lastFlash = clock
	end
	local headStrobing = headsDown and not calm -- rave hook
	if headStrobing and clock - lastFlash >= flashGap then -- rave hook
		lastFlash = clock -- rave hook
	end -- rave hook
	local flashing = strobing and clock - lastFlash < flashOn
	local headFlashing = headStrobing and clock - lastFlash < flashOn -- rave hook
	local off, hold = cue == ClubNames.Cue.Off, cue == ClubNames.Cue.Hold
	local glow = off and 0 or (hold or cue == ClubNames.Cue.Scan) and 1 or lvl
	-- the lasers' fan (moved up from the lasers: the heads' beams and wash open with it): dark under "Off"; under
	-- "Music" full through a burst, else dark; on under the other cues. It rises to full over a flash gap and
	-- falls over laserFade, each a linear ramp shown through a cosine ease, so it never flashes
	local fanOn = cue ~= BuildNames.Rig.CueDefault or burst
	fan = off and 0 or approach(fan, fanOn and 1 or 0, dt / (fanOn and not calm and flashGap or laserFade))
	-- item 17: the burst's opening, eased as the lasers' fade is
	local open = (1 - math.cos(TURN / 2 * fan)) / 2
	-- the head beams' level: full with the fan (a burst, or a cue other than "Music"), beamSoft while the swell's lift
	-- is over beamSwell (the set's louder passages), else none; it rises to full over a flash gap and otherwise eases
	-- over beamEase, shown through a cosine ease, so it never flashes
	local beamTarget = off and 0 or fanOn and 1 or swellLift > beamSwell and beamSoft or 0
	beamLvl = approach(beamLvl, beamTarget,
		dt / (beamTarget == 1 and beamLvl < 1 and not calm and flashGap or beamEase))
	local shaft = (1 - math.cos(TURN / 2 * beamLvl)) / 2
	-- the wash's breath with the swell (as the halo's glow)
	local breath = off and 0 or hold and 1 or glowMin + (1 - glowMin) * swellLift
	-- the wash's colour: under "Music" a drop's start cuts to the other colour; a burst's start once the colour has
	-- held phraseMin, or phraseMax with neither, crossfades to it over washFade
	phraseAt = phraseAt or t
	local dropping, bursting = clock < dropUntil, burst
	local mixNow = washFrom + (washTo - washFrom) * math.clamp((t - fadeAt) / washFade, 0, 1)
	if cue == BuildNames.Rig.CueDefault then
		if dropping and not wasDrop and not calm then
			-- cut to the colour the room is not mostly in now
			washTo = mixNow < 1 / 2 and 1 or 0
			washFrom, fadeAt, phraseAt = washTo, -math.huge, t
		elseif (bursting and not wasBurst and t - phraseAt >= phraseMin) or t - phraseAt >= phraseMax then
			washFrom, washTo, fadeAt, phraseAt = mixNow, 1 - washTo, t, t
		end
	end
	wasDrop, wasBurst = dropping, bursting
	local mix = washFrom + (washTo - washFrom) * math.clamp((t - fadeAt) / washFade, 0, 1)
	mix = (1 - math.cos(TURN / 2 * mix)) / 2
	local washColor, lensColor = washA:Lerp(washB, mix), lensA:Lerp(lensB, mix)
	if raveAccent and raveAccentLens then washColor, lensColor = raveAccent, raveAccentLens end -- rave hook
	if room ~= nil and room.wash ~= nil then -- rave hook
		local fromC, fromL = roleColor(room.wash.from, washColor, lensColor, raveAccent, raveAccentLens) -- rave hook
		local toC, toL = roleColor(room.wash.to, washColor, lensColor, raveAccent, raveAccentLens) -- rave hook
		if fromC ~= nil and fromL ~= nil and toC ~= nil and toL ~= nil then -- rave hook
			local m = math.clamp(room.wash.mix, 0, 1) -- rave hook
			washColor, lensColor = fromC:Lerp(toC, m), fromL:Lerp(toL, m) -- rave hook
		end -- rave hook
	end -- rave hook
	if washColor ~= washLast then
		-- the glowsticks' one source (StickColor): the wash, a client-local ClubLife attribute, any cue -- stick wash
		clubLife:SetAttribute(clubLife:GetAttribute(ClubNames.Config.StickWashAttribute), washColor) -- stick wash
		washLast, washSeq = washColor, ColorSequence.new(washColor)
	else
		washSeq = nil
	end
	-- the heads
	local steady = hold or cue == ClubNames.Cue.Scan
	local energy = off and 0 or steady and 1 or move
	local speed = steady and 1 or speedMin + (1 - speedMin) * move
	local spread = spreadMin + (1 - spreadMin) * energy
	local ease = 1 - math.exp(-dt / headEase)
	table.clear(parts)
	table.clear(frames)
	local headFlash = headFlash * headBoost -- rave hook
	local openAll = open -- rave hook
	if cones and cones.open then open = cones.open end -- rave hook
	local strobingAll, flashingAll = strobing, flashing -- rave hook
	strobing, flashing = headStrobing, headFlashing -- rave hook
	for i, e in heads do
		local washColor, lensColor = washColor, lensColor -- rave hook
		if cones and cones.headWhite[e.index] then washColor, lensColor = white, lensWhite end -- rave hook
		if not hold then
			-- the heads keep scanning through a drop and under "Strobe": they flash where they are
			local phase = TURN * (i - 1) / #heads
			local vip = e.vipLo and t % vipPeriod < vipPeriod / 2
			e.floorY = (vip and e.vipLo.Y or pitMin.Y) + beamClear
			local target = vip and scan(e.vipLo, e.vipHi, t, phase, spread) or scan(pitMin, pitMax, t, phase, spread)
			if cones and cones.aim[e.index] then target, vip, e.floorY = target:Lerp(cones.aim[e.index], cones.blend or 1), false, pitMin.Y + beamClear end -- rave hook
			-- a pit target beyond the light's Range comes in along the floor toward the point under the head,
			-- so its pool always lands (a VIP target is in reach by its box)
			local reach = target - e.origin
			local flat = Vector3.new(reach.X, 0, reach.Z)
			local reachFlat = math.sqrt(math.max(headRange * headRange - reach.Y * reach.Y, 0))
			if not vip and flat.Magnitude > reachFlat then
				target = e.origin + Vector3.new(0, reach.Y, 0) + flat.Unit * reachFlat
			end
			local d = e.panRest:VectorToObjectSpace(target - e.origin)
			local phi = math.atan2(-d.X, -d.Z)
			local theta = math.min(math.atan2(math.sqrt(d.X * d.X + d.Z * d.Z), -d.Y), tiltMax)
			-- the same aim with the pan a half turn round and the tilt mirrored: take the nearer
			local phi2 = wrap(phi + TURN / 2)
			if math.abs(wrap(phi2 - e.phi)) + math.abs(-theta - e.theta) < math.abs(wrap(phi - e.phi)) + math.abs(theta - e.theta) then
				phi, theta = phi2, -theta
			end
			local vp, vt = panSpeed * speed * dt, tiltSpeed * speed * dt
			if cones and cones.speed then vp, vt = panSpeed * cones.speed * dt, tiltSpeed * cones.speed * dt end -- rave hook
			if calmCap then vp, vt = math.min(vp, panSpeed * calmCap * dt), math.min(vt, tiltSpeed * calmCap * dt) end -- rave hook
			local phi0, theta0 = e.phi, e.theta -- rave hook
			e.phi = wrap(e.phi + math.clamp(wrap(phi - e.phi) * ease, -vp, vp))
			e.theta += math.clamp((theta - e.theta) * ease, -vt, vt)
			if cones and cones.accel then -- rave hook
				local dp, dq -- rave hook
				dp, e.panVel = raveSlew(wrap(phi - phi0), e.panVel or 0, panSpeed * cones.speed, cones.accel, dt) -- rave hook
				dq, e.tiltVel = raveSlew(theta - theta0, e.tiltVel or 0, tiltSpeed * cones.speed, cones.accel, dt) -- rave hook
				e.phi, e.theta = wrap(phi0 + dp), theta0 + dq -- rave hook
			elseif dt > 0 then -- rave hook
				e.panVel, e.tiltVel = wrap(e.phi - phi0) / dt, (e.theta - theta0) / dt -- rave hook
			end -- rave hook
		end
		local panCF = e.panRest * CFrame.Angles(0, e.phi, 0)
		local tiltCF = panCF * e.tiltOff * CFrame.Angles(e.theta, 0, 0)
		for _, q in e.panParts do
			table.insert(parts, q[1])
			table.insert(frames, panCF * q[2])
		end
		for _, q in e.tiltParts do
			table.insert(parts, q[1])
			table.insert(frames, tiltCF * q[2])
		end
		-- item 17: at rest a wide, dim wash in the room's colour breathing with the swell, its lens at washLens but for
		-- the two hot cores; opening with the burst to the ClubHead pool on the level; drop flashes white
		local full = headMin + (1 - headMin) * glow
		local rest = washLevel * breath
		local on = off and 0 or strobing and (flashing and headFlash or 0) or rest + (full - rest) * open
		if cones and not strobing and cones.heads[e.index] then on = cones.heads[e.index] end -- rave hook
		local hot = ((1 + math.cos(2 * (TURN * t / coreTurn - e.around))) / 2) ^ coreSharp
		local glint = (washLens + (1 - washLens) * hot) * breath
		local lit = off and 0 or strobing and (flashing and 1 or 0) or glint + (math.min(full, 1) - glint) * open
		if cones and not strobing and cones.heads[e.index] then lit = cones.heads[e.index] end -- rave hook
		local flash = strobing and flashing
		if e.light then
			e.light.Brightness = headBright * on
			e.light.Angle = washAngle + (burstAngle - washAngle) * open
			if cones and cones.openRange then open = cones.openRange end -- rave hook
			e.light.Range = washRange + (headRange - washRange) * open
			if cones and cones.open then open = cones.open end -- rave hook
			e.light.Color = flash and white or washColor
		end
		if e.lens then
			e.lens.Transparency = dim * (1 - lit)
			e.lens.Color = flash and lensWhite or lensColor
		end
	end
	open = openAll -- rave hook
	strobing, flashing = strobingAll, flashingAll -- rave hook
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	-- the heads' beams (item 17): at the beams' level (shaft); each runs along its light's aim to beamClear over the
	-- floor it aims at (at most its Range), as wide as the head's burst cone there, fading out at its end
	local beamsOn = shaft > 0 and not off
	beamsOn = beamsOn or cones ~= nil -- rave hook
	local coneSpread = 2 * math.tan(math.rad(burstAngle) / 2)
	for _, e in heads do
		if e.core and e.glowBeam and e.beamFrom and e.beamTo then
			local washColor, washSeq = washColor, washSeq -- rave hook
			if cones and cones.headWhite[e.index] then washColor, washSeq = white, nil end -- rave hook
			e.core.Enabled, e.glowBeam.Enabled = beamsOn, beamsOn
			if beamsOn then
				local cf = e.lens.CFrame
				local from, aim = cf * e.beamFrom.Position, cf:VectorToWorldSpace(e.aim)
				-- a shaft only runs downward: a head aimed level or up shows none
				local len = aim.Y < 0 and math.clamp((from.Y - e.floorY) / -aim.Y, 0, headRange) or 0
				e.core.Enabled, e.glowBeam.Enabled = len > 0, len > 0
				e.beamTo.Position = e.beamFrom.Position + e.aim * len
				-- a shaft widens with the cone up to beamCapLen, then stops widening and thins as capLen / len, so a long
				-- shallow shaft (a VIP sweep's) fades out instead of reading as a flat panel from below
				local w0 = 2 * lensR * beamCoreW
				local w1 = w0 + coneSpread * math.min(len, beamCapLen)
				e.core.Width0, e.core.Width1 = w0, w1
				e.glowBeam.Width0, e.glowBeam.Width1 = w0 * beamGlowW, w1 * beamGlowW
				-- its level in beamSteps steps: the transparency sequences are rebuilt only when it moves a step
				if cones then shaft = (cones.heads[e.index] or 0) * cones.shaft end -- rave hook
				local thin = math.round(shaft * math.min(1, beamCapLen / math.max(len, beamCapLen)) * beamSteps) / beamSteps
				if thin ~= e.beamLevel then
					e.beamLevel = thin
					e.core.Transparency = NumberSequence.new(1 - (1 - beamT) * thin, 1)
					e.glowBeam.Transparency = NumberSequence.new(1 - (1 - beamGlowT) * thin, 1)
				end
				if e.beamColor ~= washColor then
					local seq = washSeq or ColorSequence.new(washColor)
					e.core.Color, e.glowBeam.Color, e.beamColor = seq, seq, washColor
				end
			end
		end
	end
	-- ---- rave hook (begin) ----
	-- The silhouette haze (brief 18 item 50, README "ECLIPSE rave"; ClubLife's RaveHaze_ values, Kit.ClubLife.Rave.Haze,
	-- read each frame so they tune live): the pit's own emitters run at Base of their build rate, and a field of
	-- emitters over the whole club carries the rest, so the haze in all is Density times the pit's build rate. Every
	-- puff glows at Glow of the haze's brightness with LightEmission Emission, low, so overlapping puffs blend their
	-- colour instead of adding up to white. While RaveRig hands the wash the room's accent, the haze takes the accent
	-- toned Tone of the way from white, and AccentShare of the field drifts in the accent's patches at the full accent:
	-- white and one accent, never two accents. With no accent (Normal) it is the wash's colour, with no patches
	local function h(name)
		return life and life:GetAttribute("RaveHaze_" .. name)
	end
	local hazeOn = h("Density") ~= nil
	-- the bus's haze (RaveBus.haze): each zone's rate a multiple of its build rate, its colour by role, its burst's lift
	local hz = if hazeOn and room ~= nil then room.haze else nil
	if room ~= nil and room.haze ~= nil and not hazeOn then
		warnOnce("the bus's haze waits for ClubLife's RaveHaze_ values; the haze stays its own")
	end
	local accentShare = hazeOn and raveAccent and h("AccentShare") or 0
	local hazeBuilt = 0
	for _, q in hazes do
		q[2] = q[3] * (hazeOn and h("Base") or 1)
		if hz ~= nil then
			q[2] = q[3] * hz.pit
		end
		hazeBuilt += q[3]
	end
	local fieldRate = hazeOn and hazeBuilt * math.max(h("Density") - h("Base"), 0) or 0
	if hz ~= nil then
		-- the field's and the patches' rates, of the pit's whole build rate, as the field shares them out below
		local both = math.max(hz.field, 0) + math.max(hz.patch, 0)
		fieldRate = hazeBuilt * both
		accentShare = if both > 0 then math.max(hz.patch, 0) / both else 0
	end
	local hazeBright = hazeBright * (hazeOn and h("Glow") or 1)
	local hazeColor = raveAccent and white:Lerp(raveAccent, h("Tone") or 1) or washColor
	if hz ~= nil then
		local toned = if raveAccent then white:Lerp(raveAccent, h("Tone") or 1) else nil
		hazeColor = roleColor(hz.role, washColor, nil, toned, nil) or hazeColor
	end
	-- the burst's lift on the pit and the field (the opening, put back after the field)
	local openOwn = open
	if hz ~= nil and hz.burst ~= nil then
		open = math.clamp(hz.burst, 0, 1)
	end
	local washSeq = nil
	if hazeColor ~= hazeLast then
		hazeLast, washSeq = hazeColor, ColorSequence.new(hazeColor)
	end
	local emission = hazeOn and h("Emission") or nil
	if emission and emission ~= hazeEmission then
		hazeEmission = emission
		for _, q in hazes do
			q[1].LightEmission = emission
		end
	end
	-- the white mist over the rest of the club (17o), steady: at MistShare of its build rate, Glow of its brightness and
	-- LightEmission Emission, so it never stacks to white; with an accent in the haze's colour (one accent only), else
	-- its own white. Written only when one of those changes
	local mistColor = raveAccent and hazeColor or nil
	local mistShare = if hz ~= nil then hz.mist else h("MistShare")
	local mistLook = hazeOn and table.concat({ mistShare, h("Glow"), emission, tostring(mistColor) }, " ") or nil
	if mistLook and mistLook ~= mistLast then
		mistLast = mistLook
		local seq = mistColor and ColorSequence.new(mistColor)
		for _, m in mists do
			m.e.Rate, m.e.Brightness, m.e.LightEmission = m.rate * mistShare, m.bright * h("Glow"), emission
			m.e.Color = seq or m.color
		end
	end
	-- ---- rave hook (end) ----
	-- the wash's haze: on but under "Off", breathing with the swell in the room's colour; a burst lifts its glow and
	-- its puffs by hazeBurst at full
	for _, q in hazes do
		local haze = q[1]
		if off and haze.Enabled then
			haze:Clear()
		end
		haze.Enabled = not off
		haze.Brightness = hazeBright * breath * (1 + hazeBurst * open)
		haze.Rate = q[2] * (1 + hazeBurst * open)
		if washSeq then
			haze.Color = washSeq
		end
	end
	-- ---- rave hook (begin) ----
	-- the field (ClubRave.hazeField): the club's plan (ClubLife's ClubMin..ClubMax, less the vestibule's VestibuleMin..
	-- VestibuleMax) in columns about Cell across, floor to ceiling, densest over the pit and thinning into the room over
	-- Spread studs with no edge; each column a box with a copy of the pit column's emitter, its rate its share of the
	-- field's by weight times plan area. The accent's patches: Patches more, each PatchSize across and as tall as the
	-- pit's column, drifting over it on the shared clock at about PatchDrift times Billow studs a second, each on its
	-- own path; their puffs stay where they rise, so a patch trails a soft billow. The field's and the patches' puffs are
	-- ParticleSize across at Opacity (fading in and out over Fade of their life). Made again when those values change
	local lo, hi =
		life and life:GetAttribute(ClubNames.Geometry.ClubMin), life and life:GetAttribute(ClubNames.Geometry.ClubMax)
	local shape = hazeOn
			and hazeBand
			and lo
			and hi
			and table.concat({ h("Cell"), h("Spread"), h("Patches"), h("PatchSize") }, " ")
		or nil
	if shape ~= fieldShape then
		fieldShape, hazeLook = shape, nil
		for _, p in field do
			p.box:Destroy()
		end
		table.clear(field)
		if shape then
			local vlo, vhi =
				life:GetAttribute(ClubNames.Geometry.VestibuleMin), life:GetAttribute(ClubNames.Geometry.VestibuleMax)
			local cells = hazeField(
				lo.X,
				lo.Z,
				hi.X,
				hi.Z,
				{ pitMin.X, pitMin.Z, pitMax.X, pitMax.Z },
				h("Cell"),
				h("Spread"),
				vlo and vhi and { vlo.X, vlo.Z, vhi.X, vhi.Z } or nil
			)
			local sum = 0
			for _, c in cells do
				sum += c[5] * c[3] * c[4]
			end
			local source = hazeBand:FindFirstChildOfClass("ParticleEmitter")
			local function make(name, size, at, share, patch)
				local box = Instance.new("Part")
				box.Name, box.Anchored, box.CanCollide, box.CanQuery, box.CanTouch = name, true, false, false, false
				box.Transparency, box.CastShadow, box.Size, box.CFrame = 1, false, size, CFrame.new(at)
				local e = source:Clone()
				e.Name, e.Rate = name, 0
				e.Parent = box
				box.Parent = wash
				table.insert(field, { box = box, e = e, share = share, patch = patch, color = nil })
			end
			for _, c in cells do
				make("HazeField", Vector3.new(c[3], hi.Y - lo.Y, c[4]), Vector3.new(c[1], (lo.Y + hi.Y) / 2, c[2]),
					c[5] * c[3] * c[4] / sum, false)
			end
			local size = h("PatchSize")
			for _ = 1, h("Patches") do
				make("HazePatch", Vector3.new(size, hazeBand.Size.Y, size), hazeBand.Position, 1 / h("Patches"), true)
			end
		end
	end
	if #field > 0 then
		local look = table.concat({ h("ParticleSize"), h("Opacity"), h("Fade"), h("Emission") }, " ")
		local sizeSeq, fadeSeq = nil, nil
		if look ~= hazeLook then
			hazeLook = look
			local f, t = h("Fade"), 1 - h("Opacity")
			sizeSeq = NumberSequence.new(h("ParticleSize"))
			fadeSeq = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(f, t),
				NumberSequenceKeypoint.new(1 - f, t), NumberSequenceKeypoint.new(1, 1) })
		end
		local lift = 1 + hazeBurst * open
		local patchN = h("Patches")
		local mid, half = hazeBand.Position, hazeBand.Size / 2
		local reach = Vector3.new(math.max(half.X - h("PatchSize") / 2, 0), 0, math.max(half.Z - h("PatchSize") / 2, 0))
		-- radians a second along a patch's path: its drift over the column's longer half-width
		local w = h("PatchDrift") * h("Billow") / math.max(reach.X, reach.Z, h("PatchSize"))
		local k = 0
		for _, p in field do
			if off and p.e.Enabled then
				p.e:Clear()
			end
			p.e.Enabled = not off
			p.e.Brightness = hazeBright * breath * lift
			p.e.Rate = fieldRate * (p.patch and accentShare or 1 - accentShare) * p.share * lift
			local color = p.patch and raveAccent or hazeColor
			if p.color ~= color then
				p.color, p.e.Color = color, ColorSequence.new(color)
			end
			if sizeSeq then
				p.e.Size, p.e.Transparency, p.e.LightEmission = sizeSeq, fadeSeq, emission
			end
			if p.patch then
				-- each path a Lissajous figure, the second axis at the golden ratio of the first so it never repeats,
				-- the patches spread a turn apart over their count
				k += 1
				local phase = TURN * k / patchN
				p.box.CFrame = CFrame.new(mid + Vector3.new(reach.X * math.sin(w * t + phase), 0,
					reach.Z * math.sin(w * t * GOLDEN + 2 * phase)))
			end
		end
	end
	open = openOwn
	-- ---- rave hook (end) ----
	-- the par cans: the room's colour, breathing with the swell
	local breathAll = breath -- rave hook
	for _, q in pars do
		local washColor, lensColor = washColor, lensColor -- rave hook
		if cones and cones.parWhite[q[1]] then washColor, lensColor = white, lensWhite end -- rave hook
		if cones then breath = cones.pars[q[1]] or breathAll end -- rave hook
		q[1].Transparency = dim * (1 - breath)
		q[1].Color = lensColor
		if q[2] then
			q[2].Brightness = parBright * breath
			q[2].Color = washColor
		end
	end
	local strobeBright = strobeBright * raveBoost -- rave hook
	-- the strobes; with reduce motion on, dark, and under "Strobe" a steady glow at ClubLife's CalmFlash
	local glowing = calm and cue == ClubNames.Cue.Strobe and life and life:GetAttribute("CalmFlash") or 0
	for _, s in strobes do
		local lit = flashing and not off
		if s.light then
			s.light.Brightness = lit and strobeBright or strobeBright * glowing
		end
		s.part.Transparency = lit and 0 or dim * (1 - glowing)
	end
	-- the LED walls: their patterns in turn, LedMode seconds each
	local pattern = ledPatterns[math.floor(t / ledMode) % #ledPatterns + 1]
	-- the walls sit at LedBase and rise toward LedPeak only as the level passes LedKnee (a peak)
	local ledGlow = off and 0 or steady and 1 or ledLvl
	local lift = steady and ledPeak or ledBase + (ledPeak - ledBase) * math.clamp((ledGlow - ledKnee) / (1 - ledKnee), 0, 1)
	local led = if room ~= nil then room.led else nil -- rave hook
	local ownPattern, ownLift = pattern, lift -- rave hook
	for _, w in walls do
		ledLevels = if led ~= nil then led[w.key] else nil -- rave hook
		if ledLevels ~= nil then -- rave hook
			ledOwn, ledOwnLift, pattern, lift = ownPattern, ownLift, ledFromBus, 1 -- rave hook
		end -- rave hook
		for _, q in w.panels do
			q[1].Transparency = dim * (1 - pattern(t, q[2], q[3], w, ledGlow) * lift)
		end
		pattern, lift = ownPattern, ownLift -- rave hook
		if w.light then
			w.light.Brightness = ledBright * ledGlow * lift
		end
	end
	if raving then fanT = nil else -- rave hook
	-- the lasers: the fan from above
	local tr = 1 - (1 - laserT) * (1 - math.cos(TURN / 2 * fan)) / 2
	local fade = tr ~= fanT and NumberSequence.new(tr)
	fanT = tr
	-- the fan sweeps either way of its aim, opens with the music and tilts between laserRise and laserTilt
	-- above level, never down; each beam ends where a ray along it hits, at most laserMax
	local pitch = laserRise + (laserTilt - laserRise) * (1 - math.cos(TURN * t / laserTiltPeriod)) / 2
	table.clear(exclude)
	table.insert(exclude, rig:FindFirstChild("Lasers") or script)
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	rays.FilterDescendantsInstances = exclude
	for _, l in lasers do
		local n = #l.targets
		local o = l.origin and l.origin.Position or Vector3.zero
		local from = l.part.CFrame * o
		local safe = from.Y >= laserMinY
		if not hold and safe and fan > 0 then
			local sweep = laserSweep * math.sin(TURN * t / laserPeriod)
			for k, target in l.targets do
				local phi = spread * (laserFan * (k - 1) / math.max(n - 1, 1) - laserFan / 2) + sweep
				local dir = Vector3.new(math.cos(pitch) * math.cos(phi), math.sin(pitch), -math.cos(pitch) * math.sin(phi))
				local hit = workspace:Raycast(from, l.part.CFrame:VectorToWorldSpace(dir) * laserMax, rays)
				target.Position = o + dir * (hit and (hit.Position - from).Magnitude or laserMax)
			end
		end
		for _, b in l.beams do
			b.Enabled = safe and fan > 0
			b.Brightness = headMin + (1 - headMin) * glow
			if fade then
				b.Transparency = fade
			end
		end
		-- the lens follows its beams (brief 19 item 12): lit as far as the fan shows them, at Dim (as the rig's other -- rave hook
		-- LED parts) while they are off; its colour is its beams' (RaveRig's, else the built blue) -- rave hook
		l.part.Transparency = dim * (1 - (safe and fan > 0 and (1 - tr) / (1 - laserT) or 0)) -- rave hook
	end
	end -- rave hook
	-- the north glass: a wave chasing along its lines
	local glassLevels = if led ~= nil then led[LED.Glass] else nil -- rave hook
	for _, q in lines do
		local on = glow * (1 + math.cos(TURN * (t / glassChase - q[2] / lineCount))) / 2
		if glassLevels ~= nil and glassLevels[q[2]] ~= nil then -- rave hook
			on = glassLevels[q[2]] -- rave hook
		end -- rave hook
		q[1].Transparency = dim * (1 - on)
	end
	if not looping then -- rave hook
	-- the halo's glow: from glowMin of full to full as the swell runs from levelLo to levelHi
	local haloGlow = breath
	for _, p in glows do
		p.Transparency = dim * (1 - haloGlow)
	end
	-- the corona: coronaGlow of the halo's glow, its lights scaled the same
	local coronaOn = coronaGlow * haloGlow
	for _, p in coronaGlows do
		p.Transparency = dim * (1 - coronaOn)
	end
	for _, l in coronaLights do
		l.Brightness = coronaBright * coronaOn
	end
	end -- rave hook
	-- the light under the flush door (it streams in with HWA, so it may not be here yet)
	local leakLevels = if led ~= nil then led[LED.Leak] else nil -- rave hook
	if leakLevels ~= nil and leakLevels[1] ~= nil then -- rave hook
		glow = leakLevels[1] -- rave hook
	end -- rave hook
	local leak = script.Door.Value
	if leak then
		leak.Transparency = dim * (1 - glow)
		local light = leak:FindFirstChildWhichIsA("Light")
		if light then
			light.Brightness = leakBright * glow
		end
	end
	-- the club signal (Beat waits for the client values in ReplicatedStorage.ClubLife)
	if life and life:GetAttribute("BeatHz") then
		local spec = analyzer:GetSpectrum()
		local band = level
		if #spec > 0 then
			-- the bins are evenly spaced from 0 to SpectrumTopHz: sum the power of those under BeatHz
			local top = math.max(1, math.floor(life:GetAttribute("BeatHz") / (life:GetAttribute("SpectrumTopHz") / #spec)))
			local power = 0
			for i = 1, math.min(top, #spec) do
				power += spec[i] * spec[i]
			end
			band = math.sqrt(power)
		end
		bandFast, bandSlow = bandFast or band, bandSlow or band
		bandFast += (band - bandFast) * (1 - math.exp(-dt / life:GetAttribute("BeatFast")))
		bandSlow += (band - bandSlow) * (1 - math.exp(-dt / life:GetAttribute("BeatSlow")))
		if bandSlow > quiet and bandFast > bandSlow * life:GetAttribute("BeatRatio")
			and clock - lastOnset >= life:GetAttribute("BeatGap") then
			lastOnset, beatEnv = clock, 1
		else
			beatEnv *= math.exp(-dt / life:GetAttribute("BeatDecay"))
		end
	end
	rig:SetAttribute(ClubNames.Signal.Swell, swellLift)
	rig:SetAttribute(ClubNames.Signal.Beat, beatEnv)
	rig:SetAttribute(ClubNames.Signal.Burst, burst)
	rig:SetAttribute(ClubNames.Signal.Drop, drops)
end)

-- ---- VIP dance inlay (begin) ----
-- The VIP dance inlay's tiles (the DanceTile parts of the model the ObjectValue VipDance names; they stream in with
-- the lower floor, so they may not be here yet) pulse on the club signal the handler above sets on the rig: each
-- drop's start (Drop counting up) flashes them to VipDanceFlash at once, and each burst's start (Burst turning on)
-- CueLead seconds later, so a burst cue's flash lands on its time and a mapped drop's early rise (its burst starts
-- CueLead ahead) gives way to the drop's own flash on its time; at most FlashMaxRate flashes a second, each
-- falling away over VipDanceDecay seconds (exponentially); between flashes they
-- breathe at VipDanceBase, lifted by VipDanceSwell of the swell (Swell) and VipDanceBeat of the bass beat (Beat). The
-- track's cue map and the loudness detector both act through that signal, so on a track with no map the detector's
-- drops and peaks flash them. Under the cue "Off" they are dark, under "Hold" steady at the top of their breath. While
-- the local player has reduce motion on (the player attribute ClubLife's ReduceMotion names) they glow steady at VipDanceStill instead of pulsing. A
-- glow g shows as Transparency Dim * (1 - g), as the rig's other LED parts. The values come from
-- ReplicatedStorage.ClubLife (Kit.ClubLife.Client); until they are here the tiles stay as built.
do
	local danceRef = script:FindFirstChild("VipDance")
	-- the flash (0..1), this block's clock, its last flash (clock), the Drop count and Burst it last saw, and when a
	-- burst's start is due to flash (clock; nil for none)
	local danceFlash, danceClock, danceLastFlash, danceDrops, danceBurst = 0, 0, -math.huge, nil, nil
	local dancePending = nil
	-- the bus's tile levels (RaveBus.vip) through the inlay's own FlashMaxRate gate: each tile's level as last shown, -- rave hook
	-- the bus's last flash (this block's clock). A rise steeper than a flash gap's ramp is a flash, at most one a flash -- rave hook
	-- gap across the inlay (the gate open this frame); a rise it holds back ramps over a flash gap instead -- rave hook
	local vipShown, vipLastFlash = {}, -math.huge -- rave hook
	local function vipGate(tile, level, ownGlow, dt, gateOpen, flashed) -- rave hook
		local was = vipShown[tile] or ownGlow -- rave hook
		local ramp = dt / flashGap -- rave hook
		local shown = level -- rave hook
		if level - was > ramp then -- rave hook
			if gateOpen then -- rave hook
				flashed = true -- rave hook
			else -- rave hook
				shown = was + ramp -- rave hook
			end -- rave hook
		end -- rave hook
		vipShown[tile] = shown -- rave hook
		return shown, flashed -- rave hook
	end -- rave hook
	RunService.RenderStepped:Connect(function(dt)
		danceClock += dt
		local floor = danceRef and danceRef.Value
		local life = ReplicatedStorage:FindFirstChild(ClubNames.Inst.ClubLife)
		if not (floor and life and life:GetAttribute("VipDanceBase")) then
			return
		end
		local dropCount, bursting =
			rig:GetAttribute(ClubNames.Signal.Drop) or 0, rig:GetAttribute(ClubNames.Signal.Burst) == true
		local dropStarts = danceDrops ~= nil and dropCount > danceDrops
		if danceBurst == false and bursting and not dropStarts then
			dancePending = danceClock + (life:GetAttribute(ClubNames.Config.CueLead) or 0)
		end
		if dropStarts or (dancePending and danceClock >= dancePending) then
			dancePending = nil
			if danceClock - danceLastFlash >= flashGap then
				danceFlash, danceLastFlash = 1, danceClock
			end
		end
		danceDrops, danceBurst = dropCount, bursting
		danceFlash *= math.exp(-dt / life:GetAttribute("VipDanceDecay"))
		local cue = rig:GetAttribute(BuildNames.Rig.Cue) or BuildNames.Rig.CueDefault
		local calmName = life:GetAttribute(ClubNames.Config.ReduceMotion)
		local still = calmName ~= nil and Players.LocalPlayer:GetAttribute(calmName) == true
		local base, swellShare, beatShare =
			life:GetAttribute("VipDanceBase"), life:GetAttribute("VipDanceSwell"), life:GetAttribute("VipDanceBeat")
		local danceGlow
		if cue == ClubNames.Cue.Off then
			danceGlow = 0
		elseif still then
			danceGlow = life:GetAttribute("VipDanceStill")
		elseif cue == ClubNames.Cue.Hold then
			danceGlow = base + swellShare + beatShare
		else
			local breath = base
				+ swellShare * (rig:GetAttribute(ClubNames.Signal.Swell) or 0)
				+ beatShare * (rig:GetAttribute(ClubNames.Signal.Beat) or 0)
			danceGlow = breath + (life:GetAttribute("VipDanceFlash") - breath) * danceFlash
		end
		local ownGlow, tile, gateOpen, flashed = danceGlow, 0, danceClock - vipLastFlash >= flashGap, false -- rave hook
		if vipLevels == nil and next(vipShown) ~= nil then -- rave hook
			table.clear(vipShown) -- rave hook
		end -- rave hook
		for _, p in floor:GetChildren() do
			if p:IsA("BasePart") and p.Name == "DanceTile" then
				tile += 1 -- rave hook
				danceGlow = ownGlow -- rave hook
				if vipLevels ~= nil and vipLevels[tile] ~= nil then -- rave hook
					danceGlow, flashed = vipGate(tile, vipLevels[tile], ownGlow, dt, gateOpen, flashed) -- rave hook
				end -- rave hook
				p.Transparency = dim * (1 - danceGlow)
			end
		end
		if flashed then -- rave hook
			vipLastFlash = danceClock -- rave hook
		end -- rave hook
	end)
end
-- ---- VIP dance inlay (end) ----
