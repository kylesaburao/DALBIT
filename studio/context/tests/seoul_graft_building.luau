--!strict
-- SeoulGraft on the whole Building (brief 47 step 7), with its real constructors on build_mock_test's mock
-- (seoul_graft_roots_lib.luau). Two fresh builds of one tree are equal by fingerprint and by Snapshot.rows with 0 unknown
-- classes; the only rows are units holding a union, and the graft swaps exactly those. One prop changed in a zone with a
-- Sizzle grill grafts; each reference family of the audit moves across a unit, its holder's unit and its target's unit in
-- turn; a change in the Sound system moves it and its dependants' references follow. After each graft a tree-wide walk
-- finds every reference resolving inside the live root with the kit's path; after each revert every reference holds its old
-- instance, in the live tree and the kit. A twinned target refuses before any write. What the mock can't build: a union's
-- cut (SubtractAsync's stand-in keeps the base's box), so a changed cutter isn't exercised here.
-- Run from the repo root:
--     python3 studio/context/tests/seoul_graft_building.py
-- Prints PASS or FAIL per check, then "DONE ALL PASS"; errors on a failure.
local ctx, SRC = ...
local args = assert(loadstring(SRC))()
local L = assert(loadstring(args.lib, "seoul_graft_roots_lib"))()
L.install(ctx)

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local Tools = L.tools(ctx, args.tools)
local Snapshot, SeoulTree, SeoulGraft, SeoulFingerprint =
	Tools.Snapshot, Tools.SeoulTree, Tools.SeoulGraft, Tools.SeoulFingerprint
local sources = args.trees[1].sources
local storage = ctx.methods.GetService(ctx.env.game, "ServerStorage")
local Reason = SeoulFingerprint.Reason
local Side = SeoulFingerprint.Side
local DEPS = { Snapshot = Snapshot, cap = SeoulGraft.BUILDING_CAP }

local BUILDING, BUILD = "Building", "Build"
local FOLDER, PART = "Folder", "BasePart"
local MARK_ATTR, MARK = "GraftTestMark", 0.5
local VOLUME = 0.25
local SHOWN = 5
local PROPS, DINING, SIZZLE = "Props", "Dining", "Sizzle"
-- what each family's holder path holds, from the audit
local FAMILIES = {
	{ name = "MusicRooms Door", find = "MusicRooms > Door_" },
	{ name = "ClubRig Music", find = "ClubRig > Music" },
	{ name = "ClubRig Door", find = "ClubRig > Door" },
	{ name = "ClubRig VipDance", find = "ClubRig > VipDance" },
	{ name = "ClubRig DjLight", find = "ClubRig > DjLight" },
	{ name = "UMBRA Carry", find = "> Carry" },
	{ name = "grill Sizzle", find = "> Sizzle" },
	{ name = "tablet SeatList", find = "TabletPlace > SeatList" },
	{ name = "communal SeatList", find = "Communal_" },
}

local function building(): any
	local tree = L.tree(ctx, sources)
	local Build = ctx.requireModule(ctx.methods.FindFirstChild(tree.build, BUILD))
	local root = ctx.env.Instance.new(FOLDER)
	root.Name = BUILDING
	Build.building(root)
	return root
end

local function within(d: any, root: any): boolean
	return d == root or d:IsDescendantOf(root)
end

local function pathOf(d: any, root: any): string
	local names = {}
	local at = d
	while at ~= nil and at ~= root do
		table.insert(names, 1, at.Name)
		at = at.Parent
	end
	local path = root.Name
	for _, name in names do
		path = SeoulTree.child(path, name)
	end
	return path
end

-- Calls visit(holder, field, target) for every non-nil reference under root.
local function eachReference(root: any, visit: (any, string, any) -> ())
	local function one(d: any)
		local set = SeoulFingerprint.Fields[d.ClassName]
		if set ~= nil then
			for _, field in set.refs do
				local target = d[field]
				if target ~= nil then
					visit(d, field, target)
				end
			end
		end
	end
	one(root)
	for _, d in root:GetDescendants() do
		one(d)
	end
end

-- The sorted lines "holder field -> target", by paths from root; a target outside it is listed as such.
local function referenceLines(root: any): ({ string }, { string })
	local lines, outside = {}, {}
	eachReference(root, function(holder: any, field: string, target: any)
		local from = `{pathOf(holder, root)} {field}`
		if within(target, root) then
			table.insert(lines, `{from} -> {pathOf(target, root)}`)
		else
			table.insert(outside, `{from} -> {target:GetFullName()}`)
		end
	end)
	table.sort(lines)
	return lines, outside
end

-- every reference's instance now, to compare with after a revert
local function remembered(root: any): { { holder: any, field: string, target: any } }
	local out = {}
	eachReference(root, function(holder: any, field: string, target: any)
		table.insert(out, { holder = holder, field = field, target = target })
	end)
	return out
end

local function sameAsRemembered(rows: { any }): number
	local moved = 0
	for _, row in rows do
		if row.holder[row.field] ~= row.target then
			moved += 1
		end
	end
	return moved
end

local live = building()
local kit = building()
check(next(L.warnings) == nil, `the builds warn nothing ({#L.warnings}: {L.warnings[1] or "none"})`)
local wantLines = referenceLines(kit)
local liveRefs, kitRefs = remembered(live), remembered(kit)

-- ---------------------------------------------------------------- two builds
local base = SeoulGraft.plan(live, kit, DEPS)
local unionUnits: { [string]: boolean } = {}
do
	local c = base.comparison
	local others = {}
	for _, row in c.changed do
		if row.reason == Reason.Union then
			unionUnits[row.path] = true
		else
			table.insert(others, `{row.path}: {row.reason}`)
		end
	end
	local holding = 0
	for _ in unionUnits do
		holding += 1
	end
	print(
		`Building: {base.livePrint.parts} parts, {base.livePrint.instances} instances, {c.total.live} units at cap {DEPS.cap}`
	)
	print(
		`Building: {holding} of {c.total.live} units hold a union, {base.counts.partsOut} parts of {base.livePrint.parts} always swap`
	)
	print(
		`Building: {#c.crossReferences} cross references on both sides, {base.counts.rewired} rewired on a no-change plan`
	)
	check(c.equal, "two builds are equal by fingerprint")
	check(#others == 0, `the only changed rows are unions' ({table.concat(others, "; ")})`)
	check(#c.onlyLive == 0 and #c.onlyKit == 0, "no unit on one side only")
	check(#c.unknownClasses == 0, `0 unknown classes ({table.concat(c.unknownClasses, ", ")})`)
	check(#base.gapUnits == 0, "0 gap units")
	check(#base.refused == 0, `nothing refused ({base.refused[1] or "none"})`)
	check(Snapshot.rows(live, false) == Snapshot.rows(kit, false), "two builds are equal by Snapshot.rows")
	check(
		table.concat(referenceLines(live), "\n") == table.concat(wantLines, "\n"),
		"two builds hold the same references"
	)
	local _, outsideLive = referenceLines(live)
	check(#outsideLive == 0, `no reference leaves the Building ({outsideLive[1] or "none"})`)
end

-- ---------------------------------------------------------------- one graft and its revert
local fixtureCount = 0
-- Grafts the kit as it stands and proves the tree-wide walk and the revert; what applied, for the caller's own checks. The
-- kit's moved units go back where they were, ready for the next fixture.
local function graftAndRevert(what: string, plan: any): any
	check(#plan.refused == 0, `{what}: not refused ({plan.refused[1] or "none"})`)
	if #plan.refused > 0 then
		return nil
	end
	local kitParents = {}
	for _, unit in plan.units do
		if unit.new ~= nil then
			kitParents[unit.new] = unit.new.Parent
		end
	end
	fixtureCount += 1
	local wantRows = Snapshot.rows(kit, false)
	local result = SeoulGraft.apply(plan, {
		Snapshot = Snapshot,
		cap = DEPS.cap,
		storage = storage,
		label = `Building{fixtureCount}`,
	})
	check(result.equal and #result.differs == 0 and result.failed == nil, `{what}: the graft is equal to the kit`)
	for i = 1, math.min(#result.differs, SHOWN) do
		print(`    differs: {result.differs[i].path}: {result.differs[i].reason}`)
	end
	local lines, outside = referenceLines(live)
	check(#outside == 0, `{what}: every reference resolves in the live tree ({outside[1] or "none"})`)
	check(table.concat(lines, "\n") == table.concat(wantLines, "\n"), `{what}: every reference has the kit's path`)
	check(Snapshot.rows(live, false) == wantRows, `{what}: Snapshot.rows equal the kit's`)
	local reverted = SeoulGraft.revert(result, DEPS)
	check(reverted.equal and reverted.failed == nil, `{what}: a revert puts the live tree back`)
	check(sameAsRemembered(liveRefs) == 0, `{what}: a revert restores every live reference's instance`)
	for unit, parent in kitParents do
		unit.Parent = parent
	end
	check(sameAsRemembered(kitRefs) == 0, `{what}: a revert restores every kit reference's instance`)
	return result
end

-- the row of the plan's writes that are this family's, and how many
local function writesOf(plan: any, find: string): number
	local n = 0
	for _, w in plan.rewire.writes do
		if string.find(w.path, find, 1, true) ~= nil then
			n += 1
		end
	end
	return n
end

local function paths(plan: any, except: { [string]: boolean }): { string }
	local out = {}
	for _, path in plan.paths do
		if except[path] ~= true then
			table.insert(out, path)
		end
	end
	return out
end

-- the unit of d in the base comparison
local function unitOf(d: any): any
	local at = d
	while at ~= nil do
		if base.comparison.unitRoots[at] == true then
			return at
		end
		at = at.Parent
	end
	return nil
end

-- ---------------------------------------------------------------- one prop in a zone with a Sizzle grill
do
	local dining = kit.Main:FindFirstChild(DINING)
	local props = dining:FindFirstChild(PROPS)
	local chunks = props:GetChildren()
	table.sort(chunks, function(a: any, b: any): boolean
		return a.Name < b.Name
	end)
	local prop: any = nil
	for _, c in chunks do
		if unitOf(c) == c and base.comparison.partners[c] ~= nil and not unionUnits[pathOf(c, kit)] then
			local list = if c:IsA(PART) then { c } else c:GetDescendants()
			for _, d in list do
				if d:IsA(PART) then
					prop = d
					break
				end
			end
		end
		if prop ~= nil then
			break
		end
	end
	assert(prop ~= nil, "seoul_graft_building: no prop in Main's Dining")
	local before = prop.Transparency
	prop.Transparency += MARK
	local plan = SeoulGraft.plan(live, kit, DEPS)
	local extra = paths(plan, unionUnits)
	check(#extra == 1, `one prop: only its unit besides the unions' ({table.concat(extra, " | ")})`)
	graftAndRevert("one prop", plan)
	prop.Transparency = before
end

-- ---------------------------------------------------------------- each family, its holder's unit and its target's in turn
local function moving(what: string, unit: any, find: string): number
	local kitUnit = base.comparison.partners[unit]
	if kitUnit == nil then
		print(`{what}: no unit to move, it is a descended container or the union's own`)
		return 0
	end
	kitUnit:SetAttribute(MARK_ATTR, 1)
	local plan = SeoulGraft.plan(live, kit, DEPS)
	local writes = writesOf(plan, find)
	print(`{what}: {plan.counts.units} units, {plan.counts.rewired} rewired, {writes} of this family`)
	graftAndRevert(what, plan)
	kitUnit:SetAttribute(MARK_ATTR, nil)
	return writes
end

local rewiredInFamilies = 0
for _, family in FAMILIES do
	local ref: any = nil
	for _, r in base.comparison.crossReferences do
		if r.side == Side.Live and string.find(r.from, family.find, 1, true) ~= nil then
			ref = r
			break
		end
	end
	check(ref ~= nil, `{family.name}: crosses a unit at this cap`)
	if ref ~= nil then
		local writes = moving(`{family.name}, its holder's unit`, unitOf(ref.holder), family.find)
		writes += moving(`{family.name}, its target's unit`, unitOf(ref.target), family.find)
		check(writes > 0, `{family.name}: was rewired ({writes} writes)`)
		rewiredInFamilies += writes
	end
end
print(`families: {rewiredInFamilies} references rewired`)

-- ---------------------------------------------------------------- the Sound system
do
	local fader: any = nil
	for _, d in kit.Sound:GetDescendants() do
		if d.ClassName == "AudioFader" then
			fader = d
			break
		end
	end
	assert(fader ~= nil, "seoul_graft_building: no fader in the kit's Sound")
	local before = fader.Volume
	fader.Volume = VOLUME
	-- the whole system moves, every unit of it, as a rebuilt Sound does
	local marked = {}
	for _, d in kit.Sound:GetChildren() do
		if base.comparison.unitRoots[d] == true then
			d:SetAttribute(MARK_ATTR, 1)
			table.insert(marked, d)
		end
	end
	if base.comparison.unitRoots[kit.Sound] == true then
		kit.Sound:SetAttribute(MARK_ATTR, 1)
		table.insert(marked, kit.Sound)
	end
	local plan = SeoulGraft.plan(live, kit, DEPS)
	print(`Sound: {plan.counts.units} units, {plan.counts.rewired} rewired`)
	check(#plan.refused == 0, "Sound: rewire takes a changed Sound system")
	check(writesOf(plan, "ClubRig > Music") == 1, "Sound: ClubRig's Music follows the new Sound")
	check(writesOf(plan, "MusicRooms > Door_") > 0, "Sound: MusicRooms' doors point at the live leaves")
	graftAndRevert("Sound", plan)
	fader.Volume = before
	for _, d in marked do
		d:SetAttribute(MARK_ATTR, nil)
	end
end

-- ---------------------------------------------------------------- a twinned target refuses before any write
do
	local pick: any = nil
	for _, r in base.comparison.crossReferences do
		if r.side == Side.Kit and string.find(r.from, "> " .. SIZZLE, 1, true) ~= nil then
			pick = r
			break
		end
	end
	assert(pick ~= nil, "seoul_graft_building: no Sizzle reference in the kit")
	local kitTarget = pick.target
	local liveTarget: any = nil
	for _, r in base.comparison.crossReferences do
		if r.side == Side.Live and r.from == pick.from then
			liveTarget = r.target
			break
		end
	end
	local kitTwin, liveTwin = kitTarget:Clone(), liveTarget:Clone()
	kitTwin.Parent = kitTarget.Parent
	liveTwin.Parent = liveTarget.Parent
	local kitUnit = unitOf(pick.holder)
	kitUnit:SetAttribute(MARK_ATTR, 1)
	local plan = SeoulGraft.plan(live, kit, DEPS)
	local twinLine = false
	for _, line in plan.refused do
		twinLine = twinLine or string.find(line, "twin", 1, true) ~= nil
	end
	check(twinLine, "a twinned target refuses in the plan")
	local holdersBefore = sameAsRemembered(liveRefs)
	local childCount = #storage:GetChildren()
	local result = SeoulGraft.apply(plan, {
		Snapshot = Snapshot,
		cap = DEPS.cap,
		storage = storage,
		label = "BuildingTwin",
	})
	check(#result.refused > 0 and #result.moves == 0 and not result.equal, "apply refuses it")
	check(#storage:GetChildren() == childCount, "and takes no backup")
	check(sameAsRemembered(liveRefs) == holdersBefore, "and writes no reference")
	kitUnit:SetAttribute(MARK_ATTR, nil)
	kitTwin:Destroy()
	liveTwin:Destroy()
end

assert(failures == 0, `{failures} checks failed`)
print("DONE ALL PASS")
