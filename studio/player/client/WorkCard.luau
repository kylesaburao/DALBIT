--!strict
-- One passive shift card holds the work goal, transient message and current job.
-- Clocking out requires a second press. Only the confirmation takes modal focus.
local Players = game:GetService("Players")
local Work = require("../DalbitWork/WorkNames")
local JobRules = require("../DalbitWork/JobRules")
local Goals = require("../DalbitGoals/GoalsConfig")
local GoalNames = require("../DalbitGoals/GoalsNames")
local Scope = require("../DalbitShared/Scope")
local Names = require("./WorkClientNames")
local Goal = require("./WorkGoal")
local State = require("./WorkState")
local Pages = require("./WorkPages")
local Surface = require("./WorkSurface")
local Sheet = require("./WorkSheet")
local N = require("./HudNames")
local Card = {}
export type Controller = { render: () -> () }
local function roles(id: string): { string }?
	local def = Goals.Tonight[id]
	if def == nil then
		warn("WorkCard: unknown goal " .. id)
		return nil
	end
	return Goal.chips(def)
end
function Card.new(gui: ScreenGui, state: State.State, scope: Scope.Scope): Controller
	local T, rules = state.T, state.rules
	local me = Players.LocalPlayer
	local word, id = Goal.attribute(GoalNames), Goal.idAttribute(GoalNames)
	local picked: number? = nil
	local shift: string? = nil
	local asking = false
	local render: () -> ()
	local function stay()
		asking = false
		render()
	end
	local side = Surface.new({ gui = gui, name = Names.Panel.Job, back = stay, side = true })
	local confirm = Surface.new({ gui = gui, name = Names.Pill.OnShift, back = stay })
	scope:add(side.destroy)
	scope:add(confirm.destroy)
	local line: string? = nil
	local previous: string? = nil
	local serial = 0
	local function messages()
		local now = rules.line(state.view())
		local fresh = rules.lineNew(previous, now)
		previous = now
		if fresh ~= nil then
			line = fresh
			serial += 1
			local mine = serial
			task.delay(T.LineSeconds, function()
				if serial == mine then
					line = nil
					render()
				end
			end)
		end
	end
	local flash = 0
	local actions: Pages.Shift
	actions = {
		clockOut = function()
			if asking then
				asking = false
				state.send(Work.Request.ClockOut)
			else
				asking = true
			end
			render()
		end,
		stay = stay,
		plate = function(n)
			picked = rules.pick(picked, Names.Pick.Plate, n)
			render()
		end,
		ticket = function(n)
			local after, plate = rules.pick(picked, Names.Pick.Ticket, n)
			picked = after
			if plate ~= nil then
				state.send(Work.Request.Match, plate, n)
				if not JobRules.match(plate, n) then
					flash += 1
					local token = flash
					actions.wrongPlate, actions.wrongTicket = plate, n
					task.delay(T.Flash, function()
						if token == flash then
							actions.wrongPlate, actions.wrongTicket = nil, nil
							render()
						end
					end)
				end
			end
			render()
		end,
		call = function(n)
			state.send(Work.Request.Call, n)
		end,
	}
	function render()
		messages()
		local view = state.view()
		local chip = if view ~= nil and view.shift ~= nil then view.shift.chip else nil
		if chip ~= shift then
			asking = false
			picked = nil
			shift = chip
			flash += 1
			actions.wrongPlate, actions.wrongTicket = nil, nil
		end
		local role = rules.shiftWord(view)
		if asking and role ~= nil then
			side.show(nil)
			confirm.show(Pages.endShift(T, role, "STAY", actions))
			return
		end
		confirm.show(nil)
		local job = if view ~= nil and rules.cardShown(view) then view.job else nil
		local card = if job ~= nil then rules.card(job.card, state.dishes) else nil
		local pass = if job ~= nil then rules.pass(job.pass, picked, state.dishes) else nil
		picked = if pass ~= nil then pass.picked else nil
		local goal = Goal.shown(me:GetAttribute(word), me:GetAttribute(id), roles, chip)
		local page = Pages.shift(T, role, card, pass, goal, actions)
		if line ~= nil then
			if page == nil then
				page = Sheet.page(line, nil, nil, nil)
			else
				Sheet.line(page, line, nil, N.Tier.Meta)
			end
		end
		side.show(page)
	end
	scope:add(me:GetAttributeChangedSignal(word):Connect(render))
	scope:add(me:GetAttributeChangedSignal(id):Connect(render))
	scope:add(function()
		flash += 1
		serial += 1
	end)
	return { render = render }
end
return table.freeze(Card)
