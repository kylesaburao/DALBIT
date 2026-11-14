--!strict
-- MixCrate: the audio assets of a venue's crate, for the preload a player's arrival triggers (brief 61 item 219a). Pure, values
-- passed in; requires nothing.
--   MixCrate.uris(keys, assets, prefix) -> { string }   the content URI (prefix .. id) of each track key that has an asset,
--       in key order, each once; a key with no asset is left out (its Load fails on its own, MixEngine warns there)
-- Tested by tests/mix_crate.luau.
local MixCrate = {}

export type Assets = { [string]: { id: number } }

function MixCrate.uris(keys: { string }, assets: Assets, prefix: string): { string }
	local sorted = table.clone(keys)
	table.sort(sorted)
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, key in sorted do
		local asset = assets[key]
		if asset ~= nil then
			local uri = prefix .. tostring(asset.id)
			if not seen[uri] then
				seen[uri] = true
				table.insert(out, uri)
			end
		end
	end
	return out
end

return table.freeze(MixCrate)
