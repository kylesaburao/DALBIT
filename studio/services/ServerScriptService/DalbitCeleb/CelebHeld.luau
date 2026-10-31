-- An item in the hand by reference (phase 6b2 interfaces 6, 10; ModuleScript ServerScriptService.DalbitCeleb.CelebHeld):
-- the held item's put and clear, apart from its users so the offline tests drive it with a stubbed character. Celeb
-- holds the photocards with one; DalbitBars the champagne tower's coupes with another. It knows each character's model by
-- its own reference, never by the name cfg.Held.model: builder2's Eat welds its glass, bottle or food as a Model of that
-- name too, and as a player holding one of ours picks one of Eat's up, both are under the character for a moment.
--
--   CelebHeld.new(cfg, deps)      -- cfg: Kit.Celeb (its Held names). deps: card(item) -> the item's Model, attach
--                                 -- (character, model) -> true when welded into the hand (false: no hand), drop
--                                 -- (character) (builder2's Eat.drop: a held glass, bottle or food back where it
--                                 -- came from; a no-op where Eat is absent)
-- A held H:
--   H.put(character, item, kind)  -- the hand emptied (what another holds there through drop, our own model before it
--                                 -- destroyed), then the model built and welded and HeldItem item, HeldKind kind set.
--                                 -- The model goes once HeldItem or HeldKind stops being its (something else took the
--                                 -- hand)
--   H.clear(character, kind)      -- put away, only while our model is in the hand with HeldKind kind: it destroyed, the
--                                 -- attributes cleared
--   H.card(character)             -- the character's model of ours, or nil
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
		if character:GetAttribute(K.kind) ~= nil and not cards[character] then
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
		-- something else took the hand (its HeldItem or HeldKind is no longer ours): this model goes, and only it
		local function check()
			if (character:GetAttribute(K.kind) ~= kind or character:GetAttribute(K.item) ~= item)
				and cards[character] == card then
				dropCard(character)
			end
		end
		local watchKind = character:GetAttributeChangedSignal(K.kind):Connect(check)
		local watchItem = character:GetAttributeChangedSignal(K.item):Connect(check)
		card.Destroying:Once(function()
			watchKind:Disconnect()
			watchItem:Disconnect()
			if cards[character] == card then
				cards[character] = nil
			end
		end)
	end

	function H.clear(character, kind: string)
		if cards[character] and character:GetAttribute(K.kind) == kind then
			empty(character)
		end
	end

	function H.card(character)
		return cards[character]
	end

	return H
end

return CelebHeld
