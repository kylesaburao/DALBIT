--!strict
-- MOON VIP tab. SkyCarVipFlow owns the two slots, the cooldown and the
-- refusal holds. MoonTabs forwards the profile owner's answers even while
-- this tab is closed. Its purchase guard survives a redraw.
local ProfileResult = require("../DalbitProfile/ProfileResult")
local VipRequest = require("./VipRequest")
local VipTravel = require("./VipTravel")
local Fusion = require("../Packages/Fusion")
local HudNames = require("../DalbitPlayer/HudNames")
local HudProps = require("../DalbitPlayer/HudProps")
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
local Flow = SkyCarVipFlow
local Role, BState, Tier = HudNames.Role, HudNames.ButtonState, HudNames.Tier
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
	local purchase = VipRequest.new({
		action = Kit.Profile.Actions.BuyRobux,
		kind = Kit.Store.Kinds.Pass,
		item = Kit.Store.VipPass,
		failed = ProfileResult.Status.Failed,
	})
	local flow = deps.flow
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
					elseif effect == Flow.Effect.GetVip and VipRequest.begin(purchase) then
						deps.getVip()
					end
					changed()
				end)
				if row.press == Flow.Press.GetVip and purchase.waiting then
					made = {
						kind = HudNames.StackRowKind.Notice :: "Notice",
						notice = { kind = HudNames.NoticeKind.Done, text = "WAITING FOR ROBLOX" },
					}
				end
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

	function tab.fit(room: MoonTabFit.Room): MoonTabFit.Fit?
		return {
			width = math.min(D.StackWidth, room.width),
			height = VipTravel.Height,
			scrolls = VipTravel.Height > room.height,
		}
	end
	function tab.render(body: Frame, draw: Draw)
		shown = draw
		deps.remote.askSection()
		local scope: Scope = Fusion.scoped(Fusion)
		local show = Flow.show(flow, deps.now())
		drawnPlate = show.plate
		local made: Fusion.Value<{ HudTypes.StackRow }> = scope:Value({})
		rows = made
		local root = VipTravel.panel(scope, draw.mode == MoonLayout.Mode.Compact, show.plate, made)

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
	local disconnect = MoonTabs.onResult(function(reply)
		if purchase.waiting then
			VipRequest.answer(purchase, reply)
			if not purchase.waiting then
				changed()
			end
		end
	end)
	function tab.destroy()
		disconnect()
		alive = false
	end
	return tab
end

function SkyCarVipTab.install(tab: Tab)
	MoonTabs.register(MoonNames.Tab.Vip, tab.render, { sizing = MoonLayout.Sizing.Content, fit = tab.fit })
end

return table.freeze(SkyCarVipTab)
