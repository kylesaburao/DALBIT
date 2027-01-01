--!strict
-- Pure camera-distance policy for static rack fittings. The client owns one State
-- and supplies positions in world studs. An added fitting starts visible. The
-- callback applies transitions only, restoring hidden fittings on remove or clear.
-- step returns the number of fitting distances and grid cells examined.
-- Tests: tests/data_centre_rack_detail.luau
local ProximityGate = require("./ProximityGate")
local Detail = {}

-- Metres from the fitting centre. Leave a band for camera movement in the aisle.
Detail.Near = 15
Detail.Far = 20
-- Spread bulk changes over several updates. Distance arithmetic is cheaper
-- than writing instance properties, so allow more checks than changes.
Detail.Budget = 96
Detail.Checks = 4 * Detail.Budget

type Fitting = { x: number, y: number, z: number, cell: string, index: number, visible: boolean }
type Cell<T> = { x: number, z: number, priority: number, keys: { T }, cursor: number, due: number }
export type State<T> = {
	apply: (T, boolean) -> (),
	near: number,
	far: number,
	fittings: { [T]: Fitting },
	cells: { [string]: Cell<T> },
	work: { Cell<T> },
	x: number,
	y: number,
	z: number,
	travel: number,
	due: number,
	pending: boolean,
}

function Detail.new<T>(metresPerStud: number, apply: (T, boolean) -> ()): State<T>
	return {
		apply = apply,
		near = Detail.Near / metresPerStud,
		far = Detail.Far / metresPerStud,
		fittings = {},
		cells = {},
		work = {},
		x = 0,
		y = 0,
		z = 0,
		travel = 0,
		due = math.huge,
		pending = false,
	}
end

function Detail.add<T>(state: State<T>, key: T, x: number, y: number, z: number)
	if state.fittings[key] ~= nil then
		return
	end
	-- All racks stand on one floor. Group adjacent cabinets for scheduling
	-- only, keeping the exact 3D position of each fitting for visibility.
	local side = state.near / 2
	local i, j = math.floor(x / side), math.floor(z / side)
	local id = `{i},{j}`
	local cell = state.cells[id]
	if cell == nil then
		cell = { x = (i + 0.5) * side, z = (j + 0.5) * side, priority = 0, keys = {}, cursor = 1, due = math.huge }
		state.cells[id] = cell
	end
	table.insert(cell.keys, key)
	state.fittings[key] = { x = x, y = y, z = z, cell = id, index = #cell.keys, visible = true }
	state.pending = true
end

function Detail.remove<T>(state: State<T>, key: T)
	local part = state.fittings[key]
	if part == nil then
		return
	end
	local cell = state.cells[part.cell]
	local keys = cell.keys
	local last = keys[#keys]
	keys[part.index] = last
	state.fittings[last].index = part.index
	keys[#keys] = nil
	-- A pending tail may have moved behind the cursor.
	cell.cursor = math.min(cell.cursor, part.index)
	if #keys == 0 then
		state.cells[part.cell] = nil
	end
	state.fittings[key] = nil
	if not part.visible then
		state.apply(key, true)
	end
end

function Detail.clear<T>(state: State<T>)
	for key, part in state.fittings do
		if not part.visible then
			state.apply(key, true)
		end
	end
	table.clear(state.fittings)
	table.clear(state.cells)
	state.pending = false
	state.due = math.huge
end

local function distance(dx: number, dy: number, dz: number): number
	return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function nearer<T>(a: Cell<T>, b: Cell<T>): boolean
	return a.priority < b.priority
end

-- A fitting cannot cross its next threshold before the camera travels at
-- least its remaining distance to that threshold. Keep the earliest such
-- distance per cell, then across cells, to skip whole groups on small moves.
local function schedule<T>(state: State<T>, moved: number): number
	local count = 0
	state.due = math.huge
	for _, cell in state.cells do
		count += 1
		if moved > 0 and state.travel >= cell.due then
			cell.cursor = 1
			cell.due = math.huge
		end
		if cell.cursor <= #cell.keys then
			local dx, dz = state.x - cell.x, state.z - cell.z
			cell.priority = dx * dx + dz * dz
			table.insert(state.work, cell)
		else
			state.due = math.min(state.due, cell.due)
		end
	end
	-- Reorder pending work around the current camera, including mid-burst teleports.
	table.sort(state.work, nearer)
	return count
end

function Detail.step<T>(state: State<T>, x: number, y: number, z: number): (number, number)
	local moved = distance(x - state.x, y - state.y, z - state.z)
	state.x, state.y, state.z = x, y, z
	state.travel += moved
	if not state.pending and (moved == 0 or state.travel < state.due) then
		return 0, 0
	end

	local cells = schedule(state, moved)
	local checked, changed = 0, 0
	state.pending = false
	for _, cell in state.work do
		while cell.cursor <= #cell.keys do
			if checked == Detail.Checks or changed == Detail.Budget then
				state.pending = true
				table.clear(state.work)
				return checked, cells
			end
			local key = cell.keys[cell.cursor]
			local part = state.fittings[key]
			local d = distance(part.x - x, part.y - y, part.z - z)
			local visible = ProximityGate.decide(part.visible, d, state.near, state.far - state.near)
			if visible ~= part.visible then
				part.visible = visible
				state.apply(key, visible)
				changed += 1
			end
			local margin = if visible then state.far - d else d - state.near
			cell.due = math.min(cell.due, state.travel + margin)
			cell.cursor += 1
			checked += 1
		end
		state.due = math.min(state.due, cell.due)
	end
	table.clear(state.work)
	return checked, cells
end

return table.freeze(Detail)
