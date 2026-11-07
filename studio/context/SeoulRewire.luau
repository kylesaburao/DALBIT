--!strict
-- Keeps references across units right when a graft moves units (brief 47 step 7; SeoulGraft calls it). Any reference field
-- SeoulFingerprint lists is handled alike: an ObjectValue's Value, a Model's PrimaryPart, a Beam's attachments, a Wire's ends.
-- Pure over what it's handed: no service, so it runs on the offline mocks as in Studio. Nothing runs at require time.
--   SeoulRewire.plan(comparison, live, kit, Snapshot) -> Rewire { writes, refused }: read-only. The kit's references are the
--     truth. For a cross reference that touches a moved unit:
--       a holder moving in, its target moving in: the kit's value is right already, no write;
--       a holder moving in, its target staying: the kit's holder takes the target's live partner;
--       a holder staying, its target moving in: the live holder takes the kit's target;
--       a holder staying, its live target moving out: the live holder takes what its kit partner's value stands for;
--       a holder moving out: it goes to the backup as it is.
--     A reference that touches no moved unit passes untouched, a target outside the section included.
--     refused: readable lines. A holder moving in with a target outside the section (a graft never writes outside it), a
--       holder or target with no partner, or one with a twin SeoulTree.twinned can't tell apart. Twin holders are told apart
--       by what they point at (the seats of one booth share a name in a tablet's SeatList).
--     Write { holder, holderParent, field, path, before, after, done }: path is for reading.
--   SeoulRewire.stale(rewire) -> { string }: read-only: why a write no longer holds, before any move.
--   SeoulRewire.perform(rewire) -> string?: each write not done yet, in order; the first error's text.
--   SeoulRewire.restore(rewire) -> string?: each done write's old value, last first; the first error's text. Run it after
--     the units are back: Roblox clears a Model's PrimaryPart when the part leaves the Model.
-- ModuleScript at ServerStorage.DalbitContext.SeoulRewire. Mirror of studio/context/SeoulRewire.luau in the project folder.
-- Test: studio/context/tests/seoul_graft.luau and studio/context/tests/seoul_graft_building.py.
local SeoulFingerprint = require("./SeoulFingerprint")
local SeoulTree = require("./SeoulTree")

export type Write = {
	holder: Instance,
	holderParent: Instance?,
	field: string,
	path: string,
	before: Instance?,
	after: Instance,
	done: boolean,
}

export type Rewire = { writes: { Write }, refused: { string } }

type Pairing = { [Instance]: Instance }

type Planner = {
	comparison: SeoulFingerprint.Comparison,
	snapshot: SeoulTree.SnapshotApi,
	live: Instance,
	kit: Instance,
	movedIn: { [Instance]: boolean },
	movedOut: { [Instance]: boolean },
	pairings: { [Instance]: Pairing },
	-- holder, then field: what has its write
	written: { [Instance]: { [string]: boolean } },
	writes: { Write },
	refused: { string },
}

local Side = SeoulFingerprint.Side
local NO_PARTNER, TWINNED = "has no partner", "has a twin no pairing can tell apart"
-- between a target key's fields: appears in no name or Snapshot line
local KEY_JOIN = "\0"

local SeoulRewire = {}

local function read(holder: Instance, field: string): Instance?
	return ((holder :: unknown) :: { [string]: Instance? })[field]
end

local function within(d: Instance, root: Instance): boolean
	local at: Instance? = d
	while at ~= nil do
		if at == root then
			return true
		end
		at = at.Parent
	end
	return false
end

-- the unit holding d, nil at or above a descended container
local function unitOf(p: Planner, d: Instance): Instance?
	local roots = p.comparison.unitRoots
	local at: Instance? = d
	while at ~= nil do
		if roots[at] == true then
			return at
		end
		at = at.Parent
	end
	return nil
end

local function isIn(set: { [Instance]: boolean }, unit: Instance?): boolean
	return unit ~= nil and set[unit] == true
end

-- every matched instance of a pair of equal subtrees, both ways, once per pair; it yields per new pair, so a Studio call
-- stays short
local function pairingOf(p: Planner, anchor: Instance, partner: Instance): Pairing
	local known = p.pairings[anchor]
	if known ~= nil then
		return known
	end
	task.wait()
	local out: Pairing = {}
	local matched = SeoulTree.pair(anchor, partner, p.snapshot)
	for _, m in matched do
		out[m.a] = m.b
		out[m.b] = m.a
	end
	p.pairings[anchor] = out
	p.pairings[partner] = out
	return out
end

-- the nearest ancestor-or-self with a partner, nil when d hangs in a unit on one side only
local function anchorOf(p: Planner, d: Instance): Instance?
	local c = p.comparison
	local at: Instance? = d
	while at ~= nil do
		local partner: Instance? = c.partners[at]
		if partner ~= nil then
			return at
		elseif c.unitRoots[at] == true then
			return nil
		end
		at = at.Parent
	end
	return nil
end

-- d's instance on the other side, or nil and why not. A twin anywhere from d up to its anchor can't be told apart.
local function counterpart(p: Planner, d: Instance): (Instance?, string?)
	local anchor = anchorOf(p, d)
	if anchor == nil then
		return nil, NO_PARTNER
	end
	local at: Instance? = d
	while at ~= nil do
		if at ~= p.live and at ~= p.kit and SeoulTree.twinned(at, p.snapshot) then
			return nil, TWINNED
		end
		if at == anchor then
			break
		end
		at = at.Parent
	end
	local partner = p.comparison.partners[anchor]
	if d == anchor then
		return partner, nil
	end
	local found: Instance? = pairingOf(p, anchor, partner)[d]
	if found == nil then
		return nil, NO_PARTNER
	end
	return found, nil
end

-- What a reference points at, read the same on either side: its path from its root, its class and its Snapshot line.
local function targetKey(p: Planner, target: Instance?, root: Instance): string?
	if target == nil or not within(target, root) then
		return nil
	end
	local names = {}
	local at: Instance? = target
	while at ~= nil and at ~= root do
		table.insert(names, 1, at.Name)
		at = at.Parent
	end
	table.insert(names, target.ClassName)
	table.insert(names, p.snapshot.line(target) or "")
	return table.concat(names, KEY_JOIN)
end

-- A holder's instance on the other side. Twin holders match by what each points at; more than one match can't be told apart.
local function holderCounterpart(p: Planner, holder: Instance, field: string): (Instance?, string?)
	if not SeoulTree.twinned(holder, p.snapshot) then
		return counterpart(p, holder)
	end
	local parent = holder.Parent
	if parent == nil then
		return nil, NO_PARTNER
	end
	local otherParent, why = counterpart(p, parent)
	if otherParent == nil then
		return nil, why
	end
	local mine, other = p.live, p.kit
	if within(holder, p.kit) then
		mine, other = p.kit, p.live
	end
	local key = targetKey(p, read(holder, field), mine)
	if key == nil then
		return nil, TWINNED
	end
	local found: Instance? = nil
	for _, candidate in otherParent:GetChildren() do
		if
			candidate.ClassName == holder.ClassName
			and candidate.Name == holder.Name
			and targetKey(p, read(candidate, field), other) == key
		then
			if found ~= nil then
				return nil, TWINNED
			end
			found = candidate
		end
	end
	if found == nil then
		return nil, NO_PARTNER
	end
	return found, nil
end

local function addWrite(p: Planner, holder: Instance, field: string, after: Instance, path: string)
	local fields = p.written[holder]
	if fields == nil then
		fields = {}
		p.written[holder] = fields
	end
	fields[field] = true
	local before = read(holder, field)
	if before ~= after then
		table.insert(p.writes, {
			holder = holder,
			holderParent = holder.Parent,
			field = field,
			path = path,
			before = before,
			after = after,
			done = false,
		})
	end
end

local function refuse(p: Planner, r: SeoulFingerprint.CrossReference, why: string)
	table.insert(p.refused, `a cross reference on the {r.side} side: {r.from} {r.field} to {r.to}: {why}`)
end

-- A reference of the kit's, the truth.
local function planKitRef(p: Planner, r: SeoulFingerprint.CrossReference)
	local holderMoves = isIn(p.movedIn, unitOf(p, r.holder))
	if not within(r.target, p.kit) then
		if holderMoves then
			refuse(p, r, "the target is outside the section")
		end
		return
	end
	local targetMoves = isIn(p.movedIn, unitOf(p, r.target))
	if holderMoves and not targetMoves then
		local after, why = counterpart(p, r.target)
		if after == nil then
			refuse(p, r, `the target {why}`)
		else
			addWrite(p, r.holder, r.field, after, r.from)
		end
	elseif targetMoves and not holderMoves then
		local holder, why = holderCounterpart(p, r.holder, r.field)
		if holder == nil then
			refuse(p, r, `the holder {why}`)
		else
			addWrite(p, holder, r.field, r.target, r.from)
		end
	end
end

-- A live holder that stays, its target moving out, and no kit reference has given it a write: its kit partner's value says
-- what it should hold.
local function planLiveRef(p: Planner, r: SeoulFingerprint.CrossReference)
	if isIn(p.movedOut, unitOf(p, r.holder)) or not within(r.target, p.live) then
		return
	end
	if not isIn(p.movedOut, unitOf(p, r.target)) then
		return
	end
	local fields = p.written[r.holder]
	if fields ~= nil and fields[r.field] == true then
		return
	end
	local kitHolder, whyHolder = holderCounterpart(p, r.holder, r.field)
	if kitHolder == nil then
		refuse(p, r, `the holder {whyHolder}`)
		return
	end
	local kitTarget = read(kitHolder, r.field)
	if kitTarget == nil or not within(kitTarget, p.kit) then
		refuse(p, r, "the kit's holder doesn't point inside the kit")
		return
	end
	if isIn(p.movedIn, unitOf(p, kitTarget)) then
		addWrite(p, r.holder, r.field, kitTarget, r.from)
		return
	end
	local after, whyTarget = counterpart(p, kitTarget)
	if after == nil then
		refuse(p, r, `the target {whyTarget}`)
	else
		addWrite(p, r.holder, r.field, after, r.from)
	end
end

function SeoulRewire.plan(
	c: SeoulFingerprint.Comparison,
	live: Instance,
	kit: Instance,
	snapshot: SeoulTree.SnapshotApi
): Rewire
	local p: Planner = {
		comparison = c,
		snapshot = snapshot,
		live = live,
		kit = kit,
		movedIn = {},
		movedOut = {},
		pairings = {},
		written = {},
		writes = {},
		refused = {},
	}
	for _, row in c.changed do
		p.movedIn[row.kit] = true
		p.movedOut[row.live] = true
	end
	for _, row in c.onlyKit do
		p.movedIn[row.kit :: Instance] = true
	end
	for _, row in c.onlyLive do
		p.movedOut[row.live :: Instance] = true
	end
	for _, r in c.crossReferences do
		if r.side == Side.Kit then
			planKitRef(p, r)
		end
	end
	for _, r in c.crossReferences do
		if r.side == Side.Live then
			planLiveRef(p, r)
		end
	end
	return { writes = p.writes, refused = p.refused }
end

function SeoulRewire.stale(rewire: Rewire): { string }
	local out = {}
	for _, w in rewire.writes do
		if w.holder.Parent ~= w.holderParent or read(w.holder, w.field) ~= w.before then
			table.insert(out, `{w.path} {w.field} is no longer as planned: the plan is stale`)
		end
	end
	return out
end

local function setField(w: Write, value: Instance?): string?
	local ok, err = pcall(function()
		((w.holder :: unknown) :: { [string]: Instance? })[w.field] = value
	end)
	return if ok then nil else `{w.path} {w.field}: {err}`
end

function SeoulRewire.perform(rewire: Rewire): string?
	for _, w in rewire.writes do
		if not w.done then
			local err = setField(w, w.after)
			if err ~= nil then
				return err
			end
			w.done = true
		end
	end
	return nil
end

function SeoulRewire.restore(rewire: Rewire): string?
	for i = #rewire.writes, 1, -1 do
		local w = rewire.writes[i]
		if w.done then
			local err = setField(w, w.before)
			if err ~= nil then
				return err
			end
			w.done = false
		end
	end
	return nil
end

return table.freeze(SeoulRewire)
