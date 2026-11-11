--!strict
-- Photo mode's arithmetic and bookkeeping (phase 5q; studio/player/client/PhotoCamera.client.luau): pure Luau on plain
-- numbers and duck-typed tables, so the client runs it on Instances and the offline tests
-- (studio/player/tests/photo.luau) drive it on stand-ins. Angles are radians. Exports the types Look (disc's looks),
-- Marks, Hint (hints' units) and Group (group's parts).
-- The overlay's layout (docs/ui-spec/moonlight-hud/docs/panels/15-photo.md, calculations section 11), px at
-- ReferenceHeight:
--   PhotoRules.hints(text, marks) -> { { Hint } }   the hint's lines, each a list of units: a unit's key caps (each
--                                                   between marks.open and marks.close), else its gesture word (the
--                                                   first word, `cue`), then its action (the rest)
--   PhotoRules.valueWidth(widest, padX, unit)       a word's slot: its text with padX each side, rounded up to the
--                                                   grid (EXIT's width)
--   PhotoRules.group(labelW, valueW, sizes)         a SPEED or FOV group's parts: its label, minus, value (valueW
--                                                   wide: Kit.PhotoMode's SpeedValueWidth or FovValueWidth) and plus
--   PhotoRules.exitKind()                           EXIT's HudChips kind: the cancel style (HudNames.ChipKind.Cancel,
--                                                   its face the cancel fill, Kit.Display.CancelFillTransparency)
--   PhotoRules.stack(sizes, gap, pad)               a run's length: its parts' sizes `gap` apart, `pad` at each end (a
--                                                   column's height, a row's width)
--   PhotoRules.lineHeights(lines, sizes)            each hint line's height: a key cap's (KeyCapSize) on a line with
--                                                   keys, else one label line's (LabelHeight)
--   PhotoRules.topHeight(lines?, sizes)             the top plate's height: its padding, the controls row, the
--                                                   extras' rows (sizes.extraRows) and, with a
--                                                   hint's lines, a rule and the lines, all sizes fixed px, so the
--                                                   plate is as tall as its content and never its screen's height
-- The bookkeeping (PhotoHold holds the HUD by events with it):
--   PhotoRules.holdOne(held, gui)                   a gui that is on turned off and held; an owner's gui turned on
--                                                   mid photo mode, off again and still held
--   PhotoRules.drop(held, gui)                      a gui that left PlayerGui, no longer held
--   PhotoRules.release(held)                        every held gui back on; held emptied
--   PhotoRules.save / restore, coreOff / coreBack   the camera's fields and the core UI, back as they were
-- ModuleScript at ReplicatedStorage.DalbitPlayer.PhotoRules. Mirror of studio/player/client/PhotoRules.luau in the
-- project folder.
local HudNames = require("./HudNames")

local PhotoRules = {}

-- EXIT's HudChips kind
function PhotoRules.exitKind(): HudNames.ChipKind
	return HudNames.ChipKind.Cancel
end

-- point (x, y, z) kept inside the sphere of radius r round (cx, cy, cz): unchanged inside it, else moved straight back
-- onto its surface
function PhotoRules.clamp(x: number, y: number, z: number, cx: number, cy: number, cz: number, r: number)
	local dx, dy, dz = x - cx, y - cy, z - cz
	local d = math.sqrt(dx * dx + dy * dy + dz * dz)
	if d <= r then
		return x, y, z
	end
	local k = r / d
	return cx + dx * k, cy + dy * k, cz + dz * k
end

-- the flight's direction from a level move (x, z: the Humanoid's MoveDirection, a world direction) and the vertical
-- input v (1 up, -1 down, 0 none), at most unit length, so a diagonal flies no faster than a straight line
function PhotoRules.fly(x: number, z: number, v: number): (number, number, number)
	local d = math.sqrt(x * x + v * v + z * z)
	if d > 1 then
		return x / d, v / d, z / d
	end
	return x, v, z
end

-- value moved by `by`, kept in min..max
function PhotoRules.step(value: number, by: number, min: number, max: number): number
	return math.clamp(value + by, min, max)
end

-- the look turned by a drag of (dx, dy) at rate k per unit (right turns right, down looks down), the pitch kept within
-- pitchMax of level
function PhotoRules.look(
	yaw: number,
	pitch: number,
	dx: number,
	dy: number,
	k: number,
	pitchMax: number
): (number, number)
	return yaw - dx * k, math.clamp(pitch - dy * k, -pitchMax, pitchMax)
end

-- a disc's look and whether it responds: in a lift car (inCar) the `off` look (a text role and a ring role) and no
-- press; else the `rest` look and a press. Returns the text role, the ring role and whether it responds. Only the
-- offline tests call it: the PHOTO disc is an EdgeDisc, Unavailable in a car.
export type Look = { role: string, ring: string }
function PhotoRules.disc(inCar: boolean, rest: Look, off: Look): (string, string, boolean)
	local l = if inCar then off else rest
	return l.role, l.ring, not inCar
end

-- whether a press that moved `moved` px in all and lasted `held` seconds is a tap
function PhotoRules.isTap(moved: number, held: number, slop: number, maxTime: number): boolean
	return moved < slop and held <= maxTime
end

-- the named fields of obj, copied
function PhotoRules.save(obj, fields: { string }): { [string]: any }
	local saved = {}
	for _, f in fields do
		saved[f] = obj[f]
	end
	return saved
end

-- the saved fields written back onto obj in `fields`' order; a field saved as nil (or dropped from saved) is left
-- as it is
function PhotoRules.restore(obj, saved: { [string]: any }, fields: { string })
	for _, f in fields do
		if saved[f] ~= nil then
			obj[f] = saved[f]
		end
	end
end

-- one gui, when Enabled, turned off and added to held (gui -> true), so release turns back on exactly those; run again
-- when its owner turns it back on mid photo mode, it is off again and still held
function PhotoRules.holdOne(held: { [any]: boolean }, gui: any)
	if gui.Enabled then
		held[gui] = true
		gui.Enabled = false
	end
end

-- a gui that left (its owner took it out of PlayerGui or destroyed it) dropped from held: it is not turned back on
function PhotoRules.drop(held: { [any]: boolean }, gui: any)
	held[gui] = nil
end

-- every held gui turned back on; held emptied
function PhotoRules.release(held: { [any]: boolean })
	for gui in held do
		gui.Enabled = true
	end
	table.clear(held)
end

-- the core UI's state by type (get(t) for each of types), then all of it off (set(all, false)); coreBack puts each
-- type back as it was
function PhotoRules.coreOff(
	types: { any },
	get: (any) -> boolean,
	set: (any, boolean) -> (),
	all: any
): { [any]: boolean }
	local was = {}
	for _, t in types do
		was[t] = get(t)
	end
	set(all, false)
	return was
end

function PhotoRules.coreBack(was: { [any]: boolean }, set: (any, boolean) -> ())
	for t, on in was do
		set(t, on)
	end
end

-- The marks a hint's text is written with (Kit.PhotoMode's HintLine, HintUnit, KeyOpen and KeyClose).
export type Marks = { line: string, unit: string, open: string, close: string }
-- One hint unit: its key caps (none for a gesture), its gesture word (only when it has no keys) and its action.
export type Hint = { keys: { string }, cue: string?, action: string? }

-- text with its leading and trailing spaces dropped
local function trim(text: string): string
	return (string.match(text, "^%s*(.-)%s*$")) :: string
end

-- `text` split at every plain `mark`
local function split(text: string, mark: string): { string }
	local parts, from = {}, 1
	while true do
		local at = string.find(text, mark, from, true)
		if at == nil then
			table.insert(parts, string.sub(text, from))
			return parts
		end
		table.insert(parts, string.sub(text, from, at - 1))
		from = at + #mark
	end
end

-- one unit's key caps (its leading open..close marks), then its words: the first word is the gesture when it has no
-- keys, the rest its action
local function unit(text: string, marks: Marks): Hint
	local keys, rest = {}, trim(text)
	while string.sub(rest, 1, #marks.open) == marks.open do
		local close = string.find(rest, marks.close, #marks.open + 1, true)
		if close == nil then
			break -- an unclosed cap: the rest reads as words
		end
		table.insert(keys, string.sub(rest, #marks.open + 1, close - 1))
		rest = trim(string.sub(rest, close + #marks.close))
	end
	local cue: string? = nil
	if #keys == 0 then
		local first, after = string.match(rest, "^(%S+)%s*(.*)$")
		cue, rest = first, if after ~= nil then after else ""
	end
	return { keys = keys, cue = cue, action = if rest ~= "" then rest else nil }
end

function PhotoRules.hints(text: string, marks: Marks): { { Hint } }
	local lines = {}
	for _, line in split(text, marks.line) do
		local units = {}
		for _, part in split(line, marks.unit) do
			if trim(part) ~= "" then
				table.insert(units, unit(part, marks))
			end
		end
		table.insert(lines, units)
	end
	return lines
end

function PhotoRules.valueWidth(widest: number, padX: number, grid: number): number
	return math.ceil((widest + 2 * padX) / grid) * grid
end

-- A group's sizes: its label's left padding, the gap between its parts and a minus or plus button's width.
export type GroupSizes = { padLeft: number, gap: number, button: number }
-- A group's parts, px from its left edge, and its width (the plus button ends it, flush with the round fill).
export type Group = { labelX: number, minusX: number, valueX: number, plusX: number, width: number }

function PhotoRules.group(labelW: number, valueW: number, s: GroupSizes): Group
	local minusX = s.padLeft + labelW + s.gap
	local valueX = minusX + s.button + s.gap
	local plusX = valueX + valueW + s.gap
	return { labelX = s.padLeft, minusX = minusX, valueX = valueX, plusX = plusX, width = plusX + s.button }
end

-- the length of a run of parts `sizes` long (a column's rows, a row's parts), `gap` apart, with `pad` before the first
-- and after the last
function PhotoRules.stack(sizes: { number }, gap: number, pad: number): number
	local total = 2 * pad
	for i, size in sizes do
		total += size
		if i > 1 then
			total += gap
		end
	end
	return total
end

-- A hint line's sizes: a key cap's side and one label line's height.
export type LineSizes = { keyCap: number, label: number }

function PhotoRules.lineHeights(lines: { { Hint } }, s: LineSizes): { number }
	local heights = {}
	for _, units in lines do
		local h = s.label
		for _, u in units do
			if #u.keys > 0 then
				h = math.max(s.keyCap, s.label)
			end
		end
		table.insert(heights, h)
	end
	return heights
end

-- The top plate's sizes: its padding above and below, the controls row's height, the gap between its sections, the
-- rule's thickness, the gap between hint lines and a hint line's sizes.
export type PlateSizes = {
	pad: number,
	controls: number,
	gap: number,
	rule: number,
	lineGap: number,
	keyCap: number,
	label: number,
	extraRows: number, -- the extras' rows (FILTER, FRAME), each as tall as the controls row, under it
}

function PhotoRules.topHeight(lines: { { Hint } }?, s: PlateSizes): number
	local column: { number } = { s.controls }
	for _ = 1, s.extraRows do
		table.insert(column, s.controls)
	end
	if lines ~= nil then
		local hint =
			PhotoRules.stack(PhotoRules.lineHeights(lines, { keyCap = s.keyCap, label = s.label }), s.lineGap, 0)
		table.insert(column, s.rule)
		table.insert(column, hint)
	end
	return PhotoRules.stack(column, s.gap, s.pad)
end

return PhotoRules
