--!strict
-- Offline test for CoordOracle (studio/club/tests/show/CoordOracle.luau), the port of the accepted spec's pattern state
-- (docs/detail-notes/85-coordinated-firing/spec/patterns.py), against patterns.py's own output: coord_oracle_expected.txt,
-- written with CoordOracleRig.luau by oracle_dump.py (that file's header has the command). One test per case: every
-- pattern (RUNWAY, its OUTRO, CAROUSEL's three modes each way round, KICK WAVE's three modes, RISER, BURST, CANOPY), at
-- both venues, with REDUCE MOTION off and on, every tick of the pattern (a looping one over two loops, so the wrap is
-- covered). What each test catches: a fixture lit that the spec keeps dark or dark that it lights, per layer; a colour
-- role, mix share or level off the spec's; a laser's beam count off; a head's pool off its spec target.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/coord_oracle.luau studio/club/tests/show/coord_oracle_expected.txt
-- The runner passes the expected file's text in as `...`. It prints one line per test and ends with the totals; it exits
-- with an error when a test fails.
local CoordNames = require("../../client/Show/Coord/CoordNames")
local CoordOracle = require("./CoordOracle")
local CoordOracleRig = require("./CoordOracleRig")

type Light = CoordOracle.Light
type Lights = { [string]: { [string]: Light } }

local expectedSrc: string = ...

local LAYER = CoordNames.Layer
local ROLE = CoordOracle.Role
-- the fixture's family letters (patterns.py's state keys) as layers; S is the venue's strobe layer
local FAMILY: { [string]: string } = { L = LAYER.Lasers, H = LAYER.Heads, P = LAYER.Wash, E = LAYER.Led }
local STROBE_FAMILY = "S"
local CASE = "C"
local COMMENT = "#"
local DARK = "-"
-- the fixture writes numbers to 10 significant figures: the agreement allowed is well under that and far under any
-- visible difference
local EPS = 1e-6

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

local function near(a: number, b: number): boolean
	return math.abs(a - b) <= EPS * math.max(1, math.abs(a), math.abs(b))
end

-- a light from the fixture's code: role letter (or "m<share>:"), level, then "/<beams>" or "@<x>,<y>"
local function parseLight(code: string): Light
	local share = 0
	local role = string.sub(code, 1, 1)
	local rest = string.sub(code, 2)
	if role == ROLE.Mix then
		local s, after = string.match(rest, "^([^:]+):(.*)$")
		assert(s ~= nil and after ~= nil, "a mix code: " .. code)
		share, rest = tonumber(s) :: number, after
	end
	local beams = 0
	local target = nil
	local lv, n = string.match(rest, "^([^/]+)/(%d+)$")
	if lv ~= nil and n ~= nil then
		rest, beams = lv, tonumber(n) :: number
	else
		local l2, x, y = string.match(rest, "^([^@]+)@([^,]+),(.+)$")
		if l2 ~= nil and x ~= nil and y ~= nil then
			rest, target = l2, { x = tonumber(x) :: number, y = tonumber(y) :: number }
		end
	end
	local level = tonumber(rest)
	assert(level ~= nil, "a level: " .. code)
	return { role = role, level = level, share = share, beams = beams, target = target }
end

type Case = {
	pattern: string,
	venue: string,
	reduced: boolean,
	mode: number,
	reverse: boolean,
	ticks: number,
	-- [tick][layer][id], dense over ticks
	frames: { Lights },
}

local function words(line: string): { string }
	local out = {}
	for w in string.gmatch(line, "%S+") do
		table.insert(out, w)
	end
	return out
end

local function parse(src: string): { Case }
	local cases: { Case } = {}
	local cur: Case? = nil
	for line in string.gmatch(src, "[^\n]+") do
		local w = words(line)
		if #w == 0 or string.sub(w[1], 1, 1) == COMMENT then
			continue
		elseif w[1] == CASE then
			local ticks = tonumber(w[7]) :: number
			local frames = {}
			for t = 0, ticks - 1 do
				frames[t] = {}
			end
			cur = {
				pattern = w[2],
				venue = w[3],
				reduced = w[4] == "1",
				mode = tonumber(w[5]) :: number,
				reverse = w[6] == "1",
				ticks = ticks,
				frames = frames,
			}
			table.insert(cases, cur :: Case)
		else
			local c = cur
			assert(c ~= nil, "a fixture line before any case")
			local rig = CoordOracleRig[c.venue]
			local layer = if w[1] == STROBE_FAMILY
				then (if rig.kind == CoordOracle.Kind.Room then LAYER.Strobes else LAYER.LedBars)
				else FAMILY[w[1]]
			assert(layer ~= nil, "a family letter: " .. w[1])
			local id = w[2]
			-- run-length: "<tick>=<code>" holds until the next run
			local runs = {}
			for k = 3, #w do
				local t, code = string.match(w[k], "^(%d+)=(.+)$")
				assert(t ~= nil and code ~= nil, "a run: " .. w[k])
				table.insert(runs, { tick = tonumber(t) :: number, code = code })
			end
			for k, r in runs do
				local stop = if k < #runs then runs[k + 1].tick - 1 else c.ticks - 1
				if r.code ~= DARK then
					local light = parseLight(r.code)
					for t = r.tick, stop do
						local f = c.frames[t]
						f[layer] = f[layer] or {}
						f[layer][id] = light
					end
				end
			end
		end
	end
	return cases
end

local function same(a: Light, b: Light): boolean
	if a.role ~= b.role or not near(a.level, b.level) or not near(a.share, b.share) or a.beams ~= b.beams then
		return false
	end
	local p, q = a.target, b.target
	if p == nil or q == nil then
		return p == nil and q == nil
	end
	return near(p.x, q.x) and near(p.y, q.y)
end

local function describe(l: Light?): string
	if l == nil then
		return DARK
	end
	local t = l.target
	return string.format(
		"%s %.6g share %.6g beams %d%s",
		l.role,
		l.level,
		l.share,
		l.beams,
		if t ~= nil then string.format(" at %.4f,%.4f", t.x, t.y) else ""
	)
end

-- the first difference between the oracle's and the spec's frame, or nil
local function diff(got: Lights, want: Lights): string?
	for layer, lights in want do
		for id, w in lights do
			local g = (got[layer] or {})[id]
			if g == nil or not same(g, w) then
				return string.format("%s %s: oracle %s, spec %s", layer, id, describe(g), describe(w))
			end
		end
	end
	for layer, lights in got do
		for id, g in lights do
			if (want[layer] or {})[id] == nil then
				return string.format("%s %s: oracle %s, spec dark", layer, id, describe(g))
			end
		end
	end
	return nil
end

local cases = parse(expectedSrc)
local seen: { [string]: boolean } = {}
for _, c in cases do
	local rig = CoordOracleRig[c.venue]
	local variant = { mode = c.mode, reverse = c.reverse }
	local first: string? = nil
	for t = 0, c.ticks - 1 do
		local d = diff(CoordOracle.state(rig, c.pattern, t, c.reduced, variant), c.frames[t])
		if d ~= nil then
			first = string.format("tick %d: %s", t, d)
			break
		end
	end
	local name = string.format(
		"%s at %s, mode %d%s, REDUCE MOTION %s, %d ticks",
		c.pattern,
		c.venue,
		c.mode,
		if c.reverse then " reversed" else "",
		if c.reduced then "on" else "off",
		c.ticks
	)
	check(first == nil, name .. (if first ~= nil then ": " .. first else " match patterns.py"))
	seen[c.pattern] = true
end

-- the fixture covers every pattern the oracle names, and the oracle's cycle agrees with the fixture's lengths
for _, p in CoordOracle.PATTERNS do
	check(seen[p] == true, "the fixture has " .. p)
end
for _, c in cases do
	local ticks, loops = CoordOracle.cycle(c.pattern, CoordOracleRig[c.venue])
	if c.ticks ~= (if loops then 2 * ticks else ticks) then
		check(false, string.format("%s at %s: cycle %d ticks, fixture %d", c.pattern, c.venue, ticks, c.ticks))
	end
end
check(#cases > 0, "the fixture has cases")

print(string.format("coord_oracle: %d passed, %d failed", passed, failed))
if failed > 0 then
	error(string.format("coord_oracle: %d failed", failed))
end
