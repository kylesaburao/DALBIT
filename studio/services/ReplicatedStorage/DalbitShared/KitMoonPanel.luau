--!strict
-- The MOON disc and panel (phase 6c1; docs/detail-notes/6c-design.md decisions 17, 20, 22, 26, 28 and 29; brief 25
-- Answers 1; README section 30; studio/player/client/MoonHud.client.luau), for every player: the MOON disc on the right
-- edge (Kit.Display.EdgeButtons' Moon, between EMOTE and PHOTO, placed by EdgeSlot) opens one black-glass panel in the
-- lift HUD's look beside it, every text through HudText: MOON and the balance's big figure at the top ("1,240" at
-- TitleTextSize), the warn mark while the profile can't save, then the tabs (Kit.Profile.Client.Tabs): SHOP, OWNED,
-- ALBUM, STATS and EVENTS (Kit.Events).
-- The points toast is a small black-glass pill under the top bar. The profile's own values and the server's contract
-- are Kit.Profile.Client's (copied here, so the disc, the panel and its EVENTS tab stand without the profile server);
-- the catalogue and the star roster arrive from the server on ReplicatedStorage.<Folder>.<Config>, the player's view
-- (with its STATS rows) on State.
-- ServerScriptService.DalbitPlayer.Moon publishes this table on ReplicatedStorage.DalbitPlayer.Moon (a Configuration,
-- one attribute per entry). The pure rules are ReplicatedStorage.DalbitPlayer.MoonRules (offline tests
-- studio/player/tests/moon.luau).
-- Its own name: Kit.Moon is the moon jar's (Build/Moon).
-- Kit.MoonPanel's statements, as the function Kit calls where they stand in Kit's order (studio/build/Kit.luau), with
-- Kit itself: they set Kit.MoonPanel and read the sections
-- before them as they did inline. Read the values through Kit.
-- The one copy. It lives in ReplicatedStorage.DalbitShared, beside the clients' copy of Kit, so that copy's
-- `require(script.Parent.KitMoonPanel)` finds it; the server's and Edit's Kit (ServerStorage.DalbitBuild.Kit) reach it
-- through the forwarder ServerStorage.DalbitBuild.KitMoonPanel (studio/build/KitMoonPanel.luau).
-- ModuleScript at ReplicatedStorage.DalbitShared.KitMoonPanel. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/KitMoonPanel.luau in the project folder.

-- Kit, which is nonstrict and built field by field: every section is read as it stands when this runs
type Kit = { [string]: any }

return function(Kit: Kit)
	Kit.MoonPanel = {
		ButtonText = "MOON", -- the edge disc's word
		PriceFormat = "MOON %s", -- a SHOP item's price chip, the same way: its words without the coin (Amount)
		RobuxFormat = "R$ %s", -- a Robux price's chip (SHOP's premium items, STORE's rows), the same way
		Thousands = ",", -- between a number's groups of three digits ("1,240")
		Unavailable = "PROFILE UNAVAILABLE", -- in place of the total until the first State arrives; the profile tabs
		-- are Disabled until then
		-- SHOP (decisions 26 and 28): the items by slot, each with its price chip; a tapped item shows BUY and GIFT
		Owned = "OWNED", -- an owned item's price chip, and the mark on its card
		Worn = "WORN", -- the mark on a card of the item worn in its slot
		New = "NEW", -- the chip on the card of an item new in this month (Catalogue.isNew)
		Buy = "BUY",
		Gift = "GIFT",
		GiftHeading = "GIFT TO", -- over the picker of the other players in this server
		NoPlayers = "NO ONE ELSE HERE", -- the picker with nobody to pick
		-- the opened item's rows (a highlight row under its slot's cards), each label beside its row action: BUY, GIFT,
		-- and for STAFF EQUIP; under GIFT TO each other player's name beside SEND
		ForYou = "FOR YOU",
		ForSomeoneHere = "FOR SOMEONE HERE",
		ForStaff = "FOR STAFF",
		Send = "SEND",
		-- a shop request's scroll (ProfileState.openShop) waits for the layout to read alike two frames running, at most
		-- this many frames with its row drawn: the panel's automatic sizes settle within a few, and past it the scroll
		-- still lands with the canvas as it stands
		ScrollSettleFrames = 10,
		-- OWNED: the items by slot, EQUIP lit on what's worn; a gift carries its ribbon line
		Equip = "EQUIP",
		GiftFrom = "GIFT FROM %s", -- string.format with the sender's name (the server's `gifts`)
		NothingOwned = "NOTHING YET",
		-- STORE (brief 61 item 15): three sections of one-line rows, each with its price chip and its row action
		StoreHeadingPasses = "PASSES",
		StoreHeadingPacks = "MOON PACKS",
		StoreHeadingMoments = "MOMENTS",
		StoreFree = "FREE", -- the VIP daily confetti's action
		StoreFreeLine = "VIP DAILY CONFETTI", -- its row's words
		StoreFull = "FULL", -- a moment's action while the server's queue is full
		StoreNow = "NOW", -- the moment on show
		StoreNext = "NEXT", -- the moments waiting
		-- ALBUM (decision 29): a grid of cards, a collected one flips on a tap, a missing one an empty silhouette; a
		-- group's members as a set under its name
		Hold = "HOLD", -- under the grid for the tapped card: lit while it is in hand
		Collected = "COLLECTED", -- a flipped card's back, over the day it was collected
		DateFormat = "!%Y.%m.%d", -- that day: os.date's format of the card's time, in UTC
		SetFormat = "%d OF %d", -- a set's heading: string.format with the cards held and the set's size
		Missing = "?", -- a silhouette's one glyph
		MissingGlyphSize = 28, -- its px (the Album board): ControlTextSize scaled by MissingGlyphScale
		AlbumColumns = 6, -- cards across a section of the grid (the wide panel's grid lane and a phone's panel)
		AlbumStars = "STARS", -- the heading over the solo stars' cards, beside its SetFormat count
		Flip = "FLIP", -- the pane's button that turns the shown card to its back and again to its front
		Back = "BACK", -- a phone's large card or item view: back to its grid
		CardAspect = 4 / 3, -- a card's height over its width: a portrait photocard
		-- STATS (decision 21): State's statRows as plain rows in Kit.Profile.StatGroups' order; a yes-or-no stat reads YES
		-- or NO
		Yes = "YES",
		No = "NO",
		YesNoStats = "umbraFound", -- comma-separated
		-- the panel, px at ReferenceHeight under the HUD scale (the spacing system's grid): the HUD spec's MOON panel, its
		-- tab track across the content
		PanelWidth = 96 * Kit.Display.Unit,
		-- SHOP's and OWNED's Cards on a phone (PhoneShop, PhoneOwned; EdgeSlot.phone), device px: the 2-across Card, its
		-- picture over its name over its price (components.md "Card")
		PhoneCardHeight = 32 * Kit.Display.Unit,
		PhoneCardPicture = 16 * Kit.Display.Unit,
		-- the shop's played items outside the panel (decision 25), which ServerScriptService.DalbitPlayer.Emotes adds after
		-- Kit.Emotes' own: the dances (a Catalogue.Anims name in Kit.ClubLife.Anim) among the free ones on their style's
		-- DANCE tab (Catalogue.Style; brief 25 answer 4), the emotes (one in Kit.Profile.Emotes) on an emote wheel page of
		-- their own named ButtonText. One the player may not use shows dimmed with its price (after its name on a DANCE
		-- chip, under it on a wheel chip), and a tap on it opens this panel on ShopTab at that item
		-- (ReplicatedStorage.DalbitPlayer.ProfileState)
		EmotePage = "MoonEmotes", -- the wheel page's key
	}
	-- a Robux spend's button: its word, then its R$ price ("BUY R$ 49"; brief 61 item 126)
	Kit.MoonPanel.RobuxActionFormat = "%s %s"
	-- the widest Robux price STORE's row actions' column is sized for (MoonRules.spendWidth): a 5-digit price, the worst
	-- case docs/ops/ui-loop.md asks every view to fit; no Kit.Store price is wider (studio/player/tests/moon.luau)
	Kit.MoonPanel.RobuxWidestPrice = 10000
	do
		local V, P = Kit.MoonPanel, Kit.Profile.Client
		-- the spacing system (Kit.Display's grid, text sizes and HUD scale), one source
		Kit.displaySpacing(V)
		V.DisplayOrder = Kit.House.HudDisplayOrder
		-- the disc, the tabs and the server's contract (Kit.Profile.Client)
		V.EdgeSelf = P.EdgeName
		assert(
			table.find(string.split(Kit.Display.EdgeButtons, ","), V.EdgeSelf),
			"Kit.MoonPanel: no edge disc " .. V.EdgeSelf
		)
		V.Tabs = table.concat(P.Tabs, ",")
		local words = {
			Shop = "SHOP",
			Store = "STORE",
			Owned = "OWNED",
			Album = "ALBUM",
			Stats = "STATS",
			Goals = "GOALS",
			Events = "EVENTS",
			Wraps = "WRAPS", -- the wrap book's tab (brief 74; the food client's WrapsTab)
			Vip = "VIP", -- the sky car's tab (brief 69)
		}
		for _, tab in P.Tabs do
			V["Tab_" .. tab] = assert(words[tab], "Kit.MoonPanel: no word for the tab " .. tab)
		end
		V.EventsTab = "Events" -- the tab that stands without the profile server
		assert(table.find(P.Tabs, V.EventsTab), "Kit.MoonPanel: no tab " .. V.EventsTab)
		V.ShopTab = "Shop" -- the tab a tap on a dimmed dance or emote opens
		assert(table.find(P.Tabs, V.ShopTab), "Kit.MoonPanel: no tab " .. V.ShopTab)
		-- the wheel page is apart from Kit.Emotes' pages and DANCE tabs: a slice shows on the tab or page its group names,
		-- so a shared key would put an emote on a DANCE tab or among the gestures
		for _, g in Kit.Emotes.DanceTabs do
			assert(g.key ~= V.EmotePage, "Kit.MoonPanel: " .. V.EmotePage .. " is a Kit.Emotes DANCE tab")
		end
		for _, g in Kit.Emotes.Groups do
			assert(g.key ~= V.EmotePage, "Kit.MoonPanel: " .. V.EmotePage .. " is a Kit.Emotes wheel page")
		end
		V.Folder, V.Config, V.Request, V.State, V.Toast = P.Folder, P.Config, P.Request, P.State, P.Toast
		V.RequestGap, V.ToastSeconds, V.PulseBreaths = P.RequestGap, P.ToastSeconds, P.PulseBreaths
		-- Config's JSON attributes the panel reads: the catalogue and the star roster
		V.CatalogueAttribute, V.StarsAttribute = P.CatalogueAttribute, P.StarsAttribute
		-- the catalogue on show (Kit.Profile.Display): a prompt with this tag opens SHOP at its Item attribute's item; its
		-- words name the tab it opens
		local D = Kit.Profile.Display
		V.ShopPromptTag, V.ShopPromptItemAttribute = D.PromptTag, D.ItemAttribute
		assert(D.PromptText == V["Tab_" .. V.ShopTab], "Kit.Profile.Display.PromptText: not the SHOP tab's word")
		-- the card in hand: the character's attributes (Kit.Profile.Held) and HeldKind's value for a photocard
		local H = Kit.Profile.Held
		V.HeldItemAttribute, V.HeldKindAttribute, V.HeldCard = H.item, H.kind, H.card
		-- STATS' words: each group's heading and each stat's label (Kit.Profile.Stats)
		local groups = { Table = "AT THE TABLE", Work = "ON SHIFT", Night = "OUT AND ABOUT" }
		local stats = {
			meals = "MEALS EATEN",
			perfectPieces = "PERFECTLY GRILLED",
			burntPieces = "BURNT",
			toasts = "TOASTS",
			refills = "BANCHAN REFILLS",
			shifts = "SHIFTS",
			traysCarried = "TRAYS CARRIED",
			drinksMixed = "DRINKS MIXED",
			guestsSeated = "GUESTS SEATED",
			tracksPlayed = "TRACKS PLAYED",
			greatSets = "GREAT SETS",
			venues = "VENUES VISITED",
			celebsMet = "CELEBRITIES MET",
			photocards = "PHOTOCARDS",
			umbraFound = "UMBRA FOUND",
			nightsOut = "NIGHTS OUT",
		}
		for _, group in Kit.Profile.StatGroups do
			V["Group_" .. group] = assert(groups[group], "Kit.MoonPanel: no heading for the stat group " .. group)
			for _, name in Kit.Profile.Stats[group] do
				V["Stat_" .. name] = assert(stats[name], "Kit.MoonPanel: no label for the stat " .. name)
			end
		end
		-- the welcome's pulse: PulseBreaths of Kit.Events' breath (MoonRules.welcomeUntil)
		V.PulsePeriod = Kit.Events.PulsePeriod
		-- the toast fades as the staff's banner does, and waits while a banner holds the top of the screen (SkySync's
		-- BannerAt, shown Hold then faded over Fade)
		local B = Kit.Atmosphere.Banner
		V.ToastFade = B.Fade
		V.BannerAttribute, V.BannerHold, V.BannerFade = "BannerAt", B.Hold, B.Fade
		assert(
			Kit.Atmosphere.Attributes[V.BannerAttribute],
			"Kit.MoonPanel: SkySync has no attribute " .. V.BannerAttribute
		)
	end
	-- The wide panel (brief 61 items 107 to 113 and 134 to 136; the boards docs/detail-notes/61/moon-ui and their note n1;
	-- ReplicatedStorage.DalbitPlayer.MoonLayout reads the geometry), px at ReferenceHeight on the spacing system's grid
	-- unless named otherwise
	do
		local V, D = Kit.MoonPanel, Kit.Display
		local U = D.Unit
		-- the Roblox topbar's height the boards are drawn under; the panel reads GuiService.TopbarInset at run time
		V.TopbarReference = 58
		-- a full-height tab (SHOP, OWNED, STORE): the reference screen under the topbar, ScreenMargin above and below
		V.PanelHeightFull = D.ReferenceHeight - V.TopbarReference - 2 * D.ScreenMargin
		-- SHOP's lanes, left to right: the slot index (its widest slot word with a NEW pill, brief 61 item 136), the card
		-- grid flexing GridMin..GridMax (two cards across hold the catalogue's longest name at GridMin) and the item pane,
		-- ColumnGap apart inside PanelPadding
		V.IndexWidth = 40 * U
		V.GridMin = 128 * U
		V.GridMax = 145 * U
		V.PaneWidth = 89 * U
		V.ColumnGap = 4 * U
		local fixed = 2 * D.PanelPadding + V.IndexWidth + V.PaneWidth + 2 * V.ColumnGap
		V.PanelWidthMin = fixed + V.GridMin -- the narrowest wide panel: below it the panel goes compact
		V.PanelWidthMax = fixed + V.GridMax
		assert(
			V.PanelWidthMin == 275 * U and V.PanelWidthMax == 292 * U,
			"Kit.MoonPanel: the lanes don't sum to the boards' widths"
		)
		-- the edge disc column beside the panel (EdgeSlot's spacing): ScreenMargin at the screen's edge and at the panel's,
		-- a disc and ButtonGap between the disc and the panel
		V.DiscColumn = 2 * D.ScreenMargin + D.ButtonSize + D.ButtonGap
		assert(V.DiscColumn == 28 * U, "Kit.MoonPanel: the disc column isn't the boards' width")
		-- the header (MOON, the balance's figure, the tab track) and the narrowest a content-sized tab gets
		V.HeaderHeight = D.TitleTextSize
		V.HeaderMinWidth = 220 * U
		-- the figure at the compact size (device px: phone and tablet), and the balance from which it reads in millions
		V.CompactFigureSize = 24
		V.FigureCompactUnit = 1000000
		V.FigureCompactFrom = 10 * V.FigureCompactUnit
		V.FigureCompactFormat = "%.1fM"
		-- the 2-across item cards: picture over name over price, the hover ring at the edge discs' hover strength
		V.CardColumns = 2
		V.CardHeight = 52 * U
		V.CardPicture = 36 * U
		V.CardGap = 2 * U
		V.CardHoverRingTransparency = D.HoverRingTransparency
		-- the NEW pill on a slot word in the index (a tag's height) and on a card (a small pill's)
		V.NewPillIndexHeight = D.TagHeight
		V.NewPillCardHeight = D.PillSmallHeight
		-- the pane: its preview, the gap between its rows, its main button and the confirm button, sized for the worst
		-- case's words (studio/player/tests/moon_layout.luau measures SpendActionFormat with Confirm and MOON's
		-- MoonWidestPrice)
		V.PreviewHeight = 60 * U
		V.PaneGap = 3 * U
		V.MainButtonWidth = D.RowActionWidth
		V.ConfirmWidth = 53 * U
		V.StorePreviewHeight = 55 * U -- a STORE tile's preview in the wide pane (BC-MOON-10; the Store board)
		V.SpendButtonWidth = 40 * U -- a Robux spend (BUY R$ n) and GET MOON in the pane (BC-MOON-12; States C, M, O)
		V.Confirm = "CONFIRM"
		V.SpendActionFormat = "%s %s" -- a MOON spend's button: its word, then its MOON price ("CONFIRM MOON 450")
		V.MoonWidestPrice = 12500 -- the worst-case MOON price every view fits (note n1, the Worst board)
		-- a scroller's pad round its rows (room for a focus ring ButtonFocusGap out) and its bar's lane on the right
		V.ScrollPad = 2 * U
		V.ScrollLane = 2 * U
		assert(V.ScrollPad >= D.ButtonFocusGap + D.RingWidth, "Kit.MoonPanel: ScrollPad clips a focus ring")
		V.MissingGlyphScale = V.MissingGlyphSize / D.ControlTextSize -- the album's "?" made at the Control size
		-- motion, seconds (note n1 "Motion"): the panel's resize between tabs, the body's cross-fade, CONFIRM's input
		-- guard, the wait before BUYING shows, one turn of a preview
		V.ResizeSeconds = 0.16
		V.CrossFadeSeconds = 0.12
		V.ConfirmGuardSeconds = D.ConfirmGuard
		V.PendingDelaySeconds = D.PendingDelay
		V.PreviewTurnSeconds = 12
		-- the live previews updated per frame (the pane and the hovered or focused card; compact: the pane alone), and the
		-- grid rows built past those in view
		V.LivePreviewsWide = 2
		V.LivePreviewsCompact = 1
		V.RowsAhead = 1
		-- the header's word while the profile can't save
		V.SavingOff = "SAVING OFF"
		-- Studio only, for captures in Play (brief 61 item 172.1): this LocalPlayer attribute, a whole MOON count, is the
		-- balance the panel shows (ReplicatedStorage.DalbitPlayer.ProfileState; MoonRules.fixtureBalance), so the
		-- affordable, confirm and GIFT TO states draw; outside Studio it is never read, and the server's balance and every
		-- purchase stay the profile server's (it still refuses a buy the real balance can't pay)
		V.BalanceFixtureAttribute = "MoonBalanceFixture"
		-- the day glass's outdoor places are profile areas
		for _, area in string.split(D.GlassDayAreas, ",") do
			assert(table.find(Kit.Profile.VisitAreas, area), "Kit.Display.GlassDayAreas: no profile area " .. area)
		end
		-- the header: SectionGap between MOON and the figure, HeaderGap between them and the tab track; the edge line
		-- under it PaneGap clear above and below
		V.HeaderGap = 2 * D.SectionGap
		-- the wide panel's frame round its body, reference px: its padding, the header and the edge line's row
		V.PanelChrome = 2 * D.PanelPadding + V.HeaderHeight + 2 * V.PaneGap
		-- the compact panel's tighter spacing (the phone and Tablet boards, device px): its padding, the gap before the
		-- tab track and each tab's side padding (its frame round its body, CompactChrome, follows the compact track's)
		V.CompactPadding = 3 * U
		V.CompactHeaderGap = 3 * U
		V.CompactTabPaddingX = D.RowGap
		-- a compact pane's views track's least padding where its preview lacks room for TabPaddingX (MoonItemPaneRules)
		V.CompactTabPaddingXMin = U
		-- a gamepad's keys while the panel is open (the Focus board): LB and RB step through the tabs, B closes
		V.TabBackKey = "ButtonL1"
		V.TabNextKey = "ButtonR1"
		V.CloseKey = "ButtonB"
	end
	-- The wide panel's parts (brief 61 S2; studio/player/client/MoonParts.luau, MoonCard.luau and MoonLook.track read them)
	do
		local V = Kit.MoonPanel
		local U = Kit.Display.Unit
		-- the NEW pill beside a slot word in the index: its words this far in from its round ends, so the longest slot word
		-- and its pill share the index lane with RowGap between them (studio/player/tests/moon_parts.luau)
		V.NewPillIndexPaddingX = U
		-- a tab track's option: its words this far in from its round ends (the Tabs board)
		V.TabPaddingX = 4 * U
		-- the scroll fades (BC-MOON-18): the slot index lane's at its bottom (Shop, Owned) and the phone slot strip's at its
		-- ends (PhoneShop, PhoneOwned), each into the glass
		V.IndexFade = 12 * U
		V.StripFade = 10 * U
		-- the phone boards' scroll fade (PhoneStats, PhoneGoals, PhoneItem, PhoneShop): the compact tab track's ends while
		-- it scrolls, and the bottom of every MOON scroller on a phone while more lies under it (MoonLayout.scrollFade)
		V.ScrollFade = 6 * U
		-- the compact tab track (BC-MOON-22; the phone and Tablet boards): half a step inside its line and between its tabs,
		-- a hairline line (the track's height HudLayout.tabsHeight's)
		V.CompactTrackPadding = U / 2
		V.CompactTrackLine = Kit.Display.Hairline
		-- the compact panel's header (the compact track's height) and its frame round its body (brief 61 item 168.1; the
		-- phone boards' 86 px): CompactPadding inside its RingWidth edge at the top and bottom, the header, one RowGap
		V.CompactHeaderHeight = Kit.Display.TargetHeight + 2 * (V.CompactTrackPadding + V.CompactTrackLine)
		V.CompactChrome = 2 * (V.CompactPadding + Kit.Display.RingWidth) + V.CompactHeaderHeight + Kit.Display.RowGap
		-- STORE's icon tiles: TileColumns across, each TileHeight tall with its TileIcon square at the left
		V.TileHeight = 16 * U
		V.TileIcon = 14 * U
		V.TileColumns = 3
		-- SHOP's and OWNED's item tiles in a compact panel off a phone (the Tablet board): taller, the icon centred down them
		V.CompactCardHeight = 21 * U
	end
	-- The item pane, SHOP and OWNED (brief 61 S4; ReplicatedStorage.DalbitPlayer.MoonPane, MoonPaneRules, MoonShopRules,
	-- MoonShopTab and MoonOwnedTab; the boards Shop, Owned, States A to S and the Phone* item boards): the pane's words,
	-- the slot headings' counts and the wait for the server's answer
	do
		local V = Kit.MoonPanel
		-- the preview's views and its hint (the pane's ON ME / ON SHOW track)
		V.OnMe = "ON ME"
		V.OnShow = "ON SHOW"
		V.OnTable = "ON TABLE"
		V.DragToTurn = "DRAG TO TURN"
		-- while the last input is a gamepad (BC-MOON-16; the Inputs board): the hint's key caps and words in DRAG TO TURN's
		-- place (RS TURN, then Y and the views joined by ViewsJoin), the caps either side of the tab track (LB, RB), and
		-- ViewKey (an Enum.KeyCode name) toggling the views
		V.TurnCap = "RS"
		V.Turn = "TURN"
		V.ViewCap = "Y"
		V.ViewsJoin = " OR "
		V.TabBackCap = "LB"
		V.TabNextCap = "RB"
		V.ViewKey = "ButtonY"
		-- the EQUIP row's label: a worn item ON ME, a table item AT YOUR TABLE (the Owned board)
		V.AtYourTable = "AT YOUR TABLE"
		-- a slot heading's count on the right ("7 ITEMS"), and a played slot's (MOVE, EMOTE: played, never worn)
		V.ItemsFormat = "%d ITEMS"
		V.ItemFormat = "%d ITEM"
		V.PlayedNotWorn = "PLAYED, NOT WORN"
		-- the pane's line for the kinds whose catalogue entry has no look of its own (MoonPreviewRules.Kind)
		V.KindLine_Dance = "PLAYED FROM THE DANCE PANEL"
		V.KindLine_Emote = "PLAYED FROM THE EMOTE WHEEL"
		V.KindLine_Title = "SHOWN UNDER YOUR NAME TO EVERYONE"
		-- the price row's right end, and a Robux price's (Roblox's own prompt is the confirm: States C)
		V.YouHaveFormat = "YOU HAVE %s"
		V.RobloxConfirms = "ROBLOX CONFIRMS THE PRICE"
		-- the confirm (States A and G; brief 61 items 109 and 134 Q4): the question on its own row, the price on CONFIRM
		V.QuestionBuyFormat = "BUY %s?"
		V.QuestionGiftFormat = "GIFT TO %s?"
		-- a confirm's before and after: each a MOON amount (AmountRules.amount), the first worded with AmountAfterFormat
		-- and the second its figure alone while there is no coin
		V.LeavesFormat = "%s LEAVES %s"
		V.AmountAfterFormat = "%s MOON"
		V.GiftFromFormat = "%s FROM YOUR %s" -- a MOON gift's confirm line: its price, then the balance (States G)
		V.UsernameFormat = "@%s"
		V.Cancel = "CANCEL"
		-- waiting for the server (P) or Roblox's prompt (C)
		V.Buying = "BUYING"
		V.PendingLine = "WAITING FOR THE SERVER; NOTHING IS SPENT YET"
		V.Waiting = "WAITING"
		-- bought (D), failed (Q), sent (R), recipient left (S)
		V.AlsoInOwned = "ALSO IN OWNED"
		V.DidntGoThrough = "DIDN'T GO THROUGH"
		V.TryAgain = "TRY AGAIN"
		V.SentToFormat = "SENT TO %s"
		V.Done = "DONE"
		V.ForSomeoneElse = "FOR SOMEONE ELSE"
		V.LeftFormat = "%s LEFT"
		V.PickAgain = "PICK AGAIN"
		V.NothingSpent = "NOTHING WAS SPENT"
		-- short of MOON (B), a premium gift without the GIFT PASS (H1), nobody to gift to (H2), not on sale (E)
		V.ShortFormat = "SHORT %s" -- the shortfall, a MOON amount (worded with AmountAfterFormat while there is no coin)
		V.GetMoon = "GET MOON"
		V.NeedsMoon = "NEEDS MOON"
		V.GiftNeedsMoon = "GIFT NEEDS MOON"
		V.GiftNeedsPass = "GIFT NEEDS GIFT PASS"
		V.ViewPass = "VIEW PASS"
		V.NoOneWithout = "NO ONE HERE WITHOUT IT"
		V.NotOnSale = "NOT ON SALE YET"
		-- OWNED with nothing (States N)
		V.OpenShop = "OPEN SHOP"
		-- the item pane (brief 61 items 170, 175 to 177 and 179; the item states of the boards Shop, PhoneItem, PhoneShort
		-- and Tablet; ReplicatedStorage.DalbitPlayer.MoonItemPaneView and MoonItemPaneRules): the PriceBlock's META words
		-- before an amount (NEED the shortfall, LEFT the balance after a confirm, YOU HAVE the balance, BECOMES the balance
		-- with a pack), the Notices' words, the wide pane's preview height (the stack's width across) and the ActionStack's
		-- slots, its fixed height in every state
		V.Need = "NEED"
		V.BalanceLeft = "LEFT"
		V.YouHave = "YOU HAVE"
		V.Becomes = "BECOMES"
		V.Bought = "BOUGHT"
		V.NoOneHere = "NO ONE HERE"
		V.ItemPreviewHeight = 50 * Kit.Display.Unit
		V.ItemStackSlots = 2
		-- a failed answer's line, one per ProfileResult.Reason (studio/player/tests/moon_pane.luau checks each has one), and
		-- NoAnswer for a request the server never answered within BuyAnswerSeconds
		V.Reason_NoAnswer = "THE SERVER DIDN'T ANSWER; NO MOON WAS SPENT"
		V.Reason_Limited = "TOO QUICK; NOTHING WAS SPENT"
		V.Reason_Unknown = "NOT IN THE SHOP; NOTHING WAS SPENT"
		V.Reason_NotSold = "NOT ON SALE; NOTHING WAS SPENT"
		V.Reason_Owned = "YOU HAVE IT ALREADY; NOTHING WAS SPENT"
		V.Reason_Short = "NOT ENOUGH MOON; NOTHING WAS SPENT"
		V.Reason_Self = "NOT TO YOURSELF; NOTHING WAS SPENT"
		V.Reason_RecipientOwns = "THEY HAVE IT ALREADY; NOTHING WAS SPENT"
		V.Reason_NotReady = "YOUR PROFILE IS LOADING; NOTHING WAS SPENT"
		V.Reason_NotSaving = "SAVING IS OFF; NOTHING WAS SPENT"
		V.Reason_BuyOff = "BUYING IS OFF FOR THIS ACCOUNT"
		V.Reason_GiftOff = "GIFTING IS OFF FOR THIS ACCOUNT"
		V.Reason_NoGiftPass = "GIFT NEEDS GIFT PASS"
		V.Reason_NotGiftable = "THIS CAN'T BE GIFTED"
		V.Reason_MomentFull = "THE QUEUE IS FULL; NOTHING WAS SPENT"
		V.Reason_Cancelled = "CANCELLED; NOTHING WAS SPENT"
		-- the longest the pane waits for the server's first answer to a Buy, Gift, BuyRobux or GiftTargets before it shows
		-- NoAnswer (the request was dropped unanswered: ReplicatedStorage.DalbitPlayer.MoonPane's header). The client sends
		-- one request each RequestGap, so a few queued ones and a round trip fit well inside it; a Pending answer (a Roblox
		-- prompt open, a gift held for its save) stops the clock, so a slow save or a player reading Roblox's prompt never
		-- times out
		V.BuyAnswerSeconds = 8
		assert(
			V.BuyAnswerSeconds > V.RequestGap and V.BuyAnswerSeconds > V.PendingDelaySeconds,
			"Kit.MoonPanel.BuyAnswerSeconds: not past the request gap and the pending delay"
		)
	end

	-- STORE (brief 61 S5; ReplicatedStorage.DalbitPlayer.MoonStoreTab and MoonStoreRules; the boards Store, StoreToday,
	-- PhoneStore and States L, M and O): the groups' tags, the tiles' marks and icons, the pane's kind words
	do
		local V = Kit.MoonPanel
		-- each group's tag at its heading's right (MOMENTS shows StoreNow and the moment on show there instead)
		V.StoreTagPasses = "YOURS FOR GOOD"
		V.StoreTagPacks = "FOR YOU OR SOMEONE HERE"
		-- the lane's one line while no product has an id (StoreToday)
		V.StoreOffSale = "ROBUX ITEMS ARE NOT ON SALE YET"
		-- an ECLIPSE moment's status outside ECLIPSE, and the VIP's daily confetti's line under its name
		V.StoreEclipseOnly = "ECLIPSE ONLY"
		V.StoreFreeOnce = "FREE ONCE A DAY"
		-- the tag beside a STORE item's name in the pane
		V.StorePass = "PASS"
		V.StorePack = "PACK"
		V.StoreMoment = "MOMENT"
		-- a pack's tile mark: its bonus MOON (StoreBonus_<pack key>), the part of its Moon over the base its Line names
		V.StoreBonusFormat = "+%s" -- a MOON amount: its words without the coin
		-- a pack's line on its tile and in the pane: its base MOON (worded with AmountAfterFormat) and its bonus
		-- (StoreBonusFormat), each a MOON amount, reading as Kit.Store's Line without the coin; a pack with no bonus its MOON
		V.PackLineFormat = "%s %s BONUS"
		-- a pack's price row at its right: the balance, then the balance with the pack's MOON (States O)
		V.BecomesFormat = "%s BECOMES %s"
		V.StoreBonus_Moon1650 = 150
		V.StoreBonus_Moon6250 = 1250
		for key, pack in Kit.Store.Packs do
			local bonus = V["StoreBonus_" .. key]
			assert(
				bonus == nil or (bonus > 0 and bonus < pack.Moon),
				"Kit.MoonPanel.StoreBonus_" .. key .. ": not a bonus"
			)
		end
		-- the pane's STORE extras (BC-MOON-1; States L and M, Store): the pick-one tracks under the preview (the VIP set's
		-- pieces, PHOTO EXTRAS' filters FilterColumns across) with their words PickPaddingX in from each round end, the
		-- line under the filters naming the rest of the pass, and NOW and NEXT's grid in a moment's pane: its columns
		-- QueueColumnGap apart, its rows QueueRowGap apart
		local U = Kit.Display.Unit
		V.PickPaddingX = 2 * U
		V.FilterColumns = 3
		local frames = 0
		for _ in Kit.PhotoMode.Frames do
			frames += 1
		end
		V.StoreFiltersNote = string.format("PLUS %d FRAMES AND THE MOONLIGHT STAMP", frames)
		V.QueueColumnGap = 4 * U
		V.QueueRowGap = U
	end

	-- The panel's item previews (brief 61 S3; ReplicatedStorage.DalbitPlayer.MoonPreview and MoonPreviewRules; note n1
	-- "Live previews" and "Inputs"; the States board's C, D, J and K). The camera's lens, fill, yaw and pitch are the shop
	-- card's (Kit.Food.Menu.Card); these are the preview's own
	do
		local V = Kit.MoonPanel
		-- ON TABLE's camera, degrees above level: a seated diner's look down at the place setting
		V.PreviewTablePitch = 55
		-- a drag across the whole preview turns it this many degrees: one full turn
		V.PreviewDragDegrees = 360
		-- the right stick turns the pane's preview as photo mode's stick turns its camera, and rests under the same share
		V.PreviewStickDegrees = Kit.PhotoMode.PadLook
		V.PreviewStickDeadzone = Kit.PhotoMode.PadDeadzone
		-- the lit-look substitute for Neon, which a ViewportFrame draws flat (brief 61 Q8: stacked frames, no image): a lit
		-- part's colour this share of the way to white, and a soft glow behind the view of PreviewGlowLayers round frames in
		-- the lit colour, the largest PreviewGlowSpread times the lit parts' drawn size (the States board's halo: a 55 px
		-- glow round a 30 px ring), stacked so the glow's middle shows PreviewGlowAlpha of the colour (the board's 35%)
		V.PreviewGlowColorBoost = 0.35
		V.PreviewGlowLayers = 4
		V.PreviewGlowSpread = 1.8
		V.PreviewGlowAlpha = 0.35
		assert(
			V.PreviewGlowColorBoost >= 0 and V.PreviewGlowColorBoost <= 1,
			"Kit.MoonPanel.PreviewGlowColorBoost: not a share"
		)
		assert(V.PreviewGlowAlpha > 0 and V.PreviewGlowAlpha < 1, "Kit.MoonPanel.PreviewGlowAlpha: not a share")
		assert(
			V.PreviewGlowLayers >= 1 and V.PreviewGlowLayers % 1 == 0,
			"Kit.MoonPanel.PreviewGlowLayers: not a count"
		)
	end
end
