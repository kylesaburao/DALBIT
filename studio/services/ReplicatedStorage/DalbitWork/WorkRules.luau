-- The shift rules (phase 6c2; docs/detail-notes/6c/6c2-plan.md; 6c-design.md decisions 1-7): which WORK chips the
-- house has and whether each is OPEN or FULL, the shift book (who works which chip as which roster entry), the idle
-- clock-out, the hold and cover timers and a job's stat. Pure Luau on plain values, no game access and no requires, so
-- the offline tests drive it (studio/services/ReplicatedStorage/DalbitWork/tests/work.luau).
--
-- W is Kit.Work; roster is Kit.Npc.Staff; JobRoles is Kit.Npc.JobRoles; kitchen is Kit.Food.Kitchen (its Zone, and
-- Bar.Role the bartender's role). A shift is { chip (its id), name (the roster entry stood in for, nil for a seat
-- chip), role (the roster role the profile counts), since, still (the plan point last counted still, a { x, y, z }),
-- movedAt, jobAt }.
--
--   WorkRules.chips(W, roster)            -- the chips the house has, in W.Chips' order: a copy of each with `names`
--                                         -- cut to the roster's (a chip with none is left out; a seat chip kept) and
--                                         -- `role` its roster role (its first entry's, or the chip's own)
--   WorkRules.entry(roster, name)         -- the roster entry by name, or nil
--   WorkRules.new()                       -- an empty book { shifts = { [player] = shift } }
--   WorkRules.held(book, chipId)          -- { [name] = true } of the chip's entries held, and the count of its shifts
--   WorkRules.state(book, chip, eventOn)  -- "Open" or "Full" (W.Open / W.Full name its words)
--   WorkRules.free(book, chip)            -- { [name] = true } of the chip's entries not held (what StaffBus may retire)
--   WorkRules.clockIn(book, player, chip, name, now, at) -> shift? , reason? -- "shift" already on one, "full"
--   WorkRules.clockOut(book, player)      -- the shift ended, or nil
--   WorkRules.moved(shift, at, now, W)    -- counts a move past W.IdleMove from the still point
--   WorkRules.jobDone(shift, now)         -- a job finished now
--   WorkRules.idle(shift, now, W)         -- true once W.IdleSeconds have passed with no job and no move
--   WorkRules.stale(steppedAt, now, W)    -- a held job not stepped on for W.HoldSeconds: give it back
--   WorkRules.zonesOf(entry, JobRoles, kitchen) -- the zones an entry works ({ [zone] = true }), as the house builds
--                                         -- an NPC's: its roster zones, plus the kitchen's for a kitchen role or a
--                                         -- runner; nil for an entry that works no queue (a posted worker: not a
--                                         -- waiter, a kitchen role or a bartender with a lane)
--   WorkRules.npcCan(roster, heldNames, kind, zone, JobRoles, kitchen) -- whether some entry not held by a player
--                                         -- may take a job of kind in zone
--   WorkRules.cover(job, now, W, npcCan)  -- an open job the house finishes itself: open CoverSeconds and no NPC can
--   WorkRules.stat(W, verb)               -- the profile stat a finished job of verb counts, or nil
--   WorkRules.view(book, chips, player, eventOn, open) -- the WORK panel's part of the player's State: { open, chips =
--                                         -- { { id, state } }, shift = { chip, since } or nil }
--   WorkRules.stalled(roster, heldNames, kind, zone, JobRoles, kitchen) -- a job only players' entries could take:
--                                         -- some roster entry may take it, but none that is not held (the cover's
--                                         -- condition, so a job no entry ever takes is never the cover's)
--   WorkRules.gap(last, key, now, gap)    -- whether a request under key may run now (none under that key within gap
--                                         -- seconds before); marks it in last ({ [key] = time }) when it may
--   WorkRules.clocks(Plan, W, floors, main, lower) -- the two time clocks' places in plan terms: { { floor, at = { x, y,
--                                         -- z } (the clock's centre), face = { x, y } (the way its dial faces) } }: on
--                                         -- the core's west face south of the main service door, and on its north face
--                                         -- west of the lower one, each a Jamb from the door's edge, Mount over its
--                                         -- floor (floors: Kit.Lifts.Floors, their z), half its Depth off the wall
-- ModuleScript at ReplicatedStorage.DalbitWork.WorkRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitWork/WorkRules.luau in the project folder.
local WorkRules = {}

export type Shift = { chip: string, name: string?, role: string, since: number, still: { number }, movedAt: number,
	jobAt: number }
export type Book = { shifts: { [any]: Shift } }

function WorkRules.entry(roster, name: string)
	for _, e in roster do
		if e.name == name then
			return e
		end
	end
	return nil
end

function WorkRules.chips(W, roster)
	local out = {}
	for _, chip in W.Chips do
		local c = table.clone(chip)
		if chip.names then
			c.names = {}
			for _, e in roster do
				if table.find(chip.names, e.name) then
					table.insert(c.names, e.name)
				end
			end
			if #c.names == 0 then
				continue
			end
			c.role = WorkRules.entry(roster, c.names[1]).role
		end
		table.insert(out, c)
	end
	return out
end

function WorkRules.new(): Book
	return { shifts = {} }
end

function WorkRules.held(book: Book, chipId: string): ({ [string]: boolean }, number)
	local names, n = {}, 0
	for _, s in book.shifts do
		if s.chip == chipId then
			n += 1
			if s.name then
				names[s.name] = true
			end
		end
	end
	return names, n
end

function WorkRules.free(book: Book, chip): { [string]: boolean }
	local held = WorkRules.held(book, chip.id)
	local out = {}
	for _, name in chip.names or {} do
		if not held[name] then
			out[name] = true
		end
	end
	return out
end

function WorkRules.state(book: Book, chip, eventOn: boolean?): string
	if chip.events == false and eventOn then
		return "Full"
	end
	if chip.seats then
		local _, n = WorkRules.held(book, chip.id)
		return if n >= chip.seats then "Full" else "Open"
	end
	return if next(WorkRules.free(book, chip)) == nil then "Full" else "Open"
end

function WorkRules.clockIn(book: Book, player: any, chip, name: string?, now: number, at: { number }): (Shift?, string?)
	if book.shifts[player] then
		return nil, "shift"
	end
	if chip.names and not (name and WorkRules.free(book, chip)[name]) then
		return nil, "full"
	end
	if chip.seats then
		local _, n = WorkRules.held(book, chip.id)
		if n >= chip.seats then
			return nil, "full"
		end
	end
	local shift = { chip = chip.id, name = name, role = chip.role, since = now, still = at, movedAt = now, jobAt = now }
	book.shifts[player] = shift
	return shift
end

function WorkRules.clockOut(book: Book, player: any): Shift?
	local shift = book.shifts[player]
	book.shifts[player] = nil
	return shift
end

function WorkRules.moved(shift: Shift, at: { number }, now: number, W)
	local d = 0
	for i = 1, 3 do
		d += (at[i] - shift.still[i]) ^ 2
	end
	if math.sqrt(d) > W.IdleMove then
		shift.still, shift.movedAt = at, now
	end
end

function WorkRules.jobDone(shift: Shift, now: number)
	shift.jobAt = now
end

function WorkRules.idle(shift: Shift, now: number, W): boolean
	return now - math.max(shift.since, shift.movedAt, shift.jobAt) >= W.IdleSeconds
end

function WorkRules.stale(steppedAt: number, now: number, W): boolean
	return now - steppedAt >= W.HoldSeconds
end

-- the roles that work the kitchen's line and pass: Cook and Plate takers but the bars' own, as the house's
local function kitchenRole(role: string, JobRoles, kitchen): boolean
	if role == kitchen.Bar.Role then
		return false
	end
	return (JobRoles.Cook[role] or JobRoles.Plate[role]) == true
end

function WorkRules.zonesOf(entry, JobRoles, kitchen): { [string]: boolean }?
	local bar = entry.role == kitchen.Bar.Role and entry.zones ~= nil
	local kitchenWorker = kitchenRole(entry.role, JobRoles, kitchen)
	-- a waiter (a role that takes orders: the servers) works the queue as the house's servers do
	if not JobRoles.Order[entry.role] and not kitchenWorker and not bar then
		return nil
	end
	local zones = {}
	for _, z in entry.zones or {} do
		zones[z] = true
	end
	if kitchenWorker or entry.runner then
		zones[kitchen.Zone] = true
	end
	return zones
end

function WorkRules.npcCan(roster, heldNames: { [string]: boolean }, kind: string, zone: string, JobRoles,
	kitchen): boolean
	local roles = JobRoles[kind]
	if not roles then
		return false
	end
	for _, e in roster do
		if not heldNames[e.name] and roles[e.role] then
			local zones = WorkRules.zonesOf(e, JobRoles, kitchen)
			if zones and zones[zone] then
				return true
			end
		end
	end
	return false
end

function WorkRules.cover(job, now: number, W, npcCan: boolean): boolean
	return job.staff == nil and not job.waiting and now - job.posted >= W.CoverSeconds and not npcCan
end

function WorkRules.stat(W, verb: string): string?
	local v = W.Verbs[verb]
	return v and v.stat
end

function WorkRules.view(book: Book, chips, player: any, eventOn: boolean?, open: boolean?)
	local list = {}
	for _, chip in chips do
		table.insert(list, { id = chip.id, state = WorkRules.state(book, chip, eventOn) })
	end
	local s = book.shifts[player]
	return { open = open == true, chips = list, shift = if s then { chip = s.chip, since = s.since } else nil }
end

function WorkRules.stalled(roster, heldNames: { [string]: boolean }, kind: string, zone: string, JobRoles,
	kitchen): boolean
	return WorkRules.npcCan(roster, {}, kind, zone, JobRoles, kitchen)
		and not WorkRules.npcCan(roster, heldNames, kind, zone, JobRoles, kitchen)
end

function WorkRules.gap(last: { [string]: number }, key: string, now: number, gap: number): boolean
	local at = last[key]
	if at and now - at < gap then
		return false
	end
	last[key] = now
	return true
end

function WorkRules.clocks(Plan, W, floors, main: string, lower: string)
	local c = W.Clock
	local side = c.Jamb + c.Width / 2
	local m, l = Plan.SVC_DOOR_MAIN, Plan.SVC_DOOR_LOWER
	return {
		{ floor = main, at = { Plan.CORE[1] - c.Depth / 2, m[1] - side, floors[main].z + c.Mount }, face = { -1, 0 } },
		{ floor = lower, at = { l[1] - side, Plan.CORE[4] + c.Depth / 2, floors[lower].z + c.Mount }, face = { 0, 1 } },
	}
end

return WorkRules
