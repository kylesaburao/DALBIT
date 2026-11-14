--!strict
-- The glyphs of the edge discs whose clients live apart and must never read as one another (brief 61 item 198, the
-- user: "Own icon"): the player DJ's DECKS disc (MixPanel's edge disc and the tab layout's DECKS button, MixPanelMake)
-- and the DANCE disc (DanceHudView). Pure Luau, no Roblox API: each is a HudIconShapes.Name glyph, so the offline test
-- (studio/player/tests/hud_icons.luau) holds them apart.
--   EdgeIcons.Decks   the DECKS disc's glyph: deck, a turntable seen from above
--   EdgeIcons.Dance   the DANCE disc's glyph: note
-- Frozen. ModuleScript at ReplicatedStorage.DalbitPlayer.EdgeIcons. Mirror of studio/player/client/EdgeIcons.luau in
-- the project folder.
local HudIconShapes = require("./HudIconShapes")

local Name = HudIconShapes.Name

return table.freeze({
	Decks = Name.deck,
	Dance = Name.note,
})
