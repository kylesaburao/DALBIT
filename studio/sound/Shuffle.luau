-- The zone playlists' draw (phase 5d, brief 18 §5 item 9; README section 14): which track plays next. Pure Luau, plain
-- lists and a random source, so the server's Playlists and the offline tests (studio/sound/tests/shuffle.luau) share
-- one rule.
--   Shuffle.bags()                                        -- an empty pair of bags for a zone (new on each list change)
--   Shuffle.draw(list, party, share, last, bags, random)  -- the next key from `list`, or nil for an empty list
-- `list` is the zone's list in force; `party` its Kit.Sound.Party list and `share` its Kit.Sound.PartyShare (nil where
-- the zone has none); `last` the key playing (or just played; nil at the start); `random` returns a number in [0, 1).
-- The list's tracks on `party` are the party tracks, the rest its own. Each kind is drawn from its own bag: a shuffle of
-- that kind's tracks on the list, every one once before any repeats, and a new round never starts with `last`. With a
-- share and both kinds on the list (a normal night), a party track never follows a party track, and after an own track
-- the next is a party one with the chance share / (1 - share): a party track is then followed by an own one and an own
-- one by a party one at that chance, so in the long run the party tracks take `share` of the plays (s = (1 - s) p). With
-- party tracks alone on the list (the event mode) it shuffles them; with no share or no party track on the list it
-- shuffles the list. A staff pick plays its key outside the draw; as `last` it rules the draw after it.
-- ModuleScript at ServerScriptService.DalbitSound.Shuffle. Mirror of studio/sound/Shuffle.luau in the project folder.
local Shuffle = {}

export type Bags = { own: { string }, party: { string } }

function Shuffle.bags(): Bags
	return { own = {}, party = {} }
end

-- the next key from `bag`, refilled with a shuffle of `pool` when empty
local function deal(bag: { string }, pool: { string }, last: string?, random: () -> number): string
	if #bag == 0 then
		table.move(pool, 1, #pool, 1, bag)
		for i = #bag, 2, -1 do
			local j = math.floor(random() * i) + 1
			bag[i], bag[j] = bag[j], bag[i]
		end
		if #bag > 1 and bag[1] == last then
			bag[1], bag[#bag] = bag[#bag], bag[1]
		end
	end
	return table.remove(bag, 1) :: string
end

function Shuffle.draw(list: { string }, party: { string }?, share: number?, last: string?, bags: Bags,
	random: () -> number): string?
	if #list == 0 then
		return nil
	end
	local mixing = if share then party else nil
	local own, partyOn = {}, {}
	for _, key in list do
		table.insert(if mixing and table.find(mixing, key) then partyOn else own, key)
	end
	local fromParty
	if #own == 0 then
		fromParty = true
	elseif #partyOn == 0 then
		fromParty = false
	elseif last and table.find(mixing :: { string }, last) then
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

return Shuffle
