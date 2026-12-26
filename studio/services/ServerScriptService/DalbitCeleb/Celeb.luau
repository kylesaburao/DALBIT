--!strict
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
--          id, HeldKind Card) and the card (CelebCard.model) welded to the right hand where CelebGrip puts it (held out
--          in front of the hand, clear of the hand and forearm, in the hold pose Kit.Celeb.Card.hold when its
--          animation is uploaded, which the holder's client plays: CardHold) as the Model "Held", known by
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
--   guestSet: the club's guest set (56, 72; 6b2 interfaces 15), ServerScriptService.DalbitClub.GuestSet's start, stop,
--          revoke and showing, found on each call; nil where it is absent or fails (showing nil: no club to lend a body to)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage.DalbitBuild.Kit)
local CelebRules = require("./CelebRules")
local CelebLookData = require("./CelebLookData")
local CelebRuntime = require("./CelebRuntime")
local CelebCard = require("./CelebCard")
local CelebGrip = require("./CelebGrip")
local CelebPrompts = require("./CelebPrompts")
local CelebHeld = require("./CelebHeld")
local ClubNames = require(ReplicatedStorage.DalbitClub.ClubNames)

local C = Kit.Celeb

-- the club's module that lends a star's body to its guest set (ServerScriptService.<ClubNames.Inst.DalbitClub>)
local GUEST_SET = "GuestSet"

-- the other owners' modules, as far as the visits use them (each found on each call)
type ToastModule = { start: (origin: unknown, members: unknown, opts: unknown) -> unknown }
type EatModule = { drop: (character: Model) -> () }
type KitchenState = { q: unknown }
type Ticket = { plateTime: number, job: unknown }
type BusModule = { kitchen: KitchenState? }
type KitchenModule = {
	claimPlate: ((k: KitchenState, key: unknown, taker: unknown, now: unknown) -> Ticket?)?,
	unclaim: (k: KitchenState, ticket: Ticket) -> (),
}
type ServiceModule = { finish: (q: unknown, job: unknown) -> () }
type GuestSetModule = { [string]: (...unknown) -> unknown }
type Claim = { seconds: number, finish: () -> (), unclaim: () -> () }

local folder = ServerStorage:FindFirstChild(C.Folder)
if folder == nil then
	local made = Instance.new("Folder")
	made.Name = C.Folder
	made.Parent = ServerStorage
	folder = made
end
local events: Instance = folder

local function event(name: string): BindableEvent
	local e = events:FindFirstChild(name)
	if e ~= nil and e:IsA("BindableEvent") then
		return e
	end
	local made = Instance.new("BindableEvent")
	made.Name = name
	made.Parent = events
	return made
end

-- one of builder2's modules (Kit.Celeb.Food), found on each call; nil where it is absent
local function foodModule(name: string): ModuleScript?
	local food = ServerScriptService:FindFirstChild(C.Food.folder)
	local module = if food ~= nil then food:FindFirstChild(name) else nil
	return if module ~= nil and module:IsA("ModuleScript") then module else nil
end

local function toast(origin: unknown, members: unknown, opts: unknown): unknown
	local module = foodModule(C.Food.toast)
	if module == nil then
		return nil
	end
	local ok, res = pcall(function()
		return (require(module) :: ToastModule).start(origin, members, opts)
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
	if eat ~= nil then
		local ok, err = pcall(function()
			(require(eat) :: EatModule).drop(character)
		end)
		if not ok then
			warn("Celeb: Eat.drop: " .. tostring(err))
		end
	end
end

local function vec(v: Vector3): CelebGrip.Vec
	return { v.X, v.Y, v.Z }
end

-- the card welded to the character's right hand where CelebGrip puts it: hanging from the fingers, its front ahead,
-- clear of the hand and the forearm, turned for the hold pose (Kit.Celeb.Card.hold) on an R15 hand once the hold's
-- animation is uploaded (the holder's client plays it), else for the arm hanging; false with no hand
local function attach(character: Model, card: Model): boolean
	local G = C.Card.grip
	local r15 = character:FindFirstChild(G.part)
	local hand = if r15 ~= nil then r15 else character:FindFirstChild(G.r6)
	local part = card.PrimaryPart
	if hand == nil or not hand:IsA("BasePart") or part == nil then
		warn("Celeb: " .. character.Name .. " has no right hand to hold the card")
		return false
	end
	local grip = hand:FindFirstChild(G.attachment)
	local lower = if r15 ~= nil then character:FindFirstChild(G.lower) else nil
	local forearm = if lower ~= nil and lower:IsA("BasePart") then lower else nil
	local f = CelebGrip.frame(C, {
		hand = vec(hand.Size),
		forearm = if forearm ~= nil then vec(forearm.Size) else nil,
		pinch = if grip ~= nil and grip:IsA("Attachment") then vec(grip.Position) else nil,
		posed = forearm ~= nil and CelebGrip.posed(C, true),
	})
	local function v3(v: CelebGrip.Vec): Vector3
		return Vector3.new(v[1], v[2], v[3])
	end
	part.CFrame = hand.CFrame * CFrame.fromMatrix(v3(f.pos), v3(f.right), v3(f.up), v3(f.back))
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = hand, part
	weld.Parent = part
	card.Name = H.model
	card.Parent = character
	return true
end

local held = CelebHeld.new(C, {
	card = function(item: string): Model
		return CelebCard.model(item, C)
	end,
	attach = attach,
	drop = eatDrop,
})

-- builder2's kitchen modules (Kit.Celeb.Kitchen.modules), found on each call; nil where one is absent
local KM = C.Kitchen.modules
local function npcModule(name: string): ModuleScript?
	local npcs = ServerScriptService:FindFirstChild(KM.folder)
	local module = if npcs ~= nil then npcs:FindFirstChild(name) else nil
	return if module ~= nil and module:IsA("ModuleScript") then module else nil
end

-- f run, a failure warned
local function guarded(what: string, f: () -> ())
	xpcall(f, function(err: unknown)
		warn("Celeb: " .. what .. ": " .. tostring(err))
	end)
end

-- the plate claimed on the live kitchen: its seconds, its finish and its unclaim; nil with none
local function claimPlate(
	Bus: BusModule,
	Kitchen: KitchenModule,
	Service: ServiceModule,
	key: unknown,
	taker: unknown,
	now: unknown
): Claim?
	local k = Bus.kitchen
	local claim = Kitchen.claimPlate
	if k == nil or claim == nil then
		return nil
	end
	local t = claim(k, key, taker, now)
	if t == nil then
		return nil
	end
	local ticket: Ticket = t
	return {
		seconds = ticket.plateTime,
		finish = function()
			guarded("Service.finish", function()
				if Bus.kitchen == k and ticket.job ~= nil then
					Service.finish(k.q, ticket.job)
				end
			end)
		end,
		unclaim = function()
			guarded("Kitchen.unclaim", function()
				if Bus.kitchen == k then
					Kitchen.unclaim(k, ticket)
				end
			end)
		end,
	}
end

local kitchen = {
	claim = function(key: unknown, taker: unknown, now: unknown): Claim?
		local busM, kitchenM, serviceM = npcModule(KM.bus), npcModule(KM.kitchen), npcModule(KM.service)
		if busM == nil or kitchenM == nil or serviceM == nil then
			return nil
		end
		local ok, res = pcall(function(): Claim?
			local Bus = require(busM) :: BusModule
			local Kitchen = require(kitchenM) :: KitchenModule
			local Service = require(serviceM) :: ServiceModule
			return claimPlate(Bus, Kitchen, Service, key, taker, now)
		end)
		if not ok then
			warn("Celeb: Kitchen.claimPlate: " .. tostring(res))
			return nil
		end
		return res
	end,
}

-- the club's GuestSet (ClubLife's), found on each call
local function clubGuest(name: string): (...unknown) -> unknown
	return function(...: unknown): unknown
		local club = ServerScriptService:FindFirstChild(ClubNames.Inst.DalbitClub)
		local module = if club ~= nil then club:FindFirstChild(GUEST_SET) else nil
		if module == nil or not module:IsA("ModuleScript") then
			return nil
		end
		local ok, res = pcall(function(...: unknown): unknown
			return (require(module) :: GuestSetModule)[name](...)
		end, ...)
		if not ok then
			warn("Celeb: the guest set: " .. tostring(res))
			return nil
		end
		return res
	end
end
local guestSet = {
	start = clubGuest("start"),
	stop = clubGuest("stop"),
	revoke = clubGuest("revoke"),
	showing = clubGuest("showing"),
}

-- the star prompts' presses go to the runtime made below (its interact, set once it is made)
type Interact = (player: Player, starId: string, action: string) -> unknown
local interact: Interact? = nil
local prompts = CelebPrompts.new(C, function(player: Player, starId: string, action: string)
	if interact == nil then
		warn("Celeb: a star prompt's " .. action .. " on " .. starId .. " came before the runtime was made")
		return
	end
	interact(player, starId, action)
end)

local random = Random.new()
local Celeb = CelebRuntime.new({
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
	warn = warn,
})
interact = Celeb.interact

return Celeb
