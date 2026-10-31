-- A grill table's layout for the live setting (phase 6b1, decision 43; brief 22 A5): pure Luau on plain numbers, driven
-- by Setting and by the offline tests (tests/setting.luau). Points are the table top's (x, z): world X and Z, whatever
-- the caller's frame. Every piece on the top is a circle; the layout keeps the circles laid so far and the grill's, and
-- answers whether a new one fits (clear of them by cfg.Gap, on the top by `onTop`) and where the nearest free one is.
--
--   SettingLayout.new(cfg, cx, cz, panR, reach, onTop) -> layout
--       cfg: Kit.Food.Setting (Gap, Pitch); (cx, cz) the grill's centre and panR its pan's radius (a circle kept clear
--       of everything, its rim RimT wide past it: cfg.RimT); reach: how far from the centre spots are looked for;
--       onTop(x, z, r) -> boolean: the circle lies whole on the table top (the caller's rays; cached here per point)
--   layout:fits(x, z, r) -> boolean           clear of every circle laid and of the grill, and on the top
--   layout:clear(x, z, r) -> boolean          clear of them only (a spot already known to be on the top)
--   layout:take(x, z, r)                      lays a circle (whether or not it fits)
--   layout:nearest(r) -> x?, z?               the free grid point nearest the grill where a circle of r fits, taken;
--                                             nil when none does
--   layout:nearestShape(shape) -> x?, z?      the same for a piece of several circles: shape(x, z) -> { {x, z, r} } at
--                                             a grid point, every circle fitting; taken
--   layout:fitsAll(circles) -> boolean       every circle { x, z, r } fits among those laid (one piece's may overlap)
--   layout:takeAll(circles)                   lays them
--   layout:taken() -> { {x, z, r} }           the circles laid, in order (the grill's first)
-- Mirror of studio/services/ServerScriptService/DalbitFood/SettingLayout.luau in the project folder.
local SettingLayout = {}
SettingLayout.__index = SettingLayout

export type Circle = { number }
export type Layout = typeof(setmetatable(
	{} :: {
		cfg: any,
		circles: { Circle },
		grid: { Circle },
		onTop: (number, number, number) -> boolean,
		tops: { [number]: { [number]: boolean } },
	},
	SettingLayout
))

function SettingLayout.new(cfg, cx: number, cz: number, panR: number, reach: number,
	onTop: (number, number, number) -> boolean): Layout
	local self = setmetatable({
		cfg = cfg,
		-- the grill: its pan and the rim past it
		circles = { { cx, cz, panR + cfg.RimT } },
		grid = {},
		onTop = onTop,
		tops = {},
	}, SettingLayout)
	-- the grid round the centre within reach, nearest first (ties by angle, so the order is fixed)
	local n = math.ceil(reach / cfg.Pitch)
	for i = -n, n do
		for j = -n, n do
			local dx, dz = i * cfg.Pitch, j * cfg.Pitch
			local d = math.sqrt(dx * dx + dz * dz)
			if d <= reach then
				table.insert(self.grid, { cx + dx, cz + dz, d, math.atan2(dz, dx) })
			end
		end
	end
	table.sort(self.grid, function(a, b)
		if a[3] ~= b[3] then
			return a[3] < b[3]
		end
		return a[4] < b[4]
	end)
	return self
end

function SettingLayout.clear(self: Layout, x: number, z: number, r: number): boolean
	local gap = self.cfg.Gap
	for _, c in self.circles do
		local dx, dz = x - c[1], z - c[2]
		local need = r + c[3] + gap
		if dx * dx + dz * dz < need * need then
			return false
		end
	end
	return true
end

-- onTop for a grid point, cached by the point's index and r
local function topAt(self: Layout, i: number, r: number): boolean
	local byR = self.tops[r]
	if not byR then
		byR = {}
		self.tops[r] = byR
	end
	local v = byR[i]
	if v == nil then
		local g = self.grid[i]
		v = self.onTop(g[1], g[2], r)
		byR[i] = v
	end
	return v
end

function SettingLayout.fits(self: Layout, x: number, z: number, r: number): boolean
	return self:clear(x, z, r) and self.onTop(x, z, r)
end

function SettingLayout.take(self: Layout, x: number, z: number, r: number)
	table.insert(self.circles, { x, z, r })
end

function SettingLayout.nearest(self: Layout, r: number): (number?, number?)
	for i, g in self.grid do
		if self:clear(g[1], g[2], r) and topAt(self, i, r) then
			self:take(g[1], g[2], r)
			return g[1], g[2]
		end
	end
	return nil, nil
end

function SettingLayout.nearestShape(self: Layout, shape: (number, number) -> { Circle }): (number?, number?)
	for _, g in self.grid do
		local circles = shape(g[1], g[2])
		local ok = true
		for _, c in circles do
			if not self:clear(c[1], c[2], c[3]) then
				ok = false
				break
			end
		end
		if ok and self:fitsAll(circles) then
			self:takeAll(circles)
			return g[1], g[2]
		end
	end
	return nil, nil
end

function SettingLayout.fitsAll(self: Layout, circles: { Circle }): boolean
	for _, c in circles do
		if not self:fits(c[1], c[2], c[3]) then
			return false
		end
	end
	return true
end

function SettingLayout.takeAll(self: Layout, circles: { Circle })
	for _, c in circles do
		self:take(c[1], c[2], c[3])
	end
end

function SettingLayout.taken(self: Layout): { Circle }
	return self.circles
end

return SettingLayout
