-- The player's profile on this client (phase 6c1; docs/detail-notes/6c-design.md decisions 25 and 26): the one
-- listener of the profile server's State (ReplicatedStorage.<Folder>.<State>, Kit.Profile.Client's names as
-- Kit.MoonPanel copies them), decoded once by MoonRules.state, for every client that shows what the player may use:
-- MoonHud (the MOON panel), DanceHud (the shop's dances) and EmoteWheel (its MOON page). The profile's other
-- parts (Config's catalogue and star roster, Toast, Request) are the MOON panel's alone, and MoonHud reads them itself.
-- Nothing here waits on the profile server: until a State arrives view() is nil, so every shop item reads as not usable
-- and the free dances and emotes play as ever.
--   ProfileState.view() -> MoonRules.View?    the latest State, decoded; nil until one arrives
--   ProfileState.owns(id, sold) -> boolean    MoonRules.usable on it: owned, or sold to STAFF
--   ProfileState.playable(slice) -> boolean   MoonRules.playable on it: a free slice, or a usable shop one
--   ProfileState.price(n) -> string           a price's words as the SHOP's chips show it ("MOON 300", MoonRules.price)
--   ProfileState.changed                      a signal fired after each State
--   ProfileState.openShop(item?)              asks the MOON panel to open on its SHOP tab (Kit.MoonPanel.ShopTab) at
--                                             that item; MoonHud answers on shopAsked and opens through its
--                                             EdgeSlot.panel, so whichever edge panel is open closes
--   ProfileState.shopAsked                    a signal: (item?) for each openShop
-- ModuleScript at ReplicatedStorage.DalbitPlayer.ProfileState. Mirror of studio/player/client/ProfileState.luau in the
-- project folder.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the names it finds beside it: Moon.server's Configuration (Kit.MoonPanel, published) and the rules module
local NAMES = table.freeze({ Config = "Moon", Rules = "MoonRules" })

local folder = script.Parent
local config = folder:WaitForChild(NAMES.Config)
local MoonRules = require(folder:WaitForChild(NAMES.Rules))

local function cfg(name: string): any
	return config:GetAttribute(name)
end
-- Kit.MoonPanel read by name (MoonRules.price's format and separator)
local V = setmetatable({}, {
	__index = function(_, name)
		return cfg(name)
	end,
})

local ProfileState = {}

local view = nil -- a MoonRules.View once a State arrives
local changedEvent = Instance.new("BindableEvent")
local shopEvent = Instance.new("BindableEvent")
ProfileState.changed = changedEvent.Event
ProfileState.shopAsked = shopEvent.Event

function ProfileState.view()
	return view
end

function ProfileState.owns(id: string, sold: boolean): boolean
	return MoonRules.usable(view, id, sold)
end

function ProfileState.playable(slice: { item: string?, price: number? }): boolean
	return MoonRules.playable(view, slice)
end

function ProfileState.price(n: number): string
	return MoonRules.price(n, V)
end

function ProfileState.openShop(item: string?)
	shopEvent:Fire(item)
end

-- ---------------------------------------------------------------- State, once
local function onState(json: any)
	if type(json) ~= "string" then
		return
	end
	local ok, raw = pcall(HttpService.JSONDecode, HttpService, json)
	local v = if ok then MoonRules.state(raw) else nil
	if v ~= nil then
		view = v
		changedEvent:Fire()
	end
end

local attached = false
local function attach(profile: Instance)
	if attached then
		return
	end
	attached = true
	local function child(c: Instance)
		if c.Name == cfg("State") and c:IsA("RemoteEvent") then
			c.OnClientEvent:Connect(onState)
		end
	end
	profile.ChildAdded:Connect(child)
	for _, c in profile:GetChildren() do
		child(c)
	end
end
local profile = ReplicatedStorage:FindFirstChild(cfg("Folder"))
if profile ~= nil then
	attach(profile)
end
ReplicatedStorage.ChildAdded:Connect(function(c)
	if c.Name == cfg("Folder") then
		attach(c)
	end
end)

return ProfileState
