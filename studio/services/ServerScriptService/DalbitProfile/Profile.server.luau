-- The player profile's server (phase 6c1; docs/detail-notes/6c-design.md decisions 17-30, Kit.Profile): each player's
-- MOON points, cosmetics, stats, album and UMBRA discovery. This script is the wiring; the parts it composes are
-- ProfileState (the per-player state), ProfileConfig (what it publishes), ProfileLook (title and wearables),
-- ProfileView (the State's JSON), ProfileSaves (the writes), ProfileRequests (the Request remote's admission),
-- ProfileAreaRun and ProfileHooks (the earnings) and ProfileWatch (finding 6b's modules).
--   Session: on joining, a ProfileRules session (the value stored at load plus this session's ledger), its id this
--     server's JobId, the UserId and the join time. Times are the server clock (workspace:GetServerTimeNow(), Unix
--     seconds, UTC), the clock builder2's meal ids carry. In Studio the JobId is "", so the per-night grants (a star
--     met, a Sky Garden night) are keyed on the night alone there.
--   Load: the DataStore Store's key KeyPrefix .. UserId (GetAsync in a pcall, LoadTries tries LoadRetry seconds
--     apart). A load that fails (decision 22; Studio without API access among the causes) warns once and the session
--     works on: earnings, purchases and equips count, State says saving off, and a background load runs every
--     RetryEvery until one succeeds or a save does (UpdateAsync sees the store as surely as a load).
--   Save (ProfileSaves): UpdateAsync with ProfileRules' transform, encode(merge(decode(old), ledger)), through
--     StoreRetry, SaveDelay after the first unsaved change, again within AutosaveEvery after a failed one. A save onto
--     nothing stored grants the welcome there; a purchase the stored balance can't cover is refused there (review
--     F3-03), warned, and goes from the view. On leaving and at shutdown (BindToClose) the leaver's state stays, taking
--     grants (a meal their leave ends, review X17-01), until ProfileLeave has saved it with retries (F3-01). A MOON
--     event for a player with no state here warns (once per event).
--   Requests (Client.Request, its actions Kit.Profile.Actions): (Buy, id), (Gift, id, userId: a player in this server),
--     (Equip, slot, id or nil), (Hold, starId or nil), each checked by ProfileRules. ProfileRequests admits them first
--     (review F3-02): an action that isn't one of those is dropped and warned once per reason, and the shared limiter
--     (DalbitShared.Limiter, keyed by the player, the act the action) applies at most one of an action per
--     Client.ServerGap, a little under the panel's RequestGap so its queue survives jitter; a leaving player's record
--     is forgotten.
--   After any change the player's State (Client.State, below) and the public attributes Client.TitleAttribute (the
--     equipped title's id, "" for none) and Client.UmbraAttribute; a grant's points as a Toast ("+20 MOON MEAL"), a
--     rule's debit as one too ("-5 MOON SPILL").
--   Earnings: DAILY on joining; VISIT, UMBRA found (and its badge) and Sky Garden nights from the area test
--     (ProfileAreaRun, each player's root every AreaTick); MEAL and CHEF, SPILL's debit, toasts, cards and stars met
--     from 6b's events (ProfileHooks, Kit.Profile.Hooks), each hooked when it appears, so none needs to be there.
--   The title under the name (decision 23) and the wearables (decision 25, 6a-14): ProfileLook, set on equip, on respawn
--     and once the character's appearance has loaded.
--   Table flair: the equipped CHOPSTICKS, CUP and PLATE go to builder1's Setting (equip, the set keyed by
--     Kit.Profile.Flair's values), which writes each as the FlairId of the owner's place. TableDetail builds it from that id through ProfileParts.flairs, registered by ProfileFlair: here on the
--     server's TableDetail (a held copy), and on each client's by ProfileFlairClient.
--   STAFF (brief 25 answer 3): a player with the sky's staff attribute (Kit.Atmosphere.Staff.attribute) may equip and
--     use every item the shop sells without owning it (ProfileRules.usable): their view shows those equips, the save
--     never stores them, and when the attribute goes the session's equips of items they don't own are dropped
--     (ProfileRules.revoke). GIFT still costs the giver MOON; earned things stay earned.
--   Play multiplier (ProfileMultiplier, Kit.Store.Multiplier): VIP 1.5x, DOUBLE MOON 2x, both 3x, STAFF none, applied when
--     a play grant is credited (ProfileRules.setFactor reads the passes held and STAFF at each credit), so the entry, the
--     toast and State's `multiplier` carry the final value.
--   ProfileApi (ProfileApiRuntime): the grants, sections and signals other systems use; grant() tells it each grant that
--     lands, ProfileAreaRun each area entry, and the settlement and store paths each confirmed purchase.
--   ProfileOwedRun resolves pending MOON gifts through the recipient's durable settlement outcome.
--   Result (ProfileResultRuntime, the contract ReplicatedStorage.DalbitProfile.ProfileResult): each Buy, Gift, BuyRobux and
--     GiftTargets request answered to its sender: pending, ok, failed with a reason, sent, recipient left; GiftTargets
--     answers who a gift can go to (never the asker, an owner of the item or one it is held for: ProfileRules.owns).
-- State's JSON (ProfileView), to its own player only (points and stats stay private).
-- Script (RunContext Legacy) at ServerScriptService.DalbitProfile.Profile. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/Profile.server.luau in the project folder.
local BadgeService = game:GetService("BadgeService")
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

-- the instances this script finds by name: the build folder and its place names, the context plan, the rules' modules
-- under ReplicatedStorage.DalbitProfile and the character's head
local NAME = table.freeze({
	Build = "DalbitBuild",
	PlaceNames = "PlaceNames",
	ContextPlan = "ContextPlan",
	Rules = "ProfileRules",
	Areas = "ProfileAreas",
	Parts = "ProfileParts",
	Meshes = "ProfileMeshes",
	Flair = "ProfileFlair",
	StoreRules = "StoreRules",
	Result = "ProfileResult",
	Head = "Head",
})
local build = ServerStorage:WaitForChild(NAME.Build)
local P = require(build:WaitForChild(NAME.PlaceNames))
local Kit = require(build:WaitForChild(P.Kit))
local Catalogue = require(build:WaitForChild(P.Catalogue))
local context = ServerStorage:WaitForChild(P.Context)
local ContextPlan = require(context:WaitForChild(NAME.ContextPlan))
-- SKY GATE's park page (the SkyGarden area's box on the park's frame), when the context holds one
local parkPage = context:FindFirstChild(P.SkyGateParkPlan)
local SkyGatePark = if parkPage ~= nil and parkPage:IsA("ModuleScript") then require(parkPage) else nil
if SkyGatePark == nil then
	warn("DalbitProfile: no " .. P.SkyGateParkPlan .. " in " .. P.Context .. ", so the SkyGarden area has no box")
end
local SeoulShowPlan = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(Kit.ShowVenues.hanmadang.Plan))
local K = Kit.Profile
local C = K.Client
local EN = Kit.Atmosphere.EventNights
local folder = ReplicatedStorage:WaitForChild(C.Folder)
local ProfileRules = require(folder:WaitForChild(NAME.Rules))
local ProfileAreas = require(folder:WaitForChild(NAME.Areas))
local ProfileParts = require(folder:WaitForChild(NAME.Parts))
local ProfileMeshes = require(folder:WaitForChild(NAME.Meshes))
local ProfileFlair = require(folder:WaitForChild(NAME.Flair))
local StoreRules = require(folder:WaitForChild(NAME.StoreRules))
local ProfileResult = require(folder:WaitForChild(NAME.Result))
local ProfileLoad = require("./ProfileLoad")
local GoalsNames = require("../../ReplicatedStorage/DalbitGoals/GoalsNames")
local Tables = require("../DalbitFood/Tables")
local ProfileSaves = require("./ProfileSaves")
local ProfileRequests = require("./ProfileRequests")
local ProfileState = require("./ProfileState")
local ProfileConfig = require("./ProfileConfig")
local ProfileLook = require("./ProfileLook")
local ProfileView = require("./ProfileView")
local ProfileWatch = require("./ProfileWatch")
local ProfileHooks = require("./ProfileHooks")
local FoodNames = require("../DalbitFood/FoodNames")
local Store = require("./Store")
local Moments = require("./Moments")
local MomentsRuntime = require("./MomentsRuntime")
local MomentRules = require("./MomentRules")
local ProfileAreaRun = require("./ProfileAreaRun")
local ProfileApi = require("./ProfileApi")
local ProfileApiRuntime = require("./ProfileApiRuntime")
local ProfileRoles = require("./ProfileRoles")
local ProfileResultRules = require("./ProfileResultRules")
local ProfileResultRuntime = require("./ProfileResultRuntime")
local ProfileOwedRun = require("./ProfileOwedRun")
local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
-- the shared helpers' names under ReplicatedStorage
local MODULE = table.freeze({ Shared = "DalbitShared", SayOnce = "SayOnce", StoreRetry = "StoreRetry" })
local shared = ReplicatedStorage:WaitForChild(MODULE.Shared)
local SayOnce = require(shared:WaitForChild(MODULE.SayOnce))
local StoreRetry = require(shared:WaitForChild(MODULE.StoreRetry))
local H = K.Hooks

-- the star roster (builder4's Kit.Celeb.Stars), empty until it lands: no card or star grant holds without it
local stars = Kit.Celeb and Kit.Celeb.Stars or nil
local storeRules = StoreRules.new(Kit.Store)
local R = ProfileRules.new(K, Catalogue, stars, Kit.Store.VipPass, Kit.Store)
R.purchaseSection = GoalsNames.Section.Saved
R.purchaseField = GoalsNames.Field.Purchases

-- the area boxes: the Building's on the building frame, the park's on its own frame, the site's on Kit.world
-- (ProfileAreas)
local clubMin, clubMax = Kit.clubPlate()
local umbraMin, umbraMax = Kit.umbraPlate()
local boxes = ProfileAreas.boxes({
	frame = Kit.Building,
	world = Kit.world,
	club = { min = clubMin, max = clubMax },
	umbra = { min = umbraMin, max = umbraMax },
	Plan = Kit.Plan,
	ContextPlan = ContextPlan,
	SeoulShowPlan = SeoulShowPlan,
	park = SkyGatePark,
})

-- ---------------------------------------------------------------- the published values and the remotes

local remotes = ProfileConfig.publish({
	folder = folder,
	Client = C,
	Kit = Kit,
	Catalogue = Catalogue,
	stars = stars,
	encode = function(value)
		return HttpService:JSONEncode(value)
	end,
})
local request, stateRemote, toastRemote = remotes.request, remotes.state, remotes.toast
local resultRemote = ProfileResultRuntime.remote(folder, ProfileResult.Names.Remote)

-- the store, or nil where DataStores can't be reached (a place not published)
local okStore, store = pcall(DataStoreService.GetDataStore, DataStoreService, K.Store)
if not okStore then
	store = nil
end
local canGiftMoon = ProfileResultRules.canGiftMoon(store == nil, ProfileRules.settlementEnabled(R))

local scope = Scope.new() -- the server's connections to 6b's events; the server lives as long as they do
local watcher = ProfileWatch.new(scope, warn)
local watch, module = watcher.watch, watcher.module

-- ---------------------------------------------------------------- 6b's modules, once they appear

local Setting = nil -- builder1's ServerScriptService.DalbitFood.Setting: the table flair at the owner's seat
local Celeb = nil -- builder4's ServerScriptService.DalbitCeleb.Celeb: a held photocard
local sky = nil -- ReplicatedStorage.SkySync: the night count

-- ---------------------------------------------------------------- per player

local states: { [Player]: ProfileState.State } = {}
local say = SayOnce.new(warn) -- the warnings that can repeat: a MOON event for a player with no state here
local look =
	ProfileLook.new({ Kit = Kit, Catalogue = Catalogue, ProfileParts = ProfileParts, Meshes = ProfileMeshes.session() })

local function now(): number
	return workspace:GetServerTimeNow()
end

local function keyOf(player: Player): string
	return K.KeyPrefix .. player.UserId
end

local STAFF = Kit.Atmosphere.Staff.attribute
local PASS_ATTRIBUTE = Kit.Store.PassAttributePrefix
local function isStaff(player: Player): boolean
	return player:GetAttribute(STAFF) == true
end

-- what the player has now, and whether it shows the welcome: their STAFF use included
local function viewOf(player: Player, s)
	return ProfileRules.view(s.session, R, isStaff(player))
end

local stateOf = ProfileState.reader(states)

-- the state a MOON event's grant goes to (stateOf's), or nil with a warning, once per event (`hook`, its Kit path)
local function grantState(player, hook: string)
	local s = stateOf(player)
	if not s then
		say(
			hook,
			"DalbitProfile: " .. hook .. " for " .. tostring(player) .. ", who has no profile here: its MOON is lost"
		)
	end
	return s
end

local function toast(player: Player, words: string)
	toastRemote:FireClient(player, (string.gsub(words, "\u{00B7}", " "))) -- never a middle dot (the user's rule)
end

-- what others see and what other scripts read: the title, UMBRA found, the table flair
local function applyPublic(player: Player, s, v)
	look.wear(player, s, v)
	local title = v.equipped[Catalogue.Title] or ""
	if title ~= s.title then
		s.title = title
		player:SetAttribute(C.TitleAttribute, title)
	end
	look.showTitle(player, s)
	player:SetAttribute(C.UmbraAttribute, v.umbra ~= nil)
	for _, key in storeRules.passKeys() do
		player:SetAttribute(PASS_ATTRIBUTE .. key, v.passes[key] ~= nil) -- the held passes, for the other systems
	end
	local set, key = look.flairOf(v)
	if Setting and key ~= s.flairKey then
		s.flairKey = key
		local ok, err = pcall(Setting.equip, player, set)
		if not ok then
			warn("DalbitProfile: Setting.equip for " .. player.Name .. ": " .. tostring(err))
		end
	end
end

-- the bought moments (MomentsRuntime.start, after the store): nil until then
local moments: Moments.Moments? = nil
local NO_MOMENTS = MomentRules.view(nil, {}, false, false)

local viewDeps: ProfileView.Deps = {
	canGiftMoon = canGiftMoon,
	encode = function(value)
		return HttpService:JSONEncode(value)
	end,
	Catalogue = Catalogue,
	Rules = ProfileRules,
	R = R,
	passKeys = storeRules.passKeys(),
	multiplier = R.multiplier,
	momentsOf = function(v, staff: boolean)
		return if moments ~= nil then moments.view(v, staff) else NO_MOMENTS
	end,
}

local policy: Store.Store -- the store, for its mayGift and mayBuy (set where it is made, below)

local function publish(player: Player, s)
	if states[player] ~= s or s.leaving then
		return -- gone: nothing to show, and nobody to send it to
	end
	local v, welcomed = viewOf(player, s)
	applyPublic(player, s, v)
	local welcome = (welcomed or s.welcomeSaved) and not s.welcomeSent
	if welcome then
		s.welcomeSent = true
		toast(player, string.format(K.PointsToast, K.Earn.Welcome, K.ToastWords.Welcome))
	end
	stateRemote:FireClient(
		player,
		ProfileView.json(
			viewDeps,
			v,
			s.session.ledger.loaded,
			welcome,
			isStaff(player),
			policy.mayGift(player.UserId, player.UserId),
			policy.mayBuy(player.UserId)
		)
	)
end

local schedule -- ProfileSaves' (below)
local result: ProfileResultRuntime.Runtime<Player> -- the Result remote's answers (below, once the store exists)
local owed: ProfileOwedRun.Run<Player> -- the MOON owed back for dropped gifts (below, once the store exists)

local api: ProfileApiRuntime.Runtime
local function settled(player: Player, s: ProfileState.State, outcome: ProfileSaves.Outcome?)
	api.loaded(player, s)
	for id, credit in ProfileRules.purchaseCredits(s.session) do
		api.purchased(player, credit.item, ProfileApi.Currency.Moon, credit.gift, id)
	end
	if outcome ~= nil and outcome.buys ~= nil and not ProfileRules.settlementEnabled(R) then
		for _, buy in outcome.buys do
			api.purchased(player, buy.item, ProfileApi.Currency.Moon, false)
		end
	end
	owed.check(player, s, if outcome ~= nil then outcome.deliver else nil)
end

-- a landed save's outcome (ProfileSaves): NOT ENOUGH MOON for a refused purchase or gift, the paid gifts delivered
local function landed(player: Player, s, outcome)
	for _, entry in outcome.unlocks do
		api.landed(player, entry)
		if not s.leaving then
			toast(player, string.format(K.DebitToast, entry.price, K.ToastWords[entry.kind] or ""))
		end
	end
	if outcome.notEnough and not s.leaving then
		toast(player, K.RefusedToast)
	end
	for _, g in outcome.cancelled do
		result.giftRefused(g.entry)
	end
	settled(player, s, outcome)
end

-- the saves (ProfileSaves): scheduled, on leaving and at shutdown
local saves = ProfileSaves.new({
	store = store,
	key = keyOf,
	publish = publish,
	landed = landed,
	closed = function(player: Player)
		ProfileApi.closed:Fire(player)
	end,
	states = states,
	Rules = ProfileRules,
	StoreRetry = StoreRetry,
	R = R,
	K = K,
})
schedule = saves.schedule

-- after any change to a player's ledger: its save due, its State sent
local function changed(player: Player, s)
	schedule(player, s, K.SaveDelay)
	publish(player, s)
end

-- ---------------------------------------------------------------- the Robux store

-- the Player of a UserId whose profile is loaded here, with its state: nil while it loads, after a failed load or on leaving
local function liveState(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	local s = if player ~= nil then states[player] else nil
	if player == nil or s == nil or not s.ready or s.leaving or not s.session.ledger.loaded then
		return nil, nil
	end
	return player, s
end

local NO_STORE = "no DataStore"
local EVENT_ITEM, EVENT_MOON = "Item", "Moon" -- Store's notify kinds (StoreTypes.Event)
local disconnects = {}
local robux = Store.new({
	cfg = Kit.Store,
	rules = storeRules,
	Rules = ProfileRules,
	R = R,
	market = {
		userOwnsPass = function(userId, passId)
			return MarketplaceService:UserOwnsGamePassAsync(userId, passId)
		end,
		promptProduct = function(player, productId)
			MarketplaceService:PromptProductPurchase(player, productId)
		end,
		promptPass = function(player, passId)
			MarketplaceService:PromptGamePassPurchase(player, passId)
		end,
		onPassFinished = function(cb)
			local conn = MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
				cb(player, passId, purchased)
				result.passFinished(player, storeRules.passOf(passId), purchased)
			end)
			return function()
				conn:Disconnect()
			end
		end,
		onProductFinished = function(cb)
			local conn = MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId, productId, purchased)
				cb(userId, productId, purchased)
				result.productFinished(userId, storeRules.productOf(productId), purchased)
			end)
			return function()
				conn:Disconnect()
			end
		end,
		setReceiptHandler = function(cb)
			MarketplaceService.ProcessReceipt = cb
		end,
	},
	data = {
		get = function(key)
			assert(store ~= nil, NO_STORE)
			return store:GetAsync(key)
		end,
		update = function(key, transform)
			assert(store ~= nil, NO_STORE)
			return store:UpdateAsync(key, transform)
		end,
	},
	sessions = {
		live = function(userId)
			local _, s = liveState(userId)
			if s == nil then
				return nil
			end
			return {
				session = s.session,
				view = function()
					return (ProfileRules.view(s.session, R))
				end,
			}
		end,
		player = function(userId)
			return Players:GetPlayerByUserId(userId)
		end,
		flush = function(userId)
			local player, s = liveState(userId)
			return player ~= nil and (saves.flush(player, s))
		end,
		changed = function(userId)
			local player, s = liveState(userId)
			if player ~= nil then
				changed(player, s)
			end
		end,
		notify = function(userId, event)
			result.robuxLanded(userId, event.item, event.buyer) -- the buyer's answer, whether or not the recipient is here
			local player, s = liveState(userId)
			if player == nil then
				return
			end
			if event.from ~= nil and (event.kind == EVENT_ITEM or event.kind == EVENT_MOON) then
				toast(player, string.format(K.GiftToast, event.from))
			elseif event.kind == EVENT_MOON and event.moon ~= nil then
				toast(player, string.format(K.PointsToast, event.moon, K.ToastWords.Pack))
			end
			publish(player, s)
			if event.kind == EVENT_ITEM and event.item ~= nil then
				local buyer = if event.buyer ~= nil then Players:GetPlayerByUserId(event.buyer) else nil
				api.storeItem(player, s, event.item, event.from ~= nil, buyer)
			elseif event.kind == EVENT_MOON and event.moon ~= nil then
				api.storeMoon(player, s, event.moon, event.item)
			end
		end,
		isStaff = function(userId)
			local player = Players:GetPlayerByUserId(userId)
			return player ~= nil and isStaff(player)
		end,
		nameOf = function(userId)
			local player = Players:GetPlayerByUserId(userId)
			return if player ~= nil then player.DisplayName else nil
		end,
		userId = function(player)
			return player.UserId
		end,
	},
	policyOf = function(userId)
		local player = Players:GetPlayerByUserId(userId)
		assert(player ~= nil, "player is gone")
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end,
	key = function(userId)
		return K.KeyPrefix .. userId
	end,
	StoreRetry = StoreRetry,
	wait = task.wait,
	say = SayOnce.new(warn),
	Decision = {
		Granted = Enum.ProductPurchaseDecision.PurchaseGranted,
		NotProcessedYet = Enum.ProductPurchaseDecision.NotProcessedYet,
	},
	momentOk = function(kind: string, userId: number): (boolean, string?)
		if moments == nil then
			return false, nil
		end
		return moments.canBuy(kind, userId)
	end,
	disconnects = disconnects,
})
policy = robux
owed = ProfileOwedRun.new({
	settleOwed = ProfileRules.settleOwed,
	settleGift = robux.settleGift,
	giftResult = function(g, delivered: boolean, owned: boolean)
		if delivered then
			result.giftDelivered(g.entry)
			for other, state in states do
				if state.session == g.recipient and not state.leaving then
					toast(other, string.format(K.GiftToast, g.entry.from))
				end
			end
		elseif owned then
			result.giftOwned(g.entry)
		else
			result.giftRefunded(g.entry)
		end
	end,
	repay = robux.repay,
	userIdOf = function(player: Player): number
		return player.UserId
	end,
	liveState = liveState,
	changed = changed,
	toast = toast,
	lines = { owns = Kit.MoonPanel.Reason_RecipientOwns, cancelled = Kit.MoonPanel.Reason_Cancelled },
	spawn = task.spawn,
	say = SayOnce.new(warn),
})
result = ProfileResultRuntime.new({
	canGiftMoon = canGiftMoon,
	actions = Kit.Profile.Actions,
	kinds = Kit.Store.Kinds,
	fire = function(player: Player, payload)
		resultRemote:FireClient(player, payload)
	end,
	playerOf = function(userId: number): Player?
		return Players:GetPlayerByUserId(userId)
	end,
	userIdOf = function(player: Player): number
		return player.UserId
	end,
	players = function(): { Player }
		return Players:GetPlayers()
	end,
	ready = function(player: Player): boolean
		local s = stateOf(player)
		return s ~= nil and not s.leaving
	end,
	robuxLive = function(userId: number): boolean
		return (liveState(userId)) ~= nil
	end,
	owns = function(player: Player, key: string): boolean
		local s = states[player]
		return s ~= nil and ProfileRules.owns(s.session, key, R)
	end,
	isStaff = isStaff,
	items = R.items,
	rules = storeRules,
	store = robux,
	giftPass = Kit.Store.GiftPass,
	say = say,
})
robux.start()
scope:add(robux.momentBought.connect(result.momentLanded))
for _, disconnect in disconnects do
	scope:add(disconnect)
end
local saySkipped = SayOnce.new(warn)
moments = MomentsRuntime.start({
	cfg = Kit.Store,
	watch = watch,
	scope = scope,
	store = robux,
	ProfileRules = ProfileRules,
	R = R,
	liveState = liveState,
	changed = changed,
	publishAll = function()
		for player, s in states do
			if s.ready then
				publish(player, s)
			end
		end
	end,
	now = now,
	say = SayOnce.new(warn),
})

-- a grant rule's result: its points toasted (a rule's debit, SPILL's price, toasted as taken), the change published;
-- quiet true: no toast, the points still land and count
local function grant(player: Player, s, ok, e, quiet: boolean?): boolean
	if not ok then
		return false
	end
	if store ~= nil and type(e) == "table" and e.kind == ProfileApi.Kind.Unlock then
		changed(player, s) -- publish the pending balance, with the role still locked
		return true
	end
	api.landed(player, e)
	if s.leaving or quiet == true then
		changed(player, s) -- counted and saved (by the leave when leaving); no toast: nobody to see it, or none asked
		return true
	end
	if type(e) == "table" and (e.points or 0) > 0 then
		toast(player, string.format(K.PointsToast, e.points, e.word or K.ToastWords[e.kind] or ""))
	elseif type(e) == "table" and (e.price or 0) > 0 then
		toast(player, string.format(K.DebitToast, e.price, K.ToastWords[e.kind] or ""))
	end
	changed(player, s)
	return true
end

-- the shift pay, ranks and role locks (ProfileRoles); started with the shift event below
local roles = ProfileRoles.new({
	sessionOnly = store == nil,
	isStaff = isStaff,
	K = K,
	Rules = ProfileRules,
	R = R,
	roster = ProfileApiRuntime.rolesOf(Kit.Npc.Staff),
	now = now,
	say = say,
})

-- ProfileApi: its grants and sections through this server's grant and changed, and its signals fired as they land
api = ProfileApiRuntime.new({
	canGiftMoon = canGiftMoon,
	api = ProfileApi,
	sessionOnly = store == nil,
	Rules = ProfileRules,
	R = R,
	Catalogue = Catalogue,
	now = now,
	usable = roles.usable,
	ranksOf = roles.ranksOf,
	stateOf = stateOf,
	viewOf = function(player: Player, s)
		return (viewOf(player, s))
	end,
	isStaff = isStaff,
	grant = grant,
	changed = changed,
	say = say,
})

-- the night count (SkySync's): the night under way, and whether it is dark
local function night(): (number, boolean)
	local count = sky and sky:GetAttribute(EN.CountAttribute)
	return if type(count) == "number" then count else 0, sky ~= nil and sky:GetAttribute(EN.DarkAttribute) == true
end

-- meeting a celebrity (decision 17): once per star per server night
local function met(player, star)
	local s = grantState(player, H.ToastedWith)
	if s and type(star) == "string" then
		grant(player, s, ProfileRules.celeb(s.session, star, game.JobId, (night()), now(), R))
	end
end

local loader = ProfileLoad.new({
	K = K,
	key = keyOf,
	read = if store ~= nil
		then function(key: string)
			return store:GetAsync(key)
		end
		else nil,
	wait = function(seconds: number)
		task.wait(seconds)
	end,
	load = function(session, raw)
		ProfileRules.loaded(session, ProfileRules.decode(raw, R))
	end,
	active = function(player, s)
		return states[player] == s
	end,
})

local function retryLoad(player: Player, s: ProfileState.State)
	if loader.retry(player, s) then
		settled(player, s, nil)
		changed(player, s)
	end
end

local function join(player: Player)
	if states[player] then
		return
	end
	local id = string.format("%s:%d:%d", game.JobId, player.UserId, math.floor(now() * 1000))
	local s = ProfileState.new(ProfileRules.session(id, nil, false, player.UserId))
	ProfileRules.setFactor(s.session, function(): number
		return R.multiplier.of((viewOf(player, s)).passes, isStaff(player))
	end)
	states[player] = s
	local ok, raw = loader.initial(player, s)
	if states[player] ~= s or s.leaving then
		return -- left while loading
	end
	if ok then
		if s.session.stored == nil then
			schedule(player, s, K.SaveDelay) -- a first-ever profile: its welcome is saved even if nothing else is
		end
	else
		local retry = if store ~= nil then ", retried every " .. K.RetryEvery .. " s" else ""
		warn(`DalbitProfile: profile of {player.Name} not loaded ({raw}): session play continues, saving off{retry}`)
		if store then
			task.spawn(retryLoad, player, s)
		end
	end
	s.ready = true
	local daily = grant(player, s, ProfileRules.daily(s.session, now(), R))
	if s.session.ledger.loaded then
		settled(player, s, nil)
	end
	-- the player's policy and passes, which ask Roblox; the State is sent again once they are known (canGift, canBuy)
	task.spawn(function()
		robux.join(player.UserId)
		publish(player, s)
	end)
	if not daily then
		publish(player, s)
	end
end

-- ---------------------------------------------------------------- requests

local function hold(player: Player, s, star)
	if not Celeb or type(Celeb.hold) ~= "function" then
		return
	end
	if star ~= nil and not ProfileRules.canHold(ProfileRules.view(s.session, R), star) then
		return
	end
	local ok, err = pcall(Celeb.hold, player, star)
	if not ok then
		warn("DalbitProfile: Celeb.hold for " .. player.Name .. ": " .. tostring(err))
	end
end

-- a GIFT request: the sender pays for an item to a player in this server (ProfileRules.gift)
local function giftTo(player: Player, s, id: string, userId: number, t: number)
	if not result.admitMoonGift(player, id, userId) then
		return
	end
	local target = Players:GetPlayerByUserId(userId)
	local ts = target and stateOf(target)
	if not ts then
		result.giftLeft(player, id, userId)
		return
	end
	local gave, why, got, isHeld = ProfileRules.gift(s.session, ts.session, id, player.DisplayName, t, R, store ~= nil)
	result.moonGift(player, id, userId, gave, why, isHeld == true, got)
	if not gave then
		return
	end
	changed(player, s)
	if isHeld == true then
		schedule(player, s, 0) -- the payment's save at once: the gift lands when it does (landed)
	else
		changed(target, ts)
		api.purchased(player, id, ProfileApi.Currency.Moon, true)
		toast(target, string.format(K.GiftToast, player.DisplayName))
	end
end

-- a BuyRobux request's optional recipient: nil, or a whole number
local function isUserId(x): boolean
	return x == nil or (type(x) == "number" and x == math.floor(x))
end

-- the Request remote's actions, their gaps and the per-player limiter (ProfileRequests.admit); a dropped request's
-- warning, once per reason, and its answer when the limiter held it back; PlayerRemoving forgets a leaving player
local ACTION = Kit.Profile.Actions
local requestGaps = ProfileRequests.requestGaps(ACTION, C.ServerGap, { ProfileResult.Names.GiftTargets })
local requests: Limiter.Limiter<Player> = Limiter.new(requestGaps, SayOnce.new(warn))
local sayDropped = SayOnce.new(warn)

scope:add(request.OnServerEvent:Connect(function(player, action, a, b, c)
	local name, heldBack = ProfileRequests.admit(action, requestGaps, function(act: string): boolean
		return requests.allow(player, act, os.clock())
	end, sayDropped)
	if name == nil then
		if heldBack ~= nil then
			result.refused(player, heldBack, a, b, ProfileResult.Reason.Limited)
		end
		return
	end
	local s = stateOf(player)
	if not s then
		result.refused(player, name, a, b, ProfileResult.Reason.NotReady)
		return
	end
	local t = now()
	if name == ACTION.Buy and type(a) == "string" then
		local bought, why = ProfileRules.buy(s.session, a, t, R)
		if bought then
			changed(player, s)
			if store == nil then
				api.purchased(player, a, ProfileApi.Currency.Moon, false)
			end
		end
		result.moonBuy(player, a, bought, why)
	elseif name == ProfileResult.Names.GiftTargets then
		result.giftTargets(player, a, b)
	elseif name == ACTION.Gift and type(a) == "string" and type(b) == "number" and b == math.floor(b) then
		giftTo(player, s, a, b, t)
	elseif name == ACTION.Equip and type(a) == "string" and (b == nil or type(b) == "string") then
		if ProfileRules.equip(s.session, a, b, t, R, isStaff(player)) then
			s.equipsDirty = true
			changed(player, s)
		end
	elseif name == ACTION.Hold and (a == nil or type(a) == "string") then
		hold(player, s, a)
	elseif name == ACTION.FreeMoment then
		if moments ~= nil then
			local ok, reason = moments.freeRequest(player.UserId)
			if not ok then
				saySkipped(
					"FreeMoment:" .. tostring(reason),
					"DalbitProfile: a FreeMoment request is refused: " .. tostring(reason)
				)
			end
		end
	elseif name == ACTION.UnlockRole and type(a) == "string" then
		roles.unlock(player, s, a, isStaff(player))
	elseif name == ACTION.BuyRobux and type(a) == "string" and type(b) == "string" and isUserId(c) then
		local ok, reason = robux.buy(player.UserId, a, b, c)
		result.robuxAsked(player, a, b, c, ok, reason)
		if not ok then
			saySkipped(
				"BuyRobux:" .. tostring(reason),
				"DalbitProfile: a BuyRobux request is not prompted: " .. tostring(reason)
			)
		end
	end
end))

-- ---------------------------------------------------------------- the area test and 6b's hooks

ProfileAreaRun.start({
	K = K,
	states = states,
	boxes = boxes,
	Areas = ProfileAreas,
	Rules = ProfileRules,
	R = R,
	grant = grant,
	night = night,
	now = now,
	serverId = game.JobId,
	enter = function(player: Player, s, area: string)
		api.enter(player, s, area)
	end,
	badge = function(player: Player, badgeId: number)
		local ok, err = pcall(BadgeService.AwardBadge, BadgeService, player.UserId, badgeId)
		if not ok then
			warn("DalbitProfile: UMBRA FOUND badge for " .. player.Name .. ": " .. tostring(err))
		end
	end,
})

local foodFolder = Kit.Food.Eat.ServerFolder
ProfileHooks.connect({
	mealArea = function(key: string): string?
		local grill = Tables.partOf(key)
		local anchor = Tables.anchorOf(key)
		local point = if grill ~= nil then grill.Position elseif anchor ~= nil then anchor.WorldPosition else nil
		return if point ~= nil then ProfileAreas.areaOf(point, boxes) else nil
	end,
	H = H,
	foodEvents = {
		Order = ProfileHooks.eventPath(foodFolder, FoodNames.EVENT.Order),
		Perfect = ProfileHooks.eventPath(foodFolder, FoodNames.EVENT.Perfect),
	},
	say = say,
	watch = watch,
	scope = scope,
	Rules = ProfileRules,
	R = R,
	now = now,
	grantState = grantState,
	grant = grant,
	order = api.order,
	met = met,
})

-- gift orders (builder2's FoodBus): the menu's SEND chip is free; a gift goes out when its sender is a player in this
-- server, and only a malformed call is refused
local function giftRule(from, toKey, itemKey): (boolean, string?)
	if typeof(from) ~= "Instance" or not from:IsA("Player") or from.Parent ~= Players then
		return false, "Sender"
	end
	if type(toKey) ~= "string" or type(itemKey) ~= "string" then
		return false, "Malformed"
	end
	return true
end
watch(H.FoodBus, function(m)
	local bus = module(m, { "setGiftRule" })
	if bus then
		bus.setGiftRule(giftRule)
	end
end)

-- The table flair's set: Setting.equip(player, { [Kit.Profile.Flair value] = itemId }) (applyPublic), resent to each
-- ready player when Setting appears
watch(H.Setting, function(m)
	local t = module(m, { "equip" })
	if not t then
		return
	end
	Setting = t
	for player, s in states do
		if s.ready and not s.leaving then
			s.flairKey = nil
			applyPublic(player, s, (viewOf(player, s)))
		end
	end
end)

-- The table flair's parts: the server's TableDetail builds a held copy of a place's piece (Eat), so it wears the
-- flair as the clients' do
watch(H.TableDetail, function(m)
	local t = module(m, { "flair" })
	if t then
		ProfileFlair.register(t)
	end
end)

watch(H.Celeb, function(m)
	Celeb = module(m, { "hold" }) or Celeb
end)

watch(H.Sky, function(x)
	if x:IsA("Configuration") then
		sky = x
	end
end)

-- the shift server's events (JOB, SHIFT and the ranks they bring): ProfileRoles
roles.start({ H = H, watch = watch, scope = scope, stateOf = stateOf, grant = grant, toast = toast })

-- ---------------------------------------------------------------- joining, respawning, leaving

-- a character's wearables built afresh and its title shown, once its head is there (Title.HeadWait at most)
local function dressCharacter(player: Player, character: Model)
	local head = character:WaitForChild(NAME.Head, K.Title.HeadWait)
	local s = stateOf(player)
	if head and s and player.Character == character then
		look.wear(player, s, (viewOf(player, s)), true)
		look.showTitle(player, s)
	end
end

-- a player's own connections, cleaned when they leave (the server's `scope` lives as long as the server)
local playerScopes: { [Player]: Scope.Scope } = {}

local function track(player: Player)
	local mine = Scope.new()
	playerScopes[player] = mine
	mine:add(player.CharacterAdded:Connect(function(character)
		dressCharacter(player, character)
	end))
	-- the appearance loaded: the body parts and their scale are final, so the welded pieces are fitted again
	mine:add(player.CharacterAppearanceLoaded:Connect(function(character)
		dressCharacter(player, character)
	end))
	-- STAFF granted or revoked: on revoke the equips of items not owned go; either way the view changes
	mine:add(player:GetAttributeChangedSignal(STAFF):Connect(function()
		local s = stateOf(player)
		if not s then
			return
		end
		if not isStaff(player) then
			ProfileRules.revoke(s.session, R)
		end
		publish(player, s)
	end))
	join(player)
end

scope:add(Players.PlayerAdded:Connect(track))
for _, player in Players:GetPlayers() do
	task.spawn(track, player)
end

scope:add(Players.PlayerRemoving:Connect(function(player)
	requests.forget(player)
	robux.leave(player.UserId)
	local mine = playerScopes[player]
	if mine ~= nil then
		mine:clean()
		playerScopes[player] = nil
	end
	local s = states[player]
	if not s then
		return
	end
	if Setting then
		local ok, err = pcall(Setting.equip, player, nil)
		if not ok then
			warn("DalbitProfile: Setting.equip on leaving for " .. player.Name .. ": " .. tostring(err))
		end
	end
	saves.leave(player, s)
end))

game:BindToClose(saves.closeAll)
