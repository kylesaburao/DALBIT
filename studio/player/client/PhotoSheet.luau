--!strict
-- Free-camera controls only. PhotoCamera owns movement, capture visibility,
-- the overlay toggle and exit. PhotoExtras owns the applied look and stamp.
local Rules = require("./PhotoRules")
local Extras = require("./PhotoExtrasRules")
local Sheet = require("./MoonSheet")
local Names = require("./HudNames")
local Icons = require("./HudIconShapes").Name
local Regions = require("./HudRegions")
local Metrics = require("./HudFontMetrics")
local TypeRules = require("./HudTypeRules")
local Photo = {}
export type Stepper = { name: string, value: number, min: number, max: number, step: number, set: (number) -> () }
export type Controls = {
	shown: boolean,
	speed: Stepper,
	fov: Stepper,
	hints: { string },
	exit: () -> (),
	touch: boolean,
	pass: boolean,
	staff: boolean,
	store: (() -> ())?,
	filter: () -> (),
	frame: () -> (),
	stamp: () -> (),
	stamped: boolean,
}
export type Option = { id: string, word: string }
export type Overlay = { exit: () -> (), controls: { Sheet.Row }, altitude: { Sheet.Row }, hints: { string } }
local function stepper(step: Stepper): Sheet.Row
	local function delta(direction: number, icon: string): Sheet.Cell
		local value = Rules.step(step.value, direction * step.step, step.min, step.max)
		return {
			button = {
				icon = icon,
				role = Names.Role.Secondary,
				state = if value == step.value then Names.ButtonState.Unavailable else Names.ButtonState.Rest,
				onActivated = function()
					step.set(value)
				end,
			},
		}
	end
	return {
		cells = {
			Sheet.label(step.name, Names.Tier.Meta),
			delta(-1, Icons.minus),
			Sheet.label(tostring(step.value)),
			delta(1, Icons.plus),
		},
	}
end
function Photo.overlay(input: Controls): Overlay?
	if not input.shown then
		return nil
	end
	local rows = { stepper(input.speed), stepper(input.fov) }
	local actions: { Sheet.Cell } = {}
	if Extras.holds(input.pass, input.staff) then
		table.insert(actions, Sheet.button("FILTER", input.filter))
		table.insert(actions, Sheet.button("FRAME", input.frame))
		table.insert(actions, {
			button = {
				text = "STAMP",
				role = Names.Role.Secondary,
				state = if input.stamped then Names.ButtonState.Lit else Names.ButtonState.Rest,
				onActivated = input.stamp,
			},
		})
	elseif input.store ~= nil then
		table.insert(actions, Sheet.button("PHOTO EXTRAS", input.store, Names.Role.Tertiary))
	end
	table.insert(actions, { art = Photo.Exit })
	Sheet.grid(rows, actions, #actions)
	local altitude: { Sheet.Row } = {}
	if input.touch then
		-- Held inputs are mounted by PhotoCamera through the scoped art callback.
		Sheet.grid(altitude, { { art = Photo.Up }, { art = Photo.Down } }, 1)
	end
	return { controls = rows, altitude = altitude, hints = input.hints, exit = input.exit }
end
Photo.Exit = "EXIT"
Photo.Up = "UP"
Photo.Down = "DOWN"
function Photo.choices(
	title: string,
	items: { Option },
	selected: string?,
	apply: (string?) -> (),
	back: () -> ()
): Sheet.Page
	local page = Sheet.page(title, "PHOTO", back)
	local cells: { Sheet.Cell } = {}
	for _, item in items do
		table.insert(cells, {
			button = {
				text = item.word,
				role = Names.Role.Secondary,
				state = if item.id == selected then Names.ButtonState.Lit else Names.ButtonState.Rest,
				onActivated = function()
					apply(Extras.pick(selected, item.id))
				end,
			},
		})
	end
	Sheet.grid(page.rows, cells, 2)
	return page
end
-- Keep the controls above the movement zones. The body scrolls on short
-- screens and the altitude keys have their own touch claim.
function Photo.room(
	area: Regions.Rect,
	stick: Regions.Rect?,
	jump: Regions.Rect?,
	gap: number,
	keysHeight: number,
	maxWidth: number
): Regions.Rect
	local left = area.x
	local bottom = area.y + area.h
	if stick ~= nil then
		if area.w > area.h then
			left = math.max(left, stick.x + stick.w + gap)
		else
			bottom = math.min(bottom, stick.y - gap)
		end
	end
	if jump ~= nil then
		bottom = math.min(bottom, jump.y - gap, area.y + area.h - keysHeight - gap)
	end
	local span = math.max(0, area.x + area.w - left)
	local width = math.min(maxWidth, span)
	return { x = left + (span - width) / 2, y = area.y, w = width, h = math.max(0, bottom - area.y) }
end
local SEPARATOR = "    "
-- Keep each key with its action when a short line needs to wrap.
local function hints(rows: { Sheet.Row }, lines: { string }, width: number, size: number)
	local function add(words: string)
		table.insert(rows, { reading = true, cells = { { art = words } } })
	end
	for _, line in lines do
		local words = ""
		for _, cue in string.split(line, SEPARATOR) do
			local nextLine = if words == "" then cue else words .. SEPARATOR .. cue
			if words ~= "" and Metrics.width(string.upper(nextLine), size) > width then
				add(words)
				words = cue
			else
				words = nextLine
			end
		end
		if words ~= "" then
			add(words)
		end
	end
end

-- The screen secondary face uses Support text with the chip inset on both sides.
type Style = Sheet.Metrics & { Support: number }
local function buttonWidth(text: string, m: Style, inset: number): number
	return math.max(m.Target, TypeRules.box(text, m.Support, Metrics.width) + 2 * inset)
end
function Photo.flyWidth(m: Style, inset: number): number
	return math.max(buttonWidth(Photo.Up, m, inset), buttonWidth(Photo.Down, m, inset))
end

-- Join the two steppers and the exit on a wide screen.
function Photo.arrange(overlay: Overlay, width: number, m: Style, inset: number): { Sheet.Row }
	local rows = overlay.controls
	local first, second, actions = rows[1].cells, rows[2].cells, table.clone(rows[#rows].cells)
	local count = #first + #second
	local exitWidth = buttonWidth(Photo.Exit, m, inset)
	local result: { Sheet.Row } = {}
	if width >= count * (m.Target + m.Gap) + exitWidth then
		local merged = table.clone(first)
		for _, cell in second do
			table.insert(merged, cell)
		end
		local exit = table.clone(actions[#actions])
		exit.shares = (exitWidth + m.Gap) / (m.Target + m.Gap)
		table.insert(merged, exit)
		table.remove(actions)
		table.insert(result, { cells = merged })
	else
		table.insert(result, rows[1])
		table.insert(result, rows[2])
	end
	hints(result, overlay.hints, width, m.Meta or m.Target)
	if #actions > 0 then
		local need = exitWidth
		for _, cell in actions do
			local spec = cell.button
			if spec ~= nil and spec.text ~= nil then
				need = math.max(need, buttonWidth(spec.text, m, inset))
			end
		end
		Sheet.grid(result, actions, math.max(1, math.floor((width + m.Gap) / (need + m.Gap))))
	end
	return result
end

function Photo.lines(text: string, marks: Rules.Marks): { string }
	local lines: { string } = {}
	for _, line in Rules.hints(text, marks) do
		local words: { string } = {}
		for _, hint in line do
			local cue = hint.cue or table.concat(hint.keys, "/")
			table.insert(words, if hint.action ~= nil then cue .. " " .. hint.action else cue)
		end
		table.insert(lines, table.concat(words, SEPARATOR))
	end
	return lines
end
return table.freeze(Photo)
