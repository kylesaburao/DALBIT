--!strict
-- The player's movement (studio/player; the client script Sprint reads it from ReplicatedStorage.DalbitPlayer.Config).
-- On a touch screen an icon disc (EdgeDisc, Kit.Display.ButtonSize at the HUD scale) beside Roblox's jump button
-- (PlayerGui.TouchGui's JumpButton) toggles sprint. The house prompt look (HousePrompts) reads PromptTapWord.
-- Kit sets Kit.Player to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitPlayer)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitPlayer (studio/build/KitPlayer.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitPlayer. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitPlayer.luau in the project folder.

return function()
	-- Kit.Player's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.Player = {
		SprintScale = 1.4, -- WalkSpeed while Shift is held (or the touch disc is on), as a multiple of the
		-- character's spawn WalkSpeed
		SprintLabel = "Run", -- the touch disc's hover label (the disc itself is icon-only), in capitals
		SprintDiscGap = 0.2, -- its gap left of the jump button, a share of the jump button's size: clear of a thumb on it
		PromptTapWord = "Tap", -- a house prompt's cue on a touch screen, in the key cap's place: a gesture is a word, never
		-- drawn as a key (the HUD spec's design-system 5.9)
		-- the jump button's size and its right and bottom offsets (px) where the TouchGui has none to measure: Roblox's
		-- own small-screen layout (the TouchJump control module)
		SprintJumpSize = 70,
		SprintJumpRight = 25,
		SprintJumpBottom = 20,
	}
	return Kit.Player
end
