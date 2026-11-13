--!strict
-- Offline test of SeoulGraft (brief 47 step 5 prep) on seoul_mock with the real Snapshot and SeoulFingerprint.
-- Fixtures: one changed chunk; a tag-only chunk; twins with one differing; a loose part under a descended container; an
-- only-live and an only-kit unit; a descended pair's own line differing; a chunk crossing the cap each way; cross
-- references rewired each way, untouched when no moved unit touches them, restored by a revert and refused when outside
-- the section, twinned or stale; a unit holding a union; revert; an existing backup refused; a stale plan refused; a section that is itself the unit refused;
-- a gap's unit; a write that errors; nothing else in the section touched (other chunks keep instance identity); the stamp
-- on the root: equal and no-unit grafts write it, a refused or unequal one doesn't, a revert restores it, a section with no
-- root, a name that isn't a section's or no version refuses, and no section print can see it; no stamp in the deps grafts
-- any name and writes no version; the swap stamp: a graft that moved a unit writes a new token on SeoulGraft.swapRoot (the
-- root above a Seoul section, else the section itself), a revert another, an equal or refused one none, and a stamped root
-- section still grafts.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/context/tests/seoul_graft.luau studio/build/Snapshot.luau studio/context/SeoulTree.luau studio/context/SeoulFingerprint.luau studio/context/SeoulRewire.luau studio/context/SeoulGraft.luau
-- Prints PASS or FAIL per check, then "DONE ALL PASS" or errors on a failure.
local snapshotSrc, treeSrc, fingerprintSrc, rewireSrc, graftSrc = ...
assert(graftSrc, "run through luau_bundle.py with the sources in the header")
local Mock = require("./seoul_mock")
local SeoulNames = require("../SeoulNames")

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

-- the swap stamp with a counter for HttpService's GUIDs (the real module's token needs Studio)
local SwapStamp = require("../../build/SwapStamp")
local STAMP = "SwapStamp"
local tokens = 0
local swapStamp = table.freeze({
	Attr = SwapStamp.Attr,
	read = SwapStamp.read,
	write = function(root: Instance): string
		tokens += 1
		return SwapStamp.writeToken(root, `token {tokens}`)
	end,
})
local dalbitBuild = Mock.new("Folder")
dalbitBuild[STAMP] = STAMP

local Snapshot = Mock.load(snapshotSrc, "Snapshot", {})
local SeoulTree = Mock.load(treeSrc, "SeoulTree", {})
local SeoulFingerprint = Mock.load(
	fingerprintSrc,
	"SeoulFingerprint",
	{ SeoulTree = SeoulTree, DalbitBuild = dalbitBuild, [STAMP] = swapStamp }
)
local SeoulRewire = Mock.load(rewireSrc, "SeoulRewire", { SeoulFingerprint = SeoulFingerprint, SeoulTree = SeoulTree })
local SeoulGraft = Mock.load(graftSrc, "SeoulGraft", {
	SeoulFingerprint = SeoulFingerprint,
	SeoulNames = SeoulNames,
	SeoulRewire = SeoulRewire,
	DalbitBuild = dalbitBuild,
	[STAMP] = swapStamp,
})
local Names = SeoulGraft.Names
local Reason = SeoulFingerprint.Reason

-- a fixture's cap: its section holds more, each of its chunks fewer
local CAP = 4
local DEPS = { Snapshot = Snapshot, cap = CAP }

local SECTION, CHUNK_A, CHUNK_B, GROUP, ONLY = SeoulNames.Models.Stadium, "Chunk A", "Chunk B", "Group", "Only"
local VERSION_ATTR = SeoulNames.Attr.SectionVersion[SECTION]
local VERSION, OLD_VERSION = "kit version", "older version"
local PART, MODEL = "Part", "Model"
local SLASHED = "Gallery A/1"
local TAG, ATTRIBUTE = "Tag", "Attribute"
-- a class FIELDS doesn't know
local UNKNOWN_CLASS = "Sparkles"

local function value(src: string): any
	return Mock.load("return " .. src, "value", {})
end

local function new(class: string, name: string, parent: any): any
	local d = Mock.new(class)
	d.Name = name
	d.Parent = parent
	return d
end

local function part(name: string, x: number, parent: any): any
	local p = new(PART, name, parent)
	p.Position = value(`Vector3.new({x}, 0, 0)`)
	return p
end

-- a model of three parts at x
local function chunk(name: string, x: number, parent: any): any
	local m = new(MODEL, name, parent)
	for i = 1, 3 do
		part("P" .. i, x + i, m)
	end
	return m
end

-- a section model under a root of its own
local function sectionModel(): any
	return new(MODEL, SECTION, new(MODEL, SeoulNames.Root, nil))
end

-- a section over the cap holding two chunks of three parts each
local function fixture(): any
	local section = sectionModel()
	chunk(CHUNK_A, 0, section)
	chunk(CHUNK_B, 10, section)
	return section
end

local function child(parent: any, name: string): any
	return parent:FindFirstChild(name)
end

local function firstOfA(section: any): any
	return child(child(section, CHUNK_A), "P1")
end

local nextLabel = 0
local function applyDeps(): any
	nextLabel += 1
	return {
		Snapshot = Snapshot,
		cap = CAP,
		storage = Mock.ServerStorage,
		label = "Test" .. nextLabel,
		stamp = SeoulGraft.sectionStamp(VERSION),
	}
end

local function hashOf(section: any): number
	return SeoulFingerprint.take(section, DEPS).root.hash
end

local function grafted(live: any, kit: any): (any, any)
	local plan = SeoulGraft.plan(live, kit, DEPS)
	check(#plan.refused == 0, "the plan isn't refused")
	return plan, SeoulGraft.apply(plan, applyDeps())
end

-- ---------------------------------------------------------------- nothing to do
do
	local live = fixture()
	local a = child(live, CHUNK_A)
	local waits = Mock.waits
	local plan, result = grafted(live, fixture())
	check(plan.counts.units == 0 and #plan.paths == 0, "two equal sections plan no unit")
	check(result.equal and result.backup == nil, "an equal graft is equal and takes no backup")
	check(Mock.waits == waits and child(live, CHUNK_A) == a, "an equal graft moves nothing")
	check(live.Parent:GetAttribute(VERSION_ATTR) == VERSION, "an equal section is stamped on its root")
	check(live:GetAttribute(VERSION_ATTR) == nil, "the stamp isn't on the section")
end

-- ---------------------------------------------------------------- one changed chunk
do
	local live, kit = fixture(), fixture()
	firstOfA(kit).Position = value("Vector3.new(99, 0, 0)")
	local oldA, oldB, kitA = child(live, CHUNK_A), child(live, CHUNK_B), child(kit, CHUNK_A)
	local keptPart = child(oldB, "P1")
	local before = hashOf(kit)
	local plan = SeoulGraft.plan(live, kit, DEPS)
	local c = plan.counts
	check(
		c.units == 1 and c.changed == 1 and c.partsOut == 3 and c.partsIn == 3,
		"one changed chunk: one unit, three parts each way"
	)
	check(#plan.paths == 1 and plan.paths[1] == SeoulTree.child(SECTION, CHUNK_A), "its path is listed")
	check(oldA.Parent == live and kitA.Parent == kit, "the plan moves nothing")
	local waits = Mock.waits
	local deps = applyDeps()
	local result = SeoulGraft.apply(plan, deps)
	check(Mock.waits == waits + 2, "two moves, each one write with a task.wait()")
	check(result.equal and #result.differs == 0 and result.failed == nil, "the grafted section equals the kit's print")
	check(hashOf(live) == before, "the section's hash is the kit's")
	check(child(live, CHUNK_A) == kitA, "the kit's chunk took the old one's place")
	check(child(live, CHUNK_B) == oldB and child(oldB, "P1") == keptPart, "the other chunk keeps its instance identity")
	local backup = Mock.ServerStorage:FindFirstChild(Names.BackupPrefix .. deps.label)
	check(backup ~= nil and result.backup == backup, "the backup is named from the label, in storage")
	local slot = child(backup, "1")
	check(slot ~= nil and oldA.Parent == slot, "the old chunk sits in the backup's first numbered folder")
	check(slot:GetAttribute(Names.Attr.Path) == plan.paths[1], "the folder carries the chunk's readable path")
	check(SeoulGraft.apply(plan, applyDeps()).refused[1] ~= nil, "a used plan is stale")
end

-- ---------------------------------------------------------------- a tag-only chunk
do
	local live, kit = fixture(), fixture()
	firstOfA(kit):AddTag(TAG)
	check(Snapshot.rows(live, false) == Snapshot.rows(kit, false), "tags: Snapshot can't see the difference")
	local oldB = child(live, CHUNK_B)
	local plan, result = grafted(live, kit)
	check(
		plan.counts.units == 1 and plan.paths[1] == SeoulTree.child(SECTION, CHUNK_A),
		"tags: the one chunk is listed"
	)
	check(result.equal and firstOfA(live):HasTag(TAG), "tags: the chunk with the tag is in place")
	check(child(live, CHUNK_B) == oldB, "tags: the other chunk stays")
end

-- ---------------------------------------------------------------- twins, one differing, named with a slash
do
	local function twins(lastX: number): (any, any, any)
		local section = sectionModel()
		local same = chunk(SLASHED, 0, section)
		local other = chunk(SLASHED, lastX, section)
		chunk(CHUNK_B, 40, section)
		return section, same, other
	end
	local live, same, other = twins(10)
	local kit, kitSame, kitOther = twins(20)
	local plan, result = grafted(live, kit)
	check(plan.counts.units == 1, "twins: one unit")
	check(plan.units[1].old == other and plan.units[1].new == kitOther, "twins: the differing one, by instance")
	check(same.Parent == live and kitSame.Parent == kit, "twins: the equal twin isn't moved")
	check(other.Parent ~= live and kitOther.Parent == live, "twins: the differing twin is swapped")
	check(result.equal, "twins: equal after the graft")
end

-- ---------------------------------------------------------------- a loose part under a descended container
do
	local function loose(x: number): (any, any)
		local section = fixture()
		return section, part("Loose", x, section)
	end
	local live, oldLoose = loose(50)
	local kit, kitLoose = loose(60)
	local oldA = child(live, CHUNK_A)
	local plan, result = grafted(live, kit)
	check(plan.counts.units == 1 and plan.units[1].parent == live, "loose: its parent is the live section")
	check(oldLoose.Parent ~= live and kitLoose.Parent == live and result.equal, "loose: the part alone is swapped")
	check(child(live, CHUNK_A) == oldA, "loose: the chunks stay")
end

-- ---------------------------------------------------------------- an only-live and an only-kit unit, nested
do
	local function grouped(): (any, any)
		local section = sectionModel()
		local group = new(MODEL, GROUP, section)
		chunk(CHUNK_A, 0, group)
		chunk(CHUNK_B, 10, group)
		return section, group
	end
	local live, liveGroup = grouped()
	local kit, kitGroup = grouped()
	local onlyLive = chunk(ONLY .. " live", 20, liveGroup)
	local onlyKit = chunk(ONLY .. " kit", 30, kitGroup)
	local kept = child(liveGroup, CHUNK_A)
	local waits = Mock.waits
	local plan, result = grafted(live, kit)
	check(plan.counts.onlyLive == 1 and plan.counts.onlyKit == 1, "one-sided: one each way")
	check(plan.counts.partsOut == 3 and plan.counts.partsIn == 3, "one-sided: three parts each way")
	check(Mock.waits == waits + 2, "one-sided: one write each")
	check(onlyLive.Parent ~= liveGroup, "one-sided: the only-live unit moved out")
	check(onlyKit.Parent == liveGroup, "one-sided: the only-kit unit moved under its paired parent")
	check(child(live, GROUP) == liveGroup and child(liveGroup, CHUNK_A) == kept, "one-sided: the rest stays")
	check(result.equal, "one-sided: equal after the graft")
end

-- ---------------------------------------------------------------- a descended pair's own line differing
do
	local function grouped(): (any, any)
		local section = sectionModel()
		local group = new(MODEL, GROUP, section)
		chunk(CHUNK_A, 0, group)
		chunk(CHUNK_B, 10, group)
		chunk("Other", 20, section)
		return section, group
	end
	local live, liveGroup = grouped()
	local kit, kitGroup = grouped()
	kitGroup:SetAttribute(ATTRIBUTE, 1)
	local other = child(live, "Other")
	local plan, result = grafted(live, kit)
	check(
		plan.counts.units == 1 and plan.comparison.changed[1].reason == Reason.OwnLine,
		"own line: the group is the unit"
	)
	check(plan.counts.partsOut == 6, "own line: moved whole")
	check(
		liveGroup.Parent ~= live and kitGroup.Parent == live and child(live, "Other") == other,
		"own line: only it moved"
	)
	check(result.equal, "own line: equal after the graft")
end

-- ---------------------------------------------------------------- a chunk crossing the cap
do
	local function crossing(big: boolean): any
		local section = fixture()
		if big then
			local a = child(section, CHUNK_A)
			chunk("Nested", 30, a)
		end
		return section
	end
	-- chunk A holds no container on the live side, so it can't descend, and moves whole
	local live, kit = crossing(false), crossing(true)
	local kitA = child(kit, CHUNK_A)
	local plan, result = grafted(live, kit)
	check(plan.counts.units == 1 and plan.counts.partsOut == 3 and plan.counts.partsIn == 6, "crossing: moved whole")
	check(child(live, CHUNK_A) == kitA and result.equal, "crossing: equal after the graft")

	-- both hold a container and the kit's is over the cap: the pair descends, and only what differs moves
	local function nested(extra: boolean): any
		local section = fixture()
		local a = child(section, CHUNK_A)
		chunk("Nested", 30, a)
		if extra then
			chunk("Extra", 50, a)
		end
		return section
	end
	local liveN, kitN = nested(false), nested(true)
	local keptNested = child(child(liveN, CHUNK_A), "Nested")
	local keptA = child(liveN, CHUNK_A)
	local planN, resultN = grafted(liveN, kitN)
	check(planN.counts.units == 1 and planN.counts.onlyKit == 1, "crossing: a descending pair moves one unit")
	check(
		child(liveN, CHUNK_A) == keptA and child(keptA, "Nested") == keptNested,
		"crossing: the rest of the chunk stays"
	)
	check(resultN.equal, "crossing: a descended graft is equal")
end

-- ---------------------------------------------------------------- refusals
do
	local MOVED = value("Vector3.new(99, 0, 0)")
	-- a beam in chunk A with one end in chunk B, and a value in chunk B naming a part of chunk A
	local function beamed(): any
		local section = fixture()
		local holder = firstOfA(section)
		local chunkB = child(section, CHUNK_B)
		local beam = new("Beam", "Beam", holder)
		beam.Attachment0 = new("Attachment", "Near", holder)
		beam.Attachment1 = new("Attachment", "Far", child(chunkB, "P1"))
		local ref = new("ObjectValue", "Ref", chunkB)
		ref.Value = holder
		return section
	end
	local function beamOf(section: any): any
		return child(firstOfA(section), "Beam")
	end
	local function refOf(section: any): any
		return child(child(section, CHUNK_B), "Ref")
	end

	-- nothing moved: the references pass untouched
	local liveSame, kitSame = beamed(), beamed()
	local same = SeoulGraft.plan(liveSame, kitSame, DEPS)
	check(#same.refused == 0 and same.counts.rewired == 0, "a cross reference no moved unit touches passes untouched")

	-- chunk A moves: the kit's beam takes the live far end, and the live value takes the kit's part
	local live, kit = beamed(), beamed()
	child(child(kit, CHUNK_A), "P2").Position = MOVED
	local liveBeam, liveFar, liveRef, liveHolder = beamOf(live), beamOf(live).Attachment1, refOf(live), firstOfA(live)
	local kitFar, kitHolder = beamOf(kit).Attachment1, firstOfA(kit)
	local plan = SeoulGraft.plan(live, kit, DEPS)
	check(#plan.refused == 0, "a cross reference rewire can fix isn't refused")
	check(plan.counts.rewired == 2, `two references to rewire ({plan.counts.rewired})`)
	check(beamOf(kit).Attachment1 == kitFar and liveRef.Value == liveHolder, "the plan writes nothing")
	local deps = applyDeps()
	local result = SeoulGraft.apply(plan, deps)
	check(result.equal and #result.differs == 0, "the graft with references is equal to the kit")
	check(beamOf(live).Attachment1 == liveFar, "a holder moving in points at the staying live target")
	check(liveRef.Value == kitHolder, "a staying holder points at the target moving in")
	local reverted = SeoulGraft.revert(result, DEPS)
	check(reverted.equal, "a revert of a rewired graft is equal to the old section")
	check(firstOfA(live) == liveHolder and liveRef.Value == liveHolder, "a revert restores the live holder's value")
	check(liveBeam.Attachment1 == liveFar, "the old beam never changed")

	-- both chunks move: the kit's references are right already
	local liveBoth, kitBoth = beamed(), beamed()
	child(child(kitBoth, CHUNK_A), "P2").Position = MOVED
	child(kitBoth, CHUNK_B):SetAttribute(ATTRIBUTE, 1)
	local both = SeoulGraft.plan(liveBoth, kitBoth, DEPS)
	check(#both.refused == 0 and both.counts.rewired == 0, "both ends moving in needs no write")
	check(SeoulGraft.apply(both, applyDeps()).equal, "and the graft is equal")

	-- a Model's PrimaryPart and a Wire's end follow as an ObjectValue's Value does
	local function wired(): any
		local section = fixture()
		section.PrimaryPart = firstOfA(section)
		local wire = new("Wire", "Wire", child(section, CHUNK_B))
		local fader = new("AudioFader", "Fader", firstOfA(section))
		fader.Volume = 1
		wire.SourceInstance = fader
		return section
	end
	local liveWired, kitWired = wired(), wired()
	child(child(kitWired, CHUNK_A), "P2").Position = MOVED
	local wiredKitPart, wiredKitFader = firstOfA(kitWired), child(firstOfA(kitWired), "Fader")
	local wiredOldPart = firstOfA(liveWired)
	local wiredWire = child(child(liveWired, CHUNK_B), "Wire")
	local wiredPlan = SeoulGraft.plan(liveWired, kitWired, DEPS)
	check(#wiredPlan.refused == 0 and wiredPlan.counts.rewired == 2, "a PrimaryPart and a Wire's end are planned")
	local wiredResult = SeoulGraft.apply(wiredPlan, applyDeps())
	check(wiredResult.equal, "the graft with a PrimaryPart and a Wire is equal")
	check(liveWired.PrimaryPart == wiredKitPart, "a staying Model's PrimaryPart follows")
	check(wiredWire.SourceInstance == wiredKitFader, "a staying Wire's end follows")
	check(SeoulGraft.revert(wiredResult, DEPS).equal, "and a revert restores both")
	check(liveWired.PrimaryPart == wiredOldPart, "the PrimaryPart is the old part again")

	-- a stale reference refuses before any write
	local liveStale, kitStale = beamed(), beamed()
	child(child(kitStale, CHUNK_A), "P2").Position = MOVED
	local stalePlan = SeoulGraft.plan(liveStale, kitStale, DEPS)
	refOf(liveStale).Value = nil
	local staleA = child(liveStale, CHUNK_A)
	local staleResult = SeoulGraft.apply(stalePlan, applyDeps())
	check(#staleResult.refused == 1 and child(liveStale, CHUNK_A) == staleA, "a reference gone stale refuses the apply")
end
do
	-- a holder moving in whose target is outside the section refuses, and nothing moves
	local elsewhere = new("Part", "Elsewhere", nil)
	local function outward(): any
		local section = fixture()
		new("ObjectValue", "Ref", firstOfA(section)).Value = elsewhere
		return section
	end
	local live, kit = outward(), outward()
	firstOfA(kit).Position = value("Vector3.new(99, 0, 0)")
	local liveA = child(live, CHUNK_A)
	local waits = Mock.waits
	local plan = SeoulGraft.plan(live, kit, DEPS)
	check(
		#plan.refused == 1 and string.find(plan.refused[1], "outside", 1, true) ~= nil,
		"a target outside the section refuses"
	)
	local deps = applyDeps()
	local result = SeoulGraft.apply(plan, deps)
	check(#result.refused >= 1 and not result.equal, "apply refuses a refused plan")
	check(Mock.waits == waits and child(live, CHUNK_A) == liveA, "a refused plan writes nothing")
	check(Mock.ServerStorage:FindFirstChild(Names.BackupPrefix .. deps.label) == nil, "a refused plan makes no backup")
	local stays, stayKit = outward(), outward()
	check(
		SeoulGraft.plan(stays, stayKit, DEPS).refused[1] == nil,
		"an outside target in no moved unit passes untouched"
	)
end
do
	-- a holder moving in whose target has a twin refuses
	local function twinned(): any
		local section = fixture()
		local chunkB = child(section, CHUNK_B)
		new("Folder", "Twin", chunkB)
		local twin = new("Folder", "Twin", chunkB)
		new("ObjectValue", "Ref", firstOfA(section)).Value = twin
		return section
	end
	local live, kit = twinned(), twinned()
	firstOfA(kit).Position = value("Vector3.new(99, 0, 0)")
	local liveA = child(live, CHUNK_A)
	local plan = SeoulGraft.plan(live, kit, DEPS)
	check(
		#plan.refused == 1 and string.find(plan.refused[1], "twin", 1, true) ~= nil,
		"an ambiguous target refuses in the plan"
	)
	local result = SeoulGraft.apply(plan, applyDeps())
	check(#result.moves == 0 and child(live, CHUNK_A) == liveA, "and nothing moves")
end
do
	-- twin holders in a staying chunk: told apart by what each points at, and refused when they point at the same thing
	local function list(sameTarget: boolean): any
		local section = fixture()
		local chunkB = child(section, CHUNK_B)
		local a = child(section, CHUNK_A)
		for i = 1, 2 do
			local ref = new("ObjectValue", "Twin", chunkB)
			ref.Value = child(a, if sameTarget then "P1" else "P" .. i)
		end
		return section
	end
	local live, kit = list(false), list(false)
	child(child(kit, CHUNK_A), "P3").Position = value("Vector3.new(99, 0, 0)")
	local plan = SeoulGraft.plan(live, kit, DEPS)
	check(#plan.refused == 0 and plan.counts.rewired == 2, "twin holders with different targets are told apart")
	local result = SeoulGraft.apply(plan, applyDeps())
	check(result.equal, "and the graft is equal")
	local live2, kit2 = list(true), list(true)
	child(child(kit2, CHUNK_A), "P3").Position = value("Vector3.new(99, 0, 0)")
	local refused = SeoulGraft.plan(live2, kit2, DEPS).refused
	check(#refused >= 1 and string.find(refused[1], "twin", 1, true) ~= nil, "twin holders with one target refuse")
end
do
	-- a unit holding a union always swaps, and its row doesn't stop equal
	local function cut(): any
		local section = fixture()
		new("UnionOperation", "Cut", child(section, CHUNK_B))
		return section
	end
	local live, kit = cut(), cut()
	local plan = SeoulGraft.plan(live, kit, DEPS)
	local c = plan.comparison
	check(#c.changed == 1 and c.changed[1].reason == Reason.Union, "a union's unit is listed with its own reason")
	check(c.equal, "and two equal builds are still equal")
	check(#plan.refused == 0 and plan.counts.units == 1, "its unit is in the plan")
	local chunkB = child(live, CHUNK_B)
	local result = SeoulGraft.apply(plan, applyDeps())
	check(child(live, CHUNK_B) ~= chunkB, "it swaps")
	check(result.equal and #result.differs == 0, "and the graft is equal")
	local live2, kit2 = cut(), cut()
	child(child(kit2, CHUNK_B), "Cut"):SetAttribute(ATTRIBUTE, 1)
	local changed = SeoulGraft.plan(live2, kit2, DEPS).comparison
	check(not changed.equal and changed.changed[1].reason == Reason.Content, "a union's readable field still differs")
end
do
	local live, kit = fixture(), fixture()
	kit:SetAttribute(ATTRIBUTE, 1)
	local plan = SeoulGraft.plan(live, kit, DEPS)
	check(#plan.refused == 1 and plan.counts.units == 0, "a section that is itself the unit is refused")
end
do
	local refused = SeoulGraft.refusals({
		changed = {},
		onlyLive = {},
		onlyKit = {},
		unknownClasses = { UNKNOWN_CLASS },
		crossReferences = {},
	})
	check(#refused == 1, "an unreadable name no unit holds is refused")
end
do
	local live, kit = fixture(), fixture()
	firstOfA(kit):AddTag(TAG)
	local deps = applyDeps()
	new("Folder", Names.BackupPrefix .. deps.label, Mock.ServerStorage)
	local liveA = child(live, CHUNK_A)
	local waits = Mock.waits
	local result = SeoulGraft.apply(SeoulGraft.plan(live, kit, DEPS), deps)
	check(#result.refused == 1 and not result.equal, "an existing backup of the label refuses")
	check(Mock.waits == waits and child(live, CHUNK_A) == liveA, "an existing backup: nothing moved")
end
do
	local live, kit = fixture(), fixture()
	firstOfA(kit):AddTag(TAG)
	local plan = SeoulGraft.plan(live, kit, DEPS)
	child(live, CHUNK_A).Parent = nil
	check(#SeoulGraft.apply(plan, applyDeps()).refused == 1, "a unit no longer under its parent refuses a stale plan")
end

-- ---------------------------------------------------------------- no stamp: a root that records none
do
	local function bare(): any
		local section = new(MODEL, GROUP, new("Folder", "Elsewhere", nil))
		chunk(CHUNK_A, 0, section)
		chunk(CHUNK_B, 10, section)
		return section
	end
	local live, kit = bare(), bare()
	firstOfA(kit).Position = value("Vector3.new(99, 0, 0)")
	local oldA = child(live, CHUNK_A)
	local before = hashOf(live)
	local deps = applyDeps()
	deps.stamp = nil
	local plan = SeoulGraft.plan(live, kit, DEPS)
	local result = SeoulGraft.apply(plan, deps)
	check(#result.refused == 0 and result.equal, "no stamp: a name that isn't a Seoul section's grafts")
	check(result.stamped == nil, "no stamp: nothing recorded")
	check(next(live.Parent:GetAttributes()) == nil, "no stamp: nothing on the parent")
	local reverted = SeoulGraft.revert(result, DEPS)
	check(reverted.equal and child(live, CHUNK_A) == oldA, "no stamp: a revert restores the chunk")
	check(
		hashOf(live) == before and next(live.Parent:GetAttributes()) == nil,
		"no stamp: a revert leaves the parent bare"
	)

	local unrooted = bare()
	unrooted.Parent = nil
	local noParent = applyDeps()
	noParent.stamp = nil
	check(
		SeoulGraft.apply(SeoulGraft.plan(unrooted, bare(), DEPS), noParent).equal,
		"no stamp: a section needs no parent"
	)
end

-- ---------------------------------------------------------------- a gap's unit grafts, and never passes as equal
do
	local live, kit = fixture(), fixture()
	new(UNKNOWN_CLASS, UNKNOWN_CLASS, child(kit, CHUNK_A))
	local oldB = child(live, CHUNK_B)
	local plan, result = grafted(live, kit)
	local path = SeoulTree.child(SECTION, CHUNK_A)
	check(#plan.gapUnits == 1 and plan.gapUnits[1] == path, "a gap: its unit is listed")
	check(plan.unknownClasses[1] == UNKNOWN_CLASS, "a gap: its name is listed")
	check(not result.equal and result.failed == nil, "a gap: the result isn't equal")
	check(
		#result.differs == 1 and result.differs[1].path == path and result.differs[1].reason == Reason.Unknown,
		"a gap: the unit is all that differs"
	)
	check(child(live, CHUNK_B) == oldB, "a gap: the other chunk stays")
end

-- ---------------------------------------------------------------- revert
do
	local function grouped(): (any, any)
		local section = sectionModel()
		local group = new(MODEL, GROUP, section)
		chunk(CHUNK_A, 0, group)
		chunk(CHUNK_B, 10, group)
		return section, group
	end
	local live, liveGroup = grouped()
	local kit, kitGroup = grouped()
	child(kitGroup, CHUNK_A):SetAttribute(ATTRIBUTE, 1)
	local onlyLive = chunk(ONLY .. " live", 20, liveGroup)
	local onlyKit = chunk(ONLY .. " kit", 30, kitGroup)
	local oldA, oldB = child(liveGroup, CHUNK_A), child(liveGroup, CHUNK_B)
	local kitA = child(kitGroup, CHUNK_A)
	local before = hashOf(live)
	local deps = applyDeps()
	local plan = SeoulGraft.plan(live, kit, DEPS)
	check(plan.counts.units == 3, "revert: three units grafted")
	local result = SeoulGraft.apply(plan, deps)
	check(result.equal and hashOf(live) ~= before, "revert: the graft took")
	local waits = Mock.waits
	local reverted = SeoulGraft.revert(result, DEPS)
	check(
		reverted.equal and reverted.failed == nil and #reverted.differs == 0,
		"revert: equal to the plan's live print"
	)
	check(hashOf(live) == before, "revert: the fingerprint equals the pre-graft print")
	check(Mock.waits == waits + 4, "revert: four moves, one write each")
	check(oldA.Parent == liveGroup and onlyLive.Parent == liveGroup, "revert: the old units are back")
	check(child(liveGroup, CHUNK_B) == oldB, "revert: the untouched chunk stayed")
	check(
		kitA.Parent == reverted.holder and onlyKit.Parent == reverted.holder,
		"revert: the kit's units are in the holder"
	)
	check(reverted.holder.Parent == nil, "revert: the holder is unparented")
	check(
		result.backup == nil and Mock.ServerStorage:FindFirstChild(Names.BackupPrefix .. deps.label) == nil,
		"revert: the emptied backup is gone, so the label is free"
	)
end

-- ---------------------------------------------------------------- a write that errors stops the moves
do
	local live, kit = fixture(), fixture()
	firstOfA(kit):AddTag(TAG)
	child(kit, CHUNK_B):AddTag(TAG)
	local oldA = child(live, CHUNK_A)
	local oldB = child(live, CHUNK_B)
	local plan = SeoulGraft.plan(live, kit, DEPS)
	check(plan.counts.units == 2, "an error: two units planned")
	plan.units[1].new = setmetatable({}, {
		__index = { Name = "Broken" },
		__newindex = function()
			error("the write failed", 0)
		end,
	})
	Mock.clearWarnings()
	local result = SeoulGraft.apply(plan, applyDeps())
	check(result.failed ~= nil and not result.equal, "an error: named in failed, and not equal")
	check(#Mock.warnings >= 1, "an error: warned")
	check(oldA.Parent ~= live and oldB.Parent == live, "an error: the moves stopped, the next unit is untouched")
	local reverted = SeoulGraft.revert(result, DEPS)
	check(reverted.equal and oldA.Parent == live, "an error: revert restores what moved")
end

-- ---------------------------------------------------------------- the stamp
do
	local live, kit = fixture(), fixture()
	firstOfA(kit):AddTag(TAG)
	local root = live.Parent
	local sibling = SeoulNames.Attr.SectionVersion[SeoulNames.Models.Towers]
	root:SetAttribute(sibling, OLD_VERSION)
	root:SetAttribute(SeoulNames.Attr.BuildVersion, OLD_VERSION)
	root:SetAttribute(VERSION_ATTR, OLD_VERSION)
	local _, result = grafted(live, kit)
	check(result.equal and root:GetAttribute(VERSION_ATTR) == VERSION, "stamp: a graft stamps its section")
	check(root:GetAttribute(sibling) == OLD_VERSION, "stamp: a sibling section's version stays")
	check(root:GetAttribute(SeoulNames.Attr.BuildVersion) == OLD_VERSION, "stamp: BuildVersion stays")
	check(result.stamped.previous == OLD_VERSION, "stamp: the result keeps what it held")
	local reverted = SeoulGraft.revert(result, DEPS)
	check(reverted.equal and root:GetAttribute(VERSION_ATTR) == OLD_VERSION, "stamp: a revert restores what it held")
	check(result.stamped == nil, "stamp: a reverted result holds no stamp")
end
do
	local live, kit = fixture(), fixture()
	firstOfA(kit):AddTag(TAG)
	local _, result = grafted(live, kit)
	SeoulGraft.revert(result, DEPS)
	check(live.Parent:GetAttribute(VERSION_ATTR) == nil, "stamp: a revert clears a stamp that wasn't there before")
end
do
	-- no section print sees the root's stamp, and one written on the section itself would be seen
	local live = fixture()
	local before = SeoulFingerprint.take(live, DEPS)
	SeoulGraft.stamp(live.Parent, live, VERSION)
	local after = SeoulFingerprint.take(live, DEPS)
	check(
		after.root.hash == before.root.hash and after.root.own == before.root.own,
		"stamp: the section's print is unchanged"
	)
	check(
		SeoulFingerprint.compare(before, after).equal,
		"stamp: a stamped section compares equal with its print before"
	)
	local unstamped = fixture()
	check(SeoulGraft.plan(live, unstamped, DEPS).counts.units == 0, "stamp: a stamped root's section plans no unit")
	live:SetAttribute(VERSION_ATTR, VERSION)
	check(hashOf(live) ~= before.root.hash, "stamp: the same attribute on the section would change its print")
end
do
	check(
		not pcall(SeoulGraft.stamp, Mock.new(MODEL), new(MODEL, GROUP, nil), VERSION),
		"stamp: a name that isn't a section's errors"
	)
	-- each refused before anything moves, its section's chunk in place
	local function refusedBy(live: any, deps: any, what: string)
		local kit = fixture()
		kit.Name = live.Name
		firstOfA(kit):AddTag(TAG)
		local oldA = child(live, CHUNK_A)
		local result = SeoulGraft.apply(SeoulGraft.plan(live, kit, DEPS), deps)
		check(#result.refused == 1 and not result.equal and child(live, CHUNK_A) == oldA, `stamp: {what} refuses`)
	end
	local unrooted = fixture()
	unrooted.Parent = nil
	refusedBy(unrooted, applyDeps(), "a section with no root")
	local notASection = fixture()
	notASection.Name = GROUP
	refusedBy(notASection, applyDeps(), "a name that isn't a section's")
	local noVersion = applyDeps()
	noVersion.stamp = SeoulGraft.sectionStamp(nil)
	refusedBy(fixture(), noVersion, "no version")
end
do
	-- a gap's unit keeps the section's result unequal, so it stays unstamped
	local live, kit = fixture(), fixture()
	new(UNKNOWN_CLASS, UNKNOWN_CLASS, child(kit, CHUNK_A))
	local _, result = grafted(live, kit)
	check(not result.equal and live.Parent:GetAttribute(VERSION_ATTR) == nil, "stamp: an unequal result writes none")
	-- a refused plan writes none either
	local whole, wholeKit = fixture(), fixture()
	wholeKit:SetAttribute(ATTRIBUTE, 1)
	SeoulGraft.apply(SeoulGraft.plan(whole, wholeKit, DEPS), applyDeps())
	check(whole.Parent:GetAttribute(VERSION_ATTR) == nil, "stamp: a refused plan writes none")
end

-- ---------------------------------------------------------------- the swap stamp
do
	-- a Seoul section: the root above it takes a new token; the section carries none
	local live, kit = fixture(), fixture()
	firstOfA(kit):AddTag(TAG)
	local root = live.Parent
	check(SeoulGraft.swapRoot(live) == root, "swap stamp: a Seoul section's root is the root above it")
	SwapStamp.writeToken(root, "before")
	local _, result = grafted(live, kit)
	local applied = SwapStamp.read(root)
	check(
		result.equal and applied ~= nil and applied ~= "before" and result.swapStamp == applied,
		"swap stamp: the grafted section's root carries a new stamp, different from before"
	)
	check(SwapStamp.read(live) == nil, "swap stamp: not on the section")
	local reverted = SeoulGraft.revert(result, DEPS)
	local back = SwapStamp.read(root)
	check(
		reverted.equal and back ~= nil and back ~= applied and back ~= "before" and reverted.swapStamp == back,
		"swap stamp: a revert writes another new token, never the old one back"
	)
end
do
	-- an equal graft moves nothing and writes none; a refused one neither
	local live = fixture()
	SwapStamp.writeToken(live.Parent, "before")
	local _, result = grafted(live, fixture())
	check(
		result.swapStamp == nil and SwapStamp.read(live.Parent) == "before",
		"swap stamp: a graft that moves nothing writes none"
	)
	local whole, wholeKit = fixture(), fixture()
	wholeKit:SetAttribute(ATTRIBUTE, 1)
	SeoulGraft.apply(SeoulGraft.plan(whole, wholeKit, DEPS), applyDeps())
	check(SwapStamp.read(whole.Parent) == nil, "swap stamp: a refused plan writes none")
end
do
	-- a section that is a root of its own (the district's, the Building): the stamp is on it, and a stamped live root
	-- still grafts against an unstamped kit
	local function rootSection(): any
		local section = new(MODEL, GROUP, new("Folder", "Elsewhere", nil))
		chunk(CHUNK_A, 0, section)
		chunk(CHUNK_B, 10, section)
		return section
	end
	local live, kit = rootSection(), rootSection()
	firstOfA(kit).Position = value("Vector3.new(99, 0, 0)")
	check(SeoulGraft.swapRoot(live) == live, "swap stamp: a section that isn't a Seoul section is its own root")
	SwapStamp.writeToken(live, "before")
	local deps = applyDeps()
	deps.stamp = nil
	local plan = SeoulGraft.plan(live, kit, DEPS)
	check(#plan.refused == 0 and plan.counts.units == 1, "swap stamp: a stamped root still plans its one chunk")
	local result = SeoulGraft.apply(plan, deps)
	local applied = SwapStamp.read(live)
	check(
		result.equal and applied ~= nil and applied ~= "before" and result.swapStamp == applied,
		"swap stamp: the grafted root carries a new stamp, different from before"
	)
	check(next(live.Parent:GetAttributes()) == nil, "swap stamp: nothing above the root")
end

assert(failures == 0, `{failures} checks failed`)
print("DONE ALL PASS")
