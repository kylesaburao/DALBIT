--!strict
-- Who of a venue's hype DJs is on stage at a play of the show, and who swaps at each change (brief 46 item 25: "They swap
-- out by taking the elevator or walking the staircase"; the stairs alone). Pure Luau, plain numbers, so VenueDjs runs it
-- and the offline test (studio/club/tests/djroster.luau) drives it. No state: every answer is a function of the play's
-- number, so a server that starts at a play finds the same DJs a server that played up to it has.
--
-- A venue has `hype` hype DJs (cast indices 2..hype + 1; cast index 1, the headliner, never swaps) and `onHype` of them on
-- stage. Plays run 1, 2, 3...; the show's queue numbers its entries q = 0, 1, 2... and entry q is hype DJ q % hype. At play
-- t the entries t - 1 .. t - 1 + onHype - 1 are on stage and the rest of one lap of the queue wait: each change takes off
-- the entry on longest (t - 2, going into play t) and brings up the one off longest (t - 2 + onHype).
-- An entry on stage holds slot q % onHype (slot j is the counter DjRotation.assign gives its seats[1 + j], which never
-- move), so the DJ coming up takes the slot of the DJ going. An entry waiting holds spot q % (hype - onHype), so the DJ
-- going down takes the spot of the DJ who came up.
--
--   DjRoster.swaps(hype, onHype) -> boolean          -- whether anyone can swap: 1 <= onHype < hype
--   DjRoster.at(track, hype, onHype) -> Roster       -- play track's stage and waiters, in queue order
--   DjRoster.change(track, hype, onHype) -> Change   -- the swap going into play track (at least 2)
--   DjRoster.pickMove(names, used, current, unit) -> string?
--       -- a DJ's move among names: current when no one on stage uses it, else the one unit (in [0, 1)) picks among the
--       -- names free of used, among all names when none is free; nil with no names
-- ModuleScript at ServerScriptService.DalbitClub.DjRoster. Mirror of studio/club/DjRoster.luau in the project folder.
local DjRoster = {}

local HEADLINER = 1 -- cast index 1; a hype DJ's cast index is its place in the hype list plus this

-- a DJ on stage: its cast index and slot (1..onHype)
export type Seat = { cast: number, slot: number }
-- a DJ waiting: its cast index and spot (1..hype - onHype)
export type Waiter = { cast: number, spot: number }
export type Roster = { track: number, on: { Seat }, off: { Waiter } }
-- the swap into a play: the DJ going down and the DJ coming up (cast indices), the slot the one takes from the other and
-- the spot the other takes from the one
export type Change = { track: number, going: number, coming: number, slot: number, spot: number }

local function castOf(q: number, hype: number): number
	return HEADLINER + q % hype + 1
end

function DjRoster.swaps(hype: number, onHype: number): boolean
	return onHype >= 1 and onHype < hype
end

function DjRoster.at(track: number, hype: number, onHype: number): Roster
	local on: { Seat } = {}
	local off: { Waiter } = {}
	local first = track - 1
	for q = first, first + onHype - 1 do
		table.insert(on, { cast = castOf(q, hype), slot = q % onHype + 1 })
	end
	for q = first + onHype, first + hype - 1 do
		table.insert(off, { cast = castOf(q, hype), spot = q % (hype - onHype) + 1 })
	end
	return { track = track, on = on, off = off }
end

function DjRoster.change(track: number, hype: number, onHype: number): Change
	local going = track - 2
	local coming = going + onHype
	return {
		track = track,
		going = castOf(going, hype),
		coming = castOf(coming, hype),
		slot = going % onHype + 1,
		spot = coming % (hype - onHype) + 1,
	}
end

function DjRoster.pickMove(names: { string }, used: { [string]: boolean }, current: string?, unit: number): string?
	if current ~= nil and not used[current] then
		return current
	end
	local free: { string } = {}
	for _, name in names do
		if not used[name] then
			table.insert(free, name)
		end
	end
	local from = if #free > 0 then free else names
	if #from == 0 then
		return nil
	end
	return from[math.clamp(math.floor(unit * #from) + 1, 1, #from)]
end

return table.freeze(DjRoster)
