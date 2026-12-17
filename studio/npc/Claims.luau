--!strict
-- Who holds what (phase 6a): the one registry of the places NPCs reserve, shared by every NPC script on the server
-- (ClubLife's dancers and the house's customers and staff), so two NPCs never head for the same seat or pit spot.
-- A ModuleScript is required once per server, so every script that requires it sees the same table. Pure Luau: no
-- Roblox API, so it runs in the offline tests.
--
-- A key is anything that names one place: a Seat instance, or a string such as "Pit:12" for a pit spot. An owner is
-- the NPC's record (any table). A player sitting on a seat is not a claim: callers check Seat.Occupant themselves.
-- SeatPrompts (sit on any seat, phase 5q) reads it: a seat any owner holds shows no "Sit" prompt, and writes it: a
-- player's bench slide is a claim (the humanoid is the owner) on the target seat and every seat on the way, for the
-- slide's duration.
--
--   Claims.claim(key, owner)   -- true when owner now holds key (it was free or already owner's); false when another
--                              -- owner holds it
--   Claims.release(key, owner) -- frees key if owner holds it (owner nil frees it whoever holds it)
--   Claims.releaseAll(owner, successors?) -- transfer listed keys and free the rest before notifying watchers
--   Claims.owner(key)          -- the owner holding key, or nil
--   Claims.isFree(key)         -- true when nobody holds key
--   Claims.held(owner)         -- the keys owner holds, in no order
--   Claims.reset()             -- frees everything (tests; a script restart)
--   Claims.watch(fn)           -- calls fn(key) after each change to key's holder (a claim by a new owner, a release,
--                              -- releaseAll and reset for each key they free), so a reader needs no polling; returns a
--                              -- function that stops watching. A claim its owner already holds changes nothing
-- Mirror of studio/npc/Claims.luau in the project folder.
local Claims = {}

local holders: { [any]: any } = {}
local watchers: { (any) -> () } = {}

local function changed(keys: { any })
	for _, key in keys do
		for _, fn in table.clone(watchers) do
			fn(key)
		end
	end
end

function Claims.watch(fn: (any) -> ()): () -> ()
	table.insert(watchers, fn)
	return function()
		local i = table.find(watchers, fn)
		if i then
			table.remove(watchers, i)
		end
	end
end

function Claims.claim(key: any, owner: any): boolean
	assert(key ~= nil and owner ~= nil, "Claims.claim needs a key and an owner")
	local current = holders[key]
	if current ~= nil and current ~= owner then
		return false
	end
	if current ~= owner then
		holders[key] = owner
		changed({ key })
	end
	return true
end

function Claims.release(key: any, owner: any?)
	if key ~= nil and holders[key] ~= nil and (owner == nil or holders[key] == owner) then
		holders[key] = nil
		changed({ key })
	end
end

function Claims.releaseAll(owner: any, successors: { [any]: any }?)
	local freed = {}
	for key, current in holders do
		if current == owner then
			holders[key] = if successors ~= nil then successors[key] else nil
			table.insert(freed, key)
		end
	end
	changed(freed)
end

function Claims.owner(key: any): any?
	return holders[key]
end

function Claims.isFree(key: any): boolean
	return holders[key] == nil
end

function Claims.held(owner: any): { any }
	local out = {}
	for key, current in holders do
		if current == owner then
			table.insert(out, key)
		end
	end
	return out
end

function Claims.reset()
	local freed = {}
	for key in holders do
		table.insert(freed, key)
	end
	table.clear(holders)
	changed(freed)
end

return Claims
