--!strict
-- The host desk's parties (HostDesk: the desk's tablet, requests, holds and the private rooms).
-- Kit.Party's statements, as the function Kit calls where they stand in Kit's order (studio/build/Kit.luau), with
-- Kit itself and Plan: they set Kit.Party and read the sections
-- before them as they did inline. Read the values through Kit.
-- The one copy. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that copy's
-- `require(script.Parent.KitParty)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach it
-- through the forwarder ServerStorage.DalbitBuild.KitParty (studio/build/KitParty.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitParty. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitParty.luau in the project folder.

-- Kit, which is nonstrict and built field by field: every section is read as it stands when this runs
type Kit = { [string]: any }
-- the layout data (studio/build/Plan.luau, generated and nonstrict)
type Plan = { [string]: any }

return function(Kit: Kit, Plan: Plan)
	Kit.Party = {
		Tick = 0.5, -- seconds between HostDesk's passes (who is at the desk, the requests, the holds)
		-- the desk: the reservation tablet the Build lays on the host desk (Build/Hall's deskProps: the chunk and the part's
		-- names); HostDesk puts an Attachment (DeskPoint, tagged DeskTag for the clients) at it, or at the desk's top over
		-- Plan.HOST_DESK's middle when the tablet is not there
		DeskChunk = "HostDeskTop",
		DeskTablet = "Tablet",
		DeskPoint = "HostDeskPoint",
		DeskTag = "DalbitHostDesk",
		-- studs (flat) from the desk point within which a player is at the desk: half the hall the host greets in
		-- (Kit.Npc.GreetReach), the stretch of floor in front of the desk where a party gathers
		DeskReach = Kit.Npc.GreetReach / 2,
		-- a group (decision 32): players at the desk who share a Roblox party (Player.PartyId), or friends
		-- (Player:IsFriendsWith) who reached the desk within Window seconds of each other; a chain of such pairs is one group
		Window = 20, -- seconds: friends walking in together, the last a few steps behind the first
		MinGroup = 2, -- a group is two or more: a player alone sits where they like
		FriendRetry = 30, -- seconds before a failed IsFriendsWith is asked again (a pair is not friends till then)
		-- the TABLE FOR N prompt: made on each group member's client alone (PartyHud) in its own Attachment (TablePoint, at
		-- the desk point, untagged); its own key, and its pill stacked over the desk tablet's DESK prompt's (both
		-- AlwaysShow; PartyLayout.promptRise), so the two never overlap
		TablePrompt = "TablePrompt",
		TablePoint = "HostDeskTablePoint",
		TableFormat = "TABLE FOR %d",
		TableKey = "F", -- an Enum.KeyCode name: the desk's DESK prompt keeps the default E
		TableGamepad = "ButtonY", -- an Enum.KeyCode name: the gamepad's, beside ButtonX's DESK
		-- the desk tablet's prompt: the DESK panel, or builder5's HOST panel for a player host on shift (HostDesk.isHost)
		DeskPrompt = "DeskPrompt",
		DeskAction = "DESK",
		PromptDistance = Kit.Seats.Distance, -- studs: reached from in front of the desk, as a seat's prompt from its aisle
		PromptReach = Kit.Seats.Reach, -- studs the server allows past it on a press
		-- the player attributes HostDesk sets (their client reads them)
		OfferAttribute = "TableFor", -- the group's size N while the player may ask for a table, else nil
		WaitAttribute = "TableWait", -- true while their request waits for a table
		LedAttribute = "LedTable", -- the grill key held for them while the hold lasts (Setting.assigned counts it)
		-- the requests and the holds
		RequestTimeout = 180, -- seconds a request waits for a free table before it is dropped (the prompt comes back)
		ArriveTimeout = 120, -- seconds a held table waits for its party's first sit: a walk down the stair and back
		-- the lead (Life's host): only to a table on the host's own floor, within half a storey of the desk; a table on
		-- the other floor is sent (the party walks, the marker on the table)
		LeadRise = (Plan.Z_MAIN - Plan.Z_LOWER) / 2,
		LeadPause = Kit.Npc.GreetTime, -- seconds the host stands at the table, a gesture's length, before walking back
		-- the client's marker over the held table (an invitee's: over their seat, at the table top's height), PlaceClient's
		-- label look, AlwaysOnTop
		MarkerText = "YOUR TABLE",
		MarkerSeatText = "YOUR SEAT",
		-- studs from the table top to the marker's middle: the first-sit label's lift, so its lower edge (half
		-- MarkerHeight under it) clears the table's tallest prop, the tablet (its slab stands about D * sin(Tilt) over the
		-- top), and its upper edge stays under the hood's lowered rim (kit.luau checks both)
		MarkerLift = Kit.Food.Place.LabelLift,
		MarkerWidth = Kit.Food.Place.LabelWidth,
		MarkerHeight = Kit.Food.Place.LabelHeight,
		-- the brass chevron under the marker's label, pointing down at the table (the HUD spec's world marker): design px
		-- of the label's (a chip's height tall) across, down and its line
		ChevronWidth = 14,
		ChevronHeight = 9,
		ChevronStroke = 1.4,
		-- JOIN MY TABLE: the picker (PartyClient.openJoin, from the MENU panel's JOIN chip) and the invitee's card
		JoinTitle = "INVITE TO YOUR TABLE",
		CancelText = "CANCEL",
		NoPlayersText = "NO ONE ELSE HERE",
		PickerRows = 5, -- rows of player buttons shown before the grid scrolls
		PickerColumns = 3, -- player buttons per row, equal widths across the card's content width
		-- px at ReferenceHeight: the picker's, the invitee's card's and the DESK panel's width, edge line included (the HUD
		-- spec's party and desk panels)
		PanelWidth = 105 * Kit.Display.Unit,
		InviteFormat = "%s INVITES YOU TO %s",
		InviteTable = "THEIR TABLE", -- the table's words when it carries no number
		JoinText = "JOIN",
		NotNowText = "NOT NOW",
		CardTimeout = Kit.Food.Place.CardTimeout, -- seconds the card waits: as the switch card, then NOT NOW
		-- px at ReferenceHeight from the screen's bottom to the invitee's card: over PlaceClient's switch card (CardBottom,
		-- one card of a line and a chip row tall) and a SectionGap, so the two never overlap; the picker keeps CardBottom
		InviteBottom = Kit.Food.Place.CardBottom
			+ 2 * Kit.Display.PanelPadding
			+ Kit.Display.LabelHeight
			+ Kit.Display.SectionGap
			+ Kit.Display.ChipHeight
			+ Kit.Display.SectionGap,
		InviteGap = 5, -- seconds between one player's invites: a press per invite, never a spam of cards
		-- the remote: ReplicatedStorage.DalbitFood.<Kit.Food.Eat.RemotesName>.<Remote>; client to server ("table"),
		-- ("book", room), ("release"), ("invite", userId), ("join", id), ("decline", id); server to client ("desk"),
		-- ("lead", key, point, words) or ("lead"), ("invite", id, words)
		Remote = "Party",
		-- the remote's verbs (the first argument), each named once here
		Verbs = {
			Table = "table",
			Book = "book",
			Release = "release",
			Invite = "invite",
			Join = "join",
			Decline = "decline",
			Desk = "desk",
			Lead = "lead",
		},
		-- the command bar's bridge (a command-bar require is not the game's HostDesk): a BindableFunction in
		-- ServerStorage.<ServerFolder>, Invoke(name, ...) runs HostDesk.CALLS[name]
		ServerFolder = "DalbitHost",
		CallName = "HostCall",
		-- private rooms (decision 33): the four north rooms and the soban room (west room 2, Plan.WEST_PLATFORM_ROOM); a
		-- room's grill tables are those whose grill stands in its plan rect on the lower floor; Screens names its front's
		-- screens chunk (Build's Zones.Lower.Rooms), Out the plan direction from the room to the corridor
		RoomsConfig = "Rooms", -- the Configuration under ReplicatedStorage.DalbitFood: per room id the booker's
		-- DisplayName ("" free) and <id>By their UserId (0 free)
		ByAttribute = "%sBy",
		DeskTitle = "PRIVATE ROOMS",
		FreeText = "FREE",
		BookedText = "BOOKED",
		BookedYouText = "BOOKED | YOU", -- the local player's own booking
		-- px at ReferenceHeight: a room's row, its name over its status beside its action
		RoomRowHeight = 11 * Kit.Display.Unit,
		BookText = "BOOK",
		ReleaseText = "RELEASE",
		-- the DESK panel's unavailable BOOK: its text and ring at this transparency (40% strength) in place of the
		-- Unavailable state's Kit.Display.TextDisabledTransparency; the user (2026-11-01): "the host desk's unavailable BOOK
		-- shows at 40%; every other disabled chip stays at the spec's 20%"
		BookUnavailableTransparency = 0.6,
		EdgeSelf = "Desk", -- the DESK panel's name among the edge panels (EdgeSlot.panel: one open at a time)
		-- the occupancy glow (DECISIONS LS12): a booked room's screen fabric lit warm by an existing fixture type on each
		-- ScreenFabric and LeafFabric part, shining toward the corridor; destroyed on release (nothing else is touched)
		GlowParts = { ScreenFabric = true, LeafFabric = true },
		GlowLight = "CaseGlow", -- Kit.Light's: a short, shadowless warm glow (Kit.LightColor), no new light value
		GlowName = "BookedGlow",
		-- the brass door plates (Build parts, in Kit.Finish.SignPlate, every sign plate's brass; north room 4 has one per
		-- doorway): every part tagged Tag with the attribute RoomAttribute naming its room's id gets the booker's name on a
		-- SurfaceGui on its face toward the corridor, one line in LabelFont in the signs' dark-stone lettering, Margin in
		-- from every edge, Line high; a name too wide shrinks to MinLine, then is cut, with no ellipsis (DECISIONS
		-- b29-plates-4, the user); none while free. While booked the plate is washed by the host desk wordmark's own washer
		-- (WashLight, WashOut in front of its face, the wordmark's pattern), so the dark name reads on lit brass in a door's
		-- shadow; it goes with the name
		Plate = {
			Tag = "DalbitDoorPlate",
			RoomAttribute = "Room",
			GuiName = "BookedName",
			Pps = Kit.Detail.WORDMARK_PPS, -- the signs' pixels per stud
			Margin = Kit.Detail.SIGN_MARGIN,
			Line = Kit.Detail.SIGN_LINE, -- the house plates' line height
			MinLine = Kit.Detail.DOOR_PLATE_MIN_LINE, -- the readable minimum a long name shrinks to
			Color = Kit.Finish.SignText[2],
			Light = Kit.Detail.WORDMARK_LIGHT, -- the SurfaceGui's LightInfluence: the name is lit as the plate is
			WashLight = "WordmarkWash", -- Kit.Light's: the wordmark plate's faint shadowless washer, no new value
			WashOut = Kit.Detail.WORDMARK_WASH_D, -- studs out from the plate's face, as the wordmark's
			WashName = "BookedWash",
		},
	}
	do
		local P = Kit.Party
		P.Rooms = {}
		for i, r in Plan.NORTH_ROOMS do
			table.insert(P.Rooms, {
				id = "North" .. i,
				name = "ROOM " .. i,
				rect = { r[1], Plan.NORTH_ROOM_Y, r[2], Plan.PLATE },
				screens = "NorthRoom" .. i .. "_Screens",
				out = { 0, -1 },
			})
		end
		local w = Plan.WEST_PLATFORM_ROOM + 1
		local r = Plan.WEST_ROOMS[w]
		table.insert(P.Rooms, {
			id = "West" .. w,
			name = "SOBAN ROOM",
			rect = { 0, r[1], Plan.WEST_ROOM_X, r[2] },
			screens = "WestRoom" .. w .. "_Screens",
			out = { 1, 0 },
		})
		P.RoomFloor = { Plan.Z_LOWER, Plan.Z_MAIN } -- plan z: a room's grill stands at or over the lower floor, under the main
	end
	-- seconds between one player's Party messages of a verb (HostDesk's shared limiter, each verb on its own): one a desk
	-- pass. Runtime only: no Build constructor reads it.
	Kit.Party.RequestGap = Kit.Party.Tick
	-- The host desks (brief 68 (a); HostDesks): Main is the reservation tablet's desk above (DeskChunk, DeskTablet), the
	-- default wherever a desk is optional; every other desk is an Attachment tagged Tag in the Workspace whose attribute
	-- KeyAttribute is its key (SkyCar: the sky car's bay stand). Each desk groups, offers and leads alone; rooms, holds and
	-- JOIN MY TABLE are the house's. Runtime only: no Build constructor reads it.
	Kit.Party.Desks = table.freeze({
		Tag = "DalbitHostDeskSite",
		KeyAttribute = "Desk",
		Main = "Main",
		SkyCar = "SkyCar",
	})
	-- The booking trail (brief 38, the user's answers 1-3): brass chevrons on the floor from each booking party member's
	-- feet to their booked room, flowing toward it in a slow wave (held still under REDUCE MOTION), redrawn as they walk or
	-- stray, ended when they sit in the room, on RELEASE, CHECK or leaving, hidden off the floors it runs over and in photo
	-- mode. The server computes each member's path (HostTrail) and sends it to that player alone; their client draws it
	-- (TrailClient); the rules are TrailRules'. Runtime values only: no Build constructor reads them.
	Kit.Party.Trail = {
		-- the remote, beside Kit.Party.Remote: server to client only, (Verbs.Path, { Vector3 }) the path's waypoints from
		-- the feet, (Verbs.Hide) off the floors or with no path, (Verbs.End) the trail is over
		Remote = "PartyTrail",
		Verbs = { Path = "path", Hide = "hide", End = "end" },
		-- the client's own Folder in Workspace holding its chevrons' parts, and each chevron's two strokes' name
		Folder = "DalbitTrail",
		BarName = "TrailBar",
		-- the chevrons: about 2 studs apart (the user), the first a step ahead of the feet; a longer path draws its first
		-- MaxChevrons (a warning says so), so the parts stay few
		Spacing = 2,
		First = 2,
		MaxChevrons = 200,
		-- studs: across a chevron's open end, and from its open end to its point, which leads toward the room
		ChevronWidth = 1.2,
		ChevronDepth = 0.6,
		-- studs: a stroke's width and thickness, thin brass lines on the floor; Lift, how far over the floor the strokes'
		-- undersides float, clear of it and never z-fighting
		Stroke = 0.15,
		Thickness = 0.05,
		Lift = 0.06,
		-- studs over a chevron's path point its client looks down from for the floor, and how far down (a stair's step
		-- under the straight line between two waypoints)
		ProbeUp = 2,
		ProbeDown = 4,
		-- the look: the house brass (Kit.Display's brass label frame) in Neon (an Enum.Material name) so it glows softly;
		-- the wave between the two transparencies, steady at StillTransparency under REDUCE MOTION
		Color = Kit.Display.LabelFrame,
		Material = "Neon",
		RestTransparency = 0.7,
		PeakTransparency = 0.25,
		StillTransparency = 0.45,
		-- studs between the wave's crests, and studs a second they move toward the room: a slow wave, under a walk's speed
		Wavelength = 10,
		FlowSpeed = 4,
		-- the redraw: from the feet, at most once per RedrawInterval seconds, when they are RedrawDistance from where the
		-- trail last started or StrayDistance off it (flat)
		RedrawDistance = 6,
		RedrawInterval = 1,
		StrayDistance = 4,
		-- path computations tried per redraw (the room's seats' approaches, nearest seat first), and seconds between one
		-- player's warnings that no path reached their room
		GoalTries = 6,
		WarnGap = 30,
		-- the floors it shows on: the room's floor to the host desk's (plan z), with a body's height of slack (a player on
		-- a table, a jump); off them it hides and comes back on return
		Floors = { Plan.Z_LOWER, Plan.Z_MAIN },
		FloorSlack = Plan.AVATAR_H,
		-- the LocalPlayer's attributes: the viewer's reduce motion (Kit.House, set with Kit.Settings), and photo mode, while
		-- which the trail is hidden
		ReduceMotion = Kit.House.ReduceMotion,
		PhotoMode = Kit.PhotoMode.Attribute,
	}
end
