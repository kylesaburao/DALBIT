--!strict
-- The meal card on this client (brief 74 item 13): when a tablet's Summary and SummaryAt arrive (the server writes them at
-- a CHECK; FoodSummary), a MealCard floats over that table's grill for Kit.Food.Eat.Summary.CardSeconds from the write,
-- seen within CardDistance studs (the card's own MaxDistance). The card shows the table's totals alone: the Summary
-- attribute holds no player's MOON (decision 23), and the player's own MOON is the tablet's (TabletScreenClient). A
-- client that streams a tablet in during the card's life shows the rest of it (MealCardRules.remaining, on the server's
-- clock); a new write replaces the card; one thread fades it over the last CardFade seconds (MealCardRules.fade) and
-- removes it at its end, cancelled when the tablet goes (the ending thread clears itself, never cancelling itself). The card stands over the grill
-- Part tagged Kit.Grills.Tag with the tablet's Kit.Grills.Key, else over the tablet's Screen part (warned once); it is
-- hidden while photo mode is on (Kit.PhotoMode.Attribute). A Summary that does not decode is warned once and shows no card.
-- Script (RunContext Client) at ReplicatedStorage.DalbitFood.MealCardClient. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/MealCardClient.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local EatDepthNames = require("./EatDepthNames")
local FoodModels = require("./FoodModels")
local Fusion = require("../Packages/Fusion")
local Kit = require("../DalbitShared/Kit")
local MealCard = require("./MealCard")
local MealCardRules = require("./MealCardRules")
local MealSummaryRules = require("./MealSummaryRules")
local Scope = require("./Scope")
local TabletsWatch = require("./TabletsWatch")

local ATTR = EatDepthNames.ATTR
local SUMMARY = Kit.Food.Eat.Summary
local PLAYER_GUI = "PlayerGui"
local CODEC: MealSummaryRules.Codec = {
	encode = function(value: any): string
		return HttpService:JSONEncode(value)
	end,
	decode = function(text: string): any
		return HttpService:JSONDecode(text)
	end,
}

local player = Players.LocalPlayer
local playerGui = player:WaitForChild(PLAYER_GUI)
local warned: { [string]: boolean } = {}
local function warnOnce(key: string, why: string)
	if not warned[key] then
		warned[key] = true
		warn("MealCardClient: " .. key .. ": " .. why)
	end
end

-- whether photo mode holds the cards off, as a state the cards follow
local lifetime = Fusion.scoped(Fusion)
local hidden = lifetime:Value(player:GetAttribute(Kit.PhotoMode.Attribute) == true)
local _photo = player:GetAttributeChangedSignal(Kit.PhotoMode.Attribute):Connect(function()
	hidden:set(player:GetAttribute(Kit.PhotoMode.Attribute) == true)
end)

-- the grill Part a tablet serves, nil when it has not streamed in
local function grillOf(key: unknown): BasePart?
	for _, part in CollectionService:GetTagged(Kit.Grills.Tag) do
		if part:IsA("BasePart") and part:GetAttribute(Kit.Grills.Key) == key then
			return part
		end
	end
	return nil
end

local function onTablet(model: Instance): () -> ()
	local scope = Scope.new()
	local card: Fusion.Scope<typeof(Fusion)>? = nil
	local timer: thread? = nil

	local function clear()
		local running = timer
		timer = nil
		if running ~= nil and running ~= coroutine.running() then
			task.cancel(running)
		end
		if card ~= nil then
			Fusion.doCleanup(card)
			card = nil
		end
	end

	local function show()
		clear()
		local text, at = model:GetAttribute(ATTR.Summary), model:GetAttribute(ATTR.SummaryAt)
		if type(text) ~= "string" or type(at) ~= "number" then
			return
		end
		local remaining = MealCardRules.remaining(workspace:GetServerTimeNow(), at, SUMMARY.CardSeconds)
		if remaining <= 0 then
			return
		end
		local summary = MealSummaryRules.decode(text, CODEC)
		if summary == nil then
			warnOnce(model.Name, "its Summary attribute is not a meal summary; no card")
			return
		end
		local adornee: BasePart? = grillOf(model:GetAttribute(Kit.Grills.Key))
		if adornee == nil then
			local screen = model:FindFirstChild(FoodModels.PART.Screen)
			adornee = if screen ~= nil and screen:IsA("BasePart") then screen else nil
			warnOnce(model.Name, "its grill has not streamed in; the card floats over the tablet")
		end
		if adornee == nil then
			return
		end
		local made = Fusion.scoped(Fusion)
		card = made
		local fade = made:Value(MealCardRules.fade(remaining, SUMMARY.CardFade))
		MealCard.Card(made, { adornee = adornee, parent = playerGui, summary = summary, hidden = hidden, fade = fade })
		timer = task.spawn(function()
			while true do
				local left = MealCardRules.remaining(workspace:GetServerTimeNow(), at, SUMMARY.CardSeconds)
				fade:set(MealCardRules.fade(left, SUMMARY.CardFade))
				if left <= 0 then
					break
				end
				task.wait()
			end
			clear()
		end)
	end

	for _, name in { ATTR.Summary, ATTR.SummaryAt } do
		scope:add(model:GetAttributeChangedSignal(name):Connect(show))
	end
	task.defer(show)
	return function()
		clear()
		scope:clean()
	end
end

TabletsWatch.watch(onTablet)
