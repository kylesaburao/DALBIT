--!strict
-- The zone playlists' draw (phase 5d, brief 18 §5 item 9; README section 14): which track plays next. Pure Luau, plain
-- lists and a random source, so the server's Playlists and the offline tests (studio/sound/tests/shuffle.luau) share
-- one rule.
--   Shuffle.bags()                                        -- an empty pair of bags for a zone, kept across its list changes
--   Shuffle.draw(list, party, share, last, bags, random)  -- the next key from `list`, or nil for an empty list
--   Shuffle.after(list, key)                              -- a SKIP's key: the one after `key` in `list`, wrapping
--   Shuffle.played(bags, key)                             -- `key`, played outside the draw, out of its round
-- `list` is the zone's list in force; `party` its Kit.Sound.Party list and `share` its Kit.Sound.PartyShare (nil where
-- the zone has none); `last` the key playing (or just played; nil at the start); `random` returns a number in [0, 1).
-- The list's tracks on `party` are the party tracks, the rest its own. Each kind is drawn from its own bag: a shuffle of
-- that kind's tracks on the list, every one once before any repeats, and a new round never starts with `last`. A bag
-- deals its first key on the list in force and keeps the rest; it deals a new round only when none of its keys is on the
-- list. So a zone's bags carry its rounds across a list change: a party track played in the event mode (the party list
-- alone) isn't drawn again on the normal night until the rest of its round has played, and the reverse. With a
-- share and both kinds on the list (a normal night), a party track never follows a party track, and after an own track
-- the next is a party one with the chance share / (1 - share): a party track is then followed by an own one and an own
-- one by a party one at that chance, so in the long run the party tracks take `share` of the plays (s = (1 - s) p). With
-- party tracks alone on the list (the event mode) it shuffles them; with no share or no party track on the list it
-- shuffles the list. A staff SKIP plays the track after the one playing in the list's own order (the order the STAFF
-- panel shows), wrapping at the end, and from the list's first track when the one playing is off the list or none
-- plays. A SKIP's or pick's key plays outside the draw: Shuffle.played takes it out of its bag's round, so the draw
-- never deals it again straight after, and as `last` it rules the draw after it, so the shuffle carries on from it.
-- ModuleScript at ServerScriptService.DalbitSound.Shuffle. Mirror of studio/sound/Shuffle.luau in the project folder.
local Shuffle = {}

export type Bags = { own: { string }, party: { string } }

function Shuffle.bags(): Bags
	return { own = {}, party = {} }
end

-- the next key from `bag` that is in `pool`; when none is, a shuffle of `pool` (a new round) goes after the bag's other
-- keys (another list's round, kept for when that list is back) and its first is dealt
local function deal(bag: { string }, pool: { string }, last: string?, random: () -> number): string
	for i, key in bag do
		if table.find(pool, key) ~= nil then
			return table.remove(bag, i) :: string
		end
	end
	local first = #bag + 1
	table.move(pool, 1, #pool, first, bag)
	for i = #bag, first + 1, -1 do
		local j = first + math.floor(random() * (i - first + 1))
		bag[i], bag[j] = bag[j], bag[i]
	end
	if #bag > first and bag[first] == last then
		bag[first], bag[#bag] = bag[#bag], bag[first]
	end
	return table.remove(bag, first) :: string
end

function Shuffle.draw(
	list: { string },
	party: { string }?,
	share: number?,
	last: string?,
	bags: Bags,
	random: () -> number
): string?
	if #list == 0 then
		return nil
	end
	local mixing = if share ~= nil then party else nil
	local own, partyOn = {}, {}
	for _, key in list do
		table.insert(if mixing ~= nil and table.find(mixing, key) ~= nil then partyOn else own, key)
	end
	local fromParty
	if #own == 0 then
		fromParty = true
	elseif #partyOn == 0 or (last ~= nil and table.find(mixing :: { string }, last) ~= nil) then
		fromParty = false
	else
		local s = share :: number
		fromParty = random() < s / (1 - s)
	end
	if fromParty then
		return deal(bags.party, partyOn, last, random)
	end
	return deal(bags.own, own, last, random)
end

function Shuffle.after(list: { string }, key: string?): string?
	if #list == 0 then
		return nil
	end
	local i = if key ~= nil then table.find(list, key) else nil
	if i == nil or i == #list then
		return list[1]
	end
	return list[i + 1]
end

-- takes `key` out of each bag's round, so the draw after a track played outside it doesn't deal it straight again
function Shuffle.played(bags: Bags, key: string)
	for _, bag in { bags.own, bags.party } do
		local i = table.find(bag, key)
		if i ~= nil then
			table.remove(bag, i)
		end
	end
end

return Shuffle
