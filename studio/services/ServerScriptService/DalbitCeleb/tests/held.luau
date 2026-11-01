-- Offline tests for the photocard in the hand (CelebHeld, phase 6b2 interfaces 6, 10) with the real Kit.Celeb and a
-- stubbed character: its attributes with their changed signals, and its children (the card, and builder2's Eat model,
-- both named Held). Kit comes in as source text with the stubs' host (studio/npc/tests/kitload.luau loads it), Plan
-- straight from studio/build. Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/services/ServerScriptService/DalbitCeleb/tests/held.luau \
--       kit studio/npc/tests/kit.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails.
local kitSrc, stubsHostSrc = ...
assert(kitSrc ~= nil and stubsHostSrc ~= nil, "pass Kit's source and studio/npc/tests/kit.luau's (see the header)")
local KitLoad = require("../../../../npc/tests/kitload")
local Kit = KitLoad.load(kitSrc, stubsHostSrc, require("../../../../build/Plan"))
local CelebHeld = require("../CelebHeld")

local C = Kit.Celeb
local H = C.Held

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

local function eq(actual, expected, what: string?)
	if actual ~= expected then
		error(string.format("%s: expected %s, got %s", what or "value", tostring(expected), tostring(actual)), 2)
	end
end

-- ---------------------------------------------------------------- stubs
local function signal()
	local s = { handlers = {} }
	function s:Connect(fn)
		local c = { fn = fn, on = true }
		table.insert(s.handlers, c)
		function c:Disconnect()
			c.on = false
		end
		return c
	end
	function s:Once(fn)
		local c
		c = s:Connect(function(...)
			c:Disconnect()
			fn(...)
		end)
		return c
	end
	function s:Fire(...)
		for _, c in table.clone(s.handlers) do
			if c.on then
				c.fn(...)
			end
		end
	end
	return s
end

-- a model: Name, Parent, Destroy (out of its parent, Destroying fired first)
local function model(name: string)
	local m = { Name = name, Parent = nil, Destroying = signal(), destroyed = false }
	function m:Destroy()
		if m.destroyed then
			return
		end
		m.destroyed = true
		m.Destroying:Fire()
		if m.Parent then
			local i = table.find(m.Parent.children, m)
			if i then
				table.remove(m.Parent.children, i)
			end
		end
		m.Parent = nil
	end
	return m
end

local function character()
	local ch = { children = {}, attrs = {}, changed = {} }
	function ch:GetAttribute(k)
		return ch.attrs[k]
	end
	function ch:GetAttributeChangedSignal(k)
		ch.changed[k] = ch.changed[k] or signal()
		return ch.changed[k]
	end
	function ch:SetAttribute(k, v)
		if ch.attrs[k] == v then
			return
		end
		ch.attrs[k] = v
		if ch.changed[k] then
			ch.changed[k]:Fire()
		end
	end
	function ch:add(m)
		m.Parent = ch
		table.insert(ch.children, m)
	end
	function ch:FindFirstChild(name)
		for _, m in ch.children do
			if m.Name == name then
				return m
			end
		end
		return nil
	end
	return ch
end

-- the held item: the card a model named Held welded in (added to the character), Eat.drop logged
local function held()
	local dropped = {}
	local h = CelebHeld.new(C, {
		card = function(item)
			local m = model("Card")
			m.item = item
			return m
		end,
		attach = function(ch, card)
			card.Name = H.model
			ch:add(card)
			return true
		end,
		drop = function(ch)
			table.insert(dropped, ch)
		end,
	})
	return h, dropped
end

-- builder2's Eat taking the hand: its own model named Held under the character, HeldKind set
local function eatTakes(ch, kind: string, item: string)
	local glass = model(H.model)
	ch:add(glass)
	ch:SetAttribute(H.item, item)
	ch:SetAttribute(H.kind, kind)
	return glass
end

-- ---------------------------------------------------------------- tests
test("held: a glass picked up while holding a card: only the card goes, Eat's Held stays", function()
	local h = held()
	local ch = character()
	h.put(ch, "oda_ryu", H.card)
	local card = h.card(ch)
	eq(card and card.item, "oda_ryu", "the card in the hand")
	-- Eat welds its glass first (two models named Held for a moment), then sets HeldKind; the glass first among the
	-- children, so a look-up by name would find it before the card
	local glass = model(H.model)
	glass.Parent = ch
	table.insert(ch.children, 1, glass)
	eq(#ch.children, 2, "two Held models")
	ch:SetAttribute(H.item, "SOJU")
	ch:SetAttribute(H.kind, "Glass")
	eq(card.destroyed, true, "the card destroyed")
	eq(glass.destroyed, false, "the glass kept")
	eq(#ch.children, 1, "one Held model left")
	eq(ch.children[1], glass, "it is the glass")
	eq(h.card(ch), nil, "no card known")
	eq(ch:GetAttribute(H.kind), "Glass", "Eat's HeldKind kept")
end)

test("held: a put-away with a glass in the hand changes nothing; a card's put-away takes only the card", function()
	local h = held()
	local ch = character()
	local glass = eatTakes(ch, "Glass", "SOJU")
	h.clear(ch, H.card)
	eq(glass.destroyed, false, "the glass kept")
	eq(ch:GetAttribute(H.kind), "Glass", "still a glass")
	local ch2 = character()
	local other = model(H.model) -- a Held model the card does not own, found first by name
	ch2:add(other)
	h.put(ch2, "hexa", H.card)
	local card = h.card(ch2)
	h.clear(ch2, H.card)
	eq(card.destroyed, true, "the card put away")
	eq(other.destroyed, false, "the other Held model kept")
	eq(ch2:GetAttribute(H.kind), nil, "the hand's attributes cleared")
	eq(ch2:GetAttribute(H.item), nil, "and its item")
end)

test("held: a card over a glass drops the glass through Eat; a card over a card replaces it", function()
	local h, dropped = held()
	local ch = character()
	eatTakes(ch, "Glass", "SOJU")
	h.put(ch, "hexa", H.card)
	eq(#dropped, 1, "Eat.drop for the glass")
	local first = h.card(ch)
	h.put(ch, "mara_jung", H.card)
	eq(#dropped, 1, "no Eat.drop for a card")
	eq(first.destroyed, true, "the first card gone")
	eq(h.card(ch).item, "mara_jung", "the second in the hand")
	eq(h.card(ch).destroyed, false, "kept through its own put")
	eq(ch:GetAttribute(H.item), "mara_jung", "HeldItem the star")
	eq(ch:GetAttribute(H.kind), H.card, "HeldKind Card")
end)

test("held: another kind of ours (a tower coupe, HeldKind Glass) goes when Eat's glass takes the hand", function()
	local h, dropped = held()
	local ch = character()
	h.put(ch, "ChampagneTower", "Glass")
	local coupe = h.card(ch)
	eq(#dropped, 0, "nothing of Eat's to drop")
	-- Eat's pick: the same HeldKind, another HeldItem
	local glass = eatTakes(ch, "Glass", "SOJU")
	eq(coupe.destroyed, true, "the coupe gone as HeldItem changed")
	eq(glass.destroyed, false, "Eat's glass kept")
	eq(h.card(ch), nil, "no coupe known")
	h.clear(ch, "Glass")
	eq(ch:GetAttribute(H.kind), "Glass", "a put-away of ours leaves Eat's glass")
	eq(ch:GetAttribute(H.item), "SOJU", "and its item")
end)

test("held: a coupe over a coupe replaces it without Eat.drop; its put-away clears the hand", function()
	local h, dropped = held()
	local ch = character()
	h.put(ch, "ChampagneTower", "Glass")
	local first = h.card(ch)
	h.put(ch, "ChampagneTower", "Glass")
	eq(#dropped, 0, "no Eat.drop for our own")
	eq(first.destroyed, true, "the first gone")
	eq(h.card(ch).destroyed, false, "the second kept")
	h.clear(ch, "Glass")
	eq(h.card(ch), nil, "put away")
	eq(ch:GetAttribute(H.kind), nil, "HeldKind cleared")
end)

-- ---------------------------------------------------------------- totals
print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error("failed: " .. table.concat(failed, ", "))
end
