--!strict
-- The PlayKit play recipes' names (brief 83 item 5): every name, tolerance and bound the recipe modules use, so none
-- writes one as a literal. Pure Luau, no Roblox API; staged to the client (PlayKitNames.ClientModules) beside
-- PlayKitRecipeClient, which reads Remote, Attr, Kind and Max.
--   PlayKitRecipeNames.Remote       the RemoteEvent in the staged client folder the server asks the client through
--   PlayKitRecipeNames.Attr         Armed: set on the client's staged folder once PlayKitRecipeClient.arm has bound it
--   PlayKitRecipeNames.Kind         a client request's kind: Model (a table model's snapshot), Gui (the tablet screens), Order
--                                   (the client fires the real Order remote and reports the server's answer), Coord (a show
--                                   rig's samples or the client's log, PlayKitRecipeCoordClient), Mixer (the Mixer's group
--                                   faders, PlayKitRecipeMixerClient)
--   PlayKitRecipeNames.Coord        what a Kind.Coord request asks: Sample (the rig sampled for some seconds), Log (the client's
--                                   errors since the run's mark), Setting (a player setting changed through the settings
--                                   panel's test entry, and read back on the client)
--   PlayKitRecipeNames.Mixer        what a Kind.Mixer request asks (Hall, Make, Tag, Read, Tail, Clear) and Folder, the name of the
--                                   local folder the client's own probe player is made in
--   PlayKitRecipeNames.Verdict      a result line's first word: Pass, Fail, NotRun
--   PlayKitRecipeNames.Timeout      seconds: AskSlack (the server waits this long past a request's own timeout), Poll (a
--                                   client wait loop's step), Model (a client waits this long for a model to be built or
--                                   to reach the stage a request names), Create (after making the remote, before the
--                                   first request), Settle (a state the engine reaches in a few frames), Paint (the
--                                   client's meat colouring catching up with a change), Delivery (the most a recipe waits for
--                                   a ticket it ordered to be carried to the table on a tray), GapMargin (past a live act's
--                                   rate gap, Kit.Food.Eat.Gaps, before the next of the same act)
--   PlayKitRecipeNames.Order        Seq: the number a recipe's first order carries (the MENU panel's own are small), Count:
--                                   how many of an item a recipe orders
--   PlayKitRecipeNames.Tolerance    the comparisons' slack: Upright (an axis's world-Y component off 1), Ratio (a
--                                   fraction off its target), Size and Pos (studs), Volume (a fader's Volume off the setting's)
--   PlayKitRecipeNames.Lay          where a recipe lays an entry: Middle (the share of the way from the seat to the grill it lies at,
--                                   at most) and ReachShare (the share of the game's pick reach, Kit.Food.Eat.Reach, it lies
--                                   within of the seat, so a long table's far grill does not put it out of the hand's reach)
--   PlayKitRecipeNames.Max          Parts (a snapshot lists at most this many parts, then truncated is true), Texts (a
--                                   gui snapshot's sample of drawn words)
--   PlayKitRecipeNames.Group        the prefix a group of recipes shares: run("food") runs every food recipe
--   PlayKitRecipeNames.GroupSep     between a recipe's name and its group, and its check's name
-- Test: none of its own (constants; tests/playkit_recipe_rules.luau reads it). ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipeNames. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeNames.luau.

return table.freeze({
	Remote = "RecipeAsk",
	Attr = table.freeze({ Armed = "RecipeArmed" }),
	Kind = table.freeze({ Model = "model", Gui = "gui", Order = "order", Coord = "coord", Mixer = "mixer" }),
	Coord = table.freeze({ Sample = "sample", Log = "log", Setting = "setting" }),
	Mixer = table.freeze({
		Hall = "hall",
		Make = "make",
		Tag = "tag",
		Read = "read",
		Tail = "tail",
		Clear = "clear",
		Folder = "RecipeMixerProbe",
	}),
	Verdict = table.freeze({ Pass = "PASS", Fail = "FAIL", NotRun = "NOT RUN" }),
	Timeout = table.freeze({
		AskSlack = 3,
		Poll = 0.1,
		Model = 4,
		Create = 0.5,
		Settle = 1,
		Paint = 2,
		Delivery = 120,
		GapMargin = 0.1,
	}),
	Order = table.freeze({ Seq = 7000000, Count = 1 }),
	Lay = table.freeze({ Middle = 0.5, ReachShare = 0.5 }),
	Tolerance = table.freeze({ Upright = 0.02, Ratio = 0.06, Size = 0.01, Pos = 0.01, Volume = 0.01 }),
	Max = table.freeze({ Parts = 64, Texts = 12 }),
	Group = table.freeze({ Food = "food", Coord = "coord", Sound = "sound" }),
	GroupSep = ".",
})
