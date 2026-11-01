-- The celebrity visits' one runtime on the server (phase 6b2; ModuleScript ServerScriptService.DalbitCeleb.Celeb):
-- CelebRuntime built with the place's events and adapters, shared by everything that requires it (the Celeb script's
-- scheduler, the house's Life script, stage b3's STAFF row and prompts, 6c's album). Values from Kit.Celeb.
--
-- ServerStorage.<Kit.Celeb.Folder> (made when missing, its events kept when there, so a listener stays connected)
-- holds the BindableEvents CardGranted (player, starId) and ToastedWith (player, starId) (6b2 interfaces 9, 11).
--
--   Celeb.visit(key) / Celeb.sendHome(key)   -- the STAFF VISIT row (70): a star's id, a group's key or Kit.Celeb.Random;
--                                            -- visit returns (ok, reason), reason a CelebRules.REASON
--   Celeb.grant(player, starId, opts)        -- the session's card (interfaces 9)
--   Celeb.hold(player, starId | nil)         -- a card in the hand, or put away (interfaces 10)
--   Celeb.interact(player, starId, action)  -- a star prompt's press (52; CelebPrompts makes the prompts)
--   Celeb.visiting()                         -- the STAFF chips' keys of the acts in (CelebPass publishes them)
--   Celeb.waitingKeys()                      -- the STAFF chips' keys of the visits waiting for a table (CelebPass
--                                            -- publishes them)
--   Celeb.active(), and for the house: waiting, entered, gone, follow, stands, leftLift, fansDue; Celeb.step (the
--   CelebPass script's pass)
-- (CelebRuntime's header has each.)
--
-- Adapters (builder2's, 6b2 interfaces 5 and 6), each a no-op where its owner is absent:
--   toast: ServerScriptService.<Kit.Celeb.Food.folder>.<toast>'s start(origin, members, opts), found on each call;
--          nil where it is absent or fails (the visits then play the toast themselves)
--   held:  a card in the hand (CelebHeld): the character's held-item attributes (Kit.Celeb.Held: HeldItem the star
--          id, HeldKind Card) and the card (CelebCard.model) welded to the right hand as the Model "Held", known by
--          its own reference (Eat's held model has that name too). Whatever the hand held first goes: a glass, bottle
--          or food through builder2's Eat.drop (it goes back where it came from; Kit.Celeb.Food.eat), a card before it
--          replaced. The card goes when the hand's HeldKind stops being Card (something else took the hand). A put-away
--          clears only a held card
--   prompts: CelebPrompts on the stars' roots, their presses to Celeb.interact
--   kitchen: the chef at the pass (74; 6b2 interfaces 13): builder2's FoodBus, Kitchen and Service under
--          ServerScriptService.<Kit.Celeb.Kitchen.modules.folder>, found on each call; claim(key, taker, now) is
--          Kitchen.claimPlate on FoodBus.kitchen (the live Kitchen), its claim's finish Service.finish(k.q, ticket.job)
--          and unclaim Kitchen.unclaim(k, ticket), each skipped once FoodBus.kitchen is another (a new Building
--          dropped the ticket); nil where any of them is absent or fails, so the chef finds no plate and nods
--   guestSet: the club's guest set (56, 72; 6b2 interfaces 15), ServerScriptService.DalbitClub.GuestSet's start, stop
--          and showing, found on each call; nil where it is absent or fails (showing nil: no club to lend a body to)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local CelebRules = require(script.Parent:WaitForChild("CelebRules"))
local CelebLookData = require(script.Parent:WaitForChild("CelebLookData"))
local CelebRuntime = require(script.Parent:WaitForChild("CelebRuntime"))
local CelebCard = require(script.Parent:WaitForChild("CelebCard"))
local CelebPrompts = require(script.Parent:WaitForChild("CelebPrompts"))
local CelebHeld = require(script.Parent:WaitForChild("CelebHeld"))
local ClubNames = require(ReplicatedStorage.DalbitClub.ClubNames)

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

-- builder2's Eat.drop: a held glass, bottle or food back where it came from; a no-op where Eat is absent
local function eatDrop(character: Model)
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

-- the card welded to the character's right hand, pinched at the fingers and hanging in front of the hand, clear of the
-- arm (Kit.Celeb.Card.grip, CelebCard.grip with the hand's depth); false with no hand
local function attach(character: Model, card: Model): boolean
	local G = C.Card.grip
	local hand = character:FindFirstChild(G.part) or character:FindFirstChild(G.r6)
	local part = card.PrimaryPart
	if not (hand and hand:IsA("BasePart") and part) then
		return false
	end
	-- the fingers' point from the grip attachment, the turn from the hand (the attachment's is a tool's)
	local grip = hand:FindFirstChild(G.attachment)
	local at = if grip and grip:IsA("Attachment") then grip.WorldPosition
		else (hand.CFrame * CFrame.new(0, -hand.Size.Y / 2, 0)).Position
	local g = CelebCard.grip(C, hand.Size.Z)
	part.CFrame = CFrame.new(at) * hand.CFrame.Rotation * CFrame.new(0, 0, -g.out) * CFrame.Angles(g.tilt, 0, 0)
		* CFrame.new(0, -g.down, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = hand, part
	weld.Parent = part
	card.Name = H.model
	card.Parent = character
	return true
end

local held = CelebHeld.new(C, {
	card = function(item)
		return CelebCard.model(item, C)
	end,
	attach = attach,
	drop = eatDrop,
})

-- builder2's kitchen modules (Kit.Celeb.Kitchen.modules), found on each call; nil where one is absent
local KM = C.Kitchen.modules
local function npcModule(name: string): ModuleScript?
	local folder = ServerScriptService:FindFirstChild(KM.folder)
	local module = folder and folder:FindFirstChild(name)
	return if module and module:IsA("ModuleScript") then module else nil
end

-- f in a pcall, warned on failure
local function guarded(what: string, f: () -> ())
	local ok, err = pcall(f)
	if not ok then
		warn("Celeb: " .. what .. ": " .. tostring(err))
	end
end

local kitchen = {
	claim = function(key, taker, now)
		local busM, kitchenM, serviceM = npcModule(KM.bus), npcModule(KM.kitchen), npcModule(KM.service)
		if not (busM and kitchenM and serviceM) then
			return nil
		end
		local ok, res = pcall(function()
			local Bus, Kitchen, Service = require(busM), require(kitchenM), require(serviceM)
			local k = Bus.kitchen
			if not (k and Kitchen.claimPlate) then
				return nil
			end
			local t = Kitchen.claimPlate(k, key, taker, now)
			if not t then
				return nil
			end
			return {
				seconds = t.plateTime,
				finish = function()
					guarded("Service.finish", function()
						if Bus.kitchen == k and t.job then
							Service.finish(k.q, t.job)
						end
					end)
				end,
				unclaim = function()
					guarded("Kitchen.unclaim", function()
						if Bus.kitchen == k then
							Kitchen.unclaim(k, t)
						end
					end)
				end,
			}
		end)
		if not ok then
			warn("Celeb: Kitchen.claimPlate: " .. tostring(res))
			return nil
		end
		return res
	end,
}

-- the club's GuestSet (ClubLife's), found on each call
local function clubGuest(name: string)
	return function(...)
		local club = ServerScriptService:FindFirstChild(ClubNames.Inst.DalbitClub)
		local module = club and club:FindFirstChild("GuestSet")
		if not module then
			return nil
		end
		local ok, res = pcall(function(...)
			return require(module)[name](...)
		end, ...)
		if not ok then
			warn("Celeb: the guest set: " .. tostring(res))
			return nil
		end
		return res
	end
end
local guestSet = { start = clubGuest("start"), stop = clubGuest("stop"), showing = clubGuest("showing") }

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
	kitchen = kitchen,
	guestSet = guestSet,
})

return Celeb
