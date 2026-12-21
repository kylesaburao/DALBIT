--!strict
-- Immutable-by-convention snapshots for dining windows. Controllers supply callbacks bound
-- to a specific opening. Presentation never owns a transaction, clock or remote.
local Page = {}
export type Action = {
	text: string,
	icon: string?,
	run: () -> (),
	primary: boolean?,
	danger: boolean?,
	disabled: boolean?,
	pending: boolean?,
	lit: boolean?,
}
export type Row = {
	name: string,
	detail: string?,
	key: string?,
	pick: (() -> ())?,
	art: string?,
	hero: boolean?,
	action: Action?,
	step: { less: Action, more: Action, count: string }?,
	locked: boolean?,
}
export type Page = {
	title: string,
	tag: string?,
	parent: string?,
	back: (() -> ())?,
	rows: { Row },
	actions: { Action },
	tabs: { Action },
	selected: string?,
	offset: number,
	grid: boolean?,
	feature: boolean?,
	scroll: ((number, string?) -> ())?,
}
function Page.new(title: string, back: (() -> ())?): Page
	return { title = title, back = back, rows = {}, actions = {}, tabs = {}, offset = 0 }
end
function Page.row(p: Page, name: string, detail: string?): Row
	local row: Row = { name = name, detail = detail }
	table.insert(p.rows, row)
	return row
end
function Page.action(p: Page, text: string, run: () -> (), primary: boolean?): Action
	local a: Action = { text = text, run = run, primary = primary }
	table.insert(p.actions, a)
	return a
end
return table.freeze(Page)
