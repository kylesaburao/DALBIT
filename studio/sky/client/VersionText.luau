--!strict
-- The STAFF panel's build version, its pure half (README section 15; brief 39): what the header row shows at its right
-- end from the StringValue ReplicatedStorage.DalbitSky.BuildVersion (SkyNames.Inst.BuildVersion), which Rojo syncs
-- from the director's gitignored studio/sky/client/BuildVersion.txt: one line "<count> <sha8>", the number of commits
-- on main and the first 8 hex characters of the commit. Pure Luau on plain values, no Roblox API, so PanelVersion
-- draws from it and the offline test (studio/sky/tests/versiontext.luau) drives it.
--   VersionText.header(value, word) -> string?
--     value: the StringValue's Value (nil while it is missing); word: the panel's BUILD word (PanelUi.WORDS.Build).
--     word, a space, the count, GAP and the sha8, as written (HudText shows it in capitals). nil when the value is nil,
--     empty or malformed: after trimming the surrounding whitespace it must be exactly two fields, the count all
--     digits and the sha8 exactly SHA_LENGTH hex characters.
--   VersionText.GAP, VersionText.SHA_LENGTH   the gap between the count and the sha8, and the sha8's length
-- ModuleScript at ReplicatedStorage.DalbitSky.VersionText. Mirror of studio/sky/client/VersionText.luau in the project
-- folder.
local VersionText = {}

VersionText.GAP = "  " -- two spaces between the count and the sha8 (the brief's header text), so the two read apart
VersionText.SHA_LENGTH = 8 -- the file's short commit id (git rev-parse --short=8)

local TRIM = "^%s*(.-)%s*$"
local FIELDS = "^(%d+)%s+(%x+)$" -- the count (digits), whitespace, the sha8 (hex); nothing else
local WORD_GAP = " " -- between the BUILD word and the count

function VersionText.header(value: string?, word: string): string?
	if value == nil then
		return nil
	end
	local trimmed = string.match(value, TRIM)
	if trimmed == nil or trimmed == "" then
		return nil
	end
	local count, sha = string.match(trimmed, FIELDS)
	if count == nil or sha == nil or #sha ~= VersionText.SHA_LENGTH then
		return nil
	end
	return word .. WORD_GAP .. count .. VersionText.GAP .. sha
end

return table.freeze(VersionText)
