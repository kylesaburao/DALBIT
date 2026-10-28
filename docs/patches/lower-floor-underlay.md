# Deferred: dark underlays under the lower floor fields

The 0.1 joints of UMBRA's walnut boards and the lower HWA slate tiles show the pale
MegaDeckBelow beneath them, so they read as pale lines, like a crack of light (capture
21). The fix was written and approved, then deferred by the user ("postpone nits for
later"). To apply it:

Kit.luau, in Kit.Detail after FINISH_T:

	UNDERLAY_T = 0.05,      -- a dark underlay's top above the deck under a lower tile or board field: shows only in the joints

Kit.luau, in Kit.Finish after UmbraFloor:

	UmbraUnderlay = Kit.Palette.Lacquer,      -- under UMBRA's boards: dark seams
	HwaUnderlay = Kit.Palette.Charcoal,       -- under the lower HWA tiles: dark joints

Build.luau, Systems.Lower, after the UmbraFloor boards:

	-- dark underlays under the tile and board fields, so their joints read as dark seams, not the pale deck
	local zUnder = zL - D.FINISH_T + D.UNDERLAY_T
	Surfaces.sheet(f, "HwaUnderlay", Surfaces.minus({ wi, wi, Plan.INT_X, PLATE - wi },
		{ rect(Plan.CORE), { e[1], Plan.LANDING_Y, e[2], Plan.VOID[4] }, rect(Plan.SHAFT) }), zUnder, F.HwaUnderlay)
	Surfaces.sheet(f, "UmbraUnderlay", { { iw, po, P1, Plan.PARTITION_Y } }, zUnder, F.UmbraUnderlay)

Only the Lower system's lines change (the added sheets); rebuild through Building_Kit as usual.
