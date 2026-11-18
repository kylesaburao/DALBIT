--!strict
-- The players' emotes and dances (phase 5q; brief 18 item 34: one home for dances). The emote wheel
-- (studio/player/client/EmoteWheel.client.luau) is a radial menu of the gestures, the 6a animations and Roblox's default
-- non-dance emotes, opened by a small on-screen button or Key; every dance is in the DANCE panel only
-- (studio/club/client/DanceHud.client.luau), on its DanceTabs. ServerScriptService.DalbitPlayer.Emotes publishes this
-- table on ReplicatedStorage.DalbitPlayer.Emotes (every number and string as an attribute, List, Groups and DanceTabs
-- as JSON, each anim key resolved to its id). The wheel's look is Kit.Display's.
-- Kit.Emotes's statements, as the function Kit calls where they stand in Kit's order (studio/build/Kit.luau), with
-- Kit itself: they set Kit.Emotes and read the sections
-- before them as they did inline. Read the values through Kit.
-- The one copy. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that copy's
-- `require(script.Parent.KitEmotes)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach it
-- through the forwarder ServerStorage.DalbitBuild.KitEmotes (studio/build/KitEmotes.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitEmotes. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitEmotes.luau in the project folder.

-- Kit, which is nonstrict and built field by field: every section is read as it stands when this runs
type Kit = { [string]: any }
-- an entry of the wheel's list: an anim (a Kit.Npc.Anim key) or a default emote, with the pair's partner on one
export type Emote = { group: string, name: string, anim: string?, emote: string?, loop: boolean, pair: string? }

return function(Kit: Kit)
	Kit.Emotes = {
		Key = "B", -- the Enum.KeyCode that opens and closes the wheel
		ButtonLabel = "Emote", -- the EMOTE edge disc's hover label
		EdgeSelf = "Emote", -- the button's name in Kit.Display.EdgeButtons, which places it among the right-edge
		-- discs (EdgeSlot)
		-- the button's spacing and the viewport scaling are the house spacing system's (Kit.Display, copied in below)
		DisplayOrder = Kit.House.HudDisplayOrder,
		-- the open wheel and the full-screen sheet under it (which takes a press outside the wheel and closes it) stand in a
		-- ScreenGui of their own one step under the house HUDs, so every other HUD's disc and panel is over the sheet and
		-- takes its own press (another disc's panel opening closes the wheel)
		SheetDisplayOrder = Kit.House.HudDisplayOrder - 1,
		-- the open wheel's page keys (Enum.KeyCode names; brief 36 answer 7, the spec's "Q E TURNS THE PAGE"): back and next,
		-- and the hint under the wheel that names them (their key caps, then PageHint), shown on a keyboard while the wheel
		-- has more than one page
		PageBackKey = "Q",
		PageNextKey = "E",
		PageHint = "Turns the page",
		-- the wheel (the HUD spec's panel 06 and its calculations section 5): a round glass disc, centred, under the HUD's
		-- UIScale (px at ReferenceHeight); MaxSlices slots stand round the hub, slot k (from 1) at -90 + (k - 1) x 360 /
		-- MaxSlices degrees (straight up, then clockwise), with a hairline spoke between neighbours from SpokeInset past the
		-- hub's edge to SpokeInset inside the rim. A page's slices fill its first slots; the rest are empty slots, a dashed
		-- ring. A pointer picks the slot by its angle, from the hub's edge to the disc's edge, so a slot's whole wedge takes
		-- the tap, not just its chip. Each wheel: Diameter (the disc), Hub (the page button at the centre), Slot (a chip's
		-- diameter) and Radius (the slots' centres from the disc's centre), px
		Wheel = { Diameter = 400, Hub = 124, Slot = 80, Radius = 134 }, -- the gestures and the POSES pages
		ShopWheel = { Diameter = 320, Hub = 96, Slot = 72, Radius = 116 }, -- the MOON page (Kit.MoonPanel.EmotePage)
		MaxSlices = 8, -- the slots on a wheel, so the most slices a page holds
		SpokeInset = 2, -- px between a spoke's ends and the hub's edge and the rim
		EmptyDashes = 28, -- an empty slot's dashed ring: this many short arcs, RingWidth thick, in Led at
		EmptyDashShare = 0.6, -- Kit.Display's RuleTransparency, each this share of its step round the ring
		ChipIconGap = 6, -- px between a chip's line icon and its name (or a locked emote's price) under it
		ChipLabelInset = 8, -- px from each side of a chip to its name's box: the name stands on one row inside it
		-- a chip's name never wraps and is never cut: at Kit.Display.LabelTextSize (every wheel name fits there by the
		-- offline width estimate, studio/player/tests/wheel.luau, ShortNames and SeatPoses.Short among them), or, for a
		-- name still too long, shrunk just enough (a whole px) to fit its box (HudLayout.fitText), never below this (px)
		ChipNameMinTextSize = 7,
		HubLineGap = 4, -- px between the hub's page name and its page counter under it
		HubFillTransparency = 0.5, -- the hub's face: Kit.Display's PlateSolid at this transparency, darker than the disc
		HubRingTransparency = 0.7, -- its ring, RingWidth wide in Led (the hovered hub's: Kit.Display's HoverRingTransparency)
		PageFormat = "%d / %d", -- the hub's page counter: the page and the pages (the POSES page: 1 / 1)
		-- each wheel slice's line icon (a HUD icon name, HudIcons), by its anim key (a Kit.Npc.Anim or Kit.Profile.Emotes
		-- key) or its default emote's name: the gestures and the shop's emotes
		Icons = {
			Toast = "toast",
			Bow = "bow",
			wave = "wave",
			point = "point",
			cheer = "cheer",
			laugh = "laugh",
			FingerHeart = "heart",
			CapFlick = "sparkle",
			DeepBow = "bow",
			CheersToAll = "toast",
		},
		-- a wheel chip's shorter name, by the same keys as Icons, for a slice whose full name doesn't fit its chip on one row
		-- at the Label size (the user's, 2026-11-01): the MOON emotes, whose full names (Catalogue) the shop keeps
		-- (EmotePages.wheelName; a seated pose's is SeatPoses.Short)
		ShortNames = {
			FingerHeart = "HEART",
			CheersToAll = "CHEERS",
		},
		PoseIcon = "seat", -- every seated pose's icon (the POSES page)
		LockIcon = "lock", -- a shop emote the player may not use: this icon over its price
		ButtonIcon = "wave", -- the EMOTE edge disc's icon
		-- shares of a wheel's diameter, read only by studio/npc/tests/kit.luau's wheel test (the wheel draws from Wheel and
		-- ShopWheel); they go with that test
		HubShare = 0.28,
		RingShare = 0.355,
		ChipShare = 0.25,
		LabelShare = 0.34,
		HubPageGap = 0.02,
		HubPageShare = 0.12,
		FadeTime = 0.2, -- seconds an emote's animation takes to blend in and out
		Priority = "Action", -- the AnimationPriority a custom emote plays at: above the walk and idle
		StopSpeed = 1, -- studs/s of flat root speed above which an emote ends: walking or running away
		StopStates = "Jumping,Freefall,Seated,Dead", -- the Humanoid states that end an emote, comma-joined
		-- seconds an emote waits for its animation to arrive (its track's Length) before it plays, and a dance before it
		-- is placed on its beat again (DancePlay.loaded): a first download on a slow connection; past it, it plays as it
		-- stands
		LoadWait = 5,
		-- the Player attribute the DANCE panel's speed slider publishes (a number, which a playing dance follows; its default
		-- is the slider's). DanceGroups (set below) names the DANCE panel's tabs
		SpeedAttribute = "DanceSpeed",
		SpeedDefault = Kit.ClubLife.Client.SliderDefault,
		-- the glowsticks, gear over any dance or none (brief 18 item 27): the GLOWSTICKS toggle in the DANCE panel asks the
		-- server (RemoteSticks) to put a stick in each hand (ClubDance.sticks, so everyone sees them) or take them off; they
		-- stay till toggled off, death or leaving. The server sets the boolean Player attribute SticksAttribute while they
		-- are held, which lights the toggle
		SticksAttribute = "Glowsticks",
		-- seconds the DANCE panel waits after a GLOWSTICKS press before it sets the switch back to the attribute, for a
		-- request the server ignores without changing it (no living character, no Tool to equip)
		SticksSettle = 0.5,
		-- the tempo's inputs, on ReplicatedStorage.ClubLife: a track's bpm is the number attribute TempoPrefix .. key and its
		-- cue map the string CueMapPrefix .. key (the cue map's first cue is the track's first downbeat): Kit.ClubLife's
		-- TempoAttribute and CueMapAttribute, for the clients
		TempoPrefix = Kit.ClubLife.TempoAttribute,
		CueMapPrefix = Kit.ClubLife.CueMapAttribute,
		-- the paired Jumpstyle (the List entry that has a pair): the picker dances the first half and, while nobody has
		-- joined, shows a ProximityPrompt (named PairPromptName, on its HumanoidRootPart, ActionText and ObjectText) to
		-- players within PairRange studs; a player who accepts (the server checks PairRange + PairSlack, for latency) is set
		-- PairGap studs in front of the picker, facing them, and plays the partner half. The two start together on the
		-- server's clock; the one who walks off (intended speed, MoveDirection times WalkSpeed, over StopSpeed), jumps or
		-- stops leaves, and the other carries on alone with the prompt back
		PairRange = 6,
		PairSlack = 2,
		PairGap = 3,
		PairPromptName = "PairPrompt",
		PairActionText = "JOIN",
		PairObjectText = "JUMPSTYLE",
		-- the RemoteEvents, children of ReplicatedStorage.DalbitPlayer.Emotes: Playing (client to server: the dance key now
		-- playing or nil, and whether it is the pair), Start (server to client: whether to play the partner half, and the
		-- server time the pair started), Solo (the pair ended and the player carries on alone, as the picker) and Stop
		-- (the server ended the player's dance), and Sticks (client to server: whether the player wants the glowsticks)
		RemotePlaying = "Playing",
		RemoteStart = "Start",
		RemoteSolo = "Solo",
		RemoteStop = "Stop",
		RemoteSticks = "Sticks",
		-- SticksGap: seconds a player's glowsticks toggles on are apart at least, and the most often the sticks in their
		-- hands are put on or taken off as their hotbar Tool goes in and out of the hand (each flip makes or destroys the
		-- welded stick parts every client sees); the latest state applies once the gap has passed
		SticksGap = 0.5,
		-- the wheel's emotes and the food hand (brief 37 answers 22, 87, 88): Emote (client to server: the emote now playing,
		-- a List slice's key or default emote, or nil when none), so the server sets Kit.Food.Tools.StowFoodAttribute while
		-- an emote or a dance plays; Cheers (client to server: the wheel picked CheersEmote, the Kit.Profile.Emotes key of
		-- CHEERS TO ALL; server to client: EmoteNames.Cheers' Glass, the real glass raised through the food's toast, or
		-- Empty, the client plays the emote as it is). ReportGap: seconds a player's Emote starts, their Cheers asks and the
		-- Playing reports of a dance the server applies are apart at least (a dance reported within it applies when it ends,
		-- the latest one; a report of no dance always goes through at once)
		RemoteEmote = "Emote",
		RemoteCheers = "Cheers",
		CheersEmote = "CheersToAll",
		ReportGap = 0.25,
		-- the emote wheel's pages, in the hub's order: key and name. A page holds at most MaxSlices of the List. No dance is
		-- on a wheel page
		Groups = {
			{ key = "Gestures", name = "Gestures" },
		},
		-- the DANCE panel's tabs (brief 18 item 34), left to right: key and name. Every dance is on exactly one tab, each of
		-- Kit.ClubLife.Dances once (the pair entry besides) and Roblox's default dances (checked below). This grouping is the
		-- menu's only: the crowd's move sets (Kit.ClubLife.Moves) are apart from it
		DanceTabs = {
			{ key = "Club", name = "Club" },
			{ key = "Hard", name = "Hard" },
			{ key = "More", name = "More" },
		},
		-- the entries, by page or tab: on a wheel page in order round the wheel from the top, clockwise; on a tab in its
		-- grid's order. anim: a Kit.Npc.Anim key (the 6a and 6e animations, one source of their ids), loop: whether it plays
		-- until stopped (the once-off ones are Kit.Npc.Once's); emote: one of Roblox's default emote names, whose Animation
		-- the client takes from the character's Animate script (the StringValue of that name; looped as loop says, as the
		-- anim ones); pair: on the one pair entry, the anim key of the partner half (see PairRange). The work animations
		-- (Cook, Pour, CarryTray, Tablet, Grill) and the seated guests' (Eat, Drink, Chat, and Laugh, which the default
		-- laugh stands for) are not here. A wheel name is short so it fits a phone's chip; a tab's name fits the panel's
		List = {
			{ group = "Gestures", name = "Toast", anim = "Toast", loop = false },
			{ group = "Gestures", name = "Bow", anim = "Bow", loop = false },
			{ group = "Gestures", name = "Wave", emote = "wave", loop = false },
			{ group = "Gestures", name = "Point", emote = "point", loop = false },
			{ group = "Gestures", name = "Cheer", emote = "cheer", loop = false },
			{ group = "Gestures", name = "Laugh", emote = "laugh", loop = false },
			-- the CLUB tab: the club dances
			{ group = "Club", name = "Jacking", anim = "Jacking", loop = true },
			{ group = "Club", name = "Cutting shapes", anim = "CuttingShapes", loop = true },
			{ group = "Club", name = "Berlin sway", anim = "BerlinSway", loop = true },
			{ group = "Club", name = "Liquid", anim = "Liquid", loop = true },
			-- the HARD tab: the hard dances; the pair entry dances Jumpstyle, and its pair is the partner half
			{ group = "Hard", name = "Hakken", anim = "Hakken", loop = true },
			{ group = "Hard", name = "Jumpstyle", anim = "Jumpstyle", loop = true },
			{ group = "Hard", name = "Jumpstyle pair", anim = "Jumpstyle", pair = "JumpstyleMirror", loop = true },
			{ group = "Hard", name = "Running man", anim = "RunningMan", loop = true },
			{ group = "Hard", name = "T-step", anim = "TStep", loop = true },
			{ group = "Hard", name = "Stomp", anim = "Stomp", loop = true },
			-- the MORE tab: the original dances, then Roblox's default ones
			{ group = "More", name = "Bounce", anim = "Bounce", loop = true },
			{ group = "More", name = "Two-step", anim = "TwoStep", loop = true },
			{ group = "More", name = "Arm sway", anim = "ArmSway", loop = true },
			{ group = "More", name = "Fist pump", anim = "FistPump", loop = true },
			{ group = "More", name = "Shuffle", anim = "Shuffle", loop = true },
			{ group = "More", name = "Jump", anim = "Jump", loop = true },
			{ group = "More", name = "Spin", anim = "Spin", loop = true },
			{ group = "More", name = "Hands-up wave", anim = "HandsUpWave", loop = true },
			{ group = "More", name = "Classic 1", emote = "dance", loop = true },
			{ group = "More", name = "Classic 2", emote = "dance2", loop = true },
			{ group = "More", name = "Classic 3", emote = "dance3", loop = true },
		} :: { Emote },
		-- Roblox's default emotes that are dances: on a DANCE tab, never the wheel
		DanceEmotes = "dance,dance2,dance3",
	}
	-- the groups whose entries are dances: the DANCE panel's tabs (an anim one follows ECLIPSE's tempo there, and the
	-- player reports it to the server)
	do
		local E = Kit.Emotes
		local keys = {}
		for _, tab in E.DanceTabs do
			table.insert(keys, tab.key)
		end
		E.DanceGroups = table.concat(keys, ",")
		-- every dance on exactly one tab: each of Kit.ClubLife.Dances once as a solo entry, each default dance once; every
		-- tab entry a dance; the pair entry's dance on a tab too; the partner half never an entry of its own; no dance and
		-- no group outside the wheel's pages and the tabs
		local pages, tabs = {}, {}
		for _, g in E.Groups do
			pages[g.key] = true
		end
		for _, tab in E.DanceTabs do
			assert(not pages[tab.key], "Kit.Emotes.DanceTabs: " .. tab.key .. " is a wheel page too")
			tabs[tab.key] = true
		end
		local danceEmotes = string.split(E.DanceEmotes, ",")
		local seen = {}
		for _, e in E.List do
			assert(pages[e.group] or tabs[e.group], "Kit.Emotes.List: " .. e.name .. " is on no page or tab")
			local dance = (e.anim and table.find(Kit.ClubLife.Dances, e.anim))
				or (e.emote and table.find(danceEmotes, e.emote))
			assert(e.anim ~= Kit.ClubLife.PairPartner, "Kit.Emotes.List: " .. e.name .. " plays the partner half alone")
			if tabs[e.group] then
				assert(dance, "Kit.Emotes.List: " .. e.name .. " is on a DANCE tab but is not a dance")
				if not e.pair then
					local key = e.anim or e.emote
					assert(not seen[key], "Kit.Emotes.DanceTabs: " .. key .. " is on two tabs or twice")
					seen[key] = true
				end
			else
				assert(not dance, "Kit.Emotes.List: the dance " .. e.name .. " is on the wheel")
			end
		end
		for _, name in Kit.ClubLife.Dances do
			assert(seen[name], "Kit.Emotes.DanceTabs: the dance " .. name .. " is on no tab")
		end
		for _, name in danceEmotes do
			assert(seen[name], "Kit.Emotes.DanceTabs: the default dance " .. name .. " is on no tab")
		end
	end
end
