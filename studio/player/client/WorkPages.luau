--!strict
-- Presentation of a decoded WorkView. No private copy of taps, shift, money,
-- selection or eligibility. The caller replaces the page when those change.
local Shapes = require("./HudIconShapes")
local N = require("./HudNames")
local Sheet = require("./WorkSheet")
local View = require("./WorkView")
local Pages = {}
local Role, Tier = N.Role, N.Tier
type Page = Sheet.Page
type Values = View.Values
type Key = string | number
export type Clock = {
	close: () -> (),
	choose: (View.GroupChip) -> (),
	lock: (string) -> (),
}
export type Lock = { back: () -> (), ask: () -> (), cancel: () -> (), confirm: () -> (), pass: () -> () }
export type Shift = {
	wrongPlate: number?,
	wrongTicket: number?,
	clockOut: () -> (),
	stay: () -> (),
	plate: (number) -> (),
	ticket: (number) -> (),
	call: (number) -> (),
}
export type Bar = {
	close: () -> (),
	add: (string) -> (),
	undo: () -> (),
	finish: (string) -> (),
	word: (string) -> string,
}

local function section(p: Page, word: string)
	table.insert(p.rows, { label = word, tier = Tier.Meta, section = true })
end
function Pages.clock(T: Values, groups: { View.Group }, locks: { View.LockModel }, a: Clock): Page
	local p = Sheet.page(T.Title, nil, a.close, T.Close)
	p.wide = true
	for _, g in groups do
		section(p, g.word)
		local buttons = Sheet.grid(p, T.WorkColumns)
		for _, chip in g.chips do
			local press = if chip.tap ~= nil
				then function()
					a.choose(chip)
				end
				else nil
			local active = chip.look == N.State.Lit
			table.insert(
				buttons,
				Sheet.action(chip.word .. " / " .. (if active then T.OnShift else chip.state), press, nil, active)
			)
		end
	end
	for _, lock in locks do
		table.insert(
			Sheet.grid(p, 1),
			Sheet.action(lock.heading .. " / " .. T.Locked, function()
				a.lock(lock.key)
			end)
		)
	end
	return p
end
function Pages.lock(T: Values, m: View.LockModel, row: View.LockRow, a: Lock): Page
	assert(m.key == row.key, "WorkPages: price belongs to another lock")
	local p = Sheet.page(m.heading, T.Locked, nil, nil)
	p.header.back = a.back
	p.header.parent = T.Title
	local balance, confirm = m.balance, m.confirm
	if balance ~= nil then
		Sheet.line(p, balance.label, balance.value)
	end
	local price = { currency = N.Currency.Moon, value = row.moon, tier = Tier.Value }
	table.insert(p.rows, { label = T.Price, amount = price })
	if confirm ~= nil then
		Sheet.line(p, confirm.question)
		local buy = Sheet.action(confirm.confirm, if confirm.ready then a.confirm else nil, Role.Spend)
		buy.price = price
		buy.main = true
		p.footer = { Sheet.action(confirm.cancel, a.cancel, Role.Tertiary), buy }
	else
		local buy = Sheet.action(m.unlock.word, if m.unlock.tap then a.ask else nil, Role.Spend)
		if m.unlock.tap then
			buy.price = price
		end
		table.insert(Sheet.grid(p, 1), buy)
		local pass = m.pass
		if pass ~= nil then
			local button = Sheet.action(pass.word, if pass.tap then a.pass else nil, Role.Robux)
			if pass.tap then
				button.price = { currency = N.Currency.Robux, value = row.robux, tier = Tier.Value }
			else
				button.text = pass.word .. " / " .. pass.state
			end
			table.insert(Sheet.grid(p, 1), button)
		end
	end
	return p
end
function Pages.host(T: Values, title: string, host: View.Host?, close: () -> (), seat: (Key, Key) -> ()): Page?
	if host == nil or not host.open then
		return nil
	end
	local p = Sheet.page(title, T.OnShift, close, T.Close)
	if #host.parties == 0 then
		Sheet.line(p, T.NoParties)
	end
	for _, party in host.parties do
		Sheet.line(p, party.party, party.size, Tier.Value)
		if #party.tables == 0 then
			Sheet.line(p, T.NoTables, nil, Tier.Meta)
		else
			local buttons = Sheet.grid(p, T.TableColumns)
			local owners = { tostring(party.id) }
			for _, place in party.tables do
				table.insert(owners, tostring(place.key))
			end
			p.rows[#p.rows].owner = table.concat(owners, "|")
			for _, place in party.tables do
				table.insert(
					buttons,
					Sheet.action(place.word, function()
						seat(party.id, place.key)
					end)
				)
			end
		end
	end
	return p
end
function Pages.bar(T: Values, rules: View.Rules, title: string?, recipe: { string }?, taps: { string }, a: Bar): Page
	local p = Sheet.page(title or T.FreeMix, nil, a.close, T.Close)
	p.wide = true
	if recipe ~= nil then
		for _, step in recipe do
			Sheet.line(p, step, nil, Tier.Meta)
		end
	end
	if #taps > 0 then
		p.header.tag = tostring(#taps) .. " / " .. tostring(T.MaxTaps)
	end
	if #taps == 0 then
		section(p, T.NoTaps)
	else
		local tray = Sheet.grid(p, T.MaxTaps)
		p.rows[#p.rows].tray = true
		for _, key in taps do
			table.insert(tray, Sheet.action(a.word(key), a.undo, nil, true))
		end
	end
	local shelf = Sheet.grid(p, T.BarColumns)
	for _, key in rules.list(T.BackBar) do
		table.insert(
			shelf,
			Sheet.action(
				a.word(key),
				if #taps < T.MaxTaps
					then function()
						a.add(key)
					end
					else nil
			)
		)
	end
	local methods: { Sheet.Action } = {}
	for _, method in rules.list(T.Methods) do
		table.insert(
			methods,
			Sheet.action(
				a.word(method),
				if #taps > 0
					then function()
						a.finish(method)
					end
					else nil
			)
		)
	end
	p.footer = methods
	return p
end
local function passRows(p: Page, T: Values, pass: View.PassView, a: Shift)
	if #pass.plates + #pass.tickets == 0 then
		Sheet.line(p, T.PassEmpty)
	end
	if #pass.plates > 0 then
		section(p, T.Plates)
		local plates = Sheet.grid(p, T.WorkColumns)
		for _, plate in pass.plates do
			table.insert(
				plates,
				Sheet.action(plate.word, function()
					a.plate(plate.id)
				end, nil, pass.picked == plate.id or a.wrongPlate == plate.id)
			)
		end
	end
	if #pass.tickets > 0 then
		section(p, T.Tickets)
	end
	for _, ticket in pass.tickets do
		local buttons = Sheet.grid(p, 2)
		local pick = Sheet.action(
			(ticket.word or "") .. " / " .. (ticket.table or ""),
			if pass.picked ~= nil
				then function()
					a.ticket(ticket.id)
				end
				else nil
		)
		if ticket.id == a.wrongTicket then
			pick.state = N.ButtonState.Lit
		end
		if ticket.player then
			pick.icon = Shapes.Name.moon
		end
		table.insert(buttons, pick)
		table.insert(
			buttons,
			Sheet.action(T.Call, function()
				a.call(ticket.id)
			end, nil, ticket.called)
		)
	end
end
function Pages.shift(T: Values, role: string?, card: View.Card?, pass: View.PassView?, goal: string?, a: Shift): Page?
	if role == nil then
		return nil
	end
	local p = Sheet.page(T.OnShift, role, nil, nil)
	if goal ~= nil then
		Sheet.line(p, goal, nil, Tier.Meta)
	end
	if card ~= nil then
		Sheet.line(p, card.title, card.table, Tier.Title)
		if card.dish ~= nil then
			Sheet.line(p, card.dish, card.look, Tier.Value)
		elseif card.look ~= nil then
			Sheet.line(p, card.look)
		end
		for i, step in card.steps do
			Sheet.line(
				p,
				tostring(i) .. " / " .. step.word,
				nil,
				if step.look == N.State.Lit then Tier.Value else Tier.Meta
			)
		end
	end
	if pass ~= nil then
		passRows(p, T, pass, a)
	end
	p.footer = { Sheet.action(T.ClockOut, a.clockOut, Role.Danger) }
	return p
end
function Pages.endShift(T: Values, role: string, stay: string, a: Shift): Page
	local p = Sheet.page(T.ClockOut .. "?", nil, nil, nil)
	Sheet.line(p, T.OnShift, role)
	p.footer = { Sheet.action(stay, a.stay), Sheet.action(T.ClockOut, a.clockOut, Role.Danger) }
	return p
end
return table.freeze(Pages)
