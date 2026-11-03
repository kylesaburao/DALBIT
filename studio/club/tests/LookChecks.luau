--!strict
-- The look data checks the offline looks tests share (brief 42 answers 41 and 42): each rule a pure function over
-- looks in NpcLooks' Look shape (ClubLookData's), returning its failures as messages (an empty list when the rule
-- holds), so a test asserts `#failures == 0` and prints them. The rules past shape read the classic slots (head, face,
-- hair) and the body's torso: shape reports a look missing one, and the others may raise on it. Test helper only: Rojo maps no tests/
-- folder, and this file names no suite command (the suites that require it do).
--
--   LookChecks.skinKey(rgb)                     -- "r,g,b" in 0..255 channels
--   LookChecks.faceKey(look, sameFace?)         -- "face|hair|skin", the face by its picture when sameFace maps its id
--   LookChecks.entries(looks, label, into?)     -- { Entry }: each look with where it is ("<label> <key> <name>")
--   LookChecks.wornItems(look)                  -- { Worn }: every item a look wears with its slot's allowed kinds
--   LookChecks.shape(entries)                   -- every slot NpcLooks needs, an intent of one line, no middle dot
--   LookChecks.noPantsUnderShoes(entries)       -- no look wears classic pants and layered shoes together
--   LookChecks.shod(entries)                    -- every look wears a left and a right shoe of one pair
--   LookChecks.items(entries)                   -- every item id a positive integer of a kind its slot takes, named
--   LookChecks.oneNamePerId(entries)            -- an id has one name and one kind across the entries
--   LookChecks.uniqueNames(pool, others?)       -- no pool look's name is another pool look's or any of others'
--   LookChecks.twins(pool, opts?)               -- no pool look shares face, hair and skin with another (opts.within,
--                                               -- default true) or with opts.others; opts.sameFace counts a face by
--                                               -- its picture
--   LookChecks.presentations(looks)             -- (Counts, failures): women, men and distinct heads; each look the
--                                               -- Woman or the Man body with its own presentation's head
--   LookChecks.oneHeadEach(looks)               -- every look of a presentation wears the same classic head
--   LookChecks.ratio(looks, ratio)              -- the women and men at the ratio's share, rounded as HouseRules does
--   LookChecks.denied(look, lists)              -- { "slot note" }: the items a look wears that a deny-list holds
--   LookChecks.deny(entries, lists)             -- no look wears an item on a deny-list
--   LookChecks.garments(entries, kinds, under?) -- every garment one of kinds; one in under worn with no jacket over it
--   LookChecks.wears(look, rule)                -- whether a look wears the rule's piece (by item id, name or garment)
--   LookChecks.wearing(entries, rule)           -- rule.wearer(look) true: must wear it; false: must not; nil: either
--   LookChecks.headphones(wearer)               -- the Wear rule for headphones: an item named HEADPHONES or the Part
--                                               -- garment of that kind (Garments.KINDS)
--   LookChecks.checkPool(pool, others)          -- { Result }: every rule above a new pool's Pool record names, then
--                                               -- the cross-module names, ids and twins against others
--   LookChecks.failures(results)                -- { "rule: message" } of every result's failures
local ClubLookData = require("../ClubLookData")

local LookChecks = {}

export type Item = ClubLookData.Item
export type Rgb = ClubLookData.Rgb
export type Shoes = ClubLookData.Shoes
export type Scales = ClubLookData.Scales
export type Body = ClubLookData.Body
-- A look in NpcLooks' shape as every look data module writes it (the house's and the street's have no role).
export type Look = {
	name: string,
	role: string?,
	skin: Rgb,
	scales: Scales,
	head: Item,
	body: Body?,
	face: Item,
	pants: Item?,
	layered: { Item },
	hair: Item,
	accessories: { Item },
	shoes: Shoes?,
	garments: { string },
	intent: string,
}
-- A look with where it is, for the messages.
export type Entry = { look: Look, where: string }
-- An item a look wears, with its slot and the kinds that slot takes (nil when the look leaves the slot empty).
export type Worn = { item: Item?, kinds: { [string]: boolean }, slot: string }
-- A pool's presentations: its women, its men and its distinct classic heads.
export type Counts = { women: number, men: number, heads: number }
-- Women to men (2 and 1: two women to each man).
export type Ratio = { women: number, men: number }
-- A catalogue deny-list: id to its name and note.
export type DenyList = { [number]: string }
-- A piece some looks must wear and others must not: matched by item id, by a plain substring of the item's name or by
-- a Part garment kind; wearer(look) says true (must wear), false (must not) or nil (either).
export type Wear = {
	label: string,
	ids: { [number]: string }?,
	name: string?,
	garment: string?,
	wearer: (Look) -> boolean?,
}
-- A new pool and the rules it keeps.
export type Pool = {
	name: string, -- the pool's label in messages
	looks: { Look },
	count: number?, -- its size
	ratio: Ratio?, -- women to men
	roles: { [string]: boolean }?, -- the roles a look may take (nil: any non-empty role)
	wear: { Wear }?,
	deny: { DenyList }?,
	garmentKinds: { [string]: boolean }?, -- Garments.KINDS
	underNoJacket: { [string]: boolean }?, -- the Part garments no jacket may cover
	shoes: boolean?, -- every look in layered shoes
	sameFace: { [number]: number }?, -- lookrules' SAME_FACE
}
-- One rule's outcome.
export type Result = { rule: string, failures: { string } }

local KIND = ClubLookData.KIND
-- The two kinds NpcLooks takes that no look data module's KIND names yet: the layered shorts and a back accessory.
local SHORTS, BACK = "Shorts", "Back"

-- the kinds NpcLooks.describe takes in each slot (its CONSTANTS and the body's properties)
local SLOT_KINDS = table.freeze({
	head = table.freeze({ [KIND.CLASSIC_HEAD] = true }),
	face = table.freeze({ [KIND.CLASSIC_FACE] = true }),
	pants = table.freeze({ [KIND.CLASSIC_PANTS] = true }),
	hair = table.freeze({ [KIND.HAIR] = true }),
	accessories = table.freeze({ [KIND.HAT] = true, [KIND.FACE] = true, [BACK] = true }),
	layered = table.freeze({
		[KIND.T_SHIRT] = true,
		[KIND.SHIRT] = true,
		[KIND.SWEATER] = true,
		[KIND.JACKET] = true,
		[KIND.PANTS] = true,
		[SHORTS] = true,
		[KIND.DRESS_SKIRT] = true,
	}),
	leftShoe = table.freeze({ [KIND.LEFT_SHOE] = true }),
	rightShoe = table.freeze({ [KIND.RIGHT_SHOE] = true }),
})
-- each body slot takes its own name's kind
local BODY_PARTS = table.freeze({ KIND.TORSO, KIND.LEFT_ARM, KIND.RIGHT_ARM, KIND.LEFT_LEG, KIND.RIGHT_LEG })
local SCALES = table.freeze({ "height", "width", "depth", "head", "proportion", "bodyType" })
-- the classic bodies' and heads' catalogue names (ClubLookData's ITEMS)
local NAME = table.freeze({
	WOMAN_TORSO = "Woman Torso",
	MAN_TORSO = "Man Torso",
	WOMAN_HEAD = "Woman Head",
	MAN_HEAD = "Man Head",
})
-- headphones: the word in a Roblox headphones item's catalogue name, and Garments' Part garment kind
local HEADPHONES = "Headphones"
LookChecks.HEADPHONES = HEADPHONES
local MIDDLE_DOT = "\u{00B7}"
local NEWLINE = "\n"
LookChecks.NAME = NAME

function LookChecks.skinKey(c: Rgb): string
	return string.format("%d,%d,%d", math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255))
end

function LookChecks.faceKey(l: Look, sameFace: { [number]: number }?): string
	local face = l.face.id
	if sameFace ~= nil and sameFace[face] ~= nil then
		face = sameFace[face]
	end
	return `{face}|{l.hair.id}|{LookChecks.skinKey(l.skin)}`
end

-- looks is any look data module's pool, a list or a map by key: typed any, since each module declares its own Look
-- (with or without a role, classic pants or its own flags), and every rule checks the fields it reads
function LookChecks.entries(looks: any, label: string, into: { Entry }?): { Entry }
	local out: { Entry } = if into ~= nil then into else {}
	for k, l in looks do
		table.insert(out, { look = l, where = `{label} {tostring(k)} {tostring(l.name)}` })
	end
	return out
end

function LookChecks.wornItems(l: Look): { Worn }
	local out: { Worn } = {}
	local function add(it: Item?, kinds: { [string]: boolean }, slot: string)
		table.insert(out, { item = it, kinds = kinds, slot = slot })
	end
	add(l.head, SLOT_KINDS.head, "head")
	add(l.face, SLOT_KINDS.face, "face")
	if l.pants ~= nil then
		add(l.pants, SLOT_KINDS.pants, "pants")
	end
	add(l.hair, SLOT_KINDS.hair, "hair")
	for _, it in l.layered do
		add(it, SLOT_KINDS.layered, "layered")
	end
	for _, it in l.accessories do
		add(it, SLOT_KINDS.accessories, "accessories")
	end
	local body = l.body
	if body ~= nil then
		for _, part in BODY_PARTS do
			add((body :: any)[part], { [part] = true }, "body." .. part)
		end
	end
	local shoes = l.shoes
	if shoes ~= nil then
		add(shoes.left, SLOT_KINDS.leftShoe, "shoes.left")
		add(shoes.right, SLOT_KINDS.rightShoe, "shoes.right")
	end
	return out
end

-- the shape's checks of one look, appended to out
local function shapeOf(l: Look, w: string, out: { string })
	local function need(cond: boolean, what: string)
		if not cond then
			table.insert(out, `{w}: {what}`)
		end
	end
	need(type(l.name) == "string" and #l.name > 0, "no name")
	need(l.skin ~= nil and type(l.skin.R) == "number", "no skin")
	for _, s in SCALES do
		local v = if l.scales ~= nil then (l.scales :: any)[s] else nil
		need(type(v) == "number" and v > 0, "no scale " .. s)
	end
	need(l.head ~= nil and l.face ~= nil and l.hair ~= nil, "a classic slot is empty")
	need(l.layered ~= nil and #l.layered > 0, "no layered clothes")
	need(type(l.accessories) == "table", "no accessories list")
	need(type(l.garments) == "table", "no garments list")
	local intent = l.intent
	need(type(intent) == "string" and #intent > 0, "no intent")
	if type(intent) == "string" then
		need(string.find(intent, NEWLINE, 1, true) == nil, "the intent is more than one line")
		need(string.find(intent, MIDDLE_DOT, 1, true) == nil, "a middle dot in the intent")
	end
end

function LookChecks.shape(entries: { Entry }): { string }
	local out = {}
	for _, e in entries do
		shapeOf(e.look, e.where, out)
	end
	return out
end

function LookChecks.noPantsUnderShoes(entries: { Entry }): { string }
	local out = {}
	for _, e in entries do
		if e.look.pants ~= nil and e.look.shoes ~= nil then
			table.insert(out, `{e.where}: classic pants paint their own shoes under the layered ones`)
		end
	end
	return out
end

function LookChecks.shod(entries: { Entry }): { string }
	local out = {}
	for _, e in entries do
		local shoes = e.look.shoes
		if shoes == nil or shoes.left == nil or shoes.right == nil then
			table.insert(out, `{e.where}: no shoes`)
		elseif shoes.left.id == shoes.right.id then
			table.insert(out, `{e.where}: one shoe twice`)
		end
	end
	return out
end

function LookChecks.items(entries: { Entry }): { string }
	local out = {}
	for _, e in entries do
		for _, x in LookChecks.wornItems(e.look) do
			local it = x.item
			if it == nil then
				table.insert(out, `{e.where}: {x.slot} is empty`)
				continue
			end
			local whole = type(it.id) == "number" and it.id == math.floor(it.id)
			if not (whole and it.id > 0) then
				table.insert(out, `{e.where}: {x.slot} id {it.id}`)
			end
			if not x.kinds[it.kind] then
				table.insert(out, `{e.where}: {x.slot} {it.name} is {it.kind}`)
			end
			if not (type(it.name) == "string" and #it.name > 0) then
				table.insert(out, `{e.where}: {x.slot} {it.id} has no name`)
			end
		end
	end
	return out
end

function LookChecks.oneNamePerId(entries: { Entry }): { string }
	local out, seen: { [number]: Item } = {}, {}
	for _, e in entries do
		for _, x in LookChecks.wornItems(e.look) do
			local it = x.item
			if it == nil then
				continue
			end
			local was = seen[it.id]
			if was ~= nil and (it.name ~= was.name or it.kind ~= was.kind) then
				table.insert(out, `{e.where}: {it.id} is {it.name} ({it.kind}), elsewhere {was.name} ({was.kind})`)
			end
			seen[it.id] = it
		end
	end
	return out
end

function LookChecks.uniqueNames(pool: { Entry }, others: { Entry }?): { string }
	local out, names: { [string]: string } = {}, {}
	local seeds: { Entry } = if others ~= nil then others else {}
	for _, e in seeds do
		names[e.look.name] = e.where
	end
	for _, e in pool do
		local taken = names[e.look.name]
		if taken ~= nil then
			table.insert(out, `{e.where}: {e.look.name} is taken ({taken})`)
		end
		names[e.look.name] = e.where
	end
	return out
end

function LookChecks.twins(
	pool: { Entry },
	opts: { others: { Entry }?, sameFace: { [number]: number }?, within: boolean? }?
): { string }
	local others = if opts ~= nil then opts.others else nil
	local sameFace = if opts ~= nil then opts.sameFace else nil
	local within = opts == nil or opts.within ~= false
	local out, seen: { [string]: string } = {}, {}
	local seeds: { Entry } = if others ~= nil then others else {}
	for _, e in seeds do
		seen[LookChecks.faceKey(e.look, sameFace)] = e.where
	end
	for _, e in pool do
		local k = LookChecks.faceKey(e.look, sameFace)
		if seen[k] ~= nil then
			table.insert(out, `{e.where} twins {seen[k]}`)
		end
		if within then
			seen[k] = e.where
		end
	end
	return out
end

-- whether a look wears the Woman body; nil when it wears neither classic body
local function isWoman(l: Look): boolean?
	local torso = if l.body ~= nil then l.body.Torso.name else nil
	if torso == NAME.WOMAN_TORSO then
		return true
	elseif torso == NAME.MAN_TORSO then
		return false
	end
	return nil
end

function LookChecks.presentations(looks: { Look }): (Counts, { string })
	local out, heads, nheads, women = {}, {}, 0, 0
	for _, l in looks do
		local woman = isWoman(l)
		if woman == nil then
			table.insert(out, l.name .. ": the Woman or the Man body")
			continue
		end
		women += if woman then 1 else 0
		local head = if woman then NAME.WOMAN_HEAD else NAME.MAN_HEAD
		if l.head.name ~= head then
			table.insert(out, `{l.name}'s head: expected {head}, got {l.head.name}`)
		end
		if heads[l.head.id] == nil then
			heads[l.head.id] = true
			nheads += 1
		end
	end
	return { women = women, men = #looks - women, heads = nheads }, out
end

function LookChecks.oneHeadEach(looks: { Look }): { string }
	local out, first: { [boolean]: Look } = {}, {}
	for _, l in looks do
		local woman = isWoman(l)
		if woman == nil then
			continue
		end
		local was = first[woman]
		if was == nil then
			first[woman] = l
		elseif was.head.id ~= l.head.id then
			table.insert(out, `{l.name} wears head {l.head.id}, {was.name} of its presentation {was.head.id}`)
		end
	end
	return out
end

function LookChecks.ratio(looks: { Look }, ratio: Ratio): { string }
	local counts = LookChecks.presentations(looks)
	local women = math.round(#looks * ratio.women / (ratio.women + ratio.men))
	local out = {}
	if counts.women ~= women or counts.men ~= #looks - women then
		table.insert(out, `{counts.women} women and {counts.men} men of {#looks}, for {women} and {#looks - women}`)
	end
	return out
end

function LookChecks.denied(l: Look, lists: { DenyList }): { string }
	local out = {}
	for _, x in LookChecks.wornItems(l) do
		local it = x.item
		for _, list in lists do
			if it ~= nil and list[it.id] ~= nil then
				table.insert(out, `{x.slot} {list[it.id]}`)
			end
		end
	end
	return out
end

function LookChecks.deny(entries: { Entry }, lists: { DenyList }): { string }
	local out = {}
	for _, e in entries do
		local hits = LookChecks.denied(e.look, lists)
		if #hits > 0 then
			table.insert(out, `{e.where} wears {table.concat(hits, ", ")}`)
		end
	end
	return out
end

function LookChecks.garments(
	entries: { Entry },
	kinds: { [string]: boolean },
	under: { [string]: boolean }?
): { string }
	local out = {}
	for _, e in entries do
		for _, g in e.look.garments do
			if not kinds[g] then
				table.insert(out, `{e.where}: no garment {g}`)
			end
			if under == nil or not under[g] then
				continue
			end
			for _, it in e.look.layered do
				if it.kind == KIND.JACKET then
					table.insert(out, `{e.where}: {it.name} covers the {g}`)
				end
			end
		end
	end
	return out
end

function LookChecks.wears(l: Look, rule: Wear): boolean
	if rule.garment ~= nil and table.find(l.garments, rule.garment) ~= nil then
		return true
	end
	for _, x in LookChecks.wornItems(l) do
		local it = x.item
		if it == nil then
			continue
		end
		if rule.ids ~= nil and rule.ids[it.id] ~= nil then
			return true
		end
		if rule.name ~= nil and string.find(it.name, rule.name, 1, true) ~= nil then
			return true
		end
	end
	return false
end

function LookChecks.wearing(entries: { Entry }, rule: Wear): { string }
	local out = {}
	for _, e in entries do
		local must = rule.wearer(e.look)
		local has = LookChecks.wears(e.look, rule)
		if must == true and not has then
			table.insert(out, `{e.where}: no {rule.label}`)
		elseif must == false and has then
			table.insert(out, `{e.where}: wears {rule.label}, which it must not`)
		end
	end
	return out
end

function LookChecks.headphones(wearer: (Look) -> boolean?): Wear
	return { label = "headphones", name = HEADPHONES, garment = HEADPHONES, wearer = wearer }
end

-- the pool's own rules (no others), appended to results
local function poolRules(pool: Pool, entries: { Entry }, results: { Result })
	local function add(rule: string, failures: { string })
		table.insert(results, { rule = rule, failures = failures })
	end
	if pool.count ~= nil then
		add("count", if #pool.looks == pool.count then {} else { `{#pool.looks} looks, not {pool.count}` })
	end
	add("shape", LookChecks.shape(entries))
	add("no classic pants under layered shoes", LookChecks.noPantsUnderShoes(entries))
	if pool.shoes == true then
		add("shod", LookChecks.shod(entries))
	end
	add("items", LookChecks.items(entries))
	local _, bodies = LookChecks.presentations(pool.looks)
	add("bodies and heads", bodies)
	add("one head per presentation", LookChecks.oneHeadEach(pool.looks))
	if pool.ratio ~= nil then
		add("ratio", LookChecks.ratio(pool.looks, pool.ratio))
	end
	local roles = {}
	for _, e in entries do
		local role = e.look.role
		local ok = if pool.roles ~= nil then role ~= nil and pool.roles[role] == true else type(role) == "string"
		if not ok or role == "" then
			table.insert(roles, `{e.where}: role {tostring(role)}`)
		end
	end
	add("roles", roles)
	local wear: { Wear } = if pool.wear ~= nil then pool.wear else {}
	for _, rule in wear do
		add("wear " .. rule.label, LookChecks.wearing(entries, rule))
	end
	if pool.deny ~= nil then
		add("deny-lists", LookChecks.deny(entries, pool.deny))
	end
	if pool.garmentKinds ~= nil then
		add("garments", LookChecks.garments(entries, pool.garmentKinds, pool.underNoJacket))
	end
end

function LookChecks.checkPool(pool: Pool, others: { Entry }): { Result }
	local entries = LookChecks.entries(pool.looks, pool.name)
	local results: { Result } = {}
	poolRules(pool, entries, results)
	local every = table.clone(entries)
	table.move(others, 1, #others, #every + 1, every)
	table.insert(results, { rule = "unique names", failures = LookChecks.uniqueNames(entries, others) })
	table.insert(results, { rule = "one name per id", failures = LookChecks.oneNamePerId(every) })
	local twins = LookChecks.twins(entries, { others = others, sameFace = pool.sameFace })
	table.insert(results, { rule = "no twins", failures = twins })
	return results
end

function LookChecks.failures(results: { Result }): { string }
	local out = {}
	for _, r in results do
		for _, f in r.failures do
			table.insert(out, `{r.rule}: {f}`)
		end
	end
	return out
end

return table.freeze(LookChecks)
