--!strict
-- A chunk graft of one section (brief 47): swaps only the chunks that differ, moving a live section forward to a kit
-- section built unparented from a fresh tree. A section is a Seoul section, the ground district's root or the Sky Garden
-- (docs/ops/build.md "The district and the Sky Garden"). Pure over its deps but for the swap stamp's token
-- (DalbitBuild.SwapStamp, whose GUID comes from HttpService), so it runs on the offline mocks as in Studio. Run in Edit
-- through execute_luau from a fresh clone of DalbitContext, as Build5o's builds; nothing requires it at server start and
-- nothing runs at require time. Nothing Build reads changes. Apart from the caller's stamp and the swap stamp on
-- SeoulGraft.swapRoot, it touches nothing outside the section.
--   Deps { Snapshot, cap }: SeoulFingerprint's: studio/build/Snapshot.luau from the caller's fresh clone, and the chunk
--     value of the plan the section is built from. ApplyDeps adds { storage, label, stamp }: ServerStorage, the graft's
--     name, and the Stamp recording that the section matches its plan, nil for a root that records none.
--   Stamp { refusals, write }: refusals(section) -> { string } says why apply can't start, and write(section) -> Stamped
--     records the match and says what it replaced.
--   SeoulGraft.sectionStamp(version) -> Stamp: a Seoul section's, for the SeoulPlan.Root.version the kit was built from. It
--     writes through SeoulGraft.stamp, and refuses a section with no root above it, a name that isn't a section's, or no
--     version. It doesn't touch BuildVersion or a sibling section.
--   SeoulGraft.plan(live, kit, deps) -> Plan: read-only. SeoulFingerprint.take on both, then compare.
--     Plan { section, kit, livePrint, kitPrint, comparison, rewire, refused, gapUnits, unknownClasses, units, counts, paths }.
--     The two prints are taken before anything moves and stay as they were.
--     refused: readable lines, see SeoulGraft.refusals. A refused plan doesn't error; apply writes nothing for it.
--     gapUnits: the sorted paths of units holding what the fingerprint can't read. Such a unit is changed, even against
--       itself, so it grafts, and because a gap never passes as equal its Result stays not equal and lists it.
--     units: { path, old, new, parent, partsOut, partsIn }: each changed and one-sided unit by instance. A unit holding a
--       union is always among them (SeoulFingerprint's header).
--     rewire: SeoulRewire.plan's: the reference writes apply performs after its moves.
--     counts: { units, changed, onlyLive, onlyKit, partsOut, partsIn, rewired }; paths: the units' paths, sorted, twins repeated.
--   SeoulGraft.refusals(comparison, rewire?) -> { string }: what a chunk swap can't take: a cross reference touching a moved
--     unit that rewire can't keep right (rewire.refused); a section that is itself a changed unit (that's SeoulBuild.swap's
--     whole-section swap); and an unknownClasses name when no unit holds a gap, so it wouldn't merely change a unit.
--   SeoulGraft.BUILDING_CAP: the cap of a graft of the Building, whose chunks have no plan to read one from
--     (docs/ops/build.md "The Building").
--   SeoulGraft.swapRoot(section) -> Instance: the root a graft of section changes, which takes the swap stamp: the Seoul
--     root above a Seoul section (its parent named SeoulNames.Root), else the section itself, a root such as the
--     district's or the Building.
--   SeoulGraft.stamp(root, section, version): writes section's version attribute (SeoulNames.Attr.SectionVersion) on root,
--     saying the section matches that plan. It errors on a name that isn't a section's.
--   SeoulGraft.apply(plan, deps) -> Result { plan, moves, backup, stamped, swapStamp, refused, failed, equal, differs }.
--     It refuses, writing nothing and returning equal false, on a refused plan, an existing backup of the label, a plan
--     gone stale (a unit no longer under its parent, a reference no longer as planned), or any of the stamp's refusals.
--     Per unit the old unit moves out to the backup, then the kit's unit moves into the old unit's parent, so two copies
--     never overlap in the DataModel. An onlyLive unit only moves out and an onlyKit unit only moves in. Each move is one
--     write with a task.wait() after it; the units come from the comparison, so a move walks nothing. A write that errors
--     stops the moves and names itself in failed. With every move done it performs the rewire's writes, a failed one
--     also named in failed.
--     After the moves it takes the section again and compares it with the plan's kit print: equal, and differs
--     { path, reason } with reason a SeoulFingerprint.Reason or a Names.Only value. It never reverts by itself; the caller
--     stops. Only an equal result writes the stamp, and stamped keeps what it replaced. A plan with no units is that case
--     too: apply moves nothing, takes no backup and writes the stamp alone.
--     As its last step, when any unit moved (equal or not, a stopped graft too, since what moved stays live), it writes
--     a new swap stamp on SeoulGraft.swapRoot(section) and keeps the token in swapStamp; a graft that moved nothing
--     writes none.
--   SeoulGraft.revert(result, deps) -> Reverted { holder, failed, equal, differs, swapStamp }: undoes what result's moves
--     did, last first: each kit unit moves out to holder, a new unparented Folder, then the old unit returns to its parent, one write
--     and task.wait() each. When all have moved, each rewritten reference gets its old value back, the emptied backup is
--     destroyed and the stamp goes back to what it held. It then compares the section with the plan's live print. Moves
--     that haven't been undone stay recorded, so a failed revert can be run again. When it undid any move it writes a new
--     swap stamp on SeoulGraft.swapRoot(section), never the old token back, so a reader that saw the graft's token sees a
--     change again.
-- The backup: storage holds a Folder named Names.BackupPrefix .. label, staying until after the user saves (brief 47,
-- decision 3). Each old unit sits in a child Folder numbered by order, with its readable path as Names.Attr.Path, so nothing
-- depends on a name staying unique.
-- ModuleScript at ServerStorage.DalbitContext.SeoulGraft. Mirror of studio/context/SeoulGraft.luau in the project folder.
-- Test: studio/context/tests/seoul_graft.luau, and on demand studio/context/tests/seoul_graft_replay.py.
local SeoulFingerprint = require("./SeoulFingerprint")
local SeoulNames = require("./SeoulNames")
local SeoulRewire = require("./SeoulRewire")
local SwapStamp = require(script.Parent.Parent.DalbitBuild.SwapStamp)

export type Deps = SeoulFingerprint.Deps

-- An applied stamp: the attribute it wrote, on which instance, and what the attribute held before it.
export type Stamped = { root: Instance, attribute: string, previous: unknown }

export type Stamp = {
	refusals: (section: Instance) -> { string },
	write: (section: Instance) -> Stamped,
}

export type ApplyDeps = Deps & { storage: Instance, label: string, stamp: Stamp? }

export type Unit = {
	path: string,
	-- the live unit, nil for an onlyKit unit
	old: Instance?,
	-- the kit's unit, nil for an onlyLive unit
	new: Instance?,
	-- the live parent both sit under
	parent: Instance,
	partsOut: number,
	partsIn: number,
}

export type Counts = {
	units: number,
	changed: number,
	onlyLive: number,
	onlyKit: number,
	partsOut: number,
	partsIn: number,
	rewired: number,
}

export type Plan = {
	section: Instance,
	kit: Instance,
	livePrint: SeoulFingerprint.Print,
	kitPrint: SeoulFingerprint.Print,
	comparison: SeoulFingerprint.Comparison,
	rewire: SeoulRewire.Rewire,
	refused: { string },
	gapUnits: { string },
	unknownClasses: { string },
	units: { Unit },
	counts: Counts,
	paths: { string },
}

-- A unit's progress: what has moved and not been undone.
export type Move = {
	unit: Unit,
	movedOut: boolean,
	movedIn: boolean,
}

export type Difference = { path: string, reason: string }

export type Result = {
	plan: Plan,
	moves: { Move },
	backup: Instance?,
	stamped: Stamped?,
	-- the swap stamp apply wrote on SeoulGraft.swapRoot, nil when no unit moved
	swapStamp: string?,
	refused: { string },
	failed: string?,
	equal: boolean,
	differs: { Difference },
}

export type Reverted = {
	holder: Instance,
	failed: string?,
	equal: boolean,
	differs: { Difference },
	-- the swap stamp revert wrote on SeoulGraft.swapRoot, nil when it undid no move
	swapStamp: string?,
}

local Names = table.freeze({
	BackupPrefix = "SeoulGraft_",
	Holder = "SeoulGraftHolder",
	Attr = table.freeze({ Path = "SeoulGraftPath" }),
	Only = table.freeze({ Live = "only in the section", Kit = "only in the kit" }),
})

local Reason = SeoulFingerprint.Reason
local SectionVersion = SeoulNames.Attr.SectionVersion

local SeoulGraft = {}

SeoulGraft.Names = Names
SeoulGraft.BUILDING_CAP = 1000

local function newFolder(name: string, parent: Instance?): Instance
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

-- ---------------------------------------------------------------- plan
local function gapUnitsOf(c: SeoulFingerprint.Comparison): { string }
	local out = {}
	for _, row in c.changed do
		if row.reason == Reason.Unknown then
			table.insert(out, row.path)
		end
	end
	for _, list in { c.onlyLive, c.onlyKit } do
		for _, row in list do
			if row.gap then
				table.insert(out, row.path)
			end
		end
	end
	table.sort(out)
	return out
end

function SeoulGraft.refusals(c: SeoulFingerprint.Comparison, rewire: SeoulRewire.Rewire?): { string }
	local out = {}
	if rewire ~= nil then
		table.move(rewire.refused, 1, #rewire.refused, 1, out)
	end
	for _, row in c.changed do
		if row.parentLive == nil then
			table.insert(out, `the section {row.path} is itself the unit: a whole-section swap, not a graft`)
		end
	end
	if #gapUnitsOf(c) == 0 then
		for _, name in c.unknownClasses do
			table.insert(out, `{name} can't be read and no unit holds it`)
		end
	end
	return out
end

local function unitsOf(c: SeoulFingerprint.Comparison): { Unit }
	local units: { Unit } = {}
	for _, row in c.changed do
		local parent = row.parentLive
		if parent ~= nil then
			table.insert(units, {
				path = row.path,
				old = row.live,
				new = row.kit,
				parent = parent,
				partsOut = row.partsLive,
				partsIn = row.partsKit,
			})
		end
	end
	for _, row in c.onlyLive do
		table.insert(
			units,
			{ path = row.path, old = row.live, parent = row.parentLive, partsOut = row.parts, partsIn = 0 }
		)
	end
	for _, row in c.onlyKit do
		table.insert(
			units,
			{ path = row.path, new = row.kit, parent = row.parentLive, partsOut = 0, partsIn = row.parts }
		)
	end
	return units
end

local function warnRefused(refused: { string })
	for _, line in refused do
		warn(`SeoulGraft: refused: {line}`)
	end
end

function SeoulGraft.plan(live: Instance, kit: Instance, deps: Deps): Plan
	local livePrint = SeoulFingerprint.take(live, deps)
	local kitPrint = SeoulFingerprint.take(kit, deps)
	local c = SeoulFingerprint.compare(livePrint, kitPrint)
	local rewire = SeoulRewire.plan(c, live, kit, deps.Snapshot)
	local refused = SeoulGraft.refusals(c, rewire)
	warnRefused(refused)
	local units = unitsOf(c)
	local counts: Counts = {
		units = #units,
		changed = #c.changed,
		onlyLive = #c.onlyLive,
		onlyKit = #c.onlyKit,
		partsOut = 0,
		partsIn = 0,
		rewired = #rewire.writes,
	}
	local paths = table.create(#units)
	for i, unit in units do
		counts.partsOut += unit.partsOut
		counts.partsIn += unit.partsIn
		paths[i] = unit.path
	end
	table.sort(paths)
	return {
		section = live,
		kit = kit,
		livePrint = livePrint,
		kitPrint = kitPrint,
		comparison = c,
		rewire = rewire,
		refused = refused,
		gapUnits = gapUnitsOf(c),
		unknownClasses = c.unknownClasses,
		units = units,
		counts = counts,
		paths = paths,
	}
end

-- ---------------------------------------------------------------- moves
-- One write and its yield; the error's text when the write failed.
local function moveTo(inst: Instance, parent: Instance?): string?
	local ok, err = pcall(function()
		inst.Parent = parent
	end)
	task.wait()
	return if ok then nil else `{inst.Name}: {err}`
end

-- The old unit out to a new numbered Folder, then the kit's unit in; the first error's text.
local function forward(move: Move, order: number, backup: Instance): string?
	local unit = move.unit
	local old, new = unit.old, unit.new
	if old ~= nil then
		local slot = newFolder(tostring(order), nil)
		slot:SetAttribute(Names.Attr.Path, unit.path)
		slot.Parent = backup
		local err = moveTo(old, slot)
		if err ~= nil then
			return err
		end
		move.movedOut = true
	end
	if new ~= nil then
		local err = moveTo(new, unit.parent)
		if err ~= nil then
			return err
		end
		move.movedIn = true
	end
	return nil
end

-- What differs in a comparison after moves, listed for the caller, a gap's unit included. A union's row is no difference:
-- its unit is equal in everything readable.
local function differencesOf(c: SeoulFingerprint.Comparison): { Difference }
	local out: { Difference } = {}
	for _, row in c.changed do
		if row.reason ~= Reason.Union then
			table.insert(out, { path = row.path, reason = row.reason })
		end
	end
	for _, row in c.onlyLive do
		table.insert(out, { path = row.path, reason = Names.Only.Live })
	end
	for _, row in c.onlyKit do
		table.insert(out, { path = row.path, reason = Names.Only.Kit })
	end
	return out
end

-- The reasons apply can't start.
local function preflight(plan: Plan, deps: ApplyDeps): { string }
	local out = table.clone(plan.refused)
	local name = Names.BackupPrefix .. deps.label
	if deps.storage:FindFirstChild(name) ~= nil then
		table.insert(out, `the backup {name} exists already: a graft of this label has been run`)
	end
	for _, unit in plan.units do
		local old = unit.old
		if old ~= nil and old.Parent ~= unit.parent then
			table.insert(out, `{unit.path} is no longer under its parent: the plan is stale`)
		end
	end
	for _, line in SeoulRewire.stale(plan.rewire) do
		table.insert(out, line)
	end
	local stamp = deps.stamp
	if stamp ~= nil then
		for _, line in stamp.refusals(plan.section) do
			table.insert(out, line)
		end
	end
	return out
end

function SeoulGraft.swapRoot(section: Instance): Instance
	local parent = section.Parent
	if parent ~= nil and parent.Name == SeoulNames.Root then
		return parent
	end
	return section
end

-- How many unit moves, out and in, stand done in moves.
local function movedCount(moves: { Move }): number
	local n = 0
	for _, move in moves do
		n += (if move.movedOut then 1 else 0) + (if move.movedIn then 1 else 0)
	end
	return n
end

function SeoulGraft.stamp(root: Instance, section: Instance, version: string)
	local attr = SectionVersion[section.Name]
	assert(attr ~= nil, `SeoulGraft.stamp: {section.Name} isn't a section`)
	root:SetAttribute(attr, version)
end

function SeoulGraft.sectionStamp(version: string?): Stamp
	return {
		refusals = function(section: Instance): { string }
			local out = {}
			if SectionVersion[section.Name] == nil then
				table.insert(out, `{section.Name} isn't a section, so it has no version to stamp`)
			end
			if section.Parent == nil then
				table.insert(out, `{section.Name} has no root above it to stamp`)
			end
			if version == nil then
				table.insert(out, `no version for {section.Name}: sectionStamp takes the kit's SeoulPlan.Root.version`)
			end
			return out
		end,
		write = function(section: Instance): Stamped
			local root = section.Parent :: Instance
			local attribute = SectionVersion[section.Name]
			local stamped = { root = root, attribute = attribute, previous = root:GetAttribute(attribute) }
			SeoulGraft.stamp(root, section, version :: string)
			return stamped
		end,
	}
end

function SeoulGraft.apply(plan: Plan, deps: ApplyDeps): Result
	local result: Result = { plan = plan, moves = {}, refused = {}, equal = false, differs = {} }
	local refused = preflight(plan, deps)
	if #refused > 0 then
		warnRefused(refused)
		result.refused = refused
		return result
	end
	if #plan.units > 0 then
		result.backup = newFolder(Names.BackupPrefix .. deps.label, deps.storage)
	end
	for order, unit in plan.units do
		local move: Move = { unit = unit, movedOut = false, movedIn = false }
		table.insert(result.moves, move)
		local err = forward(move, order, result.backup :: Instance)
		if err ~= nil then
			warn(`SeoulGraft: the moves stopped at {unit.path}: {err}`)
			result.failed = `{unit.path}: {err}`
			break
		end
	end
	if result.failed == nil then
		local err = SeoulRewire.perform(plan.rewire)
		if err ~= nil then
			warn(`SeoulGraft: the rewire stopped at {err}`)
			result.failed = err
		end
	end
	local c = SeoulFingerprint.compare(SeoulFingerprint.take(plan.section, deps), plan.kitPrint)
	result.equal = c.equal and result.failed == nil
	result.differs = differencesOf(c)
	if result.equal then
		local stamp = deps.stamp
		if stamp ~= nil then
			result.stamped = stamp.write(plan.section)
		end
	else
		warn(
			`SeoulGraft: {plan.section.Name} differs from the kit in {#result.differs} units after the graft, so it stays unstamped`
		)
	end
	if movedCount(result.moves) > 0 then
		result.swapStamp = SwapStamp.write(SeoulGraft.swapRoot(plan.section))
	end
	return result
end

-- ---------------------------------------------------------------- revert
-- Undoes a move's writes, the kit's unit first; the first error's text.
local function backward(move: Move, holder: Instance): string?
	local unit = move.unit
	local old, new = unit.old, unit.new
	if move.movedIn and new ~= nil then
		local err = moveTo(new, holder)
		if err ~= nil then
			return err
		end
		move.movedIn = false
	end
	if move.movedOut and old ~= nil then
		local err = moveTo(old, unit.parent)
		if err ~= nil then
			return err
		end
		move.movedOut = false
	end
	return nil
end

function SeoulGraft.revert(result: Result, deps: Deps): Reverted
	local plan = result.plan
	local holder = newFolder(Names.Holder, nil)
	local failed: string? = nil
	local movedBefore = movedCount(result.moves)
	for i = #result.moves, 1, -1 do
		local move = result.moves[i]
		local err = backward(move, holder)
		if err ~= nil then
			failed = `{move.unit.path}: {err}`
			warn(`SeoulGraft: the revert stopped at {failed}`)
			break
		end
	end
	if failed == nil then
		failed = SeoulRewire.restore(plan.rewire)
		if failed ~= nil then
			warn(`SeoulGraft: the revert stopped at {failed}`)
		end
	end
	local backup = result.backup
	if failed == nil and backup ~= nil then
		backup:Destroy()
		result.backup = nil
	end
	local stamped = result.stamped
	if failed == nil and stamped ~= nil then
		stamped.root:SetAttribute(stamped.attribute, stamped.previous)
		result.stamped = nil
	end
	local c = SeoulFingerprint.compare(SeoulFingerprint.take(plan.section, deps), plan.livePrint)
	local reverted: Reverted =
		{ holder = holder, failed = failed, equal = c.equal and failed == nil, differs = differencesOf(c) }
	if movedCount(result.moves) < movedBefore then
		reverted.swapStamp = SwapStamp.write(SeoulGraft.swapRoot(plan.section))
	end
	return reverted
end

return table.freeze(SeoulGraft)
