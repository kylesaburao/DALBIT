--!strict
-- The club life's rules (ClubLife, the club's crowd): the decisions its runtime modules make, as pure functions over
-- plain numbers and tables, so the offline tests (studio/club/tests/clubliferules.luau) drive them. No Roblox API; a
-- floor point is { x, z } (a world point's X and Z), values come from cfg (Kit.ClubLife, passed in, never required).
--
--   ClubLifeRules.freeSpots(spots, isFree, players, near, first, cfg) -> { number }
--       -- the spot indices a dancer may take: free (isFree(i)), with no player (players' floor points) within half a
--       -- SpotSpacing, and, with near (a floor point), from DriftReach[1] to DriftReach[2] from it; without near, the
--       -- free ones of first (a list of indices, or nil) when there are any, else every free one
--   ClubLifeRules.pickLoop(names, current, draw) -> string
--       -- the DJ's next loop: one of names other than current (any when names has one), draw(1, n) choosing
--   ClubLifeRules.wanted(isGuest, guestInBooth, isBenched, eventOn, isEarly) -> Want
--       -- where a trip's body is wanted (ClubLifeNames.Want): the guest's in the booth while its set holds it (guestInBooth),
--       -- else gone; a B2B DJ benched for the guest set gone; else the booth in the event, the lounge while early,
--       -- else gone
--   ClubLifeRules.tripAction(t) -> Action
--       -- a trip's next move (ClubLifeRules.Action), from t: { lounging, want, pos, last, inBooth, busy, lent,
--       -- handover, vestibule } (lounging: on a lounge spot; pos and last: its place on its route and the route's
--       -- end; inBooth: in the booth's DJs; busy: at the deck or walking; lent: the guest's lent body; handover and
--       -- vestibule: the route's hand-over point and vestibule indices)
--   ClubLifeRules.inward(want, pos, vestibule) -> boolean -- a trip's leg heads in (to the booth, or the lounge's
--                                                          -- vestibule) rather than out
--   ClubLifeRules.heldSides(slots, pending) -> { [number]: boolean }
--       -- the waiting spots' sides held: each numeric slot of slots (the booth's DJs'), and each side of pending (the
--       -- booth-bound trips not yet in it)
--   ClubLifeRules.nextHandoverAt(times, pos, now) -> number?
--       -- the server time of the first handover in times (seconds into the track) after pos, nil when none is left
--   ClubLifeRules.scheduleBase(primary, passed, n) -> number
--       -- the B2B schedule's base: the DJ index passed handovers before primary, round n DJs
--   ClubLifeRules.otherPlayer(players, onAir) -> string -- the player not on air (players: the two DjPlayers)
--   ClubLifeRules.freeSide(players, onAir) -> number   -- the waiting spot's side by the free player: 2 when the first
--                                                       -- player is on air, else 1
--   ClubLifeRules.throughDoor(from, to, vestibule) -> boolean
--       -- whether a trip's leg between those route points goes through the club's door: the one between the vestibule and
--       -- the point before it (the door's outside), either way
--   ClubLifeRules.firstTime(book, reason) -> boolean   -- true (and booked) the first time reason comes: a warning
--                                                      -- said once, for one that would repeat every tick
--   ClubLifeRules.Action.<a>  -- tripAction's answers: Lounge, LeaveLounge, Booth, Hold, GiveBack, Exit, TryLounge, Leg
--   ClubLifeRules.Slot        -- a DJ's slot: a waiting spot's side (a number) or the deck's (a string)
-- Mirror of studio/club/ClubLifeRules.luau in the project folder.
local Names = require("./ClubLifeNames")

local ClubLifeRules = {}

export type Point = { x: number, z: number }
export type Want = string
export type Action = string
-- a waiting spot's side (a number) or another slot (the deck's, Kit.ClubLife.Client.DjDeck)
export type Slot = number | string
-- Kit.ClubLife's values freeSpots reads
export type SpotCfg = { SpotSpacing: number, DriftReach: { number } }
export type TripState = {
	lounging: boolean,
	want: Want,
	pos: number,
	last: number,
	inBooth: boolean,
	busy: boolean,
	lent: boolean,
	handover: number,
	vestibule: number,
}

local WANT = Names.Want

ClubLifeRules.Action = table.freeze({
	Lounge = "Lounge",
	LeaveLounge = "LeaveLounge",
	Booth = "Booth",
	Hold = "Hold",
	GiveBack = "GiveBack",
	Exit = "Exit",
	TryLounge = "TryLounge",
	Leg = "Leg",
})
local ACTION = ClubLifeRules.Action

local function apart(a: Point, b: Point): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

local function clearOfPlayers(p: Point, players: { Point }, room: number): boolean
	for _, r in players do
		if apart(r, p) < room then
			return false
		end
	end
	return true
end

function ClubLifeRules.freeSpots(
	spots: { Point },
	isFree: (number) -> boolean,
	players: { Point },
	near: Point?,
	first: { number }?,
	cfg: SpotCfg
): { number }
	local free, firsts = {}, {}
	local room = cfg.SpotSpacing / 2
	for i, p in spots do
		local inReach = true
		if near ~= nil then
			local d = apart(p, near)
			inReach = d >= cfg.DriftReach[1] and d <= cfg.DriftReach[2]
		end
		if isFree(i) and inReach and clearOfPlayers(p, players, room) then
			table.insert(free, i)
			if near == nil and first ~= nil and table.find(first, i) ~= nil then
				table.insert(firsts, i)
			end
		end
	end
	return if #firsts > 0 then firsts else free
end

function ClubLifeRules.pickLoop(names: { string }, current: string?, draw: (number, number) -> number): string
	local choices = {}
	for _, n in names do
		if n ~= current or #names == 1 then
			table.insert(choices, n)
		end
	end
	return choices[draw(1, #choices)]
end

function ClubLifeRules.wanted(
	isGuest: boolean,
	guestInBooth: boolean,
	isBenched: boolean,
	eventOn: boolean,
	isEarly: boolean
): Want
	if isGuest then
		return if guestInBooth then WANT.Booth else WANT.Gone
	elseif isBenched then
		return WANT.Gone
	end
	return if eventOn then WANT.Booth elseif isEarly then WANT.Lounge else WANT.Gone
end

function ClubLifeRules.tripAction(t: TripState): Action
	if t.lounging then
		return if t.want == WANT.Lounge then ACTION.Lounge else ACTION.LeaveLounge
	elseif t.want == WANT.Booth and t.pos == t.last then
		return ACTION.Booth
	elseif t.inBooth and t.busy then
		return ACTION.Hold
	elseif t.want == WANT.Gone and t.lent and t.pos <= t.handover then
		return ACTION.GiveBack
	elseif t.want == WANT.Gone and t.pos == 1 then
		return ACTION.Exit
	elseif t.want == WANT.Lounge and t.pos == t.vestibule then
		return ACTION.TryLounge
	end
	return ACTION.Leg
end

function ClubLifeRules.inward(want: Want, pos: number, vestibule: number): boolean
	return want == WANT.Booth or (want == WANT.Lounge and pos < vestibule)
end

function ClubLifeRules.throughDoor(from: number, to: number, vestibule: number): boolean
	return math.max(from, to) == vestibule and math.min(from, to) == vestibule - 1
end

function ClubLifeRules.heldSides(slots: { Slot }, pending: { number }): { [number]: boolean }
	local held = {}
	for _, slot in slots do
		if type(slot) == "number" then
			held[slot] = true
		end
	end
	for _, side in pending do
		held[side] = true
	end
	return held
end

function ClubLifeRules.nextHandoverAt(times: { number }, pos: number, now: number): number?
	for _, t in times do
		if t > pos then
			return now - pos + t
		end
	end
	return nil
end

function ClubLifeRules.scheduleBase(primary: number, passed: number, n: number): number
	return (primary - 1 - passed) % n + 1
end

function ClubLifeRules.otherPlayer(players: { string }, onAir: string): string
	return if onAir == players[1] then players[2] else players[1]
end

function ClubLifeRules.freeSide(players: { string }, onAir: string): number
	return if onAir == players[1] then 2 else 1
end

function ClubLifeRules.firstTime(book: { [string]: boolean }, reason: string): boolean
	if book[reason] ~= nil then
		return false
	end
	book[reason] = true
	return true
end

return table.freeze(ClubLifeRules)
