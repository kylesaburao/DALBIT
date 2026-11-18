--!strict
-- The named teleport's pure rules (brief 70 item 2, PlayKitGo): which keys a teleport may name and where a key lands.
-- Pure Luau, no Roblox API; PlayKitGo reads the place and passes the values in.
--   PlayKitGoRules.keys(panelKeys, landings) -> { string }   the keys a teleport may name: the panel's Teleports in their
--                                  order, then each landing's key not among them, keeping only keys with a landing
--   PlayKitGoRules.resolve(key, landings) -> (Vector3?, string?)   the landing of `key`, or nil and why not (the known keys
--                                  in the message)
--   PlayKitGoRules.rootRise(hipHeight, rootHeight) -> number   how far the character's root stands over a floor point:
--                                  HipHeight and half the root's height (the staff teleport's own rule)
-- Types: Landings { [string]: V } generic over the point type V (a Vector3 in Play, a table offline).
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_sky_go_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitGoRules. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitGoRules.luau.

local PlayKitGoRules = {}

function PlayKitGoRules.keys<V>(panelKeys: { string }, landings: { [string]: V }): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, key in panelKeys do
		if landings[key] ~= nil and not seen[key] then
			seen[key] = true
			table.insert(out, key)
		end
	end
	local extra: { string } = {}
	for key in landings do
		if not seen[key] then
			table.insert(extra, key)
		end
	end
	table.sort(extra)
	for _, key in extra do
		table.insert(out, key)
	end
	return out
end

function PlayKitGoRules.resolve<V>(key: string, landings: { [string]: V }): (V?, string?)
	local spot = landings[key]
	if spot ~= nil then
		return spot, nil
	end
	local known = PlayKitGoRules.keys({}, landings)
	return nil, "no teleport named " .. key .. "; known: " .. table.concat(known, " ")
end

function PlayKitGoRules.rootRise(hipHeight: number, rootHeight: number): number
	return hipHeight + rootHeight / 2
end

return table.freeze(PlayKitGoRules)
