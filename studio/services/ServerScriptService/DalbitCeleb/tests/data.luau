-- Offline cross-reference tests for the celebrity visits' data (phase 6b2): Kit.Celeb in the real Kit against
-- CelebLookData, CelebRules, Kit.Npc, Kit.Palette and Plan (the photographer's post); CelebLookData against
-- HouseLookData's catalogue items and skins, Garments' kinds and every other look pool (no twins); and no U+00B7 in
-- either. Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads it; kit.luau's header
-- says why Kit needs them offline), Plan straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitCeleb/tests/data.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Plan = require("../../../../build/Plan")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan)
local CelebLookData = require("../CelebLookData")
local HouseRules = require("../../../../npc/HouseRules")
local CelebRules = require("../CelebRules")
local CelebPrompts = require("../CelebPrompts")
local Machine = require("../../../../npc/Machine")
local HouseLookData = require("../../../../npc/HouseLookData")
local Garments = require("../../../../npc/Garments")
local LookRules = require("../../../../npc/tests/lookrules")
local ClubLookData = require("../../../../club/ClubLookData")
local ClubberLookData = require("../../../../club/ClubberLookData")
local StreetLookData = require("../../../../streets/StreetLookData")

local C = Kit.Celeb

-- ---------------------------------------------------------------- harness
local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("ok    " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function check(cond: any, what: string)
	if not cond then
		error(what, 2)
	end
end

-- the stable star ids agreed with 6c (docs/detail-notes/6b2/interfaces.md item 8): the tests' own list
local STAR_IDS = { "han_seoah", "oda_ryu", "glitch_moon", "lena_kwon", "hexa", "mara_jung", "unbroken_gaeul",
	"unbroken_ira", "unbroken_haneul", "unbroken_kaede", "unbroken_suzu" }
-- the STAFF VISIT row in decision 70's order
local CHIPS = { "RANDOM", "UNBROKEN", "SEOAH", "ODA RYU", "GLITCH", "LENA", "HEXA", "MARA" }
local MIDDLE_DOT = utf8.char(0x00B7)

local function skinKey(c): string
	return string.format("%d,%d,%d", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end

-- every look in a { Look } or { [key] = Look } table, with where it is
local function each(pool, where: string, out)
	for k, l in pool do
		table.insert(out, { look = l, where = where .. " " .. tostring(k) .. " " .. tostring(l.name) })
	end
	return out
end

local function celebLooks()
	local out = each(CelebLookData.STARS, "star", {})
	for role, pool in CelebLookData.ENTOURAGE do
		each(pool, role, out)
	end
	return out
end

local function otherLooks()
	local out = each(HouseLookData.CUSTOMERS, "customer", {})
	for key, pool in HouseLookData.STAFF do
		each(pool, key, out)
	end
	each(ClubLookData.LOOKS, "club", out)
	each(ClubLookData.B2B_LOOKS, "b2b", out)
	each(ClubLookData.EVENT_LOOKS, "event", out)
	each(ClubberLookData.LOOKS, "clubber", out)
	each(StreetLookData.PEDESTRIANS, "street", out)
	each(StreetLookData.SHOPKEEPERS, "shop", out)
	return out
end

-- every catalogue item a look wears
local function items(l): { any }
	local out = { l.head, l.face, l.hair }
	for _, it in l.layered do
		table.insert(out, it)
	end
	for _, it in l.accessories do
		table.insert(out, it)
	end
	for _, it in l.body or {} do
		table.insert(out, it)
	end
	if l.shoes then
		table.insert(out, l.shoes.left)
		table.insert(out, l.shoes.right)
	end
	return out
end

-- every string in a value, keys included, with its path (a table with a metatable is a Roblox stub, holding none)
local function strings(v, path: string, out, seen)
	if type(v) == "string" then
		table.insert(out, { s = v, path = path })
	elseif type(v) == "table" and not seen[v] and getmetatable(v) == nil then
		seen[v] = true
		for k, x in v do
			strings(k, path .. "[key]", out, seen)
			strings(x, path .. "." .. tostring(k), out, seen)
		end
	end
	return out
end

-- ---------------------------------------------------------------- Kit.Celeb's roster
test("Stars: exactly the agreed ids, each with a name, a kind, a look and a card style", function()
	local n = 0
	for _ in C.Stars do
		n += 1
	end
	check(n == #STAR_IDS, "Kit.Celeb.Stars has " .. n .. " stars, not " .. #STAR_IDS)
	for _, id in STAR_IDS do
		local s = C.Stars[id]
		check(s, "no star " .. id)
		check(type(s.name) == "string" and #s.name > 0, id .. ": no display name")
		check(table.find(C.Kinds, s.kind), id .. ": kind " .. tostring(s.kind) .. " is not in Kinds")
		check(CelebLookData.STARS[s.look], id .. ": no look " .. tostring(s.look))
		check(CelebLookData.STARS[s.look].role == "Star", id .. ": its look's role is not Star")
		check(C.CardStyles[s.card], id .. ": no card style " .. tostring(s.card))
	end
end)

test("Groups: UNBROKEN's five members, each a star of the group with a role", function()
	for key, g in C.Groups do
		check(#g.members > 0, key .. ": no members")
		for _, id in g.members do
			local s = C.Stars[id]
			check(s and s.group == key, key .. ": member " .. id .. " is not a star of the group")
			check(type(s.role) == "string" and #s.role > 0, id .. ": no role")
		end
		for id, s in C.Stars do
			check(s.group ~= key or table.find(g.members, id), id .. ": in " .. key .. " but not in its members")
		end
		check(g.whole > 0 and g.whole < 1, key .. ": whole is a chance")
		check(g.few[1] >= 1 and g.few[2] < #g.members, key .. ": few is part of the group")
		check(type(g.fandom) == "string", key .. ": no fandom")
	end
	check(C.Groups.UNBROKEN and #C.Groups.UNBROKEN.members == 5, "UNBROKEN has five members")
end)

test("every look and card style Kit.Celeb names exists, and every one there is named", function()
	local looks, cards = {}, {}
	for _, s in C.Stars do
		looks[s.look], cards[s.card] = true, true
	end
	for key in CelebLookData.STARS do
		check(looks[key], "CelebLookData.STARS." .. key .. " is no star's look")
	end
	for key in C.CardStyles do
		check(cards[key], "Kit.Celeb.CardStyles." .. key .. " is no star's card")
	end
end)

test("every entourage, lobby and VIP role has looks enough for its largest count", function()
	local most = {}
	local function need(counts)
		for role, range in counts do
			most[role] = math.max(most[role] or 0, range[2])
		end
	end
	need(C.Entourage)
	need(C.Lobby)
	need(C.Vip.entourage)
	for _, g in C.Groups do
		need(g.entourage)
	end
	most[C.Vip.role] = C.Vip.size[2]
	check(most[C.Guard], "the Guard role is no entourage role")
	for _, role in C.Followers do
		check(most[role], "follower " .. role .. " is no entourage role")
	end
	for role, n in most do
		local pool = CelebLookData.ENTOURAGE[role]
		check(pool and #pool >= n, role .. ": " .. (pool and #pool or 0) .. " looks for up to " .. n)
		for _, l in pool do
			check(l.role == role, role .. ": look " .. l.name .. " has role " .. tostring(l.role))
		end
	end
	for role in CelebLookData.ENTOURAGE do
		check(most[role], "CelebLookData.ENTOURAGE." .. role .. " is no role Kit.Celeb brings")
	end
end)

test("the diamond has a slot list for every guard count a party can bring", function()
	local most = math.max(C.Entourage[C.Guard][2], C.Vip.entourage[C.Guard][2])
	for _, g in C.Groups do
		most = math.max(most, g.entourage[C.Guard][2])
	end
	for n = 1, most do
		check(C.Diamond.slots[n] and #C.Diamond.slots[n] == n, "no diamond for " .. n .. " guards")
	end
	check(most <= 4, "tableGuards stands at most four, one a side")
end)

test("the chips: decision 70's row, every named act once", function()
	check(#C.StaffChips == #CHIPS, "the VISIT row has " .. #C.StaffChips .. " chips")
	local acts = {}
	for i, chip in C.StaffChips do
		check(chip.label == CHIPS[i], "chip " .. i .. " is " .. chip.label .. ", not " .. CHIPS[i])
		check(chip.label == string.upper(chip.label), chip.label .. ": not upper case")
		local act = chip.star or chip.group
		if act then
			check(not acts[act], act .. ": two chips")
			acts[act] = true
		end
	end
	for _, act in CelebRules.acts(C) do
		check(acts[act], act .. ": no chip")
	end
end)

test("the star's prompts: a column on the screen, Stack apart and centred, TOAST at its end", function()
	local P = C.Prompts
	check(P.order[#P.order] == "Toast", "TOAST is not the column's end, so hiding it leaves a hole")
	check(P.Stack > 0, "no Stack")
	local sum = 0
	for i = 1, #P.order do
		local y = CelebPrompts.rise(i, #P.order, P.Stack)
		sum += y
		if i > 1 then
			local step = CelebPrompts.rise(i - 1, #P.order, P.Stack) - y
			check(math.abs(step - P.Stack) < 1e-9, P.order[i] .. " is not Stack from " .. P.order[i - 1])
		end
	end
	check(math.abs(sum) < 1e-9, "the column is not centred on the Attachment")
end)

test("where they go: Kit.Npc's zones and venues; Who's kinds are CelebRules'", function()
	for zone in C.StarZones do
		check(Kit.Npc.Zones[zone], zone .. " is not a Kit.Npc zone")
	end
	for _, its in { C.StarItineraries, C.VipItineraries } do
		for key in its do
			for _, venue in string.split(key, ">") do
				check(Kit.Npc.Venues[venue], key .. ": no venue " .. venue)
			end
		end
	end
	for kind in C.Who do
		check(table.find(CelebRules.KINDS, kind), "Who's " .. kind .. " is not a CelebRules kind")
	end
	check(C.Window[1] >= 0 and C.Window[2] <= 1 and C.Window[1] < C.Window[2], "Window is inside the night")
	check(C.Overlap >= 2, "two parties may overlap (57)")
end)

test("HEXA's guest set (56): every visit's itinerary reaches the club's venue", function()
	local rng = CelebRules.rng(56, 1)
	for star, s in C.Stars do
		if s.guestSet then
			for _ = 1, 50 do
				local r = CelebRules.route({ kind = "Star", act = star, stars = { star } }, C, rng)
				check(table.find(r.itinerary, C.GuestSet.venue), star .. ": an itinerary without "
					.. C.GuestSet.venue .. ": " .. table.concat(r.itinerary, ">"))
			end
		end
	end
end)

test("the photographer's post (49): clear of the host desk, its neighbours and the desk's approach", function()
	local P = Plan
	local pp = C.PhotoPost
	local at = HouseRules.post(pp.rect, pp.side, pp.gap).at
	-- a path agent's room round it (Life's place looks for a clear box of 2 * AgentRadius there)
	local room = Kit.Npc.AgentRadius
	local function gap(r)
		local dx = math.max(r[1] - at[1], 0, at[1] - r[3])
		local dy = math.max(r[2] - at[2], 0, at[2] - r[4])
		return math.sqrt(dx * dx + dy * dy)
	end
	for _, name in { "HOST_DESK", "MEAT_FRIDGE", "CORE" } do
		check(gap(P[name]) >= room, string.format("the post (%.1f, %.1f) is within the agent's room of %s", at[1],
			at[2], name))
	end
	check(pp.gap >= room, "the post stands nearer its side than the agent's room")
	-- off the core door's lane to the hall and the host desk's primary approach (Plan.TARGETS' "host desk")
	check(at[1] - room > P.CORE_DOOR[2] or at[1] + room < P.CORE_DOOR[1], "the post stands in the core door's lane")
	local desk
	for _, t in P.TARGETS do
		if t.level == "main" and t.name == "host desk" then
			desk = t
		end
	end
	check(desk, "no Plan target host desk")
	local d = desk.points[1]
	check(math.abs(at[1] - d[1]) - room >= desk.width / 2 or math.abs(at[2] - d[2]) - room >= desk.width / 2,
		"the post stands on the host desk's approach")
end)

test("the ECLIPSE leg's standing places: on the VIP ledge, off the tiles and the rail spots; a set's party fits",
	function()
	local P, CL = Plan, Kit.ClubLife
	local st = C.ClubStands
	local room, spacing = CL.GuestSet.Room, CL.SpotSpacing
	local L = P.VIP_LEDGE
	local function dist(a, b)
		return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
	end
	check(#st.at > 0, "no standing place")
	for i, p in st.at do
		check(p[1] - room >= L[1] and p[1] + room <= L[3] and p[2] - room >= L[2] and p[2] + room <= L[4],
			"place " .. i .. " off the VIP ledge")
		for _, q in P.CLUB_VIP_DANCE_SPOTS do
			check(dist(p, q) >= spacing, "place " .. i .. " crowds a dance tile")
		end
		-- the rail group's spots (UNBROKEN's members walk there for HEXA's set, claimed apart): never crowded
		for j, q in CL.GuestSet.Rail do
			check(dist(p, q) >= spacing, "place " .. i .. " crowds rail spot " .. j)
		end
		for j = i + 1, #st.at do
			check(dist(p, st.at[j]) >= spacing, "places " .. i .. " and " .. j .. " crowd each other")
		end
	end
	-- the largest party a guest set's star brings (the star, the most of each entourage role) on the ledge outside the
	-- club event: the tiles ClubLife leaves (VipMax at most taken) and the standing places
	local most = 1
	for _, range in C.Entourage do
		most += range[2]
	end
	local ledge = #P.CLUB_VIP_DANCE_SPOTS - CL.VipMax + #st.at
	for star, s in C.Stars do
		if s.guestSet then
			check(ledge >= most, string.format("%s's party of %d has %d places on the ledge", star, most, ledge))
		end
	end
end)

-- a colour as Kit's offline stub makes it (Color3: { R, G, B } in 0..1)
local function isColour(v): boolean
	return type(v) == "table" and type(v.R) == "number" and type(v.G) == "number" and type(v.B) == "number"
		and v.R >= 0 and v.R <= 1 and v.G >= 0 and v.G <= 1 and v.B >= 0 and v.B <= 1
end

-- a card style's tables that are no colours: its fonts (title, body, sign) and its back's lines
local NOT_COLOURS = { fonts = true, back = true }

test("card styles: every colour the cards' own Color3 (a gradient a list of them), a motif, no pending", function()
	local palette = {}
	for _, entry in Kit.Palette do
		palette[entry] = true
	end
	for key, style in C.CardStyles do
		check(type(style.motif) == "string", key .. ": no motif")
		check(style.pending == nil, key .. ": a pending colour is left")
		check(isColour(style.base) and isColour(style.ink), key .. ": no base or ink colour")
		for _, slot in { "title", "body", "sign" } do
			check(type(style.fonts[slot]) == "string", key .. ": no " .. slot .. " font")
		end
		check(type(style.back) == "table" and #style.back >= 1, key .. ": no back lines")
		for field, v in style do
			if type(v) == "table" and not NOT_COLOURS[field] then
				check(not palette[v], key .. "." .. field .. " is a Palette entry, not a colour")
				if isColour(v) then
					continue
				end
				check(#v >= 2, key .. "." .. field .. ": a gradient needs two stops")
				for i, stop in v do
					check(isColour(stop), key .. "." .. field .. "[" .. i .. "] is no colour")
				end
			end
		end
	end
	check(#C.CardStyles.Holo.sheen >= 2, "GLITCH MOON's holographic sheen is a gradient")
	for key, g in C.Groups do
		check(palette[g.graphite] and palette[g.signal], key .. ": its colours are not Palette entries")
	end
	check(C.Card.size[1] < C.Card.size[2], "a portrait card")
end)

-- ---------------------------------------------------------------- CelebLookData
test("looks: every slot NpcLooks needs, an intent, a unique name", function()
	local names = {}
	for _, e in otherLooks() do
		names[e.look.name] = e.where
	end
	for _, e in celebLooks() do
		local l, w = e.look, e.where
		check(l.skin and type(l.skin.R) == "number", w .. ": no skin")
		check(l.head and l.face and l.hair and l.body and l.shoes, w .. ": a slot is empty")
		check(#l.layered > 0, w .. ": no layered clothes")
		check(type(l.intent) == "string" and #l.intent > 0, w .. ": no intent")
		check(not names[l.name], w .. ": the name " .. l.name .. " is taken by " .. tostring(names[l.name]))
		names[l.name] = w
	end
end)

test("looks: only catalogue items and skins HouseLookData's pools already wear", function()
	local ids, skins = {}, {}
	local house = each(HouseLookData.CUSTOMERS, "customer", {})
	for key, pool in HouseLookData.STAFF do
		each(pool, key, house)
	end
	for _, e in house do
		for _, it in items(e.look) do
			ids[it.id] = it
		end
		skins[skinKey(e.look.skin)] = true
	end
	for _, e in celebLooks() do
		for _, it in items(e.look) do
			local h = ids[it.id]
			check(h, e.where .. ": " .. it.name .. " (" .. it.id .. ") is in no HouseLookData pool")
			check(h.name == it.name and h.kind == it.kind, e.where .. ": " .. it.id .. " differs from HouseLookData's")
		end
		check(skins[skinKey(e.look.skin)], e.where .. ": a skin no HouseLookData look wears")
	end
end)

test("looks: every garment is one of Garments' kinds, the fans' prop too", function()
	for _, e in celebLooks() do
		for _, kind in e.look.garments do
			check(Garments.KINDS[kind], e.where .. ": no garment kind " .. kind)
		end
	end
	for _, g in C.Groups do
		check(Garments.KINDS[g.fanProp], "the fans' " .. tostring(g.fanProp) .. " is no garment kind")
	end
end)

test("the signal red: UNBROKEN's, LaserRed, the lightstick's glow through it", function()
	check(C.SignalRed == C.Groups.UNBROKEN.signal, "Kit.Celeb.SignalRed is the group's signal red")
	check(C.SignalRed == Kit.Palette.LaserRed, "the signal red is LaserRed (brief 23 answer 9)")
	check(Kit.Npc.Garments.Lightstick == C.SignalRed, "the lightstick glows in it")
end)

test("animations: every Celeb animation in Kit.Npc.Anim with its id; the once-off ones in Kit.Npc.Once", function()
	for name, id in C.Anim do
		check(type(id) == "number" and id >= 0, name .. ": an id or 0")
		check(Kit.Npc.Anim[name] == id, name .. " is not in Kit.Npc.Anim with its id")
	end
	for name in C.Once do
		check(C.Anim[name], name .. " is once-off but no animation")
		check(Kit.Npc.Once[name], name .. " is not in Kit.Npc.Once")
	end
	for role, work in C.Work do
		for name in work.anims do
			check(name == "Idle" or Kit.Npc.Anim[name], role .. "'s " .. name .. " is no animation")
		end
	end
	for _, name in { C.ArriveAnim, C.ToastAnim, C.WalkAnims.Manager } do
		check(Kit.Npc.Anim[name], tostring(name) .. " is no animation")
	end
end)

-- items the captures showed rendering against an intent (the catalogue names are the tests' own): the Business Coat
-- in plain Gray renders light greige, never a black suit; Top Knot - Black is a thin flat slice on the Woman Head
-- (docs/detail-notes/6a/catalog.md)
local LIGHT_COAT, TOP_KNOT, WOMAN_HEAD = "Business Coat - Gray", "Top Knot - Black", "Woman Head"

test("the look-check's fixes: dark suits on the bodyguards and managers; no top knot on a Woman Head", function()
	for _, role in { "Bodyguard", "Manager" } do
		for _, l in CelebLookData.ENTOURAGE[role] do
			for _, it in l.layered do
				check(it.name ~= LIGHT_COAT, l.name .. " wears the light grey coat, not a dark suit")
			end
		end
	end
	for _, e in celebLooks() do
		check(not (e.look.head.name == WOMAN_HEAD and e.look.hair.name == TOP_KNOT), e.where .. ": the top knot on a "
			.. "Woman Head reads as a flat slice")
	end
end)

test("a chain or a harness is never worn under a jacket; MARA JUNG is the tallest star with her chain", function()
	for _, e in celebLooks() do
		local l = e.look
		if table.find(l.garments, "Chain") or table.find(l.garments, "Harness") then
			for _, it in l.layered do
				check(it.kind ~= "Jacket", e.where .. ": a chain or harness under " .. it.name)
			end
		end
	end
	local mara = CelebLookData.STARS[C.Stars.mara_jung.look]
	check(table.find(mara.garments, "Chain"), "MARA JUNG's steel chain")
	for id, star in C.Stars do
		if id ~= "mara_jung" then
			local other = CelebLookData.STARS[star.look]
			check(mara.scales.height > other.scales.height, "MARA JUNG not taller than " .. id)
		end
	end
end)

test("no twins: no celebrity look shares face picture, hair and skin with another look anywhere", function()
	local seen = {}
	local function key(l)
		return `{LookRules.SAME_FACE[l.face.id] or l.face.id}|{l.hair.id}|{skinKey(l.skin)}`
	end
	for _, e in otherLooks() do
		seen[key(e.look)] = e.where
	end
	for _, e in celebLooks() do
		local k = key(e.look)
		check(not seen[k], e.where .. " twins " .. tostring(seen[k]))
		seen[k] = e.where
	end
end)

-- ---------------------------------------------------------------- the whole group's party
test("the whole group: its members and sitRoles sit past Kit.Npc.PartyMax, and its party is made at its own size",
	function()
		local g = C.Groups.UNBROKEN
		local rng = CelebRules.rng(71, 1)
		local who = { kind = "Star", act = "UNBROKEN", stars = table.clone(g.members), whole = true }
		local party = CelebRules.party(who, C, rng)
		local cast = CelebRules.cast(who, party, CelebLookData, C, Kit.Npc.PartyMax)
		local sitting = #g.members
		for role in g.sitRoles do
			sitting += g.entourage[role][1]
			check(g.entourage[role][1] == g.entourage[role][2], role .. ": a fixed count, so the sum is exact")
		end
		check(cast.seated == sitting, "seated " .. cast.seated .. ", expected " .. sitting)
		check(cast.seated > Kit.Npc.PartyMax, "the whole group sits past one table's PartyMax")
		check(party.size > Kit.Npc.PartyMax, "the whole group's party is past PartyMax")
		-- LifeParties.newFixedParty's call (runtime glue, not loadable offline): the visit's size its own ceiling
		local itinerary = CelebRules.route(who, C, rng).itinerary
		local ok, made = pcall(Machine.new, 1, party.size, itinerary, 0, Kit.Npc, party.size)
		check(ok, "the visit's party is made: " .. tostring(made))
		check(made.size == party.size, "it counts its whole size")
		-- a drawn party keeps Kit.Npc.PartyMax as its ceiling
		check(not pcall(Machine.new, 1, party.size, itinerary, 0, Kit.Npc), "a drawn party past PartyMax asserts")
		-- its fans' party: the lobby's people, their own count the ceiling
		check(pcall(Machine.new, 2, #cast.lobby, itinerary, 0, Kit.Npc, #cast.lobby), "the fans' party is made")
	end
)

-- ---------------------------------------------------------------- no middle dot
test("no string in Kit.Celeb or CelebLookData contains U+00B7", function()
	for _, root in { { v = C, path = "Kit.Celeb" }, { v = CelebLookData, path = "CelebLookData" } } do
		for _, e in strings(root.v, root.path, {}, {}) do
			check(not string.find(e.s, MIDDLE_DOT, 1, true), e.path .. ": a middle dot in " .. e.s)
		end
	end
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
