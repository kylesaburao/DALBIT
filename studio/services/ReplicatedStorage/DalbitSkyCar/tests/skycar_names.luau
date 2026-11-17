--!strict
-- Offline smoke test for the sky car's names and values (brief 68): SkyCarNames and Kit.SkyCar in the real Kit load;
-- each names table's strings are unique, so two names never collide on one instance or attribute; SkyCarNames copies
-- none of Kit.SkyCar.Names (the names other areas share have one home); the car's names (SkyCarNames.Part, the Lens
-- car's recipes') are unique in a car, each piece's is its group's dotted name, each list holds Kit.SkyCar's count and
-- CruiseA is the +look end's; the trim's names (the plates, end lamps and landing light: SkyCarNames.Part.Plates, .Lamps
-- and .Landing) are unique in the car and apart from its other names, each piece its group's, a plate at each end and
-- two lamps at each, and SkyCarNames.Trim lists exactly their pieces, with Kit.SkyCar's Plate, Lamps and Landing
-- looks present; the states, events and verbs are their own
-- keys; the remote's gaps cover exactly the verbs; the sounds name existing Kit.Sound.Assets takes; and every word is
-- upper case with no U+00B7. Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads it;
-- kit.luau's header says why Kit needs them offline), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ReplicatedStorage/DalbitSkyCar/tests/skycar_names.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local SkyCarNames = require("../SkyCarNames")

local C = Kit.SkyCar
-- SkyCarNames' names tables, by key
local TABLES: { [string]: { [string]: any } } = {
	Folder = SkyCarNames.Folder,
	Verb = SkyCarNames.Verb,
	Part = SkyCarNames.Part,
	Attr = SkyCarNames.Attr,
	Role = SkyCarNames.Role,
	State = SkyCarNames.State,
	Event = SkyCarNames.Event,
	Dests = SkyCarNames.Dests,
	Bind = SkyCarNames.Bind,
	Sound = SkyCarNames.Sound,
	Class = SkyCarNames.Class,
}
local MIDDLE_DOT = utf8.char(0x00B7)
-- the format directives the words carry (string.format's %s and %d), dropped before the upper-case check
local DIRECTIVE = "%%[sd]"

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}
local function test(name: string, fn: () -> ())
	local ok, err = pcall(function()
		fn()
	end)
	if ok then
		passed += 1
		print("ok    " .. name)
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

-- the string values of a flat names table, by key
local function strings(t: { [string]: any }): { [string]: string }
	local out: { [string]: string } = {}
	for k, v in t do
		if type(v) == "string" then
			out[k] = v
		end
	end
	return out
end

local function keySet(t: { [string]: any }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for k in t do
		out[k] = true
	end
	return out
end

-- ---------------------------------------------------------------- tests
test("SkyCarNames and Kit.SkyCar load, frozen", function()
	check(table.isfrozen(SkyCarNames), "SkyCarNames is not frozen")
	check(C ~= nil, "Kit.SkyCar is missing")
	check(table.isfrozen(C), "Kit.SkyCar is not frozen")
	for _, key in { "Names", "Words", "Limits" } do
		check(table.isfrozen(C[key]), "Kit.SkyCar." .. key .. " is not frozen")
	end
	for key, t in TABLES do
		check(table.isfrozen(t), "SkyCarNames." .. key .. " is not frozen")
	end
end)

test("each names table's strings are unique", function()
	local tables: { [string]: { [string]: any } } = { ["Kit.SkyCar.Names"] = C.Names }
	for key, t in TABLES do
		tables["SkyCarNames." .. key] = t
	end
	for path, t in tables do
		local seen: { [string]: string } = {}
		for k, s in strings(t) do
			check(seen[s] == nil, path .. ": " .. k .. " and " .. tostring(seen[s]) .. " are both " .. s)
			seen[s] = k
		end
	end
end)

test("SkyCarNames copies none of Kit.SkyCar.Names", function()
	local shared: { [string]: string } = {}
	for k, s in strings(C.Names) do
		shared[s] = k
	end
	check(shared[SkyCarNames.Remote] == nil, "SkyCarNames.Remote copies Kit.SkyCar.Names")
	for key, t in TABLES do
		for k, s in strings(t) do
			check(
				shared[s] == nil,
				"SkyCarNames." .. key .. "." .. k .. " copies Kit.SkyCar.Names " .. tostring(shared[s])
			)
		end
	end
end)

test("states, events, verbs and roles are their own keys", function()
	for _, key in { "State", "Event", "Verb", "Role" } do
		for k, s in strings(TABLES[key]) do
			check(k == s, "SkyCarNames." .. key .. "." .. k .. " is " .. s)
		end
	end
end)

test("the car's names: each unique in a car, each piece its group's, each list Kit.SkyCar's count", function()
	local P = SkyCarNames.Part
	local seen: { [string]: boolean } = {}
	local function name(n: string)
		check(seen[n] == nil, "the car's name " .. n .. " is there twice")
		seen[n] = true
	end
	name(P.Root)
	name(P.ThrustAt)
	-- each group's name and its pieces by key, each its group's dotted name
	local function group(groupName: string, pieces: { [string]: string })
		name(groupName)
		for key, n in pieces do
			name(n)
			check(n == SkyCarNames.piece(groupName, key), n .. " is not " .. groupName .. "'s " .. key)
		end
	end
	for _, s in P.Seats do
		group(s.name, { Belt = s.Belt, Buckle = s.Buckle })
	end
	for _, d in P.Doors do
		group(d.name, { RideAt = d.RideAt, Panel = d.Panel, StrutA = d.Struts[1], StrutB = d.Struts[2] })
	end
	for _, list in { P.Pods, P.Cruise } do
		for _, t in list do
			group(t.name, { Nozzle = t.Nozzle, Glow = t.Glow, Line = t.Line })
		end
	end
	for _, l in P.Legs do
		group(l.name, { Pad = l.Pad, Strut = l.Strut })
	end
	check(#P.Seats == C.Seats, "SkyCarNames.Part.Seats does not hold Kit.SkyCar.Seats")
	check(#P.Pods == C.Nozzles, "SkyCarNames.Part.Pods does not hold Kit.SkyCar.Nozzles")
	check(#P.Legs == C.Legs, "SkyCarNames.Part.Legs does not hold Kit.SkyCar.Legs")
	check(#P.Cruise == C.Thrusters, "SkyCarNames.Part.Cruise does not hold Kit.SkyCar.Thrusters")
	check(SkyCarNames.thrusterEnd(1) == 1 and SkyCarNames.thrusterEnd(2) == -1, "CruiseA is not the +look end's")
end)

-- each trim group's name and its pieces by key (the plates, the lamps, the landing light)
local function trimGroups(): { { name: string, pieces: { [string]: string } } }
	local P = SkyCarNames.Part
	local groups: { { name: string, pieces: { [string]: string } } } = {}
	local function add(group: { [string]: any })
		local pieces: { [string]: string } = {}
		for key, n in group do
			if type(n) == "string" and key ~= "name" then
				pieces[key] = n
			end
		end
		table.insert(groups, { name = group.name, pieces = pieces })
	end
	for _, plate in P.Plates do
		add(plate)
	end
	for _, lamp in P.Lamps do
		add(lamp)
	end
	add(P.Landing)
	return groups
end

test(
	"the trim's names: each unique in a car and apart from the rest, each piece its group's, each end dressed",
	function()
		local P = SkyCarNames.Part
		-- every name the car's other parts take: the trim adds none of them again
		local car: { [string]: boolean } = { [P.Root] = true, [P.ThrustAt] = true }
		local lists: { { { [string]: any } } } =
			{ P.Seats :: any, P.Doors :: any, P.Pods :: any, P.Cruise :: any, P.Legs :: any }
		for _, list in lists do
			for _, g in list do
				for _, n in g do
					if type(n) == "string" then
						car[n] = true
					end
				end
			end
		end
		for _, n in strings(P.Body) do
			car[n] = true
		end
		local seen: { [string]: boolean } = {}
		local function name(n: string)
			check(seen[n] == nil, "the trim's name " .. n .. " is there twice")
			check(car[n] == nil, "the trim's name " .. n .. " is also a name of the car's other parts")
			seen[n] = true
		end
		for _, g in trimGroups() do
			name(g.name)
			for key, n in g.pieces do
				name(n)
				check(n == SkyCarNames.piece(g.name, key), n .. " is not " .. g.name .. "'s " .. key)
			end
		end
		-- a plate at each end of the car and two lamps (its two sides) at each
		check(#P.Plates == #P.Cruise, "SkyCarNames.Part.Plates does not hold a plate per end")
		check(#P.Lamps == 2 * #P.Cruise, "SkyCarNames.Part.Lamps does not hold two lamps per end")
		local lampsAt: { [number]: number } = {}
		for _, lamp in P.Lamps do
			lampsAt[lamp.End] = (lampsAt[lamp.End] or 0) + 1
		end
		check(
			lampsAt[SkyCarNames.thrusterEnd(1)] == 2 and lampsAt[SkyCarNames.thrusterEnd(2)] == 2,
			"SkyCarNames.Part.Lamps does not hold two lamps at each of the thrusters' ends"
		)
	end
)

test("SkyCarNames.Trim lists exactly the trim's pieces; Kit.SkyCar has the trim's looks", function()
	local want: { [string]: boolean } = {}
	local wantCount = 0
	for _, g in trimGroups() do
		for _, n in g.pieces do
			want[n] = true
			wantCount += 1
		end
	end
	check(table.isfrozen(SkyCarNames.Trim), "SkyCarNames.Trim is not frozen")
	check(#SkyCarNames.Trim == wantCount, "SkyCarNames.Trim holds " .. #SkyCarNames.Trim .. " names, not " .. wantCount)
	local seen: { [string]: boolean } = {}
	for _, n in SkyCarNames.Trim do
		check(want[n] == true, "SkyCarNames.Trim lists " .. n .. ", which is no trim piece")
		check(seen[n] == nil, "SkyCarNames.Trim lists " .. n .. " twice")
		seen[n] = true
	end
	-- the looks Build/SkyCar dresses the trim with
	check(type(C.Plate) == "table" and type(C.Plate.Pps) == "number", "Kit.SkyCar.Plate has no Pps")
	check(
		type(C.Lamps) == "table" and C.Lamps.Head ~= nil and C.Lamps.Tail ~= nil,
		"Kit.SkyCar.Lamps has no Head or Tail"
	)
	check(type(C.Landing) == "table" and C.Landing.Light ~= nil, "Kit.SkyCar.Landing has no Light")
end)

test("the remote's gaps cover exactly the verbs", function()
	local verbs, gaps = keySet(SkyCarNames.Verb), keySet(C.Limits)
	for k in verbs do
		check(gaps[k] == true, "Kit.SkyCar.Limits has no gap for " .. k)
		local gap = C.Limits[k]
		check(type(gap) == "number" and gap > 0, "Kit.SkyCar.Limits." .. k .. " is not a positive number")
	end
	for k in gaps do
		check(verbs[k] == true, "Kit.SkyCar.Limits." .. k .. " is no verb")
	end
end)

test("the sounds are existing Kit.Sound.Assets takes", function()
	local keys = { C.Chime, C.Wind }
	check(#C.Thrust > 0, "Kit.SkyCar.Thrust is empty")
	table.move(C.Thrust, 1, #C.Thrust, #keys + 1, keys)
	for _, key in keys do
		check(Kit.Sound.Assets[key] ~= nil, "no Kit.Sound.Assets." .. tostring(key))
	end
end)

test("every word is upper case with no U+00B7", function()
	for k, s in strings(C.Words) do
		local bare = string.gsub(s, DIRECTIVE, "")
		check(string.upper(bare) == bare, "Kit.SkyCar.Words." .. k .. " is not upper case: " .. s)
		check(string.find(s, MIDDLE_DOT, 1, true) == nil, "Kit.SkyCar.Words." .. k .. " has a middle dot")
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("skycar_names: " .. table.concat(failed, ", "))
end
