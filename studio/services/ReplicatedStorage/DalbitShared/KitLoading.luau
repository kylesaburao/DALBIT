--!strict
-- The loading screen (phase 5q; the HUD spec's panel 18; ReplicatedFirst.Loading, studio/first/LoadingScreen.luau,
-- run by the LocalScript Loading): the 달빛 MOONLIGHT wordmark in LED on a full-screen sheet of black glass, in
-- Kit.Display's look, until the world has streamed in round the spawn. ServerScriptService.DalbitDisplay.Display
-- publishes these as the attributes of ReplicatedStorage.DalbitDisplay.Loading (a Configuration), so every value is a
-- number or a string. Sizes are px at the spec's screen height (ReferenceHeight below), scaled by the viewport's height
-- over it (unclamped: the wordmark is the screen's one subject on every device). LoadingRules (studio/first) holds the
-- wordmark's geometry and the glow's plates.
-- Kit sets Kit.Loading to the table this module's function returns; read it through Kit. The function builds the table
-- anew on each call: Roblox runs a ModuleScript once, and Kit writes into and freezes its sections, so a table the
-- module held would be written and frozen by the first evaluation of Kit and written again by the next (the server's
-- copy of Kit and the clients' are two in one place).
-- The one copy of the values. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that
-- copy's `require(script.Parent.KitLoading)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach
-- it through the forwarder ServerStorage.DalbitBuild.KitLoading (studio/build/KitLoading.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitLoading. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitLoading.luau in the project folder.

return function()
	-- Kit.Loading's table, under the head Kit's readers map it by
	local Kit = {}
	Kit.Loading = {
		Korean = "달빛", -- the wordmark's top line: the house's wordmark (README section 15), Korean over Latin
		Latin = "MOONLIGHT", -- its line below
		-- seconds from the client's start at most: past it the screen fades whatever has streamed, so a slow phone or a
		-- stuck spawn shows the world loading instead of a black screen for ever
		MaxWait = 30,
		FadeTime = 1, -- seconds of the wordmark's fade in and of the screen's fade out: a calm dissolve into the room
		-- seconds the wordmark stays at full after its fade in, however soon the world is in: long enough to read, so the
		-- screen never flashes past
		HoldTime = 2,
		-- px of viewport height the sizes below are drawn for: the spec's panel 18 draws the whole screen this tall, so its
		-- wordmark keeps the share of the screen the spec gives it
		ReferenceHeight = 518,
		KoreanTextSize = 112, -- 달빛's line (the spec's), px at ReferenceHeight: the larger line, as on the house's signs
		LatinTextSize = 48, -- MOONLIGHT's line under it (the spec's)
		LineGap = 12, -- px between the two lines (the spec's)
		MarkAspect = 2, -- the wordmark's box, its width over its height (the two lines and the gap): room for MOONLIGHT
		MarkWidth = 0.8, -- the box's widest, a share of the screen's width: a narrow screen shrinks the wordmark to it
		-- the glow (brief 36 answer 14: a faint second ring, no blur): behind each line GlowLayers round plates in the
		-- Primary text colour, each a step wider, out to the line's glow reach (px at ReferenceHeight past its ink on every
		-- side: the spec's text-shadow blur) and together the line's peak opacity where they all overlap (the spec's render:
		-- the haze between 달빛's strokes and between MOONLIGHT's letters); a soft haze, never a second copy of the words
		KoreanGlow = 28,
		LatinGlow = 22,
		KoreanGlowPeak = 0.12,
		LatinGlowPeak = 0.06,
		GlowLayers = 4, -- enough steps that no plate's edge reads as a line, few enough to stay a handful of frames
		-- the wordmark is drawn at this share of its size and its UIScale makes up the rest: Roblox caps a text's size at
		-- 100 px, under 달빛's size on most screens
		DrawScale = 0.5,
	}
	return Kit.Loading
end
