--!strict
-- ======== phase 6b2, celebrity visits (brief 23 item 1; docs/detail-notes/6b-design.md decisions 47-58, 62-65,
-- 69-74): Kit.Celeb, read by ServerScriptService.DalbitCeleb (its pure CelebRules, passed in, never required) ========
-- The roster is invented: no real person's name or likeness (47). Stars are keyed by stable ids, never display names
-- (6b2 interfaces 8): 6c's album and CardGranted key on them. Looks are CelebLookData's (by each star's `look` key and
-- each entourage role's name); the photocards' styles are CardStyles (by each star's `card` key).
-- Kit.Celeb's statements, as the function Kit calls where they stand in Kit's order (studio/build/Kit.luau), with
-- Kit itself and Plan: they set Kit.Celeb and read the sections
-- before them as they did inline. Read the values through Kit.
-- The one copy. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that copy's
-- `require(script.Parent.KitCeleb)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach it
-- through the forwarder ServerStorage.DalbitBuild.KitCeleb (studio/build/KitCeleb.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitCeleb. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitCeleb.luau in the project folder.

-- Kit, which is nonstrict and built field by field: every section is read as it stands when this runs
type Kit = { [string]: any }
-- the layout data (studio/build/Plan.luau, generated and nonstrict)
type Plan = { [string]: any }

return function(Kit: Kit, Plan: Plan)
	local rgb = Color3.fromRGB
	Kit.Celeb = {
		-- the stars (47, 56, 64). name: the display name (cards and prompts); kind: what they are famous for (Kinds);
		-- look: CelebLookData.STARS' key; card: CardStyles' key; sign: the signature on the card, in their own hand (its
		-- case kept: a card in the world, not screen UI); group: the Groups key of an idol's group; role: an idol's part
		-- in it (64)
		Stars = {
			han_seoah = { name = "HAN SEOAH", kind = "actor", look = "HanSeoah", card = "FilmStill", sign = "Seoah" },
			oda_ryu = {
				name = "CHEF ODA RYU",
				kind = "chef",
				look = "OdaRyu",
				card = "Washi",
				sign = "Oda Ryu",
				kitchenChance = 0.5,
			}, -- 74: on about half his visits he plates one dish at the pass
			glitch_moon = {
				name = 'JAY "GLITCH" MOON',
				kind = "esports",
				look = "GlitchMoon",
				card = "Holo",
				sign = "Glitch",
			}, -- 56
			lena_kwon = { name = "LENA KWON", kind = "racer", look = "LenaKwon", card = "Livery", sign = "Lena K" },
			hexa = {
				name = "HEXA",
				kind = "dj",
				look = "Hexa",
				card = "Flyer",
				sign = "hexa",
				guestSet = { tracks = 2, rail = "UNBROKEN" },
			}, -- 56, 72: a 2-track guest set in ECLIPSE; with UNBROKEN
			-- in, its members watch from the VIP rail
			mara_jung = { name = "MARA JUNG", kind = "model", look = "MaraJung", card = "Lookbook", sign = "Mara" },
			-- UNBROKEN (55, 64): three Korean members, then two Japanese, as the user's split
			unbroken_gaeul = {
				name = "GAEUL",
				kind = "idol",
				group = "UNBROKEN",
				role = "RAPPER",
				look = "UnbrokenGaeul",
				card = "Unbroken",
				sign = "Gaeul",
			},
			unbroken_ira = {
				name = "IRA",
				kind = "idol",
				group = "UNBROKEN",
				role = "LEAD VOCAL",
				look = "UnbrokenIra",
				card = "Unbroken",
				sign = "Ira",
			},
			unbroken_haneul = {
				name = "HANEUL",
				kind = "idol",
				group = "UNBROKEN",
				role = "MAIN VOCAL",
				look = "UnbrokenHaneul",
				card = "Unbroken",
				sign = "Haneul",
			},
			unbroken_kaede = {
				name = "KAEDE",
				kind = "idol",
				group = "UNBROKEN",
				role = "LEADER, MAIN DANCER",
				look = "UnbrokenKaede",
				card = "Unbroken",
				sign = "Kaede",
			},
			unbroken_suzu = {
				name = "SUZU",
				kind = "idol",
				group = "UNBROKEN",
				role = "MAKNAE",
				look = "UnbrokenSuzu",
				card = "Unbroken",
				sign = "Suzu",
			},
		},
		-- what a star can be famous for (47, 56): a star's kind is one of these
		Kinds = { "actor", "chef", "esports", "racer", "dj", "model", "idol" },
		-- the idol group (37, 55, 64, 71): its members in their line-up order, colours, fandom and how it visits
		Groups = {
			UNBROKEN = {
				name = "UNBROKEN",
				members = { "unbroken_kaede", "unbroken_haneul", "unbroken_gaeul", "unbroken_ira", "unbroken_suzu" },
				graphite = Kit.Palette.BlackStone, -- the group's graphite (37): the Palette's darkest matte grey
				signal = Kit.Palette.LaserRed, -- its signal red (37, 66): ECLIPSE's LaserRed, the user's one exception
				-- outside ECLIPSE (brief 23 answer 9): the fans' lightsticks, the LIGHTSTICK
				-- SODA's stirrer and the members' accents read it here, and nothing else
				fandom = "STEEL", -- 37
				whole = 0.5, -- 71: half the time the whole group visits
				few = { 1, 2 }, -- 71: otherwise one or two members
				-- 71: the whole group's bigger entourage, in place of Entourage's
				entourage = { Bodyguard = { 4, 4 }, Manager = { 2, 2 }, Stylist = { 1, 1 } },
				fanProp = "Lightstick", -- 71: their fans wave signal-red lightsticks
				-- the whole group's table (brief 23 b3): the members and these entourage roles sit (the stylist and the
				-- bodyguards stand), at a lower private room's two tables taken together (Seating.choose's pairs) or one
				-- table holding at least Kit.Npc.PartyMax (a terrace grill), the rest standing there
				sitRoles = { Manager = true },
				roomPair = true,
			},
		},
		-- a star's entourage (48), each role's count as { min, max }: 2-3 black-suited bodyguards in a diamond, a manager
		-- with a tablet, a stylist with a garment bag. They count toward Kit.Npc.Cap (69)
		Entourage = { Bodyguard = { 2, 3 }, Manager = { 1, 1 }, Stylist = { 1, 1 } },
		Guard = "Bodyguard", -- the entourage role that takes the diamond and the table's sides (48)
		-- the roles that follow behind the diamond (48), in their order behind it
		Followers = { "Manager", "Stylist" },
		-- the anonymous VIPs (47): generic looks with no identity, no card and no fans; a VIP or two with a bodyguard or
		-- two, seated anywhere a party sits
		Vip = { role = "Vip", size = { 1, 2 }, entourage = { Bodyguard = { 1, 2 } } },
		-- fans and paparazzi (49), each role's count per named visit as { min, max }: 2-4 fans and one photographer, who
		-- wait at the lobby and the host desk and are never counted in the cap (69)
		Lobby = { Fan = { 2, 4 }, Photographer = { 1, 1 } },
		LobbyDelay = 60, -- seconds after the star: "a minute after the star" (49)
		-- the visits (50, 51, 57): a quiet surprise, no banner
		PerNight = { [1] = 1, [2] = 1 }, -- visits per in-game night, weighted: once or twice at random (51)
		Window = { 0.05, 0.55 }, -- when in the night (Kit.Atmosphere.Night, as 0..1 of it) a visit arrives:
		-- after dusk has settled, early enough that its meal plays out in the dark
		Who = { Star = 2, Vip = 1 }, -- a visit's kind, weighted: named stars most nights, a VIP now and then (51)
		Overlap = 3, -- celebrity parties in the house at once at most (57), not counting one sent
		-- home or on its way out (its slot frees at once)
		WaitLimit = 300, -- seconds a visit waits for a table before it gives up and is gone (runtime only)
		-- where they sit (51): a named star at a lower HWA private room or a terrace grill (zones of Kit.Npc.Zones,
		-- weighted), often going on to ECLIPSE's VIP booths; an anonymous VIP anywhere, as any party (Kit.Npc.Itineraries).
		-- Neither takes a table the zone keeps free for players (Kit.Npc.FreeTablesFloor; 69)
		StarZones = { ["Lower.Rooms"] = 1, ["Portal.Terrace"] = 1 },
		StarItineraries = { Hwa = 2, ["Hwa>Eclipse"] = 3 }, -- "often" ending in ECLIPSE (51): three visits in five
		VipItineraries = Kit.Npc.Itineraries, -- an anonymous VIP goes where any party goes (51)
		-- the formation (48): the bodyguards on a diamond round the star (or the group), the followers behind it.
		-- Slots: which diamond points n bodyguards take, in order (a single guard leads; a pair front and back)
		Diamond = {
			reach = Kit.Lifts.SpotGap, -- studs from the star (or the group's edge) to each point: a body's room
			gap = Kit.Npc.PartyGap, -- a group of stars, and the followers, stand as a party does (HouseRules.spread)
			row = Kit.Npc.PartyRow,
			slots = {
				{ "Front" },
				{ "Front", "Back" },
				{ "Front", "Left", "Right" },
				{ "Front", "Left", "Right", "Back" },
			},
		},
		-- at the table while the star eats (48): bodyguards stand off the table's sides, the ends first, then the long
		-- sides, past the chairs (Plan's chair gap and depth) by half a body's room, facing out
		TableGap = Plan.CHAIR_GAP + Plan.CHAIR_DEPTH + Kit.Lifts.SpotGap / 2,
		-- a bodyguard's stand with no clear floor (a table's end over a patio heater, its top short of where the seats say, or
		-- against a wall) moves this many Kit.Npc.StandRoom steps at most along and across to the nearest clear floor
		-- (StandSearch), else it is left out and the guard stops near the table: enough to pass a table's chairs (a chair row's
		-- reach, past the table's half-depth, plus a path agent's half)
		StandSteps = 4,
		-- a star lent to the club (GuestSet) returns to its party after this many seconds: the user's 10 minutes, brief 70
		-- item 5
		LentLimit = 600,
		-- meetings (57, 72): a walking star passing within an aisle of another star's table toasts with it
		MeetReach = Plan.CLEAR_AISLE,
		-- the photocard (53, 58, 62, 65): one per star, held for the session (6c saves it); a thin Part whose two faces are
		-- SurfaceGuis drawn by DalbitCeleb.CelebCard from CardStyles (frames, gradients and built-in fonts, no images)
		Card = {
			size = { 0.6, 0.9 }, -- studs, width by height: a photocard in the hand (brief 23 item 1)
			thick = 0.02, -- studs: card stock, thin enough to read as paper from the side
			canvas = 400, -- px across a face's width (its height in proportion): sharp at arm's length
			-- in photo mode, light enough for a card per player
			-- the hand that holds it, shown the way a photocard is: R15's right hand (R6's right arm), the card pinched
			-- at the grip attachment's point (the fingers; the hand's foot without one), hanging from the fingers with
			-- its front facing ahead of the holder whatever the hand's turn (the hold's below, or the arm hanging at
			-- rest), pushed out from the pinch only as far as it must go to clear the hand and the forearm by gap
			-- (DalbitCeleb.CelebGrip, from the parts' sizes). lower: R15's right forearm, the part above the hand. gap:
			-- studs between the hand or forearm and the card, a finger pad's thickness, so the card reads as pinched
			-- rather than pressed into the hand; down: the share of the card's height from the pinch down to its centre
			-- (its upper edge just inside the pinch); tilt: degrees its top leans back toward the holder, the front
			-- turned up to a standing viewer's eyes
			grip = {
				part = "RightHand",
				r6 = "Right Arm",
				lower = "RightLowerArm",
				attachment = "RightGripAttachment",
				gap = 0.05,
				down = 0.4,
				tilt = 15,
			},
			-- the arm held out while a card is in the hand (brief 23 item 14): the holder's own client plays anim (the
			-- uploaded HoldFoodChest, Kit.Npc.Anim's, studio/anim/out/tools: the right forearm level in front of the chest;
			-- a 0 id leaves the arm hanging and the card at the side) looped at priority (an Enum.AnimationPriority
			-- name, above the emotes' and dances' Action, as the glass in hand's is), faded in and out over fade seconds.
			-- hand: the R15 right hand's turn in the character's frame in that hold, degrees in CFrame.Angles order, and
			-- wrist: its pitch at the wrist from the forearm, degrees; both HoldFoodChest's rest key (Kit.Food.Tools.HoldPose),
			-- so the server's grip turns the card to face ahead once the hand is in the hold
			hold = {
				anim = Kit.Npc.Anim.HoldFoodChest,
				priority = "Action2",
				fade = Kit.Emotes.FadeTime,
				hand = Kit.Food.Tools.HoldPose.hand,
				wrist = Kit.Food.Tools.HoldPose.wrist,
			},
			portrait = { 0.62, 0.48 }, -- the screen's usual box on the front (the living portrait's; each motif lays
			-- its own round it, CelebCardFaces.screen), a share of the face (width,
			-- height): the card's subject, room under it for the name and the signature
		},
		-- each card's art (58, 65), by CardStyles key: the cards' own colours as plain Color3 (brief 23 answer 10: the
		-- card art keeps its own colours, outside the frozen Palette; nothing but the cards reads them), each with why;
		-- a Palette colour where the card shares the house's (the Palette entry's colour); motif names what the face draws.
		-- fonts: Enum.Font names, built in (title: the name and wordmark; body: the small lines; sign: the signature);
		-- tag: the small line on the front under the name (nil: the star's role, an idol's); back: the back's lines under
		-- its big title (the star's name; an idol card's wordmark). No card names Moonlight (brief 23 item 1)
		CardStyles = {
			-- 58: matte graphite with a signal-red slash, the UNBROKEN wordmark, the member's name, a silver-ink signature
			Unbroken = {
				base = Kit.Palette.BlackStone[2], -- the group's matte graphite
				accent = rgb(214, 20, 44), -- the printed slash: the signal red as ink on matte stock, not a glow
				violet = rgb(96, 58, 168), -- the wordmark's foil underline: UNBROKEN's second colour
				ink = Kit.Palette.Stainless[2], -- the silver-ink signature, the wordmark and the type
				motif = "Slash",
				wordmark = "UNBROKEN",
				fonts = { title = "Michroma", body = "GothamMedium", sign = "Kalam" },
				back = { "FANDOM STEEL", "OFFICIAL PHOTOCARD" },
			},
			-- 58: a cream film still: a still framed in sprocket holes, signed in black
			FilmStill = {
				base = Kit.Palette.Ceramic[2],
				accent = Kit.Palette.Walnut[2],
				ink = Kit.Palette.Black[2],
				motif = "Sprockets",
				fonts = { title = "Garamond", body = "SpecialElite", sign = "IndieFlower" },
				tag = "SCENE 12  TAKE 3",
				back = { "A FILM STILL", "35MM  24 FRAMES" },
			},
			-- 58: a holographic player card: black stock under a silver-to-violet sheen, its stops in order across the card
			Holo = {
				base = Kit.Palette.Black[2], -- the card stock
				sheen = { -- the holographic foil, a gradient's stops left to right
					rgb(214, 220, 228), -- cool silver
					rgb(170, 196, 236), -- an ice-blue shift
					rgb(150, 120, 226), -- lavender
					rgb(110, 56, 196), -- deep violet
				},
				sheenAlpha = 0.55, -- the foil's transparency over the stock: a sheen, the portrait under it
				ink = Kit.Palette.LedWhite[2], -- the white type
				motif = "Holo",
				fonts = { title = "Sarpanch", body = "RobotoMono", sign = "PermanentMarker" },
				tag = "PRO PLAYER  SEASON 2100",
				back = { "APM 412", "WINS 1,204", "RANK 1" },
			},
			-- 58: a team-livery card: the hover-racing team's own livery
			Livery = {
				base = rgb(16, 28, 54), -- the team's deep navy
				accent = rgb(255, 122, 24), -- its signal orange stripe, the colour of LENA KWON's car
				ink = rgb(244, 244, 240), -- the livery's white numbers and type
				motif = "Livery",
				number = "07", -- her car's number, on the stripe
				fonts = { title = "Oswald", body = "TitilliumWeb", sign = "Kalam" },
				tag = "HOVER RACING",
				back = { "CAR 07", "SEOUL SKYWAY GRAND PRIX" },
			},
			-- 58: a black rave flyer, the six-sided mask motif (56)
			Flyer = {
				base = Kit.Palette.Black[2],
				accent = Kit.Palette.LaserRed[2],
				ink = Kit.Palette.LedWhite[2],
				motif = "Hexagon",
				fonts = { title = "GothamBlack", body = "Michroma", sign = "PermanentMarker" },
				tag = "GUEST SET  ALL NIGHT",
				back = { "B2B  2 TRACKS", "NO PHOTOS ON THE FLOOR" },
			},
			-- 58: a lookbook print: white stock, black type
			Lookbook = {
				base = Kit.Palette.Ceramic[2],
				accent = Kit.Palette.Charcoal[2],
				ink = Kit.Palette.Black[2],
				motif = "Lookbook",
				fonts = { title = "Bodoni", body = "JosefinSans", sign = "IndieFlower" },
				tag = "LOOK 01",
				back = { "LOOKBOOK 2100", "SEOUL  PARIS  TOKYO" },
			},
			-- 65: heavy washi in charcoal, his portrait in chef whites over a hand-inked dish sketch, a brush-ink signature
			-- and a vermilion hanko seal in the corner
			Washi = {
				base = Kit.Palette.Charcoal[2], -- the charcoal washi
				accent = Kit.Palette.Ceramic[2], -- the chef whites and the sketch's paper
				ink = Kit.Palette.Hood[2], -- the brush ink, on the sketch's paper
				seal = rgb(206, 52, 36), -- the hanko's vermilion seal paste
				mark = "龍", -- the seal's character: his given name, ryu (dragon)
				motif = "Washi",
				fonts = { title = "Merriweather", body = "Merriweather", sign = "PermanentMarker" },
				tag = "OMAKASE",
				back = { "SEASONAL KAISEKI", "KYOTO  SEOUL" },
			},
		},
		-- the STAFF panel's VISIT row (70), in order: RANDOM draws a visit as the night's do; a star's or the group's
		-- chip starts its visit, or sends it home when it is in
		StaffChips = {
			{ label = "RANDOM" },
			{ label = "UNBROKEN", group = "UNBROKEN" },
			{ label = "SEOAH", star = "han_seoah" },
			{ label = "ODA RYU", star = "oda_ryu" },
			{ label = "GLITCH", star = "glitch_moon" },
			{ label = "LENA", star = "lena_kwon" },
			{ label = "HEXA", star = "hexa" },
			{ label = "MARA", star = "mara_jung" },
		},
		-- the 6b2 animations (studio/anim/out/Celeb; brief 23 answer 8's set of ten), their ids from the user's upload
		-- (USER_REQUIRED_ACTIONS.md on main, 8d9c706). They join Kit.Npc.Anim below, one source with the 6a set; an id of 0
		-- is skipped there, for any added before its upload
		Anim = {
			StarWave = 86989254378405, -- a star's wave back to the room
			GuardScan = 108809290126081, -- a bodyguard's slow look round, hands clasped
			PaparazziShoot = 94570867093003, -- the photographer's camera up, a burst of shots
			FanCheer = 102610367243829, -- a fan's cheer, the lightstick up
			PhotoPose = 104807991825243, -- a star's pose for a photo (stage b3's prompt)
			AutographSign = 113283349740883, -- a star signing a card (stage b3's prompt)
			-- the terrace cart's bartender (decision 44) and a drink in hand while dancing (22): later stages'
			CartPour = 89673473474434,
			CartLadle = 85347343839333,
			CartWipe = 73575867050503,
			GlassHold = 139380522162708,
		},
		Once = { StarWave = true, PaparazziShoot = true, PhotoPose = true, AutographSign = true }, -- played once per pick
		-- what each visiting role plays where it stands (the house's Kit.Npc.Work shape: weighted animations, a name with no
		-- id such as Idle standing still, seconds between picks): the bodyguards at the table, the fans and the photographer
		-- at the lobby (49: flashes and excited gestures)
		Work = {
			Bodyguard = { anims = { GuardScan = 1, Idle = 2 }, gap = { 6, 15 } },
			Fan = { anims = { FanCheer = 2, Idle = 1 }, gap = { 4, 10 } },
			Photographer = { anims = { PaparazziShoot = 2, Idle = 1 }, gap = { 3, 8 } },
		},
		WalkAnims = { Manager = "Tablet" }, -- a role's animation over its walk: the manager reads the tablet (6a's Tablet)
		ArriveAnim = "StarWave", -- a star's gesture as its party stops in front of the host
		ToastAnim = "Toast", -- the meeting's toast (57, 72): 6a's Toast, through builder2's Toast when there
		-- the table (48): its top found from its seats' middles, inset by a chair's gap and half its depth (the seats'
		-- centres stand that far off the top's edge), for TableGap's posts
		SeatInset = Plan.CHAIR_GAP + Plan.CHAIR_DEPTH / 2,
		-- the photographer's post beside the host desk (49): half an aisle out from the south face of the meat display
		-- fridge, the desk's east neighbour (Plan.MEAT_FRIDGE), off the core door's route to the hall and the host desk's
		-- approach; Life faces it toward where the star stops for the host's bow
		PhotoPost = { rect = Plan.MEAT_FRIDGE, side = "S", gap = Plan.CLEAR_AISLE / 2 },
		LobbyFloor = Kit.Lifts.MAIN, -- the fans' floor: the main lift lobby by the host desk (49)
		-- the runtime (ServerScriptService.DalbitCeleb.Celeb): ServerStorage.<Folder> holds the CardGranted BindableEvent
		-- (6b2 interfaces 9); a session's card is the player attribute CardPrefix .. star id
		Folder = "DalbitCeleb",
		CardGranted = "CardGranted",
		ToastedWith = "ToastedWith", -- fired (player, starId) for each player in a toast a star takes part in (11)
		CardPrefix = "Card_",
		Tick = 1, -- seconds between the scheduler's and the meetings' passes
		-- builder2's held item (6b2 interfaces 6): the character's attributes and its welded model's name; HeldKind Card
		-- for a photocard
		Held = { item = "HeldItem", kind = "HeldKind", sip = "SipAt", model = "Held", card = "Card" },
		-- builder2's modules (6b2 interfaces 5, 6; docs/detail-notes/6b/interfaces.md on b2-food), each under
		-- ServerScriptService.<folder> and found when it is there: toast (Toast.start; the visits play ToastAnim themselves
		-- where it is not), tables (the grill registry: Tables.ofSeat(seat) -> the table's GrillKey; the seat group's key
		-- where it is absent) and eat (the held item's owner: Eat.drop(character) puts a held glass, bottle or food back
		-- before a card takes the hand; the held model is dropped where it is absent)
		Food = { folder = "DalbitFood", toast = "Toast", tables = "Tables", eat = "Eat" },
		-- the players' prompts on a visiting star (52), one ProximityPrompt each with its own key, so they never fight
		-- each other, the seats', doors' and lifts' E (Kit.Seats) or the held item's keys (Kit.Food.Eat's DropKey and
		-- ToastKey: a PHOTO with the autographed card in hand must not put it back): WAVE (the star waves back), PHOTO (the star holds
		-- its pose PhotoHold seconds for the player's photo mode), AUTOGRAPH (the star signs: the player's card, given and
		-- put in the hand) and TOAST (only for a player seated at the star's table or the next, checked on the press;
		-- shown while the star's party is seated). Each: its word, its keyboard and gamepad keys (Enum.KeyCode names) and
		-- the star's animation
		Prompts = {
			order = { "Wave", "Photo", "Autograph", "Toast" },
			Wave = { text = "WAVE", key = "F", pad = "ButtonX", anim = "StarWave" },
			Photo = { text = "PHOTO", key = "V", pad = "ButtonY", anim = "PhotoPose" },
			Autograph = { text = "AUTOGRAPH", key = "G", pad = "ButtonB", anim = "AutographSign" },
			Toast = { text = "TOAST", key = "H", pad = "ButtonR1", anim = "Toast" },
			Name = "StarPrompt_", -- each prompt's name: this and its action
			PointName = "StarPromptPoint", -- the Attachment in the star's root that holds them
			-- the four share the Attachment, where Roblox draws prompts over one another, so each stands in a column centred
			-- on it, in order's order Stack px apart along UIOffset's Y (CelebPrompts.rise), TOAST at the end so the column
			-- keeps no hole while it is hidden: a default prompt's height and a RowGap. 72 px is Roblox's default prompt
			-- frame's height, which no Kit value carries (the prompts keep the default look, DECISIONS 5q-b4-2)
			Stack = 72 + Kit.Display.RowGap,
			Height = Kit.Seats.PromptHeight, -- studs above the root: about the chest, as a seat's
			Distance = Kit.Seats.Distance, -- studs from the player: a step across a table, as a seat's
			-- TOAST reaches the next table: across the star's table and its chairs, an aisle, and the next table and its
			ToastDistance = 2 * (Plan.TABLE_DEPTH + Plan.CHAIR_GAP + Plan.CHAIR_DEPTH) + Plan.CLEAR_AISLE,
			HoldDuration = Kit.Seats.HoldDuration, -- a press
			LineOfSight = false, -- a person, not furniture: the star's own body would block the line
			Gap = 2, -- seconds between one player's presses on one star (a press sooner is
			-- ignored): a wave or a toast plays out before the next
			Reach = Kit.Seats.Reach, -- studs the server allows past a prompt's distance on a press
		},
		PhotoHold = 8, -- seconds the star replays PhotoPose for a player's photo: time to frame a shot
		-- the bodyguards' playful step into the way (52): a guard standing at the table, a player within reach of it,
		-- takes a short sidestep towards the player's line to the star, plays GuardScan, holds, and steps back. Never
		-- closer than clear to the player, so it never blocks or pushes; gap seconds before that guard does it again
		Sidestep = {
			reach = 2 * Kit.Lifts.SpotGap, -- studs from the guard: about two bodies' room, as the player comes up
			step = Kit.Lifts.SpotGap / 2, -- studs: half a body's room, a lean into the way rather than a wall
			clear = Kit.Lifts.SpotGap, -- studs it always leaves between itself and the player
			hold = 2, -- seconds it stands there, scanning, before it steps back
			gap = 12, -- seconds before the same guard steps again: playful, not every pass
			anim = "GuardScan",
		},
		-- the visits in, for the STAFF panel's VISIT chips (70): ReplicatedStorage.<folder>.<name> (a Configuration the
		-- Celeb runtime makes) carries `visiting`, the chip keys of the acts in (a star's id or a group's key), and
		-- `waiting`, the chip keys of the visits still waiting for a table (a star's id or a group's key, Random for a
		-- VIP), each comma-joined
		State = { folder = "DalbitCeleb", name = "State", visiting = "Visiting", waiting = "WaitingTable" },
		-- the STAFF panel's word for a VISIT press's answer and a visit waiting for a table, by CelebRules.REASON
		ReasonText = {
			Started = "STARTED",
			SentHome = "SENT HOME",
			Full = "ALL VISIT SLOTS IN USE",
			Unknown = "UNKNOWN GUEST",
			Waiting = "WAITING FOR A TABLE",
		},
		Random = "RANDOM", -- the VISIT row's draw chip's key and /visit's word for it
	}
	-- CHEF ODA RYU at the pass (74; 6b2 interfaces 13; CelebRuntime's chef): a star with a kitchenChance, once his party
	-- has sat `settle` seconds at his table (on either floor: from the lower one up the monolithic stair, on the navmesh),
	-- walks to the kitchen's door (door: the passage's middle
	-- in front of it), his bodyguards following and holding there (holds, in the order the guards take them: either side
	-- of the door along the kitchen's east wall, a body's room apart, facing across the passage; one per diamond slot),
	-- goes in to nod at the line (line: the east aisle's middle inside the door, facing the cooking line; nod: 6a's Bow
	-- played at `weight`, a small nod, given `hold` seconds), then to the pass (pass: its kitchen side in the east aisle,
	-- clear of the pass cook's post at its middle and of the door's parked leaf, facing it). There builder2's
	-- Kitchen.claimPlate gives him his table's oldest Ready plate, tried each pass for up to `wait` seconds; he plates it
	-- (plateAnim, 6a's Cook, for the ticket's plate seconds), or nods with none, and walks back out by the door to his
	-- seat. modules: builder2's FoodBus, Kitchen and Service under ServerScriptService.<folder> (6b2 interfaces 13)
	do
		local K, D, gap = Plan.KITCHEN, Plan.KITCHEN_DOOR, Kit.Lifts.SpotGap
		local wall = K[3] -- the east wall's passage face
		local aisle = (Plan.KITCHEN_ISLAND[3] + K[3] - Plan.ROOM_WALL) / 2 -- the east aisle's middle: island to wall
		local across = Plan.CORE[1] -- the passage's far side, the core's west face
		local doorY = (D[1] + D[2]) / 2
		local holds = {}
		for i = 1, #Kit.Celeb.Diamond.slots do
			-- south of the door, then north, each pair a body's room further out along the wall
			local out = (math.ceil(i / 2) - 0.5) * gap
			local y = if i % 2 == 1 then D[1] - out else D[2] + out
			table.insert(holds, { at = { wall + gap / 2, y }, face = { across, y } })
		end
		Kit.Celeb.Kitchen = {
			floor = Kit.Lifts.MAIN,
			settle = 30, -- seconds his party sits before he gets up: settled, its order taken
			wait = 60, -- seconds at the pass for a Ready plate of his table's before he nods and goes back
			door = { at = { (wall + across) / 2, doorY } },
			holds = holds,
			line = { at = { aisle, doorY }, face = { Plan.KITCHEN_WEST[3], doorY } },
			pass = { at = { aisle, Plan.KITCHEN_PASS[2] - Kit.Npc.CounterGap }, face = { aisle, Plan.KITCHEN_PASS[4] } },
			nod = { anim = "Bow", weight = 0.5, hold = 2 },
			plateAnim = "Cook",
			modules = { folder = "DalbitNpcs", bus = "FoodBus", kitchen = "Kitchen", service = "Service" },
		}
	end
	-- HEXA's guest set from the house's side (6b2 interfaces 15; ServerScriptService.DalbitClub's GuestSet plays it): the
	-- set star's own body walks from its party's ECLIPSE leg to the club's hand-over point (front, on floor) and the club
	-- takes it from there; the rail group's members walk to the rail spots (rail: { at, face } facing the deck, claimed
	-- in Claims as railKey .. i) and play moves every gap seconds. The club's values, Kit.ClubLife's
	do
		local G, B = Kit.ClubLife.GuestSet, Kit.ClubLife.B2B
		local club
		for name, v in Kit.Npc.Venues do
			if v.club then
				assert(club == nil, "Kit.Celeb.GuestSet: more than one club venue")
				club = name
			end
		end
		local rail = {}
		for i, p in G.Rail do
			rail[i] = { at = p, face = B.Deck }
		end
		Kit.Celeb.GuestSet = {
			front = { at = G.Front },
			floor = Kit.Lifts.LOWER,
			venue = club, -- the club's venue (Kit.Npc.Venues): the walks to the rail hold its doors
			rail = rail,
			railKey = G.RailKey,
			moves = G.RailMoves,
			gap = G.RailGap,
		}
	end
	-- A visit party's standing places on the VIP ledge in its ECLIPSE leg (Life, HouseRules.clubRoom): its bodyguards',
	-- and its dancers' when the dance inlay's tiles are taken (ClubLife's VipDancers hold most of them). A column each
	-- side of the inlay, a body's room (the rail spots' Room) in from an aisle kept along the west rail (the way to the
	-- restroom door) and the east rail; on the tiles' rows and a row either side, each place kept where it stands a
	-- SpotSpacing from every tile, rail spot (the rail group's walk, 56) and VIP speaker, a body's room off the ledge's
	-- edge, the booths and the host stand, and clear of a booth's approach (its Plan target's half aisle and a body's
	-- room). at: plan points on the ledge; key: a place's key in Claims with its index
	do
		local G, L, inlay = Kit.ClubLife.GuestSet, Plan.VIP_LEDGE, Plan.CLUB_VIP_DANCE
		local room, spacing = G.Room, Kit.ClubLife.SpotSpacing
		local function dist(p: { number }, q: { number }): number
			return math.sqrt((p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2)
		end
		local function rectGap(r: { number }, p: { number }): number
			local dx = math.max(r[1] - p[1], 0, p[1] - r[3])
			local dy = math.max(r[2] - p[2], 0, p[2] - r[4])
			return math.sqrt(dx * dx + dy * dy)
		end
		local avoid = {}
		for _, list in { Plan.CLUB_VIP_DANCE_SPOTS, G.Rail, Plan.CLUB_VIP_SPEAKERS } do
			for _, q in list do
				table.insert(avoid, q)
			end
		end
		local rects = { Plan.VIP_HOST_STAND }
		for _, x in Plan.VIP_BOOTH_X do
			table.insert(rects, { x, Plan.VIP_BOOTH_Y, x + Plan.BOOTH, Plan.VIP_BOOTH_Y + Plan.BOOTH })
		end
		local approaches = {}
		for _, t in Plan.TARGETS do
			if t.name == "club VIP booth" then
				table.insert(approaches, t.points[1])
			end
		end
		assert(#approaches == #Plan.VIP_BOOTH_X, "Kit.Celeb.ClubStands: a VIP booth without its Plan target")
		local ys, seen = {}, {}
		for _, q in Plan.CLUB_VIP_DANCE_SPOTS do
			if not seen[q[2]] then
				seen[q[2]] = true
				table.insert(ys, q[2])
			end
		end
		table.sort(ys)
		table.insert(ys, 1, ys[1] - spacing)
		table.insert(ys, ys[#ys] + spacing)
		local at = {}
		for _, x in { L[1] + Plan.CLEAR_AISLE + room, L[3] - Plan.CLEAR_AISLE - room } do
			assert(x + room <= inlay[1] or x - room >= inlay[3], "Kit.Celeb.ClubStands: a column on the dance inlay")
			for _, y in ys do
				local p = { x, y }
				local ok = y - room >= L[2] and y + room <= L[4]
				for _, q in avoid do
					ok = ok and dist(p, q) >= spacing
				end
				for _, r in rects do
					ok = ok and rectGap(r, p) >= room
				end
				for _, q in approaches do
					ok = ok and dist(p, q) >= Plan.CLEAR_AISLE / 2 + room
				end
				if ok then
					table.insert(at, p)
				end
			end
		end
		assert(#at > 0, "Kit.Celeb.ClubStands: no standing place on the VIP ledge")
		Kit.Celeb.ClubStands = { at = at, key = Kit.ClubLife.Venue .. ":VipStand:" }
	end
	-- UNBROKEN's signal red, the one reference the fans' lightsticks, the LIGHTSTICK SODA's stirrer (builder2's) and the
	-- members' accents read (brief 23 answer 9), so one change switches them all
	Kit.Celeb.SignalRed = Kit.Celeb.Groups.UNBROKEN.signal
end
