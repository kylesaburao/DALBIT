--!strict
-- The show core's energy signal (brief 41 item 5): one track's musical energy in [0, 1] as a function of song time,
-- compiled once from the TrackAnalysis, with its running integral, so a window mean is two binary searches and a
-- pure function of time: a seek, a late join and every frame agree (A04, A11).
--
-- The source, in order:
--   - the analysis's CURVE curve (ShowNames.Curve.Energy), its samples clamped to [0, 1] (the analysis normalises
--     the curve to [0, 1]; a value outside is clamped, never rescaled), linear between samples. A sample inside one of
--     the curve's gaps or non-finite is unknown and counts as 0, calm (I08). Outside the curve's span the energy is 0;
--   - else the sections: each Section.energy over its [startBeat, endBeat) in song time (BeatMap.timeAt), stepped
--     at its edges; an unknown energy (nil) is 0, and time no section covers is 0. A section overlapping an earlier
--     one starts where the earlier ends;
--   - else 0 everywhere.
--
-- API:
--   Energy.CURVE: CurveName                                   the band curve the energy reads
--   Energy.build(analysis, map) -> EnergyTrack                the compiled signal (frozen)
--   Energy.at(track, time) -> number                          the energy at a song time
--   Energy.mean(track, startTime, endTime) -> number          the mean over [startTime, endTime); at(startTime) when
--                                                             the span is empty or reversed
--   Energy.smoothed(track, time, window) -> number            the centred mean over window seconds (at(time) for a
--                                                             window of 0 or less): the smoothing BASELINE uses
-- Queries allocate nothing, so they are safe per frame. Pure: no Roblox API, no Kit; requires ShowTypes, ShowNames,
-- BeatMap and Vec. ModuleScript at ReplicatedStorage.DalbitClub.Show.Energy. Mirror of
-- studio/club/client/Show/Energy.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")
local BeatMap = require("./BeatMap")
local Vec = require("./Vec")

type TrackAnalysis = ShowTypes.TrackAnalysis
type Curve = ShowTypes.Curve
type Section = ShowTypes.Section
type CurveName = ShowTypes.CurveName
type BeatMap = BeatMap.BeatMap

-- the signal as knots: times non-decreasing (an edge repeats its time), values at them, and the integral from the
-- first knot to each knot. Between knots the value is linear; outside the knots it is 0.
export type EnergyTrack = { times: { number }, values: { number }, integral: { number } }

-- energy is a share in [0, 1]: calm and full
local CALM = 0
local FULL = 1

local Energy = {}

Energy.CURVE = ShowNames.Curve.Energy :: CurveName

local function share(x: number?): number
	if x == nil or not Vec.finite(x) then
		return CALM
	end
	return math.clamp(x, CALM, FULL)
end

local function inGap(curve: Curve, time: number): boolean
	local gaps = curve.gaps
	if gaps == nil then
		return false
	end
	for _, gap in gaps do
		if time >= gap.startTime and time < gap.endTime then
			return true
		end
	end
	return false
end

local function curveKnots(curve: Curve, times: { number }, values: { number })
	for i, v in curve.values do
		local t = curve.start + (i - 1) * curve.hop
		table.insert(times, t)
		table.insert(values, if inGap(curve, t) then CALM else share(v))
	end
end

local function sectionKnots(sections: { Section }, map: BeatMap, times: { number }, values: { number })
	local ordered = table.clone(sections)
	table.sort(ordered, function(a: Section, b: Section): boolean
		return a.startBeat < b.startBeat
	end)
	local reached = -math.huge
	for _, section in ordered do
		local t0, t1 = BeatMap.timeAt(map, section.startBeat), BeatMap.timeAt(map, section.endBeat)
		if t0 ~= nil and t1 ~= nil then
			local from = math.max(t0, reached)
			if t1 > from then
				local e = share(section.energy)
				for _, knot in { { from, CALM }, { from, e }, { t1, e }, { t1, CALM } } do
					table.insert(times, knot[1])
					table.insert(values, knot[2])
				end
				reached = t1
			end
		end
	end
end

function Energy.build(analysis: TrackAnalysis, map: BeatMap): EnergyTrack
	local times: { number }, values: { number } = {}, {}
	local curve = analysis.curves[Energy.CURVE]
	if curve ~= nil and Vec.finite(curve.hop) and curve.hop > 0 and Vec.finite(curve.start) then
		curveKnots(curve, times, values)
	else
		sectionKnots(analysis.sections, map, times, values)
	end
	local integral: { number } = table.create(#times)
	for i = 1, #times do
		if i == 1 then
			integral[i] = 0
		else
			integral[i] = integral[i - 1] + (times[i] - times[i - 1]) * (values[i] + values[i - 1]) / 2
		end
	end
	return table.freeze({
		times = table.freeze(times),
		values = table.freeze(values),
		integral = table.freeze(integral),
	})
end

function Energy.at(track: EnergyTrack, time: number): number
	local times = track.times
	local k = BeatMap.bisectRight(times, time)
	if k == 0 or k >= #times then
		return CALM
	end
	-- times[k] <= time < times[k + 1], so the segment has width
	local u = (time - times[k]) / (times[k + 1] - times[k])
	return track.values[k] + (track.values[k + 1] - track.values[k]) * u
end

-- the integral of the signal from the first knot to time, the knots' span clamped
local function integralTo(track: EnergyTrack, time: number): number
	local times = track.times
	local n = #times
	if n == 0 or time <= times[1] then
		return 0
	end
	if time >= times[n] then
		return track.integral[n]
	end
	local k = BeatMap.bisectRight(times, time)
	return track.integral[k] + (time - times[k]) * (track.values[k] + Energy.at(track, time)) / 2
end

function Energy.mean(track: EnergyTrack, startTime: number, endTime: number): number
	if not (endTime > startTime) then
		return Energy.at(track, startTime)
	end
	return (integralTo(track, endTime) - integralTo(track, startTime)) / (endTime - startTime)
end

function Energy.smoothed(track: EnergyTrack, time: number, window: number): number
	if not (window > 0) then
		return Energy.at(track, time)
	end
	return Energy.mean(track, time - window / 2, time + window / 2)
end

return table.freeze(Energy)
