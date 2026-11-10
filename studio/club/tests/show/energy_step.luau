--!strict
-- Offline tests for the energy plan's steps (studio/club/client/Show/Laser/EnergyStep.luau, brief 55 item 18), on every
-- track TrackData holds, with the section values read from Kit.LaserEngine.Sections. They check the user's rule ("build
-- in steps"): intros, breakdowns, outros, quiet main bars and rests are Calm, other main bars Groove, builds Build with
-- their 2-bar steps, drops Drop; each moment's bar start is its bar's downbeat. Each test names the failure it catches.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/energy_step.luau kit studio/npc/tests/kit.luau
-- The runner passes Kit's source and studio/npc/tests/kit.luau (the Roblox stubs' host) in as `...` (KitShim). It prints
-- one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsSrc = ...
local EnergyStep = require("../../client/Show/Laser/EnergyStep")
local SectionMap = require("../../client/Show/Laser/SectionMap")
local ShowNames = require("../../client/Show/ShowNames")
local TrackData = require("../../client/Show/TrackData")
local Kit = require("../KitShim")(kitSrc, stubsSrc)

type Bar = SectionMap.Bar

local PARAMS: SectionMap.Params = Kit.LaserEngine.Sections
local STEP = EnergyStep.Step
local LABEL = ShowNames.SectionLabel
-- the labels whose bars are Calm (brief 55 items 3 and 18)
local CALM_LABELS = { LABEL.Intro, LABEL.Breakdown, LABEL.Outro }

local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok: boolean, err: unknown = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end
local function check(cond: boolean, what: string)
	if not cond then
		error(what, 2)
	end
end

local KEYS: { string } = {}
for key in TrackData do
	table.insert(KEYS, key)
end
table.sort(KEYS)

-- the step a bar must take by the user's rule
local function wanted(bar: Bar): EnergyStep.Step
	if bar.number == 0 or bar.rest or bar.quiet then
		return STEP.Calm
	elseif bar.label == LABEL.Build then
		return STEP.Build
	elseif bar.label == LABEL.Drop then
		return STEP.Drop
	elseif table.find(CALM_LABELS, bar.label) ~= nil then
		return STEP.Calm
	end
	return STEP.Groove
end

test("each bar takes its section's step: calm, groove, build or drop (catches a busy calm or a sparse drop)", function()
	local seen: { [string]: number } = {}
	for _, key in KEYS do
		local outcome = EnergyStep.compile(TrackData[key], PARAMS)
		check(outcome.ok, key .. ": refused")
		local map = SectionMap.compile(TrackData[key], PARAMS)
		check(map.ok, key .. ": no section map")
		if not outcome.ok or not map.ok then
			continue
		end
		for _, bar in map.value.bars do
			local moment = EnergyStep.at(outcome.value, (bar.startBeat + bar.endBeat) / 2)
			check(moment ~= nil, key .. ": no moment in bar " .. bar.index)
			if moment ~= nil then
				check(moment.step == wanted(bar), `{key}: bar {bar.index} is {moment.step}, wants {wanted(bar)}`)
				seen[moment.step] = (seen[moment.step] or 0) + 1
			end
		end
	end
	for _, step in { STEP.Calm, STEP.Groove, STEP.Build, STEP.Drop } do
		check((seen[step] or 0) > 0, "no real track has a " .. step .. " bar")
	end
end)

test("a build's moments count its 2-bar steps and every moment starts on its bar (catches item 73's steps)", function()
	for _, key in KEYS do
		local outcome = EnergyStep.compile(TrackData[key], PARAMS)
		local map = SectionMap.compile(TrackData[key], PARAMS)
		if not outcome.ok or not map.ok then
			continue
		end
		for _, bar in map.value.bars do
			local moment = EnergyStep.at(outcome.value, bar.startBeat)
			check(moment ~= nil and moment.barStart == bar.startBeat, key .. ": bar start")
			if moment ~= nil and moment.step == STEP.Build then
				check(moment.buildStep == bar.buildStep, key .. ": build step")
				check(moment.buildStep >= 1, key .. ": a build bar with no step")
			elseif moment ~= nil then
				check(moment.buildStep == 0, key .. ": a step outside a build")
			end
		end
	end
end)

test(
	"at gives nothing outside the track and the same frozen moment within a bar (catches per-frame allocation)",
	function()
		local key = KEYS[1]
		local outcome = EnergyStep.compile(TrackData[key], PARAMS)
		check(outcome.ok, key .. ": refused")
		if not outcome.ok then
			return
		end
		local steps = outcome.value
		local first = steps.map.bars[1]
		check(EnergyStep.at(steps, first.startBeat - 1) == nil, "before the track")
		check(EnergyStep.at(steps, steps.map.endBeat) == nil, "at the end")
		check(EnergyStep.at(steps, 0 / 0) == nil, "NaN")
		local a, b = EnergyStep.at(steps, first.startBeat), EnergyStep.at(steps, (first.startBeat + first.endBeat) / 2)
		check(a ~= nil and a == b and table.isfrozen(a), "one frozen moment per bar")
	end
)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " tests failed")
end
