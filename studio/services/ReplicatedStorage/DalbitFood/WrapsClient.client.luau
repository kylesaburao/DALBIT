--!strict
-- The wrap book on this client (brief 74 item 8): registers the MOON panel's WRAPS tab (WrapBookView, MoonTabs full sizing)
-- and keeps the book it draws from, the classic wraps this player has found. The server sends the found ids to this player
-- alone on the RemoteEvent EatDepthNames.REMOTE.WrapBook (FoodWraps: on load and on every change); until one arrives, or
-- when the remote never does, the book is empty and every card is locked. The remote is made by the server, maybe after
-- this script runs, so it is looked for now and when the Remotes folder gains a child. A message that is not a list of
-- classic ids is warned once per kind of fault and dropped; an id that is no classic is ignored.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.WrapsClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/WrapsClient.client.luau in the project folder.
local EatDepthNames = require("./EatDepthNames")
local Fusion = require("../Packages/Fusion")
local Kit = require("../DalbitShared/Kit")
local MoonLayout = require("../DalbitPlayer/MoonLayout")
local MoonNames = require("../DalbitPlayer/MoonNames")
local MoonTabs = require("../DalbitPlayer/MoonTabs")
local SayOnce = require("../DalbitShared/SayOnce")
local WrapsTab = require("./WrapBookView")

local lifetime = Fusion.scoped(Fusion) -- the book, which lasts as long as this script
local found = lifetime:Value({} :: WrapsTab.Found)
local say = SayOnce.new(warn)

local known: { [string]: boolean } = {}
for _, classic in Kit.Food.Wraps.Classics do
	known[classic.id] = true
end

local function onBook(ids: unknown)
	if type(ids) ~= "table" then
		say("shape", "WrapsClient: a " .. EatDepthNames.REMOTE.WrapBook .. " message that is not a list; dropped")
		return
	end
	local book: WrapsTab.Found = {}
	for _, id in ids :: { unknown } do
		if type(id) == "string" and known[id] == true then
			book[id] = true
		end
	end
	found:set(book)
end

local remotes = script.Parent:WaitForChild(Kit.Food.Menu.RemotesName)
local listening = false
local function listen()
	local remote = remotes:FindFirstChild(EatDepthNames.REMOTE.WrapBook)
	if listening or remote == nil then
		return
	end
	if not remote:IsA("RemoteEvent") then
		say("class", "WrapsClient: " .. EatDepthNames.REMOTE.WrapBook .. " is not a RemoteEvent")
		return
	end
	listening = true
	table.insert(lifetime, remote.OnClientEvent:Connect(onBook))
end
table.insert(lifetime, remotes.ChildAdded:Connect(listen))
listen()

local tab = WrapsTab.new(found)
MoonTabs.register(MoonNames.Tab.Wraps, tab.render, { sizing = MoonLayout.Sizing.Full })
