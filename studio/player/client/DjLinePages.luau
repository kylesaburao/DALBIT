--!strict
-- Queue and left-stack cards consume the line owner's rows verbatim. A press
-- retains its source coordinates and identity so the owner can reject stale input.
local Sheet = require("./WorkSheet")
local N = require("./HudNames")
local Types = require("./HudTypes")
local Pages = {}
type Panel = typeof(require("../DalbitMix/MixLinePanel"))
type Strip = typeof(require("../DalbitMix/MixLineView"))
type Names = typeof(require("../DalbitMix/MixNames"))
export type Part = {
	kind: string,
	text: string,
	amount: number?,
	robux: number?,
	attached: boolean?,
	tier: string,
	verb: string?,
	act: string?,
	role: string?,
	enabled: boolean,
}
export type Row = { id: string, form: string, group: string, parts: { Part } }
export type Press = (number, number, Part) -> ()
export type NoticePart = { kind: string, text: string, dim: boolean, verb: string?, role: string?, reserve: string? }
export type Notice = {
	id: string,
	parts: { NoticePart },
	card: {
		word: string,
		detail: string?,
		jobs: number?,
		lines: { { label: string, moon: number } },
		action: NoticePart?,
	}?,
}
local function price(n: number): Types.AmountSpec
	return { currency = N.Currency.Moon, value = n, tier = N.Tier.Value }
end
local function action(panel: Panel, part: Part, press: () -> (), pending: boolean): Sheet.Action
	local roles = panel.PartRole
	local role: N.Role = N.Role.Secondary
	if part.role == roles.Danger then
		role = N.Role.Danger
	elseif part.role == roles.Primary then
		role = N.Role.Primary
	elseif part.role == roles.Cancel then
		role = N.Role.Tertiary
	elseif part.role == roles.Spend or part.role == roles.SpendMain then
		role = N.Role.Spend
	elseif part.role == roles.Robux then
		role = N.Role.Robux
	end
	local result = Sheet.action(part.text, if part.enabled then press else nil, role)
	if pending then
		result.state = N.ButtonState.Pending
	end
	if part.role == roles.SpendMain then
		result.main = true
	end
	if part.amount ~= nil then
		result.price = price(part.amount)
	elseif part.robux ~= nil then
		result.price = { currency = N.Currency.Robux, value = part.robux, tier = N.Tier.Value }
	end
	return result
end
local function facts(page: Sheet.Page, row: Row, panel: Panel)
	local label: string? = nil
	for _, part in row.parts do
		if part.amount ~= nil then
			table.insert(page.rows, { label = label, amount = price(part.amount) })
			label = nil
		elseif part.attached then
			local last = page.rows[#page.rows]
			last.label = (last.label or "") .. part.text
		elseif label ~= nil then
			Sheet.line(page, label, part.text, N.Tier.Value)
			label = nil
		else
			label = part.text
		end
	end
	if label ~= nil then
		Sheet.line(page, label, nil, if row.parts[1].tier == panel.Tier.Hint then N.Tier.Meta else N.Tier.Value)
	end
end
function Pages.queue(
	panel: Panel,
	names: Names,
	rows: { Row },
	press: Press,
	pending: Part?,
	mapped: { [Part]: Sheet.Action }?
): Sheet.Page?
	if #rows == 0 then
		return nil
	end
	local page = Sheet.page(names.Words.DjLine, nil, nil, nil)
	for i, row in rows do
		if row.form == panel.Form.Tag then
			page.header.tag = row.parts[1].text
		elseif row.form == panel.Form.Halves or row.form == panel.Form.Wide then
			local buttons = Sheet.grid(page, if row.form == panel.Form.Halves then 2 else 1)
			for j, part in row.parts do
				table.insert(
					buttons,
					action(panel, part, function()
						press(i, j, part)
					end, part == pending)
				)
				if mapped ~= nil then
					mapped[part] = buttons[#buttons]
				end
			end
		else
			facts(page, row, panel)
		end
	end
	return page
end
local function noticeAction(strip: Strip, part: NoticePart, send: (string) -> ()): Sheet.Action
	local verb = part.verb
	local role: N.Role = if part.role == strip.PartRole.Primary
		then N.Role.Primary
		elseif part.role == strip.PartRole.Danger then N.Role.Danger
		else N.Role.Secondary
	return Sheet.action(
		part.text,
		if verb ~= nil
			then function()
				send(verb)
			end
			else nil,
		role
	)
end
function Pages.notice(strip: Strip, names: Names, row: Notice, send: (string) -> ()): Sheet.Page
	local card = row.card
	if card ~= nil then
		local page = Sheet.page(card.word, card.detail, nil, nil)
		if card.jobs ~= nil then
			table.insert(page.rows, { label = names.Words.Jobs, amount = price(card.jobs) })
		end
		for _, pay in card.lines do
			table.insert(page.rows, { label = pay.label, amount = price(pay.moon) })
		end
		if card.action ~= nil then
			page.footer = { noticeAction(strip, card.action, send) }
		end
		return page
	end
	local page = Sheet.page(names.Words.DjLine, nil, nil, nil)
	local buttons: { Sheet.Action } = {}
	for _, part in row.parts do
		if part.kind == strip.PartKind.Button then
			table.insert(buttons, noticeAction(strip, part, send))
		else
			Sheet.line(page, part.text, nil, if part.dim then N.Tier.Meta else N.Tier.Value)
		end
	end
	if #buttons > 0 then
		page.footer = buttons
	end
	return page
end
return table.freeze(Pages)
