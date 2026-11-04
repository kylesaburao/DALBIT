--!strict
-- DropFallback: a track whose analysis detects no drop uses its loudest section as the drop (brief 42 answer 143), so
-- the cues (TrackCues), the scene plan (SceneRules, ScenePlan), the room's cues and the semantic stream (Semantic) all
-- see one drop and brief 41's drop rules apply as for any track. TrackData applies it to every logged track as it
-- loads, the one place every reader of an analysis's sections shares.
--
--   DropFallback.apply(sections: { Section }) -> ({ Section }, number?)
--       when any section is labelled Drop, or no section can be the loudest: the input table itself and nil. Else a
--       new array, in the input's order, where the loudest section is a frozen copy labelled Drop (its bounds, energy,
--       confidence and reason kept), every other entry the input's own; and that section's index in the array.
--       The loudest is the section with the highest Section.energy (the analysis's musical energy: the mean of its
--       energy curve over the section's known bins), the earlier start beat on a tie (then the earlier index). A
--       section whose energy is nil or not finite, or whose label is Unknown, is never the loudest (I08: unknown stays
--       unknown). The input is never changed.
-- Pure Luau: no Roblox API, no Kit and no venue names. Allocates only when it relabels.
-- ModuleScript at ReplicatedStorage.DalbitClub.Show.DropFallback. Mirror of studio/club/client/Show/DropFallback.luau.
local ShowNames = require("./ShowNames")
local ShowTypes = require("./ShowTypes")

type Section = ShowTypes.Section

local Label = ShowNames.SectionLabel

local DropFallback = {}

local function finite(x: number): boolean
	return x == x and x ~= math.huge and x ~= -math.huge
end

-- the index of the loudest section that may become the drop, or nil when none has a known energy
local function loudest(sections: { Section }): number?
	local best: number?, bestEnergy, bestStart = nil, 0, 0
	for i, s in sections do
		local e = s.energy
		if e == nil or not finite(e) or s.label == Label.Unknown then
			continue
		end
		if best == nil or e > bestEnergy or (e == bestEnergy and s.startBeat < bestStart) then
			best, bestEnergy, bestStart = i, e, s.startBeat
		end
	end
	return best
end

function DropFallback.apply(sections: { Section }): ({ Section }, number?)
	for _, s in sections do
		if s.label == Label.Drop then
			return sections, nil
		end
	end
	local index = loudest(sections)
	if index == nil then
		return sections, nil
	end
	local s = sections[index]
	local out = table.clone(sections)
	out[index] = table.freeze({
		startBeat = s.startBeat,
		endBeat = s.endBeat,
		label = Label.Drop,
		energy = s.energy,
		confidence = s.confidence,
		reason = s.reason,
	})
	return out, index
end

return table.freeze(DropFallback)
