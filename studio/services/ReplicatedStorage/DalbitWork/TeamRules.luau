--!strict
-- TeamRules: the TEAM bonus's chain book (brief 61 item 43), pure Luau on plain values with no Roblox API, so the offline
-- tests drive it (tests/team.luau). A chain is the hands one order passes through: a player cook, then a player pass, then a
-- player server or runner, then a player diner; a bartender then a diner. Each player's hand on a ticket is noted
-- (`touch`); when the ticket's tray is delivered the chain settles (`settle`): every distinct player in it is paid when at
-- least MinPlayers distinct players are, each ticket once, each player at most once each Gap seconds. A carrier who is the
-- diner is one player, so delivering to their own seat counts for nothing more. The values are Kit.Profile.Team's.
--
--   TeamRules.new(cfg) -> Book   cfg: { MinPlayers, Gap, KeepSeconds }; one book for one server, its tables its own
--   book.touch(ticket, userId, now)   the player's hand on the ticket (an order's id) at `now`; chains older than
--                                 KeepSeconds are dropped here, so a ticket that is never delivered costs nothing for long
--   book.settle(ticket, diner, now) -> { number }   the chain's players to pay now, in the order they touched (the diner last,
--                                 when a player), and the ticket forgotten: none when fewer than MinPlayers distinct players
--                                 are in it, and a player paid within Gap seconds is left out (the chain still counts them).
--                                 Settling pays nothing by itself: the Gap starts at `paid`
--   book.paid(userId, now)        the player's pay landed at `now`: starts their Gap; entries older than Gap are dropped here
--   book.leave(userId)            the player left: their Gap entry is dropped
--   book.size() -> number         the tickets held, for the tests
-- Types: Config, Book. Offline test: tests/team.luau.
-- ModuleScript at ReplicatedStorage.DalbitWork.TeamRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitWork/TeamRules.luau.
local TeamRules = {}

export type Config = { MinPlayers: number, Gap: number, KeepSeconds: number }
export type Book = {
	touch: (ticket: number, userId: number, now: number) -> (),
	settle: (ticket: number, diner: number?, now: number) -> { number },
	paid: (userId: number, now: number) -> (),
	leave: (userId: number) -> (),
	size: () -> number,
}

type Chain = { players: { number }, seen: { [number]: boolean }, at: number }

function TeamRules.new(cfg: Config): Book
	local chains: { [number]: Chain } = {}
	local paidAt: { [number]: number } = {}
	local held = 0
	local book = {} :: Book

	local function forget(ticket: number)
		if chains[ticket] ~= nil then
			chains[ticket] = nil
			held -= 1
		end
	end

	function book.touch(ticket: number, userId: number, now: number)
		for id, chain in chains do
			if now - chain.at > cfg.KeepSeconds then
				forget(id)
			end
		end
		local chain = chains[ticket]
		if chain == nil then
			chain = { players = {}, seen = {}, at = now }
			chains[ticket] = chain
			held += 1
		end
		if chain.seen[userId] ~= true then
			chain.seen[userId] = true
			table.insert(chain.players, userId)
		end
		chain.at = now
	end

	function book.settle(ticket: number, diner: number?, now: number): { number }
		local chain = chains[ticket]
		forget(ticket)
		local players: { number } = if chain ~= nil then table.clone(chain.players) else {}
		if diner ~= nil and (chain == nil or chain.seen[diner] ~= true) then
			table.insert(players, diner)
		end
		local out: { number } = {}
		if #players < cfg.MinPlayers then
			return out
		end
		for _, userId in players do
			local last = paidAt[userId]
			if last == nil or now - last >= cfg.Gap then
				table.insert(out, userId)
			end
		end
		return out
	end

	function book.paid(userId: number, now: number)
		for id, at in paidAt do
			if now - at >= cfg.Gap then
				paidAt[id] = nil
			end
		end
		paidAt[userId] = now
	end

	function book.leave(userId: number)
		paidAt[userId] = nil
	end

	function book.size(): number
		return held
	end

	return table.freeze(book)
end

return table.freeze(TeamRules)
