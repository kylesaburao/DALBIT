--!strict
-- The Footsteps client's records, one per character model, kept only while the model is still in the round (README
-- section 14). Pure Luau, no Roblox API: the offline tests (studio/sound/tests/footsteproster.luau) drive it.
-- A strong table, swept each round: Footsteps touches every model it walks over in a round (each player's character
-- and each tagged NPC model), and sweep then drops the record of every model not touched since the last sweep (a
-- character respawned or gone, an NPC destroyed or streamed out). A weak-keyed table can't do this, since a record that
-- holds its own model keeps the key alive.
--   FootstepRoster.new() -> Roster<K, V>
--   FootstepRoster.touch(roster, key) -> V?   -- key's record (nil when it has none), and key kept through the next sweep
--   FootstepRoster.set(roster, key, record)   -- key's record, kept through the next sweep
--   FootstepRoster.sweep(roster) -> number    -- drops every record not touched or set since the last sweep; how many
-- ModuleScript at ReplicatedStorage.DalbitSound.FootstepRoster. Mirror of studio/sound/client/FootstepRoster.luau in
-- the project folder.

export type Roster<K, V> = {
	records: { [K]: V },
	seen: { [K]: boolean },
}

local FootstepRoster = {}

function FootstepRoster.new<K, V>(): Roster<K, V>
	return { records = {}, seen = {} }
end

function FootstepRoster.touch<K, V>(roster: Roster<K, V>, key: K): V?
	roster.seen[key] = true
	return roster.records[key]
end

function FootstepRoster.set<K, V>(roster: Roster<K, V>, key: K, record: V)
	roster.seen[key] = true
	roster.records[key] = record
end

function FootstepRoster.sweep<K, V>(roster: Roster<K, V>): number
	local dropped = 0
	for key in roster.records do
		if roster.seen[key] == nil then
			roster.records[key] = nil
			dropped += 1
		end
	end
	table.clear(roster.seen)
	return dropped
end

return table.freeze(FootstepRoster)
