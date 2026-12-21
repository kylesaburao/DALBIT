--!strict
-- The clock and its unlock detail share a single opening. The shift, job and
-- station prompts follow the same decoded state even with the clock closed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Result = require("../DalbitProfile/ProfileResult")
local whenChild = require("./LineWhenChild")
local Fusion = require("../Packages/Fusion")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local WorkNames = require("../DalbitWork/WorkNames")
local MixLineNames = require("../DalbitMix/MixLineNames")
local MixLineView = require("../DalbitMix/MixLineView")
local WorkState = require("./WorkState")
local WorkView = require("./WorkView")
local Names = require("./WorkClientNames")
local Surface = require("./WorkSurface")
local Pages = require("./WorkPages")
local WorkCard = require("./WorkCard")
local WorkPrompts = require("./WorkPrompts")
local MoonRules = require("./MoonRules")
local ProfileState = require("./ProfileState")
local me = Players.LocalPlayer
local state = WorkState.get()
local rules, T = state.rules, state.T
local ACTION, KINDS = Kit.Profile.Actions, Kit.Store.Kinds
local scope = Scope.new()
local life = Fusion.scoped(Fusion)
scope:add(function()
	Fusion.doCleanup(life)
end)
local gui = Surface.gui(life, Names.Gui.Work, T.DisplayOrder)
local prompts = WorkPrompts.new(state, scope)
local card = WorkCard.new(gui, state, scope)
local dismissed = false
local chosen: WorkView.View? = nil
local purchasing: string? = nil
local detail: string? = nil
local asking: string? = nil
local askedAt = 0
local renderWork: (WorkView.View?) -> ()
local panel: Surface.Window
local function close()
	dismissed = true
	renderWork(state.view())
	state.send(WorkNames.Request.Close, WorkNames.Panel.Work)
end
panel = Surface.new({ name = Names.Panel.Work, gui = gui, back = close })
scope:add(panel.destroy)
local function lockRow(view: WorkView.View, row: WorkView.LockRow): WorkView.LockModel
	local profile = ProfileState.view()
	local money: WorkView.LockMoney = {
		balance = if profile ~= nil then profile.balance else nil,
		canBuy = purchasing == nil and profile ~= nil and profile.canBuy,
		confirming = asking == row.key,
		askedFor = if asking == row.key then os.clock() - askedAt else nil,
	}
	return rules.lockRow(view, row, money, {
		passName = Kit.Store.Passes[row.key].Name,
		price = function(n: number): string
			return MoonRules.number(n, Kit.MoonPanel.Thousands)
		end,
		robux = function(n: number): string
			return MoonRules.robux(n, Kit.MoonPanel)
		end,
		number = function(n: number): string -- a shortfall (NEED n MORE): a MOON amount, its figure alone in words
			local figure = MoonRules.number(n, Kit.MoonPanel.Thousands)
			return figure
		end,
		confirm = Kit.MoonPanel.Confirm,
		cancel = Kit.MoonPanel.Cancel,
		guard = Kit.MoonPanel.ConfirmGuardSeconds,
	})
end
local barTick = 0 -- the redraw scheduled last; an older one does nothing
local function barClock(): string?
	local ends = me:GetAttribute(MixLineNames.Mine.BarEndsAt)
	if type(ends) ~= "number" then
		return nil
	end
	local left = ends - workspace:GetServerTimeNow()
	if left <= 0 then
		return nil
	end
	barTick += 1
	local mine = barTick
	task.delay(left - math.floor(left - 1e-3), function()
		if mine == barTick then
			renderWork(state.view())
		end
	end)
	return MixLineView.clock(left)
end
local function showLock(view: WorkView.View, row: WorkView.LockRow, model: WorkView.LockModel)
	local key = row.key
	local function valid(): boolean
		return detail == key and view == state.view() and not dismissed
	end
	local function cancel()
		asking = nil
		renderWork(state.view())
	end
	panel.show(Pages.lock(T, model, row, {
		back = function()
			detail = nil
			cancel()
		end,
		cancel = cancel,
		ask = function()
			if not valid() then
				return
			end
			asking, askedAt = key, os.clock()
			local stamp = askedAt
			task.delay(Kit.MoonPanel.ConfirmGuardSeconds, function()
				if asking == key and stamp == askedAt then
					renderWork(state.view())
				end
			end)
			renderWork(view)
		end,
		confirm = function()
			if not valid() then
				return
			end
			local current = lockRow(view, row).confirm
			if asking == key and current ~= nil and current.ready then
				asking = nil
				state.profile(ACTION.UnlockRole, key)
				renderWork(view)
			end
		end,
		pass = function()
			if not valid() then
				return
			end
			local pass = lockRow(view, row).pass
			if purchasing == nil and pass ~= nil and pass.tap then
				purchasing = key
				state.profile(ACTION.BuyRobux, KINDS.Pass, key)
				renderWork(view)
			end
		end,
	}))
end
function renderWork(view: WorkView.View?)
	if view == nil or not view.open or dismissed then
		detail, asking = nil, nil
		panel.show(nil)
		return
	end
	local locks: { WorkView.LockModel } = {}
	for _, row in view.locks do
		local model = lockRow(view, row)
		if detail == row.key then
			showLock(view, row, model)
			return
		end
		table.insert(locks, model)
	end
	detail, asking = nil, nil
	panel.show(Pages.clock(T, rules.groups(view, barClock()), locks, {
		close = close,
		lock = function(key)
			detail = key
			renderWork(state.view())
		end,
		choose = function(chip)
			if chosen == view or view ~= state.view() or dismissed then
				return
			end
			chosen = view
			if chip.tap == Names.Tap.Switch then
				state.send(WorkNames.Request.ClockOut)
			end
			state.send(WorkNames.Request.ClockIn, chip.id)
		end,
	}))
end
local function render()
	local view = state.view()
	if view == nil or not view.open then
		dismissed = false
	end
	renderWork(view)
	card.render()
	prompts.render(view)
end
local function refresh()
	renderWork(state.view())
end
scope:add(state.changed:Connect(render))
whenChild(ReplicatedStorage, Kit.Profile.Client.Folder, scope, function(folder)
	whenChild(folder, Result.Names.Remote, scope, function(remote)
		if not remote:IsA("RemoteEvent") then
			return
		end
		scope:add(remote.OnClientEvent:Connect(function(data: unknown)
			if not Result.valid(data) then
				return
			end
			local answer = data :: Result.Payload
			if
				purchasing ~= nil
				and answer.item == purchasing
				and answer.action == ACTION.BuyRobux
				and answer.kind == KINDS.Pass
				and answer.status ~= Result.Status.Pending
			then
				purchasing = nil
				refresh()
			end
		end))
	end)
end)
scope:add(ProfileState.changed:Connect(function()
	refresh()
end))
scope:add(me:GetAttributeChangedSignal(MixLineNames.Mine.BarEndsAt):Connect(refresh))
scope:add(script.Destroying:Connect(function()
	barTick += 1
	asking = nil
	scope:clean()
end))
render()
