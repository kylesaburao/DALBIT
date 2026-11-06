-- The player profile's server (phase 6c1; docs/detail-notes/6c-design.md decisions 17-30, Kit.Profile): each player's
-- MOON points, cosmetics, stats, album and UMBRA discovery.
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
--     (ProfileAreas, each player's root every AreaTick); MEAL and CHEF, SPILL's debit, toasts, cards and stars met
--     from 6b's events
--     (Kit.Profile.Hooks), each hooked when it appears, so none needs to be there.
--   The title under the name (decision 23): a BillboardGui on each character's head (Kit.Profile.Title), set on equip
--     and on respawn; none without a title. It stands over any item worn on the head, raised when a big head's item
--     would reach it.
--   Wearables (decision 25, 6a-14): each equipped PIN, NECK, HEAD, FACE, POCKET and HAND item is built by
--     ProfileParts and welded to the character's rig part, one Model per slot under the character (Kit.Profile.Parts'
--     Model name), rebuilt when the slot's item changes, removed when it is cleared; built again on respawn and once
--     the character's appearance has loaded (its body parts and their scale are final then). Cosmetic: massless, no
--     collision. A rig part a character lacks wears nothing there.
--   Table flair: the equipped CHOPSTICKS, CUP, PLATE and TONGS go to builder1's Setting (equip, the set keyed by
--     Kit.Profile.Flair's values), which writes each as the FlairId of the owner's place (the Tongs on the table's
--     ToolRest). TableDetail builds it from that id through ProfileParts.flairs, registered by ProfileFlair: here on the
--     server's TableDetail (a held copy), and on each client's by ProfileFlairClient.
--   STAFF (brief 25 answer 3): a player with the sky's staff attribute (Kit.Atmosphere.Staff.attribute) may equip and
--     use every item the shop sells without owning it (ProfileRules.usable): their view shows those equips, the save
--     never stores them, and when the attribute goes the session's equips of items they don't own are dropped
--     (ProfileRules.revoke). GIFT still costs the giver MOON; earned things stay earned.
-- State's JSON, to its own player only (points and stats stay private): { balance: number, earned: number, owned:
-- [{ id, from (the giver's display name, absent unless a gift) }] in the catalogue's order, equipped: [{ slot, id }] in
-- Catalogue.Slots' order, album: [{ star, at (the card's time) }] oldest first, statRows: [{ group, name, value }] in
-- the STATS tab's order, saving: boolean (the store is known, so this session saves), welcome: boolean (true in the
-- one State that first shows the welcome), staff: boolean (STAFF: every sold item usable, none of it owned unless in
-- owned) }. Arrays throughout: JSON makes an empty table an array.
-- Script (RunContext Legacy) at ServerScriptService.DalbitProfile.Profile. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/Profile.server.luau in the project folder.
local BadgeService = game:GetService("BadgeService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local build = ServerStorage:WaitForChild("DalbitBuild")
local P = require(build:WaitForChild("PlaceNames"))
local Kit = require(build:WaitForChild(P.Kit))
local Catalogue = require(build:WaitForChild(P.Catalogue))
local context = ServerStorage:WaitForChild(P.Context)
local ContextPlan = require(context:WaitForChild("ContextPlan"))
local SkyGardenPlan = require(context:WaitForChild(P.SkyGardenPlan))
local SeoulShowPlan = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(Kit.ShowVenues.hanmadang.Plan))
local K = Kit.Profile
local C = K.Client
local EN = Kit.Atmosphere.EventNights
local folder = ReplicatedStorage:WaitForChild(C.Folder)
local ProfileRules = require(folder:WaitForChild("ProfileRules"))
local ProfileAreas = require(folder:WaitForChild("ProfileAreas"))
local ProfileParts = require(folder:WaitForChild("ProfileParts"))
local ProfileFlair = require(folder:WaitForChild("ProfileFlair"))
local ProfileSaves = require("./ProfileSaves")
local ProfileRequests = require("./ProfileRequests")
local Limiter = require(ReplicatedStorage.DalbitShared.Limiter)
-- the shared helpers' names under ReplicatedStorage
local MODULE = table.freeze({ Shared = "DalbitShared", SayOnce = "SayOnce", StoreRetry = "StoreRetry" })
local shared = ReplicatedStorage:WaitForChild(MODULE.Shared)
local SayOnce = require(shared:WaitForChild(MODULE.SayOnce))
local StoreRetry = require(shared:WaitForChild(MODULE.StoreRetry))
local H = K.Hooks

-- the wearable slots (a rig part to weld to) in the catalogue's order, and those worn on the head (the title stands over
-- them)
local WEARABLE, ON_HEAD = {}, {}
for _, slot in Catalogue.Slots do
	local d = Catalogue.PartSlots[slot]
	if d and d.on then
		table.insert(WEARABLE, slot)
		ON_HEAD[slot] = d.on == "Head" or nil
	end
end

-- the star roster (builder4's Kit.Celeb.Stars), empty until it lands: no card or star grant holds without it
local stars = Kit.Celeb and Kit.Celeb.Stars or nil
local R = ProfileRules.new(K, Catalogue, stars)

local clubMin, clubMax = Kit.clubBox()
local umbraMin, umbraMax = Kit.umbraBox()
local boxes = ProfileAreas.boxes({
	world = Kit.world,
	club = { min = clubMin, max = clubMax },
	umbra = { min = umbraMin, max = umbraMax },
	Plan = Kit.Plan,
	ContextPlan = ContextPlan,
	SkyGardenPlan = SkyGardenPlan,
	SeoulShowPlan = SeoulShowPlan,
})

-- ---------------------------------------------------------------- the published values and the remotes

local function fresh(className: string, name: string)
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local x = Instance.new(className)
	x.Name = name
	return x
end

do
	local config = fresh("Configuration", C.Config)
	-- every Client value, a list joined with commas (as the settings publish theirs)
	for name, v in C do
		config:SetAttribute(name, if type(v) == "table" then table.concat(v, ",") else v)
	end
	local items = {}
	for _, item in Catalogue.List do
		table.insert(items, { id = item.id, name = item.name, slot = item.slot, price = item.price,
			earned = item.earn ~= nil })
	end
	local played = {}
	for _, slot in Catalogue.Slots do
		if Catalogue.Played[slot] then
			table.insert(played, slot)
		end
	end
	config:SetAttribute(C.CatalogueAttribute, HttpService:JSONEncode({ slots = Catalogue.Slots,
		title = Catalogue.Title, played = played, items = items }))
	config:SetAttribute(C.StatsAttribute, HttpService:JSONEncode({ groups = K.StatGroups, stats = K.Stats }))
	local roster = {}
	for id, star in stars or {} do
		table.insert(roster, { id = id, name = star.name, group = star.group })
	end
	table.sort(roster, function(a, b)
		return a.id < b.id
	end)
	config:SetAttribute(C.StarsAttribute, HttpService:JSONEncode(roster))
	config.Parent = folder
end

local request = fresh("RemoteEvent", C.Request)
request.Parent = folder
local stateRemote = fresh("RemoteEvent", C.State)
stateRemote.Parent = folder
local toastRemote = fresh("RemoteEvent", C.Toast)
toastRemote.Parent = folder

-- the store, or nil where DataStores can't be reached (a place not published)
local okStore, store = pcall(DataStoreService.GetDataStore, DataStoreService, K.Store)
if not okStore then
	store = nil
end

-- ---------------------------------------------------------------- 6b's modules, once they appear

local Setting = nil -- builder1's ServerScriptService.DalbitFood.Setting: the table flair at the owner's seat
local Celeb = nil   -- builder4's ServerScriptService.DalbitCeleb.Celeb: a held photocard
local sky = nil     -- ReplicatedStorage.SkySync: the night count

-- ---------------------------------------------------------------- per player

-- per player: session (ProfileRules'), ready (the load has been tried: requests apply from then), saving (a save in
-- flight), saveWaiters (threads waiting for it to end), leaving (the player has left: the leave's saves own the state),
-- left (the leave has settled) and leftWaiters (threads waiting for that: BindToClose), due (os.clock of the next save,
-- nil when none is set), token (the save timer's), equipsDirty (an equip unsaved), title (the title shown, "" for none),
-- flairKey (the flair last sent to Setting), welcomeSent, welcomeSaved (a save granted the welcome), areas (entered
-- this session), umbraEntered, skyNight (the night last counted in the Sky Garden), warned (load and save warnings
-- given), worn (by wearable slot: { id, model, top (its highest point over its rig part's centre) }) and wornIn (the
-- character they are on)
local states = {}
local say = SayOnce.new(warn) -- the warnings that can repeat: a MOON event for a player with no state here

local function now(): number
	return workspace:GetServerTimeNow()
end

local function keyOf(player: Player): string
	return K.KeyPrefix .. player.UserId
end

local STAFF = Kit.Atmosphere.Staff.attribute
local function isStaff(player: Player): boolean
	return player:GetAttribute(STAFF) == true
end

-- what the player has now, and whether it shows the welcome: their STAFF use included
local function viewOf(player: Player, s)
	return ProfileRules.view(s.session, R, isStaff(player))
end

-- the state of a player in this server whose load has been tried, from a value another script passed
local function stateOf(player)
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		return nil
	end
	local s = states[player]
	return if s and s.ready then s else nil
end

-- the state a MOON event's grant goes to (stateOf's), or nil with a warning, once per event (`hook`, its Kit path)
local function grantState(player, hook: string)
	local s = stateOf(player)
	if not s then
		say(hook, "DalbitProfile: " .. hook .. " for " .. tostring(player) .. ", who has no profile here: its MOON is lost")
	end
	return s
end

local function toast(player: Player, words: string)
	toastRemote:FireClient(player, (string.gsub(words, "\u{00B7}", " "))) -- never a middle dot (the user's rule)
end

-- the title's height over the head's centre: Title.Offset, or higher when an item on the head reaches the title's
-- bottom there (a scaled-up head's)
local function titleOffset(s): number
	local T = K.Title
	local top = -math.huge
	for slot, w in s.worn do
		if ON_HEAD[slot] and w.top then
			top = math.max(top, w.top)
		end
	end
	return math.max(T.Offset, top + T.Height / 2)
end

local function showTitle(player: Player, s)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head then
		return
	end
	local T = K.Title
	local gui = head:FindFirstChild(T.Name)
	local item = Catalogue.Items[s.title or ""]
	if not item then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = T.Name
		gui.Size = UDim2.new(T.Width, 0, T.Height, 0)
		gui.MaxDistance = T.MaxDistance
		gui.LightInfluence = 0 -- an LED's light, never shaded by the room
		gui.Adornee = head
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(1, 1) -- the whole billboard
		label.BackgroundTransparency = 1 -- no plate: the words alone
		label.TextScaled = true
		label.FontFace = Font.new(Kit.Display.LabelFont, Enum.FontWeight[Kit.Display.LabelFontWeight])
		label.TextColor3 = Kit.Display.Led
		label.TextStrokeColor3 = Kit.Display.Glass
		label.TextStrokeTransparency = Kit.Display.GlassTransparency
		label.Parent = gui
		gui.Parent = head
	end
	gui.StudsOffset = Vector3.new(0, titleOffset(s), 0)
	gui.Label.Text = item.name
end

-- the equipped wearables on the player's character (the view's equips): each slot's Model rebuilt when its item
-- changes or its Model is gone, removed when cleared; fresh, every one rebuilt (a new character, or its appearance
-- loaded). An item whose rig part is missing is tried again at the next call
local function wear(player: Player, s, v, fresh: boolean?)
	local character = player.Character
	if not character then
		return
	end
	if fresh or s.wornIn ~= character then
		for _, w in s.worn do
			w.model:Destroy()
		end
		table.clear(s.worn)
		s.wornIn = character
	end
	for _, slot in WEARABLE do
		local want = v.equipped[slot]
		local cur = s.worn[slot]
		if cur and (cur.id ~= want or cur.model.Parent ~= character) then
			cur.model:Destroy()
			s.worn[slot] = nil
			cur = nil
		end
		if want and not cur then
			local ok, model, top = pcall(ProfileParts.wear, character, want, Kit, Catalogue)
			if ok and model then
				model.Parent = character
				s.worn[slot] = { id = want, model = model, top = top }
			elseif not ok then
				warn("DalbitProfile: " .. want .. " on " .. player.Name .. ": " .. tostring(model))
			end
		end
	end
end

-- the table flair Setting.equip takes (ProfileParts.flairSet) and a key for it
local function flairOf(v)
	local set, parts = ProfileParts.flairSet(Kit, v.equipped), {}
	for name, id in set do
		table.insert(parts, name .. "=" .. id)
	end
	table.sort(parts)
	return set, table.concat(parts, ",")
end

-- what others see and what other scripts read: the title, UMBRA found, the table flair
local function applyPublic(player: Player, s, v)
	wear(player, s, v)
	local title = v.equipped[Catalogue.Title] or ""
	if title ~= s.title then
		s.title = title
		player:SetAttribute(C.TitleAttribute, title)
	end
	showTitle(player, s)
	player:SetAttribute(C.UmbraAttribute, v.umbra ~= nil)
	local set, key = flairOf(v)
	if Setting and key ~= s.flairKey then
		s.flairKey = key
		local ok, err = pcall(Setting.equip, player, set)
		if not ok then
			warn("DalbitProfile: Setting.equip for " .. player.Name .. ": " .. tostring(err))
		end
	end
end

-- the player's State as JSON (the shape in the header)
local function viewJson(s, v, welcome: boolean, staff: boolean): string
	local owned, equipped, album = {}, {}, {}
	for _, item in Catalogue.List do
		if v.owned[item.id] then
			table.insert(owned, { id = item.id, from = v.gifts[item.id] })
		end
	end
	for _, slot in Catalogue.Slots do
		if v.equipped[slot] then
			table.insert(equipped, { slot = slot, id = v.equipped[slot] })
		end
	end
	for star, at in v.album do
		table.insert(album, { star = star, at = at })
	end
	table.sort(album, function(a, b)
		return if a.at ~= b.at then a.at < b.at else a.star < b.star
	end)
	return HttpService:JSONEncode({
		balance = v.balance,
		earned = v.earned,
		owned = owned,
		equipped = equipped,
		album = album,
		statRows = ProfileRules.statRows(v, R),
		saving = s.session.ledger.loaded,
		welcome = welcome,
		staff = staff,
	})
end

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
	stateRemote:FireClient(player, viewJson(s, v, welcome, isStaff(player)))
end

local schedule -- ProfileSaves' (below)

-- a held gift whose payment landed (ProfileRules.saved's deliver): the item into its recipient's ledger, if they are
-- still here (their state stays while they leave); else the gift is cancelled and the giver refunded
-- (ProfileRules.refund, saved with their next save), with a warning and no toast (they had the MOON)
local function deliverGift(player: Player, s, g)
	for target, ts in states do
		if ts.session == g.recipient then
			ProfileRules.deliver(ts.session, g.entry)
			schedule(target, ts, K.SaveDelay)
			publish(target, ts)
			if not ts.leaving then
				toast(target, string.format(K.GiftToast, g.entry.from))
			end
			return
		end
	end
	ProfileRules.refund(s.session, g)
	schedule(player, s, K.SaveDelay)
	publish(player, s)
	local item, from = tostring(g.entry.item), tostring(g.entry.from)
	warn(string.format("DalbitProfile: gift %s from %s paid after its recipient left: cancelled, refunded", item, from))
end

-- a landed save's outcome (ProfileSaves): NOT ENOUGH MOON for a refused purchase or gift, the paid gifts delivered
local function landed(player: Player, s, outcome)
	if outcome.notEnough and not s.leaving then
		toast(player, K.RefusedToast)
	end
	for _, g in outcome.deliver do
		deliverGift(player, s, g)
	end
end

-- the saves (ProfileSaves): scheduled, on leaving and at shutdown
local saves = ProfileSaves.new({
	store = store,
	key = keyOf,
	publish = publish,
	landed = landed,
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

-- a grant rule's result: its points toasted (a rule's debit, SPILL's price, toasted as taken), the change published
local function grant(player: Player, s, ok, e): boolean
	if not ok then
		return false
	end
	if s.leaving then
		changed(player, s) -- counted and saved by the leave; nobody to toast
		return true
	end
	if type(e) == "table" and (e.points or 0) > 0 then
		toast(player, string.format(K.PointsToast, e.points, K.ToastWords[e.kind] or ""))
	elseif type(e) == "table" and (e.price or 0) > 0 then
		toast(player, string.format(K.DebitToast, e.price, K.ToastWords[e.kind] or ""))
	end
	changed(player, s)
	return true
end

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

-- a background load after a failed one (decision 22): every RetryEvery until a load or a save succeeds
local function retryLoad(player: Player, s)
	while true do
		task.wait(K.RetryEvery)
		if states[player] ~= s or s.leaving or s.session.ledger.loaded then
			return
		end
		local ok, raw = pcall(store.GetAsync, store, keyOf(player))
		if ok and states[player] == s and not s.session.ledger.loaded then
			ProfileRules.loaded(s.session, ProfileRules.decode(raw, R))
			changed(player, s)
			return
		end
	end
end

local function join(player: Player)
	if states[player] then
		return
	end
	local id = string.format("%s:%d:%d", game.JobId, player.UserId, math.floor(now() * 1000))
	local s = { session = ProfileRules.session(id, nil, false), ready = false, saving = false, saveWaiters = {},
		leaving = false, left = false, leftWaiters = {}, due = nil, token = 0, equipsDirty = false,
		title = nil, flairKey = nil,
		welcomeSent = false, welcomeSaved = false, areas = {}, umbraEntered = false, skyNight = nil, warned = {},
		worn = {}, wornIn = nil }
	states[player] = s
	local ok, raw = false, nil
	if store then
		for try = 1, K.LoadTries do
			ok, raw = pcall(store.GetAsync, store, keyOf(player))
			if ok or try == K.LoadTries then
				break
			end
			task.wait(K.LoadRetry)
		end
	end
	if states[player] ~= s or s.leaving then
		return -- left while loading
	end
	if ok then
		ProfileRules.loaded(s.session, ProfileRules.decode(raw, R))
		if s.session.stored == nil then
			schedule(player, s, K.SaveDelay) -- a first-ever profile: its welcome is saved even if nothing else is
		end
	else
		warn("DalbitProfile: profile of " .. player.Name .. " not loaded (" .. tostring(raw or "no DataStore")
			.. "): this session's points and items work, saving off" .. (if store then ", retried every "
			.. K.RetryEvery .. " s" else ""))
		if store then
			task.spawn(retryLoad, player, s)
		end
	end
	s.ready = true
	if not grant(player, s, ProfileRules.daily(s.session, now(), R)) then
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

-- the Request remote's actions, their gaps and the per-player limiter (ProfileRequests.admit); a dropped request's
-- warning, once per reason; PlayerRemoving forgets a leaving player
local ACTION = Kit.Profile.Actions
local requestGaps = ProfileRequests.requestGaps(ACTION, C.ServerGap)
local requests: Limiter.Limiter<Player> = Limiter.new(requestGaps, SayOnce.new(warn))
local sayDropped = SayOnce.new(warn)

request.OnServerEvent:Connect(function(player, action, a, b)
	local name = ProfileRequests.admit(action, requestGaps, function(act: string): boolean
		return requests.allow(player, act, os.clock())
	end, sayDropped)
	if name == nil then
		return
	end
	local s = stateOf(player)
	if not s then
		return
	end
	local t = now()
	if name == ACTION.Buy and type(a) == "string" then
		if ProfileRules.buy(s.session, a, t, R) then
			changed(player, s)
		end
	elseif name == ACTION.Gift and type(a) == "string" and type(b) == "number" and b == math.floor(b) then
		local target = Players:GetPlayerByUserId(b)
		local ts = target and stateOf(target)
		local ok, held = false, false
		if ts then
			local gave, _, _, isHeld =
				ProfileRules.gift(s.session, ts.session, a, player.DisplayName, t, R, store ~= nil)
			ok, held = gave, isHeld == true
		end
		if ok then
			changed(player, s)
			if held then
				schedule(player, s, 0) -- the payment's save at once: the gift lands when it does (landed)
			else
				changed(target, ts)
				toast(target, string.format(K.GiftToast, player.DisplayName))
			end
		end
	elseif name == ACTION.Equip and type(a) == "string" and (b == nil or type(b) == "string") then
		if ProfileRules.equip(s.session, a, b, t, R, isStaff(player)) then
			s.equipsDirty = true
			changed(player, s)
		end
	elseif name == ACTION.Hold and (a == nil or type(a) == "string") then
		hold(player, s, a)
	end
end)

-- ---------------------------------------------------------------- the area test

local function enterArea(player: Player, s, area: string)
	if not s.areas[area] then
		s.areas[area] = true
		grant(player, s, ProfileRules.visit(s.session, area, now(), R))
	end
	if area == "Umbra" and not s.umbraEntered then
		s.umbraEntered = true
		grant(player, s, ProfileRules.umbra(s.session, now(), R))
		-- the badge on each session's first entry while it has an id: awarding a held badge changes nothing, and a
		-- player whose award failed once gets it on the next visit
		if K.UmbraBadgeId ~= 0 then
			task.spawn(function()
				local ok, err = pcall(BadgeService.AwardBadge, BadgeService, player.UserId, K.UmbraBadgeId)
				if not ok then
					warn("DalbitProfile: UMBRA FOUND badge for " .. player.Name .. ": " .. tostring(err))
				end
			end)
		end
	end
	if area == "SkyGarden" then
		local count, dark = night()
		-- a night in the garden (CLOUD WATCHER): only while the night is dark, once per night
		if dark and s.skyNight ~= count then
			s.skyNight = count
			grant(player, s, ProfileRules.skyGarden(s.session, game.JobId, count, now(), R))
		end
	end
end

task.spawn(function()
	while true do
		task.wait(K.AreaTick)
		for player, s in states do
			local character = s.ready and not s.leaving and player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local area = root and ProfileAreas.areaOf(root.Position, boxes)
			if area then
				enterArea(player, s, area)
			end
		end
	end
end)

-- ---------------------------------------------------------------- 6b's hooks

-- Watch for the instance at a dotted path (Kit.Profile.Hooks) and call onFound with it whenever it appears, again if
-- it (or a folder on its path) is replaced; it never waits on anything.
local function watch(path: string, onFound: (Instance) -> ())
	local names = string.split(path, ".")
	local function step(parent: Instance, i: number)
		if i > #names then
			onFound(parent)
			return
		end
		local conn
		local function try(child: Instance)
			if not conn or child.Name ~= names[i] then
				return
			end
			conn:Disconnect()
			conn = nil
			local gone
			gone = child.AncestryChanged:Connect(function()
				if child.Parent ~= parent then
					gone:Disconnect()
					step(parent, i) -- look for its replacement under the same parent
				end
			end)
			step(child, i + 1)
		end
		conn = parent.ChildAdded:Connect(try)
		local found = parent:FindFirstChild(names[i])
		if found then
			try(found)
		end
	end
	step(game:GetService(names[1]), 2)
end

-- a ModuleScript's table, or nil: a module that errors, or lacks a function in needs, is left out with one warning
-- (naming what it lacks) per module instance
local unused = setmetatable({}, { __mode = "k" })
local function module(m: Instance, needs: { string })
	if not m:IsA("ModuleScript") then
		return nil
	end
	local ok, t = pcall(require, m)
	local why
	if ok and type(t) == "table" then
		local missing = {}
		for _, fn in needs do
			if type(t[fn]) ~= "function" then
				table.insert(missing, fn)
			end
		end
		if #missing == 0 then
			return t
		end
		why = "it lacks " .. table.concat(missing, ", ")
	else
		why = tostring(t)
	end
	if not unused[m] then
		unused[m] = true
		warn("DalbitProfile: " .. m:GetFullName() .. " not used: " .. why)
	end
	return nil
end

-- MEAL and CHEF (builder2): (player, mealId "<tableKey>:<userId>:<sitting start ms>", { items, bites, checked, chef =
-- { grilled, burnt }, left = when the player left the seat, the server clock's seconds })
watch(H.MealComplete, function(e)
	if not e:IsA("BindableEvent") then
		return
	end
	e.Event:Connect(function(player, mealId, info)
		local s = grantState(player, H.MealComplete)
		if not s or type(mealId) ~= "string" or type(info) ~= "table" then
			return
		end
		local tableKey, startMs = string.match(mealId, "^(.+):[^:]*:([^:]*)$")
		if not tableKey then
			return
		end
		local start = tonumber(startMs)
		grant(player, s, ProfileRules.meal(s.session, { id = mealId, seat = tableKey, bites = info.bites,
			start = start and start / 1000, left = info.left }, now(), R)) -- the ms to the server clock's seconds
		local chef = info.chef
		if type(chef) == "table" then
			local ev = { id = mealId, checked = info.checked == true, grilled = chef.grilled, burnt = chef.burnt }
			grant(player, s, ProfileRules.chef(s.session, ev, now(), R))
		end
	end)
end)

-- SPILL (builder2's FoodMeals): (player, mealId, count), each spill in a meal; the rule takes its MOON back once
watch(H.Spill, function(e)
	if not e:IsA("BindableEvent") then
		return
	end
	e.Event:Connect(function(player, mealId, n)
		local s = grantState(player, H.Spill)
		if s and type(mealId) == "string" and type(n) == "number" then
			grant(player, s, ProfileRules.spill(s.session, { id = mealId, count = n }, now(), R))
		end
	end)
end)

-- a toast (builder2): (tableKey or nil for a standing toast, players, count clinking with NPCs, kind "Toast" or
-- "Tower", counted alike, meals: meals[i] players[i]'s served meal's id or false). Only a toast during a meal earns
-- Toast, each meal's first (review F3-04, the user: "the toast's +5 MOON pays only during a meal"); every one counts,
-- and at a table the count is FULL TABLE's
watch(H.ToastDone, function(e)
	if not e:IsA("BindableEvent") then
		return
	end
	e.Event:Connect(function(key, players, count, _kind, meals)
		if type(players) ~= "table" then
			return
		end
		local atTable = if type(key) == "string" and type(count) == "number" then count else nil
		for i, player in players do
			local s = grantState(player, H.ToastDone)
			if s then
				local meal = if type(meals) == "table" then meals[i] else nil
				local ev = { meal = if type(meal) == "string" then meal else nil, atTable = atTable }
				grant(player, s, ProfileRules.toast(s.session, ev, now(), R))
			end
		end
	end)
end)

-- a photocard given (builder4): (player, starId), the album's card and the star met (an autograph)
watch(H.CardGranted, function(e)
	if not e:IsA("BindableEvent") then
		return
	end
	e.Event:Connect(function(player, star)
		local s = grantState(player, H.CardGranted)
		if s and type(star) == "string" then
			grant(player, s, ProfileRules.card(s.session, star, now(), R))
			met(player, star)
		end
	end)
end)

-- a toast with a star (builder4): (player, starId), the star met
watch(H.ToastedWith, function(e)
	if e:IsA("BindableEvent") then
		e.Event:Connect(met)
	end
end)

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

-- The seams for shifts and jobs (6c2: the time clocks and builder2's job system; their events come later). Each
-- takes the player and applies ProfileRules' rule: clockIn(player, role), job(player, stat or nil), clockOut(player).
local Shifts = {}
function Shifts.clockIn(player: Player, role: string)
	local s = stateOf(player)
	if s then
		ProfileRules.clockIn(s.session, role, now())
	end
end
function Shifts.job(player: Player, stat: string?)
	local s = stateOf(player)
	if s then
		grant(player, s, ProfileRules.job(s.session, { stat = stat }, now(), R))
	end
end
function Shifts.clockOut(player: Player)
	local s = stateOf(player)
	if s then
		grant(player, s, ProfileRules.clockOut(s.session, now(), R))
	end
end
local _ = Shifts -- unhooked until 6c2

-- ---------------------------------------------------------------- joining, respawning, leaving

-- a character's wearables built afresh and its title shown, once its head is there (Title.HeadWait at most)
local function dressCharacter(player: Player, character: Model)
	local head = character:WaitForChild("Head", K.Title.HeadWait)
	local s = stateOf(player)
	if head and s and player.Character == character then
		wear(player, s, (viewOf(player, s)), true)
		showTitle(player, s)
	end
end

local function track(player: Player)
	player.CharacterAdded:Connect(function(character)
		dressCharacter(player, character)
	end)
	-- the appearance loaded: the body parts and their scale are final, so the welded pieces are fitted again
	player.CharacterAppearanceLoaded:Connect(function(character)
		dressCharacter(player, character)
	end)
	-- STAFF granted or revoked: on revoke the equips of items not owned go; either way the view changes
	player:GetAttributeChangedSignal(STAFF):Connect(function()
		local s = stateOf(player)
		if not s then
			return
		end
		if not isStaff(player) then
			ProfileRules.revoke(s.session, R)
		end
		publish(player, s)
	end)
	join(player)
end

Players.PlayerAdded:Connect(track)
for _, player in Players:GetPlayers() do
	task.spawn(track, player)
end

Players.PlayerRemoving:Connect(function(player)
	requests.forget(player)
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
end)

game:BindToClose(saves.closeAll)
