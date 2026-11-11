--!strict
-- Offline test of SeoulTree and SeoulPatch (brief 47 step 2) on seoul_mock with the real Snapshot.
-- - Fixtures: tag-only, lock-only both ways, both, a removed tag, the structural attribute with a flip, an attribute difference refused, a geometry
--   difference refused (unmatched), a wrong expected count refused with nothing written, a Gallery A/1 name, repeated
--   sibling names, sibling order, a light under a part, the yield pace, and rows checked before and after.
-- - Real sections: Roof and Towers built twice by the real constructors at this tree (seoul_patch_real.luau), one copy's
--   Kit.Atmosphere.DayNight tag stripped, then patched: the tag plan adds one tag per part the section's SeoulPlan rows
--   light with a Kit.Atmosphere.DayNight kind, and a second plan finds nothing.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_patch.luau kit studio/build/Snapshot.luau studio/context/SeoulTree.luau studio/context/SeoulPatch.luau studio/context/SeoulParts.luau studio/context/SeoulRowsRead.luau studio/context/SeoulRows.luau studio/context/SeoulShow.luau studio/context/SeoulTowersFacade.luau studio/context/SeoulTowers.luau studio/context/SeoulStadium.luau studio/context/SeoulRoof.luau studio/context/Context.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
local kitSrc, snapshotSrc, treeSrc, patchSrc, partsSrc, readSrc, rowsSrc, showSrc, facadeSrc, towersSrc, stadiumSrc, roofSrc, contextSrc =
	...
assert(contextSrc, "run through luau_bundle.py with the sources in the header")
local Mock = require("./seoul_mock")
local Real = require("./seoul_patch_real")
local SeoulNames = require("../SeoulNames")
local SeoulPlan = require("../SeoulPlan")
local VenueNames = require("../../club/client/VenueNames")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local Snapshot = Mock.load(snapshotSrc, "Snapshot", {})
local SeoulTree = Mock.load(treeSrc, "SeoulTree", {})
local SeoulPatch = Mock.load(patchSrc, "SeoulPatch", { SeoulTree = SeoulTree })
local Refusal = SeoulPatch.Refusal
local realKit = Mock.kit(kitSrc)
local STRUCTURAL: string = realKit.STRUCTURAL
local DEPS = { Snapshot = Snapshot, structuralAttr = STRUCTURAL }

local TAG, OTHER_TAG = "PatchTag", "OtherTag"
local ATTRIBUTE = "PatchAttribute"
local SLASH_NAME = "Gallery A/1"
local MODEL, PART, LIGHT = "Model", "Part", "PointLight"

local function model(parent: any?, name: string): any
	local m = Mock.new(MODEL)
	m.Name = name
	m.Parent = parent
	return m
end

local function part(parent: any, name: string, x: number): any
	local p = Mock.new(PART)
	p.Name = name
	p.Size = { X = 1, Y = 1, Z = 1 }
	p.Position = { X = x, Y = 0, Z = 0 }
	p.Anchored = true -- Kit.structural errors on an unanchored part
	p.Parent = parent
	return p
end

-- two section roots with one part each
local function twoParts(): (any, any, any, any)
	local live, kit = model(nil, MODEL), model(nil, MODEL)
	return live, kit, part(live, PART, 1), part(kit, PART, 1)
end

local function counts(
	tags: { [string]: { adds: number, removes: number } }?,
	on: number?,
	off: number?,
	lockAttributes: number?
): any
	return { tags = tags or {}, lockedOn = on or 0, lockedOff = off or 0, lockAttributes = lockAttributes or 0 }
end

-- apply's error text, or nil when it applied
local function refusal(live: any, kit: any, expected: any): string?
	local ok, err = pcall(SeoulPatch.apply, live, kit, DEPS, expected)
	return if ok then nil else tostring(err)
end

local function names(err: string?, reason: string): boolean
	return err ~= nil and string.find(err, reason, 1, true) ~= nil
end

-- ---------------------------------------------------------------- tags and Locked
do
	local live, kit, a, b = twoParts()
	b:AddTag(TAG)
	local plan = SeoulPatch.plan(live, kit, DEPS)
	check(plan.counts.tags[TAG].adds == 1 and plan.counts.tags[TAG].removes == 0, "tag-only: one add planned")
	check(not a:HasTag(TAG), "plan writes nothing")
	local before = Snapshot.rows(live, false)
	local result = SeoulPatch.apply(live, kit, DEPS, counts({ [TAG] = { adds = 1, removes = 0 } }))
	check(a:HasTag(TAG) and result.written == 1, "tag-only: applied")
	check(result.rowsUnchanged and Snapshot.rows(live, false) == before, "tag-only: rows unchanged")
end
do
	local live, kit, a, b = twoParts()
	b.Locked = true
	check(SeoulPatch.plan(live, kit, DEPS).counts.lockedOn == 1, "lock-only: one Locked on planned")
	SeoulPatch.apply(live, kit, DEPS, counts(nil, 1, 0))
	check(a.Locked == true, "lock-only: on applied")
	local liveOff, kitOff, c = twoParts()
	c.Locked = true
	check(SeoulPatch.plan(liveOff, kitOff, DEPS).counts.lockedOff == 1, "lock-only: one Locked off planned")
	SeoulPatch.apply(liveOff, kitOff, DEPS, counts(nil, 0, 1))
	check(c.Locked == false, "lock-only: off applied")
end
do
	local live, kit, a, b = twoParts()
	b:AddTag(TAG)
	b.Locked = true
	local result = SeoulPatch.apply(live, kit, DEPS, counts({ [TAG] = { adds = 1, removes = 0 } }, 1, 0))
	check(a:HasTag(TAG) and a.Locked == true and result.written == 2, "both: tag and Locked applied")
end
do
	local live, kit, a = twoParts()
	a:AddTag(TAG)
	local result = SeoulPatch.apply(live, kit, DEPS, counts({ [TAG] = { adds = 0, removes = 1 } }))
	check(not a:HasTag(TAG) and result.counts.tags[TAG].removes == 1, "a removed tag: applied")
end
do
	local live, kit = model(nil, MODEL), model(nil, MODEL)
	live:AddTag(TAG)
	SeoulPatch.apply(live, kit, DEPS, counts({ [TAG] = { adds = 0, removes = 1 } }))
	check(not live:HasTag(TAG), "the roots themselves are compared")
end

-- ---------------------------------------------------------------- the structural attribute travels with Locked
do
	local live, kit, a, b = twoParts()
	realKit.structural(b)
	local plan = SeoulPatch.plan(live, kit, DEPS)
	check(
		plan.counts.lockedOn == 1 and plan.counts.lockAttributes == 1 and plan.attributes == 0,
		"Kit.structural on the kit: one flip with its attribute, no attribute difference"
	)
	check(names(refusal(live, kit, counts(nil, 1, 0, 0)), Refusal.Counts), "the attribute's count is expected exactly")
	local result = SeoulPatch.apply(live, kit, DEPS, counts(nil, 1, 0, 1))
	check(
		a.Locked == true and a:GetAttribute(STRUCTURAL) == true and result.written == 2,
		"the attribute is reconciled"
	)
	local again = SeoulPatch.plan(live, kit, DEPS)
	check(again.counts.lockedOn == 0 and again.attributes == 0, "a second plan finds nothing")

	local liveOff, kitOff, c = twoParts()
	realKit.structural(c)
	SeoulPatch.apply(liveOff, kitOff, DEPS, counts(nil, 0, 1, 1))
	check(c.Locked == false and c:GetAttribute(STRUCTURAL) == nil, "a flip off clears the attribute")

	local liveMatch, kitMatch, d, e = twoParts()
	d:SetAttribute(STRUCTURAL, true)
	e:SetAttribute(STRUCTURAL, true)
	e.Locked = true
	local matching = SeoulPatch.apply(liveMatch, kitMatch, DEPS, counts(nil, 1, 0, 0))
	check(d.Locked == true and matching.written == 1, "a flip whose attribute already agrees writes Locked alone")

	local liveWrong, kitWrong, f, g = twoParts()
	f:SetAttribute(STRUCTURAL, false)
	g:SetAttribute(STRUCTURAL, true)
	g.Locked = true
	SeoulPatch.apply(liveWrong, kitWrong, DEPS, counts(nil, 1, 0, 1))
	check(f:GetAttribute(STRUCTURAL) == true, "a flip whose attribute differs takes the kit's value")

	local liveAlone, kitAlone, h, i = twoParts()
	i:SetAttribute(STRUCTURAL, true)
	local err = refusal(liveAlone, kitAlone, counts())
	check(names(err, Refusal.Attributes) and h:GetAttribute(STRUCTURAL) == nil, "the attribute without a flip: refused")

	local liveOther, kitOther, j, k = twoParts()
	k.Locked = true
	k:SetAttribute(STRUCTURAL, true)
	k:SetAttribute(ATTRIBUTE, 1)
	local other = refusal(liveOther, kitOther, counts(nil, 1, 0, 1))
	check(
		names(other, Refusal.Attributes) and j.Locked == false,
		"another attribute with a flip: refused, nothing written"
	)
	check(
		not pcall(SeoulPatch.plan, liveOther, kitOther, { Snapshot = Snapshot } :: any),
		"no structuralAttr: an error"
	)
end

-- ---------------------------------------------------------------- refusals
do
	local live, kit, a, b = twoParts()
	b:AddTag(TAG)
	b:SetAttribute(ATTRIBUTE, 1)
	check(SeoulPatch.plan(live, kit, DEPS).attributes == 1, "attribute on one side: counted")
	local err = refusal(live, kit, counts({ [TAG] = { adds = 1, removes = 0 } }))
	check(names(err, Refusal.Attributes), "attribute difference: refused")
	check(not a:HasTag(TAG), "attribute difference: nothing written")
	a:SetAttribute(ATTRIBUTE, 2)
	check(SeoulPatch.plan(live, kit, DEPS).attributes == 1, "attribute with another value: counted once")
	local liveOnly, kitOnly, c = twoParts()
	c:SetAttribute(ATTRIBUTE, 1)
	check(SeoulPatch.plan(liveOnly, kitOnly, DEPS).attributes == 1, "attribute on the live side: counted")
end
do
	local live, kit = model(nil, MODEL), model(nil, MODEL)
	local a = part(live, PART, 1)
	local b = part(kit, PART, 2)
	b:AddTag(TAG)
	local plan = SeoulPatch.plan(live, kit, DEPS)
	check(#plan.unmatched == 2, "geometry difference: both sides unmatched")
	local err = refusal(live, kit, counts({ [TAG] = { adds = 1, removes = 0 } }))
	check(names(err, Refusal.Unmatched), "geometry difference: refused")
	check(not a:HasTag(TAG), "geometry difference: nothing written")
end
do
	local live, kit, a, b = twoParts()
	b:AddTag(TAG)
	b.Locked = true
	local exact = { [TAG] = { adds = 1, removes = 0 } }
	check(names(refusal(live, kit, counts(nil, 1, 0)), Refusal.Counts), "expected without the tag: refused")
	check(names(refusal(live, kit, counts(exact, 0, 0)), Refusal.Counts), "expected without the flip: refused")
	check(names(refusal(live, kit, counts(exact, 0, 1)), Refusal.Counts), "expected flip the other way: refused")
	local extra = { [TAG] = { adds = 1, removes = 0 }, [OTHER_TAG] = { adds = 1, removes = 0 } }
	check(names(refusal(live, kit, counts(extra, 1, 0)), Refusal.Counts), "expected with an extra tag: refused")
	check(not a:HasTag(TAG) and a.Locked == false, "wrong expected counts: nothing written")
	local zero = { [TAG] = { adds = 1, removes = 0 }, [OTHER_TAG] = { adds = 0, removes = 0 } }
	check(refusal(live, kit, counts(zero, 1, 0)) == nil, "a tag expected at zero counts as absent")
end
do
	local live, kit, _, b = twoParts()
	b:AddTag(TAG)
	local calls = 0
	local moving = table.clone(Snapshot)
	moving.rows = function(root: any, modelRows: boolean): string
		calls += 1
		return Snapshot.rows(root, modelRows) .. string.rep(TAG, calls)
	end
	local err = refusal(live, kit, nil :: any)
	check(err ~= nil, "no expected counts: refused")
	local ok, moved = pcall(
		SeoulPatch.apply,
		live,
		kit,
		{ Snapshot = moving, structuralAttr = STRUCTURAL },
		counts({ [TAG] = { adds = 1, removes = 0 } })
	)
	check(not ok and names(tostring(moved), Refusal.RowsChanged) and calls == 2, "rows that change: an error")
end

-- ---------------------------------------------------------------- pairing
do
	local live, kit = model(nil, MODEL), model(nil, MODEL)
	local a = part(model(live, SLASH_NAME), SLASH_NAME, 1)
	local b = part(model(kit, SLASH_NAME), SLASH_NAME, 1)
	b:AddTag(TAG)
	local plan = SeoulPatch.plan(live, kit, DEPS)
	check(#plan.unmatched == 0 and plan.counts.tags[TAG].adds == 1, "a name with a slash: pairs")
	SeoulPatch.apply(live, kit, DEPS, counts({ [TAG] = { adds = 1, removes = 0 } }))
	check(a:HasTag(TAG), "a name with a slash: applied, with rows read")
	part(kit:FindFirstChild(SLASH_NAME), PART, 3)
	local _, unmatched = SeoulTree.pair(live, kit, Snapshot)
	check(
		#unmatched == 2 and string.find(unmatched[1], SLASH_NAME, 1, true) ~= nil,
		"a name with a slash: whole in a readable path"
	)
end
do
	local live, kit = model(nil, MODEL), model(nil, MODEL)
	local x, y = part(live, PART, 1), part(live, PART, 1)
	local z = part(kit, PART, 1)
	part(kit, PART, 1)
	x:AddTag(TAG)
	z:AddTag(TAG)
	local plan = SeoulPatch.plan(live, kit, DEPS)
	check(next(plan.counts.tags) == nil and #plan.unmatched == 0, "repeated names: twins that agree pair together")
	y:AddTag(OTHER_TAG)
	check(SeoulPatch.plan(live, kit, DEPS).counts.tags[OTHER_TAG].removes == 1, "repeated names: one twin differs")
	part(kit, PART, 1)
	local _, unmatched = SeoulTree.pair(live, kit, Snapshot)
	check(#unmatched == 1 and string.find(unmatched[1], SeoulTree.ONLY_IN_B, 1, true) ~= nil, "a third twin: unmatched")
end
do
	local function repeated(reverse: boolean): (any, any)
		local live, kit = model(nil, MODEL), model(nil, MODEL)
		local order: { number } = if reverse then { 3, 2, 1 } else { 1, 2, 3 }
		for _, i in order do
			local inner = model(live, MODEL)
			local p = part(inner, PART, 1)
			p.Name = PART .. i
			if i == 1 then
				p:AddTag(TAG)
			end
		end
		for i = 1, 3 do
			local p = part(model(kit, MODEL), PART, 1)
			p.Name = PART .. i
			if i == 2 then
				p:AddTag(OTHER_TAG)
			end
		end
		return live, kit
	end
	local live, kit = repeated(false)
	local liveR, kitR = repeated(true)
	local plan, planR = SeoulPatch.plan(live, kit, DEPS), SeoulPatch.plan(liveR, kitR, DEPS)
	check(#plan.unmatched == 0 and #planR.unmatched == 0, "twin containers with different insides: nothing unmatched")
	check(
		plan.counts.tags[TAG].removes == 1
			and plan.counts.tags[OTHER_TAG].adds == 1
			and planR.counts.tags[TAG].removes == 1
			and planR.counts.tags[OTHER_TAG].adds == 1,
		"sibling order: the same counts either way"
	)
end
do
	local live, kit = model(nil, MODEL), model(nil, MODEL)
	local a = part(live, PART, 1)
	local b = part(kit, PART, 1)
	local light = Mock.new(LIGHT)
	light.Parent = b
	check(Snapshot.line(light) ~= nil and Snapshot.line(live) == nil, "Snapshot.line: a light's, none for a model")
	local _, unmatched = SeoulTree.pair(live, kit, Snapshot)
	local want = SeoulTree.child(SeoulTree.child(MODEL, PART), LIGHT) .. SeoulTree.ONLY_IN_B
	check(#unmatched == 1 and unmatched[1] == want, "a part's light on one side: unmatched by its path")
	check(a:GetChildren()[1] == nil, "pairing writes nothing")
end
do
	local live, kit = model(nil, MODEL), model(nil, MODEL)
	local n = SeoulPatch.WRITES_PER_YIELD + 1
	for i = 1, n do
		part(live, PART, i)
		part(kit, PART, i):AddTag(TAG)
	end
	local waits = Mock.waits
	local result = SeoulPatch.apply(live, kit, DEPS, counts({ [TAG] = { adds = n, removes = 0 } }))
	check(result.written == n and Mock.waits == waits + 1, "one task.wait per WRITES_PER_YIELD writes")
end

-- ---------------------------------------------------------------- the real sections at this tree
local build = Real.builder(Mock, { SeoulNames = SeoulNames, SeoulPlan = SeoulPlan, VenueNames = VenueNames }, {
	kit = kitSrc,
	parts = partsSrc,
	read = readSrc,
	rows = rowsSrc,
	show = showSrc,
	facade = facadeSrc,
	towers = towersSrc,
	stadium = stadiumSrc,
	roof = roofSrc,
	context = contextSrc,
})
local DAY_NIGHT_TAG: string = realKit.Atmosphere.DayNight.tag
local DAY_NIGHT_KINDS: { [string]: any } = realKit.Atmosphere.DayNight.kinds
local ROWS = SeoulNames.Rows
local LIGHT_COLUMNS = ROWS.Columns.Lights
local KIT_LIGHT: string = ROWS.Light.Kit

-- The DayNight tags a section's plan asks for: one per part a Lights row lights with a Kit light (Rows.Light.Kit) of a
-- DayNight kind (SeoulRows tags that part through Kit.dayNight), counted once per part
local function planDayNight(section: string): number
	local tables = SeoulPlan[section]
	local strings: { string } = tables[ROWS.Key.Strings]
	local tagged: { [number]: boolean } = {}
	local count = 0
	for _, row: { number } in tables[ROWS.Key.Lights] do
		local class = strings[row[LIGHT_COLUMNS.class]]
		local kind = string.sub(class, #KIT_LIGHT + 1)
		local lit = row[LIGHT_COLUMNS.part]
		if string.sub(class, 1, #KIT_LIGHT) == KIT_LIGHT and DAY_NIGHT_KINDS[kind] ~= nil and tagged[lit] == nil then
			tagged[lit] = true
			count += 1
		end
	end
	return count
end

for _, section in { SeoulNames.Plan.Roof, SeoulNames.Plan.Towers } do
	local want = planDayNight(section)
	local live, kit = build(section), build(section)
	for _, d in live:GetDescendants() do
		d:RemoveTag(DAY_NIGHT_TAG)
	end
	local plan = SeoulPatch.plan(live, kit, DEPS)
	local got = plan.counts.tags[DAY_NIGHT_TAG]
	print(
		`{section}: {if got ~= nil then got.adds else 0} {DAY_NIGHT_TAG} adds, {plan.attributes} attributes, {#plan.unmatched} unmatched`
	)
	check(#plan.unmatched == 0, `{section}: two builds of one tree pair whole`)
	check(plan.attributes == 0, `{section}: no attribute differs`)
	check(got ~= nil and got.adds == want and got.removes == 0, `{section}: the tag plan is the plan's {want}`)
	check(plan.counts.lockedOn == 0 and plan.counts.lockedOff == 0, `{section}: no Locked flips`)
	local before = Snapshot.rows(live, false)
	local result = SeoulPatch.apply(live, kit, DEPS, counts({ [DAY_NIGHT_TAG] = { adds = want, removes = 0 } }))
	check(result.written == want and result.rowsUnchanged, `{section}: patched`)
	check(Snapshot.rows(live, false) == before, `{section}: rows unchanged`)
	check(next(SeoulPatch.plan(live, kit, DEPS).counts.tags) == nil, `{section}: a second plan finds nothing`)
end

if failures > 0 then
	error(`seoul_patch: {failures} failures`)
end
print("DONE ALL PASS")
