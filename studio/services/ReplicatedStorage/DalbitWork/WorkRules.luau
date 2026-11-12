--!strict
-- The shift rules (6c-design.md decisions 1-7): which WORK chips the house has and whether each is OPEN or FULL, the
-- shift book (who works which chip as which roster entry), the idle clock-out, the hold and cover timers and a job's
-- stat. Pure Luau on plain values, no game access; its only requires are WorkNames and WorkConfig (types only), so the
-- offline tests drive it
-- (studio/services/ReplicatedStorage/DalbitWork/tests/work.luau). ModuleScript at ReplicatedStorage.DalbitWork.WorkRules.
--
-- The config values passed in are WorkConfig's (Chips, Verbs, IdleSeconds, IdleMove, HoldSeconds, CoverSeconds,
-- Clock); roster is Kit.Npc.Staff, JobRoles is Kit.Npc.JobRoles, kitchen is Kit.Food.Kitchen (its Zone, and Bar.Role the
-- bartender's role). A shift is { chip (its id), name (the roster entry stood in for), role (the roster role the
-- profile counts), since, still (the plan point last counted still, a { x, y, z }), movedAt, jobAt, seat (booked as a DJ
-- seat: DeckHooks' seat, not the WORK panel), apart (a DJ seat of a venue whose DJs never step the chip's NPC aside) }.
--
--   WorkRules.chips(config, roster)       -- the chips the house has, in config.Chips' order: a copy of each with `names`
--                                         -- cut to the roster's (a chip with none is left out, its id listed in the
--                                         -- second result for the caller to warn of) and `role` its first entry's role; a
--                                         -- seat chip (chip.seat) stays whole, its names = { its id } and its role given
--   WorkRules.entry(roster, name)         -- the roster entry by name, or nil
--   WorkRules.new()                       -- an empty book { shifts = { [player] = shift }, closed = { [chipId] = true } }
--                                         -- (closed: a seat chip the club says may not be taken: FULL)
--   WorkRules.held(book, chipId)          -- { [name] = true } of the chip's entries held, and the count of its shifts
--   WorkRules.state(book, chip)           -- WorkNames.State.Line for a line chip (chip.line: the DJ line is the only way
--                                         -- onto it, from server start), else Open or Full (Full too while book.closed
--                                         -- has the chip)
--   WorkRules.seat(book, player, chip, name, now, at, apart) -> shift?, reason? -- a DJ seat booked under name (a
--                                         -- roster name the house freed, or a WorkNames.SeatName no NPC stands behind):
--                                         -- WorkNames.Refusal.Shift (already on one), Full (that name held) or Role;
--                                         -- the shift carries seat = true, and apart = true when apart is (a seat of a
--                                         -- venue whose DJs book beside the chip's NPC DJ and never step it aside)
--   WorkRules.heir(book, chip, ended) -> player?   who takes over the NPC an ended shift stepped aside: a DJ seat on the
--                                         -- same chip booked under no roster name and not apart, when the ended shift
--                                         -- held one; else nil (the NPC goes back), so the NPC DJ stays off while players
--                                         -- hold its booth, and a seat apart (another venue's) never holds the NPC's name
--   WorkRules.free(book, chip)            -- { [name] = true } of the chip's entries not held (what StaffBus may retire)
--   WorkRules.clockIn(book, player, chip, name, now, at) -> shift?, reason? -- WorkNames.Refusal.Shift (already on one)
--                                         -- or Full
--   WorkRules.clockOut(book, player)      -- the shift ended, or nil
--   WorkRules.moved(shift, at, now, config) -- counts a move past config.IdleMove from the still point
--   WorkRules.jobDone(shift, now)         -- a job finished now
--   WorkRules.idle(shift, now, config)    -- true once config.IdleSeconds have passed with no job and no move
--   WorkRules.stale(steppedAt, now, config) -- a held job not stepped on for config.HoldSeconds: give it back
--   WorkRules.zonesOf(entry, JobRoles, kitchen) -- the zones an entry works ({ [zone] = true }), as the house builds
--                                         -- an NPC's: its roster zones, plus the kitchen's for a kitchen role or a
--                                         -- runner; nil for an entry that works no queue (a posted worker: not a
--                                         -- waiter, a kitchen role or a bartender with a lane)
--   WorkRules.npcCan(roster, heldNames, kind, zone, JobRoles, kitchen) -- whether some entry not held by a player
--                                         -- may take a job of kind in zone
--   WorkRules.cover(job, now, config, npcCan) -- an open job the house finishes itself: open CoverSeconds and no NPC can
--   WorkRules.stat(config, verb)          -- the profile stat a finished job of verb counts, or nil
--   WorkRules.view(book, chips, player, open) -- the WORK panel's part of the player's State: { open, chips =
--                                         -- { { id, state } }, shift = { chip, since } or nil }
--   WorkRules.stalled(roster, heldNames, kind, zone, JobRoles, kitchen) -- a job only players' entries could take:
--                                         -- some roster entry may take it, but none that is not held (the cover's
--                                         -- condition, so a job no entry ever takes is never the cover's)
--   WorkRules.gap(last, key, now, gap)    -- whether a request under key may run now (none under that key within gap
--                                         -- seconds before); marks it in last ({ [key] = time }) when it may
--   WorkRules.clocks(plan, config, floors, main, lower) -- the two time clocks' places in plan terms: { { floor, at =
--                                         -- { x, y, z } (the clock's centre), face = { x, y } (the way its dial faces)
--                                         -- } }: on the core's west face south of the main service door, and on its
--                                         -- north face west of the lower one, each a Jamb from the door's edge, Mount
--                                         -- over its floor (floors: Kit.Lifts.Floors, their z), half its Depth off
--                                         -- the wall
-- Types: Shift, Book, RosterEntry, Chip, Roster, JobRoles, Kitchen, Job, Clock.
local WorkConfig = require("./WorkConfig")
local WorkNames = require("./WorkNames")

local State, Refusal = WorkNames.State, WorkNames.Refusal

local WorkRules = {}

export type Shift = {
	chip: string,
	name: string,
	role: string,
	since: number,
	still: { number },
	movedAt: number,
	jobAt: number,
	seat: boolean?,
	apart: boolean?,
}
export type Book = { shifts: { [any]: Shift }, closed: { [string]: boolean } }
export type RosterEntry = { name: string, role: string, zones: { string }?, runner: boolean? }
export type Roster = { RosterEntry }
export type Chip = WorkConfig.Chip
export type JobRoles = { [string]: { [string]: boolean } }
export type Kitchen = { Zone: string, Bar: { Role: string } }
export type Job = { staff: unknown?, waiting: boolean?, posted: number }
export type Clock = WorkConfig.Clock
export type Floors = { [string]: { z: number } }
export type Plan = { CORE: { number }, SVC_DOOR_MAIN: { number }, SVC_DOOR_LOWER: { number } }
export type ClockPlace = { floor: string, at: { number }, face: { number } }
export type PanelChip = { id: string, state: string, lock: string? }
export type PanelView = { open: boolean, chips: { PanelChip }, shift: { chip: string, since: number }? }

function WorkRules.entry(roster: Roster, name: string): RosterEntry?
	for _, e in roster do
		if e.name == name then
			return e
		end
	end
	return nil
end

function WorkRules.chips(config: { Chips: { Chip } }, roster: Roster): ({ Chip }, { string })
	local out, left = {}, {}
	for _, chip in config.Chips do
		local c = table.clone(chip)
		if chip.seat == true then
			-- a seat chip's one seat is named by its id, not a roster entry
			c.names = { chip.id }
			table.insert(out, c)
			continue
		end
		c.names = {}
		for _, e in roster do
			if table.find(chip.names, e.name) ~= nil then
				table.insert(c.names, e.name)
			end
		end
		local first = WorkRules.entry(roster, c.names[1] or "")
		if first == nil then
			table.insert(left, chip.id)
			continue
		end
		c.role = first.role
		table.insert(out, c)
	end
	return out, left
end

function WorkRules.new(): Book
	return { shifts = {}, closed = {} }
end

function WorkRules.held(book: Book, chipId: string): ({ [string]: boolean }, number)
	local names, n = {}, 0
	for _, s in book.shifts do
		if s.chip == chipId then
			n += 1
			names[s.name] = true
		end
	end
	return names, n
end

function WorkRules.free(book: Book, chip: Chip): { [string]: boolean }
	local held = WorkRules.held(book, chip.id)
	local out = {}
	for _, name in chip.names do
		if held[name] ~= true then
			out[name] = true
		end
	end
	return out
end

function WorkRules.state(book: Book, chip: Chip): string
	if chip.line == true then
		return State.Line
	end
	if book.closed[chip.id] == true or next(WorkRules.free(book, chip)) == nil then
		return State.Full
	end
	return State.Open
end

function WorkRules.clockIn(
	book: Book,
	player: any,
	chip: Chip,
	name: string,
	now: number,
	at: { number }
): (Shift?, string?)
	if book.shifts[player] ~= nil then
		return nil, Refusal.Shift
	end
	if WorkRules.free(book, chip)[name] ~= true then
		return nil, Refusal.Full
	end
	local role = chip.role
	if role == nil then
		return nil, Refusal.Role
	end
	local shift = { chip = chip.id, name = name, role = role, since = now, still = at, movedAt = now, jobAt = now }
	book.shifts[player] = shift
	return shift
end

function WorkRules.seat(
	book: Book,
	player: any,
	chip: Chip,
	name: string,
	now: number,
	at: { number },
	apart: boolean
): (Shift?, string?)
	if book.shifts[player] ~= nil then
		return nil, Refusal.Shift
	end
	local held = WorkRules.held(book, chip.id)
	if held[name] == true then
		return nil, Refusal.Full
	end
	local role = chip.role
	if role == nil then
		return nil, Refusal.Role
	end
	local shift: Shift =
		{ chip = chip.id, name = name, role = role, since = now, still = at, movedAt = now, jobAt = now, seat = true }
	if apart then
		shift.apart = true
	end
	book.shifts[player] = shift
	return shift
end

function WorkRules.heir(book: Book, chip: Chip, ended: Shift): any?
	if table.find(chip.names, ended.name) == nil then
		return nil
	end
	for player, s in book.shifts do
		if s.chip == chip.id and s.seat == true and s.apart ~= true and table.find(chip.names, s.name) == nil then
			return player
		end
	end
	return nil
end

function WorkRules.clockOut(book: Book, player: any): Shift?
	local shift = book.shifts[player]
	book.shifts[player] = nil
	return shift
end

function WorkRules.moved(shift: Shift, at: { number }, now: number, config: { IdleMove: number })
	local d = 0
	for i = 1, 3 do
		d += (at[i] - shift.still[i]) ^ 2
	end
	if math.sqrt(d) > config.IdleMove then
		shift.still, shift.movedAt = at, now
	end
end

function WorkRules.jobDone(shift: Shift, now: number)
	shift.jobAt = now
end

function WorkRules.idle(shift: Shift, now: number, config: { IdleSeconds: number }): boolean
	return now - math.max(shift.since, shift.movedAt, shift.jobAt) >= config.IdleSeconds
end

function WorkRules.stale(steppedAt: number, now: number, config: { HoldSeconds: number }): boolean
	return now - steppedAt >= config.HoldSeconds
end

-- the roles that work the kitchen's line and pass: Cook and Plate takers but the bars' own, as the house's
local function kitchenRole(role: string, jobRoles: JobRoles, kitchen: Kitchen): boolean
	if role == kitchen.Bar.Role then
		return false
	end
	return jobRoles[WorkNames.Kind.Cook][role] == true or jobRoles[WorkNames.Kind.Plate][role] == true
end

function WorkRules.zonesOf(entry: RosterEntry, jobRoles: JobRoles, kitchen: Kitchen): { [string]: boolean }?
	local bar = entry.role == kitchen.Bar.Role and entry.zones ~= nil
	local kitchenWorker = kitchenRole(entry.role, jobRoles, kitchen)
	-- a waiter (a role that takes orders: the servers) works the queue as the house's servers do
	if jobRoles[WorkNames.Kind.Order][entry.role] ~= true and not kitchenWorker and not bar then
		return nil
	end
	local zones: { [string]: boolean } = {}
	local own: { string } = entry.zones or {}
	for _, z in own do
		zones[z] = true
	end
	if kitchenWorker or entry.runner == true then
		zones[kitchen.Zone] = true
	end
	return zones
end

function WorkRules.npcCan(
	roster: Roster,
	heldNames: { [string]: boolean },
	kind: string,
	zone: string,
	jobRoles: JobRoles,
	kitchen: Kitchen
): boolean
	local roles = assert(jobRoles[kind], "WorkRules: no job kind in Kit.Npc.JobRoles")
	for _, e in roster do
		if heldNames[e.name] ~= true and roles[e.role] == true then
			local zones = WorkRules.zonesOf(e, jobRoles, kitchen)
			if zones ~= nil and zones[zone] == true then
				return true
			end
		end
	end
	return false
end

function WorkRules.cover(job: Job, now: number, config: { CoverSeconds: number }, npcCan: boolean): boolean
	return job.staff == nil and job.waiting ~= true and now - job.posted >= config.CoverSeconds and not npcCan
end

function WorkRules.stat(config: { Verbs: { [string]: WorkConfig.VerbEntry } }, verb: string): string?
	local v = config.Verbs[verb]
	if v == nil then
		return nil
	end
	return v.stat
end

function WorkRules.view(book: Book, chips: { Chip }, player: any, open: boolean?): PanelView
	local list = {}
	for _, chip in chips do
		table.insert(list, { id = chip.id, state = WorkRules.state(book, chip) })
	end
	local s = book.shifts[player]
	return {
		open = open == true,
		chips = list,
		shift = if s ~= nil then { chip = s.chip, since = s.since } else nil,
	}
end

function WorkRules.stalled(
	roster: Roster,
	heldNames: { [string]: boolean },
	kind: string,
	zone: string,
	jobRoles: JobRoles,
	kitchen: Kitchen
): boolean
	return WorkRules.npcCan(roster, {}, kind, zone, jobRoles, kitchen)
		and not WorkRules.npcCan(roster, heldNames, kind, zone, jobRoles, kitchen)
end

function WorkRules.gap(last: { [string]: number }, key: string, now: number, gap: number): boolean
	local at = last[key]
	if at ~= nil and now - at < gap then
		return false
	end
	last[key] = now
	return true
end

function WorkRules.clocks(
	plan: Plan,
	config: { Clock: Clock },
	floors: Floors,
	main: string,
	lower: string
): { ClockPlace }
	local c = config.Clock
	local side = c.Jamb + c.Width / 2
	local m, l = plan.SVC_DOOR_MAIN, plan.SVC_DOOR_LOWER
	return {
		{ floor = main, at = { plan.CORE[1] - c.Depth / 2, m[1] - side, floors[main].z + c.Mount }, face = { -1, 0 } },
		{ floor = lower, at = { l[1] - side, plan.CORE[4] + c.Depth / 2, floors[lower].z + c.Mount }, face = { 0, 1 } },
	}
end

return WorkRules
