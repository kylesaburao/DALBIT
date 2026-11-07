--!strict
-- Prints the stadium's high-energy laser patterns (brief 46 items 62 and 64) as played, track by track, for a person to read.
-- To run it, from the repo root, give studio/gates/luau_bundle.py this file and the sources
-- `kit studio/npc/tests/kit.luau`; every track of the venue's lists compiles, so it takes minutes. It checks nothing and
-- ends with DONE. For every track, through VenueTrack.compile on SeoulRoom and SeoulManifest in normal motion at the
-- venue's flash cap, then RoomShow.evaluate at SAMPLE_RATE frames a second:
--   TRACK: its set, its tempo, and each pattern's share of the song's time;
--   ONSETS: per flash family, and for the two pattern looks, the onsets the guard accepts and refuses, and the highest
--     accepted rate over the venue's flash window;
--   RATE: per family of the lit beams (each fire group, shapes, and the scenes' own looks) the seconds it plays, and over
--     them, per beam, the off-to-on changes a second, the share of frames lit, the share of frames with a lit white ray
--     (VenueColours.hits: the heads' white), and, as StadiumRig writes them through LaserGroups' gate, the most lasers lit in
--     any frame and the most beams lit on any laser (an own look's whole-rig bursts, allAccent, count under own_burst);
--   SECTIONS: per pattern the beats it plays in each section label, and in each scene.
local kitSrc, stubsSrc = ...
local Beat = require("../../client/Show/Beat")
local ClubWarn = require("../../client/ClubWarn")
local FlashGuard = require("../../client/Show/FlashGuard")
local LaserGroups = require("../../client/LaserGroups")
local PatternPlan = require("../../client/Show/PatternPlan")
local RaveShow = require("../../client/RaveShow")
local RoomNames = require("../../client/Show/RoomNames")
local RoomShow = require("../../client/Show/RoomShow")
local SeoulManifest = require("../../client/SeoulManifest")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local SeoulRoom = require("../../client/SeoulRoom")
local Semantic = require("../../client/Show/Semantic")
local TrackData = require("../../client/Show/TrackData")
local VenueBeams = require("../../client/VenueBeams")
local VenueTrack = require("../../client/VenueTrack")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

local SAMPLE_RATE = 60
local FAMILIES = {
	RoomNames.RoomFamily.Heads,
	RoomNames.RoomFamily.Architecture,
	RoomNames.RoomFamily.Lasers,
	RoomNames.RoomFamily.Events,
}
local LOOK = RoomNames.LaserLook
local OWN = "own_look"
local OWN_BURST = "own_burst"
local LOOK_PATTERN = "^([%w_]+):"
local ONSET_LOOKS: { string } = {}
table.insert(ONSET_LOOKS, LOOK.RapidFire)
table.insert(ONSET_LOOKS, LOOK.TowerShapes)
table.insert(ONSET_LOOKS, OWN)

local function warnLine(m: string)
	print("WARN " .. m)
end

local venue = Kit.ShowVenues.hanmadang
local flash = venue.Show.Flash
local warnOnce = ClubWarn.new("pattern_probe", warnLine)
local beams = VenueBeams.of(venue, warnOnce)
local deps: any = {
	venueId = venue.Id,
	show = venue.Show,
	kit = VenueBeams.kit({ Detail = Kit.Detail, ClubLife = Kit.ClubLife, Sound = Kit.Sound }, beams),
	manifest = VenueBeams.manifest(SeoulManifest.build(SeoulPlan, Kit), beams, warnLine),
	hardTracks = Kit.Sound.Party[venue.Lists.Hard],
	tracks = TrackData,
	baselineSource = function(_i: string, _t: number, _b: number): any
		return { intensity = 0 }
	end,
	speedScale = 1,
	room = SeoulRoom.build(SeoulPlan, Kit, warnLine),
	trackCues = RaveShow.showCues(venue.Show.Cues, warnOnce),
	warn = warnLine,
}
local comfort: any = { flashMaxRate = flash.MaxRate, reduceMotion = false }
local groups = LaserGroups.assign(SeoulPlan.Production.Fixtures :: any)
local groupStep = assert(beams.laserStepBeats, "the stadium's beams set laserStepBeats")

local function isOn(ray: any): boolean
	return ray.valid and ray.intensity > 0
end

-- the beams the rig writes lit for frame f: an exempt frame's own, a burst's every ray, else the gate's
local function gatedBeams(f: any, beat: number, burst: boolean): number
	local count, mask = 0, 0
	for k, ray in f.rays do
		if isOn(ray) then
			count += 1
			mask = LaserGroups.with(mask, k)
		end
	end
	if LaserGroups.exempt(f) then
		return count
	elseif burst then
		-- LaserGroups.level lights only a burst's valid rays, so a dark projector stays dark
		count = 0
		for _, ray in f.rays do
			if ray.valid then
				count += 1
			end
		end
		return count
	end
	local entry = groups[f.projectorId]
	if entry == nil or not LaserGroups.lit(entry.group, math.floor(beat), groupStep, false) then
		return 0
	end
	count = 0
	for k in f.rays do
		if mask ~= 0 and LaserGroups.keep(k, mask) then
			count += 1
		end
	end
	return count
end

-- the family a frame plays: the group's for rapid_fire, the look's name for shapes, else the scene's own
local function familyOf(rig: any, row: any): string
	if row == nil then
		return OWN
	elseif row.look == LOOK.RapidFire then
		return "fire_" .. rig.state.fireGroup
	elseif row.look == LOOK.TowerShapes then
		return "shapes"
	end
	return OWN
end

local function fmt(x: number): string
	return string.format("%.3f", x)
end

local function printOnsets(key: string, room: any)
	local row = { key }
	local byLook: { [string]: { number } } = {}
	local maxCount = 0
	for _, family: any in FAMILIES do
		local accepted, refused = 0, 0
		for _, onset in room.onsets[family] or {} do
			local ok = FlashGuard.accepted(room.flash, RoomShow.requestId(family, onset.id))
			if ok then
				accepted += 1
				maxCount = math.max(maxCount, FlashGuard.count(room.flash, onset.time - flash.Window, onset.time))
			else
				refused += 1
			end
			if family == RoomNames.RoomFamily.Lasers then
				local look: any = string.match(onset.id, LOOK_PATTERN) or OWN
				local name = if look == LOOK.RapidFire or look == LOOK.TowerShapes then look else OWN
				local counts = byLook[name]
				if counts == nil then
					counts = { 0, 0 }
					byLook[name] = counts
				end
				counts[if ok then 1 else 2] += 1
			end
		end
		table.insert(row, family .. "=" .. accepted .. "/" .. refused)
	end
	for _, name: string in ONSET_LOOKS do
		local c = byLook[name] or { 0, 0 }
		table.insert(row, name .. "=" .. c[1] .. "/" .. c[2])
	end
	table.insert(row, "maxRate=" .. fmt(maxCount / flash.Window))
	print("ONSETS\t" .. table.concat(row, "\t"))
end

-- each pattern's beats by section label and by scene
local function printSections(key: string, room: any)
	local data = TrackData[key]
	local beats: { [string]: { [string]: number } } = {}
	local function add(pattern: string, name: string, n: number)
		local list = beats[pattern]
		if list == nil then
			list = {}
			beats[pattern] = list
		end
		list[name] = (list[name] or 0) + n
	end
	local plan = room.patterns
	for _, s in if plan ~= nil then plan.spans else {} do
		local span = s.row.span
		for _, sec in data.sections do
			local n = math.min(span.endBeat, sec.endBeat) - math.max(span.startBeat, sec.startBeat)
			if n > 0 then
				add(s.pattern, "section " .. sec.label, n)
			end
		end
		for _, cue in room.cues.entries do
			local n = math.min(span.endBeat, cue.endBeat) - math.max(span.startBeat, cue.startBeat)
			if n > 0 then
				add(s.pattern, "scene " .. cue.sceneId, n)
			end
		end
	end
	for pattern, list in beats do
		local names = {}
		for name in list do
			table.insert(names, name)
		end
		table.sort(names)
		local row = {}
		for i, name in names do
			row[i] = name .. "=" .. list[name]
		end
		print("SECTIONS\t" .. key .. "\t" .. pattern .. "\t" .. table.concat(row, ", "))
	end
end

local function sampleTrack(key: string, t: any, room: any, totals: { [string]: { number } }): { [string]: { number } }
	local sample, state, inputs = t.sample, t.state, t.inputs
	local last: { { boolean } } = {}
	local stats: { [string]: { number } } = {}
	local beamCount = 0
	for j, f in room.output.lasers do
		last[j] = table.create(#f.rays, false)
		beamCount += #f.rays
	end
	for i = 0, math.floor(TrackData[key].duration * SAMPLE_RATE) do
		local song = i / SAMPLE_RATE
		if Beat.sample(t.clock, song, sample) and Semantic.at(room.semantic, song, state) then
			inputs.beat, inputs.beatSeconds = sample.beat, sample.period
			inputs.accent = state.accent or RoomNames.Accent.AccentA
			inputs.allAccent, inputs.energy = state.allAccent, state.energy
			inputs.reduceMotion, inputs.flashMaxRate = false, t.flashMaxRate
			local row = RoomShow.evaluate(room, song, inputs)
			if row ~= nil then
				local plan = room.patterns
				local family =
					familyOf(room.laserRig, if plan ~= nil then PatternPlan.rowAt(plan, inputs.beat) else nil)
				if family == OWN and inputs.allAccent then
					family = OWN_BURST
				end
				local s = stats[family]
				if s == nil then
					s = { 0, 0, 0, 0, 0, 0 }
					stats[family] = s
				end
				s[1] += 1
				local white = false
				local lasersLit = 0
				for j, f in room.output.lasers do
					local beamsLit = 0
					for k, ray in f.rays do
						local on = isOn(ray)
						if on then
							beamsLit += 1
							s[2] += 1
							white = white or ray.role == RoomNames.ColourRole.ImpactWhite
							if not last[j][k] then
								s[3] += 1
							end
						end
						last[j][k] = on
					end
					local gated = gatedBeams(f, inputs.beat, inputs.allAccent)
					lasersLit += if gated > 0 then 1 else 0
					s[6] = math.max(s[6], gated)
				end
				s[5] = math.max(s[5], lasersLit)
				if white then
					s[4] += 1
				end
			end
		end
	end
	for family, s in stats do
		print(
			"RATE\t"
				.. key
				.. "\t"
				.. family
				.. "\t"
				.. fmt(s[1] / SAMPLE_RATE)
				.. "s\tonsPerBeamPerSec="
				.. fmt(s[3] / beamCount / (s[1] / SAMPLE_RATE))
				.. "\tlitShare="
				.. fmt(s[2] / (beamCount * s[1]))
				.. "\twhite="
				.. fmt(s[4] / s[1])
				.. "\tmaxLasers="
				.. s[5]
				.. "\tmaxBeams="
				.. s[6]
		)
		local total = totals[family]
		if total == nil then
			total = { 0, 0, 0, 0, 0, 0 }
			totals[family] = total
		end
		for n = 1, 4 do
			total[n] += s[n]
		end
		total[5] = math.max(total[5], s[5])
		total[6] = math.max(total[6], s[6])
	end
	return stats
end

local list = table.clone(Kit.Sound.Party.Hanmadang)
for _, key in Kit.Sound.Playlists[venue.Lists.Club] do
	if table.find(list, key) == nil then
		table.insert(list, key)
	end
end
local totals: { [string]: { number } } = {}
local beamTotal = 0
for _, key in list do
	local data = TrackData[key]
	if data ~= nil then
		local t: any = VenueTrack.compile(deps, key, data.duration, comfort, ClubWarn.new("compile", warnLine))
		local room = t.room
		local beats = 0
		local shares: { [string]: number } = {}
		local plan = room.patterns
		for _, s in if plan ~= nil then plan.spans else {} do
			local span = s.row.span
			shares[s.pattern] = (shares[s.pattern] or 0) + (span.endBeat - span.startBeat)
		end
		beats = #data.beats - 1
		print(
			"TRACK\t"
				.. key
				.. "\t"
				.. tostring(t.config.set)
				.. "\tbpm="
				.. fmt(60 * beats / (data.beats[beats + 1] - data.beats[1]))
				.. "\tfire="
				.. fmt((shares.fire or 0) / beats)
				.. "\tshapes="
				.. fmt((shares.shapes or 0) / beats)
		)
		printOnsets(key, room)
		printSections(key, room)
		sampleTrack(key, t, room, totals)
		beamTotal = 0
		for _, f in room.output.lasers do
			beamTotal += #f.rays
		end
	end
end
local names = {}
for name in totals do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	local s = totals[name]
	print(
		"TOTAL\t"
			.. name
			.. "\t"
			.. fmt(s[1] / SAMPLE_RATE)
			.. "s\tonsPerBeamPerSec="
			.. fmt(s[3] / beamTotal / (s[1] / SAMPLE_RATE))
			.. "\tlitShare="
			.. fmt(s[2] / (beamTotal * s[1]))
			.. "\twhite="
			.. fmt(s[4] / s[1])
	)
end
print("DONE")
