--!strict
-- The player's profile on this client (phase 6c1; docs/detail-notes/6c-design.md decisions 25 and 26): the one
-- listener of the profile server's State (ReplicatedStorage.<Folder>.<State>, Kit.Profile.Client's names as
-- Kit.MoonPanel copies them), decoded once by MoonRules.state, for every client that shows what the player may use:
-- MoonHud (the MOON panel), DanceHud (the shop's dances), EmoteWheel (its MOON page) and DjLine (the MOON balance on
-- UNLOCK's confirm). The profile's other
-- parts (Config's catalogue and star roster, Toast, Request) are the MOON panel's alone, and MoonHud reads them itself.
-- Nothing here waits on the profile server: until a State arrives view() is nil, so every shop item reads as not usable
-- and the free dances and emotes play as ever. In Studio alone, the LocalPlayer attribute
-- Kit.MoonPanel.BalanceFixtureAttribute (a whole MOON count) stands for the view's balance (MoonRules.fixtureBalance;
-- brief 61 item 172.1), applied to each State and again whenever it changes; it writes nothing and the server's balance
-- is untouched. Outside Studio the attribute is never read.
--   ProfileState.view() -> MoonRules.View?    the latest State, decoded; nil until one arrives
--   ProfileState.owns(id, sold) -> boolean    MoonRules.usable on it: owned, or sold to STAFF
--   ProfileState.playable(slice) -> boolean   MoonRules.playable on it: a free slice, or a usable shop one
--   ProfileState.price(n) -> string           a price as the SHOP's chips show it: a MOON amount (MoonRules.price;
--                                             Amount draws it)
--   ProfileState.canBuy() -> boolean          the player's policy lets them buy with Robux (State's canBuy); true until a
--                                             State says otherwise, as the store's unknown policy buys
--   ProfileState.changed                      a signal fired after each State
--   ProfileState.openShop(item?)              asks the MOON panel to open on its SHOP tab (Kit.MoonPanel.ShopTab) at
--                                             that item; MoonHud answers on shopAsked and opens through its
--                                             EdgeSlot.panel, so whichever edge panel is open closes
--   ProfileState.shopAsked                    a signal: (item?) for each openShop
--   ProfileState.send(action, ...)            asks the profile server for `action` (Kit.Profile.Actions) with its
--                                             arguments, for a module outside the MOON panel (photo mode's PHOTO EXTRAS
--                                             pass); MoonHud answers on requested and sends it through its one queue and
--                                             Request remote, so there is no second remote
--   ProfileState.requested                    a signal: (action, ...) for each send
-- ModuleScript at ReplicatedStorage.DalbitPlayer.ProfileState. Mirror of studio/player/client/ProfileState.luau in the
-- project folder.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local WARN = "DalbitPlayer.ProfileState: " -- this module's warnings start with its name

local PlayerNames = require("./PlayerNames")
local MoonRules = require("./MoonRules")
-- Moon.server's Configuration (Kit.MoonPanel, published)
local config = script.Parent:WaitForChild(PlayerNames.Config.Moon)

local function cfg(name: string): any
	return config:GetAttribute(name)
end
-- Kit.MoonPanel by name (MoonRules.price's format and separator): Moon.server publishes them once, before the
-- Configuration's Parent, so they are all here
local V: MoonRules.Words = config:GetAttributes()

-- a State's warning, once per reason (the server sends one each change)
local warned: { [string]: boolean } = {}
local function warnOnce(reason: string)
	if warned[reason] == nil then
		warned[reason] = true
		warn(WARN .. "a State dropped: " .. reason)
	end
end

local ProfileState = {}

local view: MoonRules.View? = nil -- the latest State as the panel shows it, once one arrives
local decoded: MoonRules.View? = nil -- the latest State as the server sent it
local IS_STUDIO = RunService:IsStudio()
local FIXTURE: string = V.BalanceFixtureAttribute -- Studio's balance fixture, the LocalPlayer's attribute

-- the view with Studio's balance fixture in its balance (MoonRules.fixtureBalance; outside Studio, `v` itself)
local function shown(v: MoonRules.View): MoonRules.View
	if not IS_STUDIO then
		return v
	end
	local balance = MoonRules.fixtureBalance(v.balance, Players.LocalPlayer:GetAttribute(FIXTURE), IS_STUDIO)
	if balance == v.balance then
		return v
	end
	local fixed = table.clone(v)
	fixed.balance = balance
	return fixed
end
local changedEvent = Instance.new("BindableEvent")
local shopEvent = Instance.new("BindableEvent")
local requestEvent = Instance.new("BindableEvent")
ProfileState.changed = changedEvent.Event
ProfileState.shopAsked = shopEvent.Event
ProfileState.requested = requestEvent.Event

function ProfileState.view(): MoonRules.View?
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

function ProfileState.canBuy(): boolean
	return view == nil or view.canBuy
end

function ProfileState.openShop(item: string?)
	shopEvent:Fire(item)
end

function ProfileState.send(action: string, ...: any)
	requestEvent:Fire(action, ...)
end

-- ---------------------------------------------------------------- State, once
local function onState(json: any)
	if type(json) ~= "string" then
		warnOnce("not a JSON string")
		return
	end
	local ok, raw = pcall(HttpService.JSONDecode, HttpService, json)
	if not ok then
		warnOnce("its JSON does not decode")
		return
	end
	local v = MoonRules.state(raw)
	if v == nil then
		warnOnce("not a State MoonRules reads")
		return
	end
	decoded = v
	view = shown(v)
	changedEvent:Fire()
end

-- Studio's balance fixture changing: the latest State shown again with it (never connected outside Studio)
if IS_STUDIO then
	Players.LocalPlayer:GetAttributeChangedSignal(FIXTURE):Connect(function()
		local v = decoded
		if v ~= nil then
			view = shown(v)
			changedEvent:Fire()
		end
	end)
end

-- The profile server's folder, once: its State remote's connection ends with the remote, and the folder's ChildAdded
-- is module-lifetime (the folder lives for the session). The wait for the folder ends when it arrives.
local attached = false
local folderWatch: RBXScriptConnection? = nil
local function attach(profile: Instance)
	if attached then
		return
	end
	attached = true
	if folderWatch ~= nil then
		folderWatch:Disconnect()
		folderWatch = nil
	end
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
else
	folderWatch = ReplicatedStorage.ChildAdded:Connect(function(c: Instance)
		if c.Name == cfg("Folder") then
			attach(c)
		end
	end)
end

return ProfileState
