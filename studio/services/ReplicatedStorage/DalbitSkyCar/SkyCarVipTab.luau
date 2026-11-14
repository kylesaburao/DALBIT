--!strict
-- The MOON panel's VIP tab on each client (brief 69 items 1, 9, 20, 25, 26, 43, 47, 55; the accepted boards
-- docs/ui-spec/player-sky-car/Menu.dc.html, sky-car-69-boards 78423e104): a Fusion tree of the house components registered
-- with MoonTabs (the goals' own pattern), thin wiring over SkyCarVipFlow (the states) and the pilot remote's typed client.
-- The tab is one pane's content, StackWidth wide: a header row (the title SKY CAR at the left, the plate Tag at the right:
-- VIP, STAFF, or VIP ONLY for a player who may not fly) and the ActionStack of two slots, whose height is fixed so nothing
-- jumps between states: SUMMON SKY CAR PRIMARY in slot 1, in slot 2 nothing, SEND AWAY SECONDARY, GET VIP (the ROBUX
-- role, filled, with the pass's Robux price on the button) or a Notice (CAR SENT AWAY). A refusal reads in slot 1 as a
-- Notice with SUMMON as slot 2's PRIMARY. A button that has no live press looks Unavailable, as the house stacks do, and
-- one filled button stands per view (an Unavailable PRIMARY is drawn as a SECONDARY, so GET VIP is the one filled).
--   SkyCarVipTab.new(deps) -> Tab          the tab: render(body, draw) and fit(room) for MoonTabs.register
--       deps.flow       SkyCarVipFlow.Flow (the states; this tab is its one writer)
--       deps.remote     SkyCarPilotRemote.Client
--       deps.getVip     brief 61's VIP pass purchase (ProfileState.send of BuyRobux for the pass)
--       deps.now        the server's time (workspace:GetServerTimeNow)
--       deps.plate      () -> SkyCarPilotRules.Plate?: the player's plate, nil for a player who may not fly
--   tab.render(body, draw), tab.fit(room)  MoonTabs'; the stack follows the flow in place, the pane is drawn anew only
--                                          when the plate word changes
--   tab.changed()                          the flow changed (a Section, a press, the plate): the stack follows it, and a
--                                          one second tick runs while a clock or a held notice does
--   tab.destroy()                          ends every connection and timer
--   SkyCarVipTab.install(tab)              registers the tab under MoonNames.Tab.Vip with MoonTabs (Content sizing)
-- The clock: SUMMON SKY CAR's Unavailable Button carries the cooldown as its VALUE clock (HudButton's clock slot), and a
-- one second tick runs while a clock or a held notice does.
-- Test: the states are tests/skycar_vip_flow.luau's; this glue is Play's.
-- ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarVipTab. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarVipTab.luau.
local Fusion = require("../Packages/Fusion")
local HudActionStack = require("../DalbitPlayer/HudActionStack")
local HudChips = require("../DalbitPlayer/HudChips")
local HudNames = require("../DalbitPlayer/HudNames")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")
local HudType = require("../DalbitPlayer/HudType")
local HudTypes = require("../DalbitPlayer/HudTypes")
local Kit = require("../DalbitShared/Kit")
local MoonLayout = require("../DalbitPlayer/MoonLayout")
local MoonLook = require("../DalbitPlayer/MoonLook")
local MoonNames = require("../DalbitPlayer/MoonNames")
local MoonTabFit = require("../DalbitPlayer/MoonTabFit")
local MoonTabs = require("../DalbitPlayer/MoonTabs")
local SkyCarPilotRemote = require("./SkyCarPilotRemote")
local SkyCarPilotRules = require("./SkyCarPilotRules")
local SkyCarVipFlow = require("./SkyCarVipFlow")

type Scope = HudProps.Scope
type Draw = MoonLook.Draw

export type Deps = {
	flow: SkyCarVipFlow.Flow,
	remote: SkyCarPilotRemote.Client,
	getVip: () -> (),
	now: () -> number,
	plate: () -> SkyCarPilotRules.Plate?,
}
export type Tab = {
	render: MoonTabs.Render,
	fit: MoonTabs.Fit,
	changed: () -> (),
	destroy: () -> (),
}

local D = Kit.Display
local SCREEN = Kit.SkyCar.Screen
local Children = Fusion.Children
local Flow = SkyCarVipFlow
local Role, BState, Tier = HudNames.Role, HudNames.ButtonState, HudNames.Tier
local CLEAR = 1 -- a clear frame (Roblox's transparency scale)
local NAME = table.freeze({ Header = "Header", Tag = "Tag" })
local ROLE: { [string]: HudNames.Role } = {
	[Flow.Role.Primary] = Role.Primary,
	[Flow.Role.Secondary] = Role.Secondary,
	[Flow.Role.Robux] = Role.Robux,
}
local TICK = 1 -- seconds between ticks while a clock or a held notice runs

local SkyCarVipTab = {}

-- the stack row of a flow row: a Button, a Notice, or none for an empty slot
local function stackRow(row: SkyCarVipFlow.Row, press: (SkyCarVipFlow.Press) -> ()): HudTypes.StackRow?
	if row.kind == Flow.Kind.Empty then
		return nil
	elseif row.kind == Flow.Kind.Notice then
		local kind: HudNames.NoticeKind = if row.failed then HudNames.NoticeKind.Failed else HudNames.NoticeKind.Done
		return { kind = HudNames.StackRowKind.Notice :: "Notice", notice = { kind = kind, text = row.text } }
	end
	local state: HudNames.ButtonState = if row.look == Flow.Look.Pending
		then BState.Pending
		elseif row.look == Flow.Look.Unavailable then BState.Unavailable
		else BState.Rest
	-- one filled button per view: an Unavailable PRIMARY is drawn as a SECONDARY
	local role: HudNames.Role = if state == BState.Unavailable and row.role == Flow.Role.Primary
		then Role.Secondary
		else ROLE[row.role]
	local price: HudTypes.AmountSpec? = nil
	if row.price ~= nil then
		price =
			{ currency = HudNames.Currency.Robux, value = row.price, tier = Tier.Action, strength = nil, sign = nil }
	end
	local spec: HudTypes.ButtonSpec = {
		role = role,
		main = if row.role == Flow.Role.Robux then true else nil,
		text = row.text,
		clock = row.clock,
		price = price,
		state = state,
		onActivated = function()
			local pressed = row.press
			if pressed ~= nil then
				press(pressed)
			end
		end,
	}
	return { kind = HudNames.StackRowKind.One :: "One", button = spec }
end

function SkyCarVipTab.new(deps: Deps): Tab
	local flow = deps.flow
	local slots = 2
	local stackH = slots * D.ButtonHeight + (slots - 1) * D.RowGap
	local height = D.ListLineHeight + D.RowGap + stackH
	local rows: Fusion.Value<{ HudTypes.StackRow }>? = nil
	local shown: Draw? = nil
	local drawnPlate = ""
	local turn = 0 -- the latest tick; an older timer ends nothing
	local alive = true
	local changed: () -> () = function() end

	local function refresh()
		local r = rows
		if r ~= nil then
			local now = deps.now()
			local show = Flow.show(flow, now)
			local list: { HudTypes.StackRow } = {}
			for _, row in { show.first, show.second } do
				local made = stackRow(row, function(press: SkyCarVipFlow.Press)
					local effect = Flow.press(flow, press, deps.now())
					if effect == Flow.Effect.Summon then
						deps.remote.summon()
					elseif effect == Flow.Effect.SendAway then
						deps.remote.sendAway(nil)
					elseif effect == Flow.Effect.GetVip then
						deps.getVip()
					end
					changed()
				end)
				if made ~= nil then
					table.insert(list, made)
				end
			end
			r:set(list)
			local d = shown
			if show.plate ~= drawnPlate and d ~= nil and d.state.shown == MoonNames.Tab.Vip then
				d.render()
			end
		end
	end
	local tab = {} :: Tab
	tab.changed = function()
		changed()
	end

	function tab.fit(_room: MoonTabFit.Room): MoonTabFit.Fit?
		return { width = D.StackWidth, height = height, scrolls = false }
	end

	function tab.render(body: Frame, draw: Draw)
		shown = draw
		deps.remote.askSection()
		local scope: Scope = Fusion.scoped(Fusion)
		local show = Flow.show(flow, deps.now())
		drawnPlate = show.plate
		local made: Fusion.Value<{ HudTypes.StackRow }> = scope:Value({})
		rows = made
		local title = HudType.Label(scope, {
			spec = { tier = Tier.Title, text = SCREEN.Words.Title },
		})
		scope:Hydrate(title)({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
		local headerParts: { Instance } = { title }
		local header = scope:New("Frame")({
			Name = NAME.Header,
			BackgroundTransparency = CLEAR,
			BorderSizePixel = 0,
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, D.ListLineHeight),
			[Children] = headerParts,
		}) :: Frame
		-- a held plate (VIP, STAFF) in full Led with its ring; VIP ONLY at the rest strength with no ring (Menu 1 to 9)
		local tag =
			HudChips.tag(header, show.plate, if show.held then { role = HudText.Role.Primary } else { ring = false })
		tag.root.Name = NAME.Tag
		tag.root.AnchorPoint = Vector2.new(1, 0.5)
		tag.root.Position = UDim2.fromScale(1, 0.5)
		local stack = HudActionStack.ActionStack(scope, { slots = slots, rows = made })
		scope:Hydrate(stack)({ LayoutOrder = 2 })
		local parts: { Fusion.Child } = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Vertical,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, D.RowGap),
			}),
			header,
			stack,
		}
		local root = scope:New("Frame")({
			BackgroundTransparency = CLEAR,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(D.StackWidth, height),
			[Children] = parts,
		}) :: Frame
		table.insert(
			scope,
			root.Destroying:Connect(function()
				-- Destroying is deferred: a newer draw's rows stand when an older root's handler runs
				if rows == made then
					rows = nil
				end
				Fusion.doCleanup(scope)
			end)
		)
		refresh()
		draw.look.place(root, body)
	end

	-- one tick while a clock or a held notice runs
	local function tick()
		turn += 1
		local mine = turn
		task.delay(TICK, function()
			if not alive or turn ~= mine then
				return
			end
			Flow.tick(flow, deps.now())
			refresh()
			if Flow.waiting(flow, deps.now()) or flow.endsAt > 0 then
				tick()
			end
		end)
	end
	changed = function()
		refresh()
		if Flow.waiting(flow, deps.now()) or flow.endsAt > 0 then
			tick()
		end
	end
	function tab.destroy()
		alive = false
	end
	return tab
end

function SkyCarVipTab.install(tab: Tab)
	MoonTabs.register(MoonNames.Tab.Vip, tab.render, { sizing = MoonLayout.Sizing.Content, fit = tab.fit })
end

return table.freeze(SkyCarVipTab)
