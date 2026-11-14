--!strict
-- Offline test of the worded marks in a wave strip lane (DalbitMix/MixStripMarks.luau) on Kit's own Kit.Display. Each test
-- names the failure it catches. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitMix/tests/mix_strip_marks.luau kit studio/npc/tests/kit.luau
-- (Kit's source and the stubs' host are its arguments, loaded by kit_arg.luau in studio/player/tests). It prints one line per
-- test and the totals; it exits with an error when a test fails. The HUD overlap gate counts every visible label, so the rule
-- under test is that every visible box lies inside its lane and none meets another, in every state the lane can be in.
local Kit = require("../../../../player/tests/kit_arg").load(...)
local MixConfig = require("../MixConfig")
local MixStripAxis = require("../MixStripAxis")
local MixStripConfig = require("../MixStripConfig")
local MixStripMarks = require("../MixStripMarks")
local MixStripState = require("../MixStripState")

local DISPLAY = Kit.Display
local Chip, Profile = MixStripConfig.Chip, MixStripConfig.Profile
local HOT = MixConfig.HotCue.Count
local DURATION = 240
local passed, failed = 0, {}
local function expect(ok: boolean, what: string?)
	if not ok then
		error(what or "expectation failed", 2)
	end
end
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function(): string?
		fn()
		return nil
	end)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

type Variant = { profile: MixStripConfig.Profile, laneW: number, bottom: boolean }
local VARIANTS: { Variant } = {
	{ profile = Profile.Desktop, laneW = 964, bottom = false },
	{ profile = Profile.Desktop, laneW = 964, bottom = true },
	{ profile = Profile.Phone, laneW = 578, bottom = false },
	{ profile = Profile.Phone, laneW = 578, bottom = true },
	{ profile = Profile.Phone, laneW = 459, bottom = false }, -- the compact phone's lane
}

local PLAYING = MixStripState.lane({ loaded = true, audible = true, onAir = true, looping = false })
local PAUSED = MixStripState.lane({ loaded = true, audible = false, onAir = false, looping = false })
local EMPTY = MixStripState.lane({ loaded = false, audible = false, onAir = false, looping = false })

local function input(
	v: Variant,
	pos: number,
	cues: { [number]: number },
	loop: { start: number, length: number }?,
	lane: MixStripState.Lane
): MixStripMarks.Input
	return {
		profile = v.profile,
		laneW = v.laneW,
		ring = DISPLAY.RingWidth,
		outerBottom = v.bottom,
		pos = pos,
		speed = MixStripAxis.speed(1),
		duration = DURATION,
		hotCues = cues,
		loop = loop,
		lane = lane,
		textSize = DISPLAY.LabelTextSize,
		advance = DISPLAY.TextAdvanceEstimate,
	}
end

local function boxes(p: MixStripMarks.Placed): { MixStripMarks.Box }
	local list: { MixStripMarks.Box } = { p.before, p.after, p.loop, p.status }
	for _, flag in p.flags do
		table.insert(list, flag)
	end
	return list
end

-- every visible box inside the lane's inner area and none meeting another
local function clear(v: Variant, p: MixStripMarks.Placed, where: string)
	local ring = DISPLAY.RingWidth
	local list = boxes(p)
	for i, a in list do
		if a.visible then
			expect(a.x >= ring - 1e-6 and a.x + a.w <= v.laneW - ring + 1e-6, `{where}: box {i} leaves the lane across`)
			expect(
				a.y >= ring - 1e-6 and a.y + a.h <= v.profile.Lane - ring + 1e-6,
				`{where}: box {i} leaves the lane down`
			)
			for j = i + 1, #list do
				local b = list[j]
				if b.visible then
					local meet = a.x < b.x + b.w - 1e-6
						and b.x < a.x + a.w - 1e-6
						and a.y < b.y + b.h - 1e-6
						and b.y < a.y + a.h - 1e-6
					expect(not meet, `{where}: boxes {i} and {j} meet`)
				end
			end
		end
	end
end

local function placed(
	v: Variant,
	pos: number,
	cues: { [number]: number },
	loop: { start: number, length: number }?,
	lane: MixStripState.Lane
): MixStripMarks.Placed
	local into = MixStripMarks.new()
	MixStripMarks.place(into, input(v, pos, cues, loop, lane))
	return into
end

local function lineX(v: Variant, time: number, pos: number): number
	-- the strip scrolls inside the lane's clip, inset by the ring
	return DISPLAY.RingWidth
		+ (v.laneW - 2 * DISPLAY.RingWidth) * MixStripAxis.laneShare(time, pos, MixStripAxis.speed(1))
end

test(
	"flag: a hot cue in the window gets its numbered flag 3 px right of the line's left, on the lane's outer edge",
	function()
		for _, v in VARIANTS do
			local p = placed(v, 100, { [2] = 105 }, nil, PLAYING)
			local flag = p.flags[2]
			expect(flag.visible and flag.w == Chip.FlagW and flag.h == Chip.FlagH, "the flag is not 18 x 16")
			local lineLeft = lineX(v, 105, 100) - MixStripConfig.Line.Hot / 2
			expect(math.abs(flag.x - (lineLeft + Chip.FlagOffset)) < 1e-6, "the flag is not 3 px right of its line")
			local top = DISPLAY.RingWidth
			local bottom = v.profile.Lane - DISPLAY.RingWidth - Chip.FlagH
			expect(flag.y == (if v.bottom then bottom else top), "the flag is not on the outer edge")
			expect(not p.flags[1].visible and not p.before.visible and not p.after.visible, "an unset cue shows")
		end
	end
)

test("flag: a cue at the lane's right end flips its flag to the line's left, inside the lane", function()
	for _, v in VARIANTS do
		local p = placed(v, 100, { [3] = 100 + 16 * (1 - MixConfig.Wave.PlayheadShare) - 0.1 }, nil, PLAYING)
		expect(p.flags[3].visible, "the end cue has no flag")
		expect(
			p.flags[3].x + p.flags[3].w <= lineX(v, 100 + 16 * (1 - MixConfig.Wave.PlayheadShare) - 0.1, 100) + 2,
			"not flipped"
		)
		clear(v, p, "right end")
	end
end)

test(
	"edge chips: a hot cue before the window joins the left chip and one after it the right, listing their numbers",
	function()
		for _, v in VARIANTS do
			local p = placed(v, 100, { [1] = 80, [4] = 130, [3] = 70 }, nil, PLAYING)
			expect(p.before.visible and p.before.mask == bit32.bor(1, 4), "the left chip does not hold cues 1 and 3")
			expect(p.after.visible and p.after.mask == 8, "the right chip does not hold cue 4")
			expect(
				MixStripMarks.edgeText(p.before.mask) == "1 3",
				"edge text " .. MixStripMarks.edgeText(p.before.mask)
			)
			expect(not p.flags[1].visible and not p.flags[4].visible, "an outside cue keeps its flag")
			clear(v, p, "edge chips")
		end
	end
)

test("edge chips: the width is padding, the drawn arrow, a gap and the numbers, a digit and a space each", function()
	for _, v in VARIANTS do
		local one = placed(v, 100, { [1] = 80 }, nil, PLAYING).before
		local two = placed(v, 100, { [1] = 80, [3] = 70 }, nil, PLAYING).before
		local digit = DISPLAY.LabelTextSize * DISPLAY.TextAdvanceEstimate
		local fixed = 2 * Chip.EdgePad + Chip.ArrowDepth + Chip.Gap
		expect(math.abs(one.w - (fixed + math.ceil(digit))) < 1e-6, `one cue chip {one.w}`)
		expect(math.abs(two.w - (fixed + math.ceil(3 * digit))) < 1e-6, `two cue chip {two.w}`)
	end
end)

test("worst case: playhead, cue and three hot cues on one x pack side by side, none over another", function()
	for _, v in VARIANTS do
		local pos = 100
		local p = placed(
			v,
			pos,
			{ [1] = pos + 0.05, [2] = pos + 0.1, [3] = pos + 0.15 },
			{ start = pos, length = 8 * 0.5 },
			PLAYING
		)
		for index = 1, 3 do
			expect(p.flags[index].visible, "a stacked flag is missing")
		end
		expect(p.flags[1].x < p.flags[2].x and p.flags[2].x < p.flags[3].x, "the flags are not in cue order")
		clear(v, p, "worst case")
	end
end)

test(
	"loop chip: drawn in the looping lane on desktop only, centred in the region, hidden where it won't fit",
	function()
		local desktop, phone = VARIANTS[1], VARIANTS[3]
		local pos, loop = 100, { start = 98, length = 4 }
		local p = placed(
			desktop,
			pos,
			{},
			loop,
			MixStripState.lane({ loaded = true, audible = true, onAir = true, looping = true })
		)
		expect(p.loop.visible, "the loop chip is missing on the desktop lane")
		local mid = lineX(desktop, 98, pos) + (lineX(desktop, 102, pos) - lineX(desktop, 98, pos)) / 2
		expect(math.abs(p.loop.x + p.loop.w / 2 - mid) < 1e-6, "the chip is not centred in the region")
		expect(not placed(phone, pos, {}, loop, PLAYING).loop.visible, "the phone lane draws the LOOP chip")
		expect(
			not placed(desktop, pos, {}, { start = 100, length = 0.3 }, PLAYING).loop.visible,
			"a too short region shows a chip"
		)
	end
)

test("status: PAUSED shows off the flags' edge and clear of every box, EMPTY centred with nothing else", function()
	for _, v in VARIANTS do
		local p = placed(v, 100, { [1] = 80, [2] = 101, [3] = 101.2 }, { start = 99, length = 6 }, PAUSED)
		expect(p.status.visible and p.statusWord == MixStripConfig.Words.Paused, "no PAUSED tag")
		clear(v, p, "paused")
		expect(p.status.h == Chip.StatusH, "the PAUSED tag is not the board's StatusH tall")
		expect(
			math.abs(p.status.y - (v.profile.Lane - Chip.StatusH) / 2) < 1e-6,
			"the PAUSED tag is not centred between the lane's edges"
		)
		local e = placed(v, 100, { [2] = 101 }, nil, EMPTY)
		expect(e.status.visible and e.statusWord == MixStripConfig.Words.Empty, "no EMPTY tag")
		expect(math.abs(e.status.x + e.status.w / 2 - v.laneW / 2) < 1, "EMPTY is not centred")
		expect(e.status.h == v.profile.EmptyH, "the EMPTY plate is not the profile's EmptyH tall")
		expect(
			e.status.w
				== math.ceil(#MixStripConfig.Words.Empty * DISPLAY.LabelTextSize * DISPLAY.TextAdvanceEstimate)
					+ 2 * Chip.EmptyPad
					+ Chip.Crescent
					+ Chip.EmptyGap,
			"the EMPTY plate is not padding, crescent, gap and word"
		)
		for _, flag in e.flags do
			expect(not flag.visible, "an empty lane keeps a flag")
		end
		expect(not e.before.visible and not e.after.visible and not e.loop.visible, "an empty lane keeps a chip")
		clear(v, e, "empty")
		expect(placed(v, 100, {}, nil, PLAYING).statusWord == "", "a playing lane shows a status word")
	end
end)

test("sweep: every state of a lane at every position keeps each visible box inside it and clear of the rest", function()
	local seed = 12345
	local function rand(): number
		seed = (seed * 1103515245 + 12345) % 2147483648
		return seed / 2147483648
	end
	local lanes = {
		PLAYING,
		PAUSED,
		MixStripState.lane({ loaded = true, audible = true, onAir = true, looping = true }),
		MixStripState.lane({ loaded = true, audible = false, onAir = false, looping = true }),
	}
	for _, v in VARIANTS do
		for _ = 1, 400 do
			local pos = 20 + rand() * 200
			local cues: { [number]: number } = {}
			for index = 1, HOT do
				if rand() < 0.75 then
					cues[index] = pos + (rand() - 0.5) * (if rand() < 0.5 then 6 else 40)
				end
			end
			local loop = if rand() < 0.6 then { start = pos + (rand() - 0.5) * 10, length = 0.5 + rand() * 10 } else nil
			clear(v, placed(v, pos, cues, loop, lanes[1 + math.floor(rand() * #lanes)]), `sweep {pos}`)
		end
	end
end)

test("allocation: place rewrites the same boxes, it makes none", function()
	local v = VARIANTS[1]
	local into = MixStripMarks.new()
	local before = into.flags[1]
	MixStripMarks.place(into, input(v, 100, { [1] = 101 }, nil, PLAYING))
	MixStripMarks.place(into, input(v, 101, { [1] = 101 }, nil, PLAYING))
	expect(into.flags[1] == before, "place replaced a box")
end)

if #failed > 0 then
	error(`{#failed} failed: {table.concat(failed, "; ")}`)
end
print(`{passed} passed`)
