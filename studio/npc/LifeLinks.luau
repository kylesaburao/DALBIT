--!strict
-- The other systems the house life finds on first use (6b3-L, the Life split), each nil or empty where it is absent so
-- the house runs on without it. The caches are LifeState's (eventLooks, clubberLooks, clubberBuild, nightCount,
-- nightCountLooked, celebLooked, celebModule, liftModule, menuItems).
--
--   LifeLinks.eventLookList()   -- the event dancers' looks (ServerScriptService.DalbitClub.EventLooks' LOOKS); {} where
--                               -- absent, and its dancers are then built plain
--   LifeLinks.clubberLookList() -- the experienced clubbers' looks the house's clubber guests wear: the guests' part of
--                               -- ServerScriptService.DalbitClub.ClubberLookData's (Clubbers.partition, past the
--                               -- Kit.Npc.ClubberDancerLooks ClubLife's clubber dancers wear), built by its ClubLooks.build
--                               -- (S.clubberBuild); {} where absent, and the guests then wear the customers' looks
--   LifeLinks.nightRule()       -- the sky's own night rule (ReplicatedStorage.DalbitSky.NightCount), or nil: never night
--   LifeLinks.nightLeft()       -- the seconds left of the sky's night now (Clubbers.nightLeft, by
--                               -- ReplicatedStorage.SkySync's clock attributes); nil by day, or with no sky running
--   LifeLinks.clubberStay(p, now) -- a clubber party in the club stays through the night: its stay's deadline at least
--                               -- the night's end (Clubbers.stay)
--   LifeLinks.celeb()           -- the celebrity visits' runtime (ServerScriptService.DalbitCeleb.Celeb), or nil: then no
--                               -- visit comes in
--   LifeLinks.streetGuests()    -- the street's hand-off (ServerScriptService.<Kit.Npc.StreetScripts>.StreetGuests), or nil
--   LifeLinks.eatDrop(m)        -- a diner's held glass or food goes back to the table
--                               -- (ServerScriptService.DalbitFood.Eat.drop, where it runs)
--   LifeLinks.menuItem(key)     -- the menu's item of that key (ReplicatedStorage.DalbitFood.MenuData's items), or nil:
--                               -- where the menu is absent (warned about once) a delivery's line names the kitchen's
--                               -- classes
--   LifeLinks.liftCar()         -- the working service lift (ServerScriptService.DalbitLifts.ServiceLift), or nil: its car
--                               -- takes a loaded tray and reports it arrived (its Arrived, a signal or a BindableEvent,
--                               -- calls Kitchen.arrive); until then Kitchen's ride timer stands in
-- Kit values: Kit.Npc (ClubberDancerLooks, StreetScripts), Kit.Atmosphere.
-- Mirror of studio/npc/LifeLinks.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local DalbitNpcs = script.Parent
local D = require(DalbitNpcs.LifeDeps) :: any
local S = require(DalbitNpcs.LifeState) :: any
local N = require(DalbitNpcs.LifeNames) :: any

local Kit, Clubbers, Kitchen = D.Kit, D.Clubbers, D.Kitchen
local C = Kit.Npc

-- a party (Machine's record) and a guest: loose records many Life modules add fields to
type Party = any
type Member = any

local LifeLinks = {}

-- the event dancers' looks (ServerScriptService.DalbitClub.EventLooks), found on first use; none where it is absent,
-- and its dancers are then built plain
function LifeLinks.eventLookList(): { any }
	if S.eventLooks == nil then
		local club = ServerScriptService:FindFirstChild(N.Module.DalbitClub)
		local module = club and club:FindFirstChild(N.Module.EventLooks)
		local ok, looks = false, nil
		if module then
			ok, looks = pcall(require, module)
		end
		S.eventLooks = if ok and looks then looks.LOOKS else {}
	end
	return S.eventLooks :: { any }
end

-- the experienced clubbers' looks the house's clubber guests wear (ServerScriptService.DalbitClub.ClubberLookData,
-- built by its ClubLooks.build): the guests' part of them (Clubbers.partition, past the C.ClubberDancerLooks
-- ClubLife's clubber dancers wear), found on first use; none where they are absent, and the guests then wear the
-- customers' looks
function LifeLinks.clubberLookList(): { any }
	if S.clubberLooks == nil then
		local club = ServerScriptService:FindFirstChild(N.Module.DalbitClub)
		local data = club and club:FindFirstChild(N.Module.ClubberLookData)
		local looks = club and club:FindFirstChild(N.Module.ClubLooks)
		local ok, d, l = false, nil, nil
		if data and looks then
			ok, d = pcall(require, data)
			if ok then
				ok, l = pcall(require, looks)
			end
		end
		S.clubberLooks = {}
		if ok and d and l then
			local _, guests = Clubbers.partition(d.LOOKS, C.ClubberDancerLooks)
			S.clubberLooks = guests
		end
		S.clubberBuild = if ok and l then l.build else nil
	end
	return S.clubberLooks :: { any }
end

-- the sky's own night rule (ReplicatedStorage.DalbitSky.NightCount, b2's), found on first use; nil where it is absent,
-- and then it is never night
function LifeLinks.nightRule(): any
	if not S.nightCountLooked then
		local sky = ReplicatedStorage:FindFirstChild(N.Module.DalbitSky)
		local module = sky and sky:FindFirstChild(N.Module.NightCount)
		if module then
			S.nightCountLooked = true
			local ok, m = pcall(require, module)
			S.nightCount = if ok then m else nil
		end
	end
	return S.nightCount
end

-- the seconds left of the sky's night now (Clubbers.nightLeft, by ReplicatedStorage.SkySync's clock attributes); nil
-- by day, or with no sky running
function LifeLinks.nightLeft(): number?
	local sync = ReplicatedStorage:FindFirstChild(N.Inst.SkySync)
	if not sync then
		return nil
	end
	return Clubbers.nightLeft(LifeLinks.nightRule(), sync:GetAttributes(), workspace:GetServerTimeNow(), Kit.Atmosphere)
end

-- a clubber party in the club stays through the night: its stay's deadline at least the night's end (Clubbers.stay)
function LifeLinks.clubberStay(p: Party, now: number)
	if p.clubber and p.deadline then
		p.deadline = now + Clubbers.stay(p.deadline - now, LifeLinks.nightLeft())
	end
end

-- the celebrity visits' runtime (ServerScriptService.DalbitCeleb.Celeb), found on first use (S.celebModule, once
-- S.celebLooked); nil where it is absent, and then no visit comes in
function LifeLinks.celeb(): any
	if not S.celebLooked then
		local folder = ServerScriptService:FindFirstChild(N.Module.DalbitCeleb)
		local module = folder and folder:FindFirstChild(N.Module.Celeb)
		if module and module:IsA("ModuleScript") then
			S.celebLooked = true
			local ok, m = pcall(require, module)
			if not ok then
				warn("Life: the celebrity visits: " .. tostring(m))
			end
			S.celebModule = if ok then m else nil
		end
	end
	return S.celebModule
end

-- the street's hand-off (ServerScriptService.<Kit.Npc.StreetScripts>.StreetGuests, 5o's), or nil where the street
-- does not run
function LifeLinks.streetGuests(): any
	local folder = ServerScriptService:FindFirstChild(C.StreetScripts)
	local module = folder and folder:FindFirstChild(N.Module.StreetGuests)
	if not module then
		return nil
	end
	local ok, guests = pcall(require, module)
	return if ok then guests else nil
end

-- a diner's held glass or food goes back to the table (ServerScriptService.DalbitFood.Eat.drop, where it runs)
function LifeLinks.eatDrop(m: Member)
	local food = ServerScriptService:FindFirstChild(N.Module.DalbitFood)
	local module = food and food:FindFirstChild(N.Module.Eat)
	if module and m.npc then
		pcall(function()
			require(module).drop(m.npc.model)
		end)
	end
end

-- the menu's item of key (ReplicatedStorage.DalbitFood.MenuData's items by key), found on first use (S.menuItems,
-- false where absent)
function LifeLinks.menuItem(key: string): any
	if S.menuItems == nil then
		local food = ReplicatedStorage:FindFirstChild(N.Module.DalbitFood)
		local module = food and food:FindFirstChild(N.Module.MenuData)
		local ok, menu = false, nil
		if module then
			ok, menu = pcall(require, module)
		end
		S.menuItems = false
		if ok and type(menu) == "table" and type(menu.items) == "table" then
			local byKey = {}
			for _, item in menu.items do
				byKey[item.key] = item
			end
			S.menuItems = byKey
		else
			warn("Life: no menu (ReplicatedStorage.DalbitFood.MenuData): deliveries name kitchen classes")
		end
	end
	return if S.menuItems then S.menuItems[key] else nil
end

-- builder3's working service lift (ServerScriptService.DalbitLifts.ServiceLift), once it exists: its car takes a
-- loaded tray and reports it arrived (Kitchen.arrive); until then Kitchen's ride timer stands in
function LifeLinks.liftCar(): any
	if S.liftModule == nil then
		local lifts = ServerScriptService:FindFirstChild(N.Module.DalbitLifts)
		local m = lifts and lifts:FindFirstChild(N.Module.ServiceLift)
		local ok, lift = false, nil
		if m then
			ok, lift = pcall(require, m)
		end
		S.liftModule = if ok and lift then lift else false
		if S.liftModule then
			-- Arrived: a signal, or a BindableEvent's
			local arrived = S.liftModule.Arrived
			local kind = typeof(arrived)
			pcall(function()
				local connection: any = (if kind == "Instance" then arrived.Event else arrived):Connect(function(id)
					local n = tonumber(id)
					if n then
						Kitchen.arrive(S.kitchen, n, os.clock())
					end
				end)
				table.insert(S.connections, connection)
			end)
		end
	end
	return S.liftModule or nil
end

return LifeLinks
