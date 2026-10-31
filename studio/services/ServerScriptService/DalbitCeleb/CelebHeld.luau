-- A photocard in the hand (phase 6b2 interfaces 6, 10; ModuleScript ServerScriptService.DalbitCeleb.CelebHeld): the
-- held item's put and clear that Celeb hands its runtime, apart from Celeb so the offline tests drive it with a
-- stubbed character. It knows each character's card by its own reference, never by the name cfg.Held.model: builder2's
-- Eat welds its glass, bottle or food as a Model of that name too, and as a player holding a card picks one up both are
-- under the character for a moment.
--
--   CelebHeld.new(cfg, deps)      -- cfg: Kit.Celeb. deps: card(item) -> the card Model (CelebCard.model's), attach
--                                 -- (character, card) -> true when welded into the hand (false: no hand), drop
--                                 -- (character) (builder2's Eat.drop: a held glass, bottle or food back where it
--                                 -- came from; a no-op where Eat is absent)
-- A held H:
--   H.put(character, item, kind)  -- the hand emptied (a held glass, bottle or food through drop, a card of its own
--                                 -- before it destroyed), then the card built and welded and HeldItem item, HeldKind
--                                 -- kind set. The card goes once HeldKind stops being cfg.Held.card (something else
--                                 -- took the hand)
--   H.clear(character, kind)      -- put away, only while HeldKind is kind: its card destroyed, the attributes cleared
--   H.card(character)             -- the character's card, or nil
local CelebHeld = {}

function CelebHeld.new(cfg, deps)
	local K = cfg.Held
	local cards = setmetatable({}, { __mode = "k" }) -- character -> the card in its hand
	local H = {}

	-- the character's own card destroyed (nothing else of the hand's)
	local function dropCard(character)
		local card = cards[character]
		cards[character] = nil
		if card then
			card:Destroy()
		end
	end

	local function empty(character)
		local kind = character:GetAttribute(K.kind)
		if kind ~= nil and kind ~= K.card then
			deps.drop(character)
		end
		dropCard(character)
		character:SetAttribute(K.item, nil)
		character:SetAttribute(K.kind, nil)
	end

	function H.put(character, item: string, kind: string)
		empty(character)
		local card = deps.card(item)
		if not deps.attach(character, card) then
			card:Destroy()
			return
		end
		cards[character] = card
		character:SetAttribute(K.item, item)
		character:SetAttribute(K.kind, kind)
		-- something else took the hand (its HeldKind is no longer Card): this card goes, and only it
		local watch = character:GetAttributeChangedSignal(K.kind):Connect(function()
			if character:GetAttribute(K.kind) ~= K.card and cards[character] == card then
				dropCard(character)
			end
		end)
		card.Destroying:Once(function()
			watch:Disconnect()
			if cards[character] == card then
				cards[character] = nil
			end
		end)
	end

	function H.clear(character, kind: string)
		if character:GetAttribute(K.kind) == kind then
			empty(character)
		end
	end

	function H.card(character)
		return cards[character]
	end

	return H
end

return CelebHeld
