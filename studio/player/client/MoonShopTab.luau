--!strict
-- The MOON panel's SHOP tab (README section 30): the priced items by slot (MoonRules.shop), each its name and its price
-- chip (OWNED once owned; Disabled when owned or unaffordable). A tapped item shows BUY and GIFT (each Disabled when it
-- can't be done), and for STAFF (State's staff: every sold item usable without buying) EQUIP, lit while worn; GIFT
-- opens a picker of the other players in this server (MoonRules.giftTargets; each its DisplayName in its own case,
-- HudText.Keep.Typed), a tap on one sending the gift. The row of the item a shop request asked for (state.scrollItem)
-- is recorded in state.scrollRow for MoonScroll. Until the catalogue and the chips' widths are here it shows
-- PROFILE UNAVAILABLE, Disabled.
--   MoonShopTab.render(b, draw)   tab box b drawn from draw.state (b already cleared)
-- The requests are the profile server's actions, sent through draw.send: "Buy" (item), "Gift" (item, user id) and
-- "Equip" (slot, item or nil to take it off).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonShopTab. Mirror of studio/player/client/MoonShopTab.luau in the
-- project folder.
local Players = game:GetService("Players")

local HudText = require("./HudText")
local MoonHudState = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")

type Draw = MoonLook.Draw

local MoonShopTab = {}

local LEFT = Enum.TextXAlignment.Left

-- the gift picker under the tapped item: the other players, each a chip sending the gift
local function giftPicker(b: Frame, sec: Frame, r: MoonRules.ShopItem, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	look.note(sec, "Secondary", V.GiftHeading)
	local people = {}
	for _, p in Players:GetPlayers() do
		table.insert(people, { id = p.UserId, name = p.DisplayName })
	end
	local targets = MoonRules.giftTargets(people, Players.LocalPlayer.UserId)
	if #targets == 0 then
		look.note(sec, "Disabled", V.NoPlayers)
	end
	for _, p in targets do
		local c, ring = look.chip(nil, p.name, 0, HudText.Keep.Typed) -- a DisplayName, as its player typed it
		c.Size = UDim2.new(1, 0, 0, look.chipH)
		look.chipState(c, ring, "Rest")
		look.place(c, sec)
		look.connect(
			b,
			c.Activated:Connect(function()
				draw.send("Gift", r.item, p.id)
				state.giftFor = nil
				draw.render()
			end)
		)
	end
end

-- the tapped item's BUY and GIFT (and EQUIP for STAFF, lit while worn), and the gift picker while open
local function actions(b: Frame, sec: Frame, r: MoonRules.ShopItem, actionW: number, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local gap = look.rowGap
	local act = look.row(sec, look.chipH)
	if r.equip then
		local equip = look.rightChip(act, V.Equip, actionW, if r.worn then "Lit" else "Rest", 2 * (actionW + gap))
		look.connect(
			b,
			equip.Activated:Connect(function()
				draw.send("Equip", r.slot, if r.worn then nil else r.item)
			end)
		)
	end
	local buy = look.rightChip(act, V.Buy, actionW, if r.buy then "Rest" else "Disabled", actionW + gap)
	look.connect(
		b,
		buy.Activated:Connect(function()
			if r.buy then
				draw.send("Buy", r.item)
			end
		end)
	)
	local giftState = if not r.gift then "Disabled" elseif state.giftFor == r.item then "Lit" else "Rest"
	local gift = look.rightChip(act, V.Gift, actionW, giftState)
	look.connect(
		b,
		gift.Activated:Connect(function()
			if r.gift then
				MoonHudState.toggleGift(state, r.item)
				draw.render()
			end
		end)
	)
	if state.giftFor == r.item then
		giftPicker(b, sec, r, draw)
	end
end

-- an item's row: its name and its price chip, a tap on either tapping it
local function itemRow(b: Frame, sec: Frame, r: MoonRules.ShopItem, priceW: number, draw: Draw): boolean
	local look, state = draw.look, draw.state
	local picked = state.pickedItem == r.item
	local function pick()
		MoonHudState.pickItem(state, r.item)
		draw.render()
	end
	local f = look.row(sec, look.chipH)
	if picked and state.scrollItem == r.item then
		state.scrollRow = f
	end
	local name = HudText.new("TextButton", f, {
		text = r.name,
		size = "Label",
		role = if picked then "Primary" elseif r.gift then "Secondary" else "Disabled",
	}) :: TextButton
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, -(priceW + look.rowGap), 1, 0)
	name.TextXAlignment = LEFT
	look.connect(b, name.Activated:Connect(pick))
	local chipState = if not r.buy then "Disabled" elseif picked then "Lit" else "Rest"
	look.connect(b, look.rightChip(f, r.chip, priceW, chipState).Activated:Connect(pick))
	return picked
end

function MoonShopTab.render(b: Frame, draw: Draw)
	local look, state, V = draw.look, draw.state, draw.V
	local catalogue, view, priceW, actionW = state.catalogue, state.view, state.priceW, state.actionW
	if catalogue == nil or view == nil or priceW == nil or actionW == nil then
		look.note(b, "Disabled", V.Unavailable)
		return
	end
	local nextSection = look.sections(b)
	local sec: Frame? = nil
	for _, row in MoonRules.shop(catalogue, view, V) do
		local heading = (row :: MoonRules.Heading).heading
		if heading ~= nil then
			sec = nextSection()
			look.note(sec :: Frame, "Primary", heading)
			continue
		end
		local into = if sec ~= nil then sec else nextSection() -- MoonRules.shop heads every slot, so sec is there
		sec = into
		local r = row :: MoonRules.ShopItem
		if itemRow(b, into, r, priceW, draw) then
			actions(b, into, r, actionW, draw)
		end
	end
end

return table.freeze(MoonShopTab)
