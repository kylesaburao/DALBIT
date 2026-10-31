-- The celebrity visits' one runtime on the server (phase 6b2; ModuleScript ServerScriptService.DalbitCeleb.Celeb):
-- CelebRuntime built with the place's events and adapters, shared by everything that requires it (the Celeb script's
-- scheduler, the house's Life script, stage b3's STAFF row and prompts, 6c's album). Values from Kit.Celeb.
--
-- ServerStorage.<Kit.Celeb.Folder> (made when missing, its events kept when there, so a listener stays connected)
-- holds the BindableEvents CardGranted (player, starId) and ToastedWith (player, starId) (6b2 interfaces 9, 11).
--
--   Celeb.visit(key) / Celeb.sendHome(key)   -- the STAFF VISIT row (70): a star's id, "UNBROKEN" or "RANDOM"
--   Celeb.grant(player, starId, opts)        -- the session's card (interfaces 9)
--   Celeb.hold(player, starId | nil)         -- a card in the hand, or put away (interfaces 10)
--   Celeb.interact(player, starId, action)  -- a star prompt's press (52; CelebPrompts makes the prompts)
--   Celeb.visiting()                         -- the STAFF chips' keys of the acts in (CelebPass publishes them)
--   Celeb.active(), and for the house: waiting, entered, gone, follow, stands, leftLift, fansDue; Celeb.step (the
--   CelebPass script's pass)
-- (CelebRuntime's header has each.)
--
-- Adapters (builder2's, 6b2 interfaces 5 and 6), each a no-op where its owner is absent:
--   toast: ServerScriptService.<Kit.Celeb.Food.folder>.<toast>'s start(origin, members, opts), found on each call;
--          nil where it is absent or fails (the visits then play the toast themselves)
--   held:  a card in the hand: the character's held-item attributes (Kit.Celeb.Held: HeldItem the star id, HeldKind
--          Card) and the card (CelebCard.model) welded to the right hand as the Model "Held". Whatever the hand held
--          first goes: a glass, bottle or food through builder2's Eat.drop (it goes back where it came from; Kit.Celeb
--          .Food.eat), any other held model dropped, a card before it replaced. The card goes when the hand's
--          HeldKind stops being Card (something else took the hand). A put-away clears only a held card
--   prompts: CelebPrompts on the stars' roots, their presses to Celeb.interact
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local CelebRules = require(script.Parent:WaitForChild("CelebRules"))
local CelebLookData = require(script.Parent:WaitForChild("CelebLookData"))
local CelebRuntime = require(script.Parent:WaitForChild("CelebRuntime"))
local CelebCard = require(script.Parent:WaitForChild("CelebCard"))
local CelebPrompts = require(script.Parent:WaitForChild("CelebPrompts"))

local C = Kit.Celeb

local folder = ServerStorage:FindFirstChild(C.Folder)
if not folder then
	folder = Instance.new("Folder")
	folder.Name = C.Folder
	folder.Parent = ServerStorage
end

local function event(name: string): BindableEvent
	local e = folder:FindFirstChild(name)
	if not (e and e:IsA("BindableEvent")) then
		e = Instance.new("BindableEvent")
		e.Name = name
		e.Parent = folder
	end
	return e :: BindableEvent
end

-- one of builder2's modules (Kit.Celeb.Food), found on each call; nil where it is absent
local function foodModule(name: string): ModuleScript?
	local food = ServerScriptService:FindFirstChild(C.Food.folder)
	local module = food and food:FindFirstChild(name)
	return if module and module:IsA("ModuleScript") then module else nil
end

local function toast(origin, members, opts)
	local module = foodModule(C.Food.toast)
	if not module then
		return nil
	end
	local ok, res = pcall(function()
		return require(module).start(origin, members, opts)
	end)
	if not ok then
		warn("Celeb: the toast: " .. tostring(res))
		return nil
	end
	return res
end

local H = C.Held

-- the hand empty: a held glass, bottle or food goes back through builder2's Eat; then any held model goes and the
-- attributes clear
local function empty(character: Model)
	local kind = character:GetAttribute(H.kind)
	if kind ~= nil and kind ~= H.card then
		local eat = foodModule(C.Food.eat)
		if eat then
			local ok, err = pcall(function()
				require(eat).drop(character)
			end)
			if not ok then
				warn("Celeb: Eat.drop: " .. tostring(err))
			end
		end
	end
	local old = character:FindFirstChild(H.model)
	if old then
		old:Destroy()
	end
	character:SetAttribute(H.item, nil)
	character:SetAttribute(H.kind, nil)
end

-- the card welded to the character's right hand, its top edge in the fingers (Kit.Celeb.Card.grip); false with no hand
local function attach(character: Model, card: Model): boolean
	local G = C.Card.grip
	local hand = character:FindFirstChild(G.part) or character:FindFirstChild(G.r6)
	local part = card.PrimaryPart
	if not (hand and hand:IsA("BasePart") and part) then
		return false
	end
	local grip = hand:FindFirstChild(G.attachment)
	local base = if grip and grip:IsA("Attachment") then grip.WorldCFrame else hand.CFrame
	part.CFrame = base * CFrame.new(0, -part.Size.Y * G.down, -G.out)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = hand, part
	weld.Parent = part
	card.Name = H.model
	card.Parent = character
	return true
end

local held = {
	put = function(character, item, kind)
		empty(character)
		local card = CelebCard.model(item, C)
		if not attach(character, card) then
			card:Destroy()
			return
		end
		character:SetAttribute(H.item, item)
		character:SetAttribute(H.kind, kind)
		-- something else took the hand (its HeldKind is no longer Card): the card goes
		local watch = character:GetAttributeChangedSignal(H.kind):Connect(function()
			if character:GetAttribute(H.kind) ~= H.card then
				card:Destroy()
			end
		end)
		card.Destroying:Once(function()
			watch:Disconnect()
		end)
	end,
	clear = function(character, kind)
		if character:GetAttribute(H.kind) == kind then
			empty(character)
		end
	end,
}

-- the star prompts' presses go to the runtime made below
local Celeb
local prompts = CelebPrompts.new(C, function(player, starId, action)
	Celeb.interact(player, starId, action)
end)

local random = Random.new()
Celeb = CelebRuntime.new({
	cfg = C,
	rules = CelebRules,
	looks = CelebLookData,
	partyMax = Kit.Npc.PartyMax,
	rng = random,
	seed = random:NextInteger(1, CelebRules.SEED_MAX), -- one per server: each server's nights differ
	events = { CardGranted = event(C.CardGranted), ToastedWith = event(C.ToastedWith) },
	toast = toast,
	held = held,
	prompts = prompts,
})

return Celeb
