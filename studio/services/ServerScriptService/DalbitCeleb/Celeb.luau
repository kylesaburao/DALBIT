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
--   Celeb.active(), and for the house: waiting, entered, gone, follow, stands; Celeb.step (the Celeb script's pass)
-- (CelebRuntime's header has each.)
--
-- Adapters (builder2's, 6b2 interfaces 5 and 6), each a no-op where its owner is absent:
--   toast: ServerScriptService.<Kit.Celeb.Food.folder>.<toast>'s start(origin, members, opts), found on each call;
--          nil where it is absent or fails (the visits then play the toast themselves)
--   held:  the character's held-item attributes (Kit.Celeb.Held: HeldItem, HeldKind); the card's model in the hand
--          ("Held") is stage b3's, so here only the attributes are set, and a put-away clears them only while the held
--          thing is a card
--   guestSet: the club's guest set (56, 72), ServerScriptService.DalbitClub.GuestSet's start and stop, found on each
--          call; nothing where it is absent or fails
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(ServerStorage:WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local CelebRules = require(script.Parent:WaitForChild("CelebRules"))
local CelebLookData = require(script.Parent:WaitForChild("CelebLookData"))
local CelebRuntime = require(script.Parent:WaitForChild("CelebRuntime"))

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

local function toast(origin, members, opts)
	local food = ServerScriptService:FindFirstChild(C.Food.folder)
	local module = food and food:FindFirstChild(C.Food.toast)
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
local held = {
	put = function(character, item, kind)
		character:SetAttribute(H.item, item)
		character:SetAttribute(H.kind, kind)
	end,
	clear = function(character, kind)
		if character:GetAttribute(H.kind) == kind then
			character:SetAttribute(H.item, nil)
			character:SetAttribute(H.kind, nil)
		end
	end,
}

-- the club's GuestSet (ClubLife's), found on each call
local function clubGuest(name: string)
	return function(...)
		local club = ServerScriptService:FindFirstChild("DalbitClub")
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
local guestSet = { start = clubGuest("start"), stop = clubGuest("stop") }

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
	guestSet = guestSet,
})

return Celeb
