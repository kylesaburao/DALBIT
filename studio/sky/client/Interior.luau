--!strict
-- The interior ambient zones' pure part (brief 13 item 24, brief 65; Kit.Atmosphere.Interiors), for SkyCycle: which
-- zone a point is in and the ease between zones. A zone is an oriented box: its centre `pos`, its unit axes `x`, `y`
-- and `z` (a CFrame's XVector, YVector and ZVector) and its `size` along them, with `name`, its entry's name. Vectors
-- are any tables with X, Y and Z (Vector3 in the client, plain tables in the tests). An entry is { AmbientScale,
-- Exposure, Scale?, Shape? }: the factor on Ambient and OutdoorAmbient and the step added to ExposureCompensation at
-- full weight; Scale, per group, per property, the factor on the look's value at full weight (a property left out is
-- a factor of 1); Shape, the name of a zone that is no box (Kit.Atmosphere.Interiors.Shapes), which the caller tests.
-- pick(point, zones, entries, held?): of the entries whose zones hold the point, and of `held` (entries whose shapes
-- the caller found holding it), the darkest (the lowest AmbientScale, then the lowest Exposure), or nil.
-- shaped(entries, shape): the entries whose Shape is `shape`, in no order.
-- step(state, entry, dt, easeS): eases state's values toward entry's (or toward OUTSIDE's with no entry) and returns
-- the ambient scale, the exposure step, whether they still move and the Scale factors shown (state.scales, updated in
-- place: read them before the next step). Each change of target (any value differing) starts a smoothstep ease of
-- easeS seconds from the values shown, so going in, going out and moving between two entries are all smooth.
-- ModuleScript at ReplicatedStorage.DalbitSky.Interior. Mirror of studio/sky/client/Interior.luau in the project folder.
local Interior = {}

-- anything with X, Y and Z: a Vector3 in the client, a plain table in the tests
export type Vec = Vector3 | { X: number, Y: number, Z: number }
-- per group (a class name), per property, a factor
export type Scales = { [string]: { [string]: number } }
-- an entry: Kit.Atmosphere.Interiors.Entries'
export type Entry = { AmbientScale: number, Exposure: number, Scale: Scales?, Shape: string? }
-- a zone: an oriented box and its entry's name
export type Zone = { pos: Vec, x: Vec, y: Vec, z: Vec, size: Vec, name: string? }
-- an ease's state (Interior.new)
export type State = {
	scale: number,
	exposure: number,
	scales: Scales,
	fromScale: number,
	fromExposure: number,
	fromScales: Scales,
	target: Entry,
	p: number,
}

-- a factor that changes nothing
local KEEP = 1

-- outside every zone: the look as the cycle made it (a factor of 1 and a step of 0 change nothing)
Interior.OUTSIDE = table.freeze({ AmbientScale = KEEP, Exposure = 0 }) :: Entry

-- point p inside the oriented box at pos with unit axes x, y, z and size (faces included)
function Interior.inside(p: Vec, pos: Vec, x: Vec, y: Vec, z: Vec, size: Vec): boolean
	local dx, dy, dz = p.X - pos.X, p.Y - pos.Y, p.Z - pos.Z
	local function along(a: Vec): number
		return math.abs(dx * a.X + dy * a.Y + dz * a.Z)
	end
	return along(x) <= size.X / 2 and along(y) <= size.Y / 2 and along(z) <= size.Z / 2
end

-- the darker of two entries
local function darker(a: Entry, b: Entry): boolean
	if a.AmbientScale ~= b.AmbientScale then
		return a.AmbientScale < b.AmbientScale
	end
	return a.Exposure < b.Exposure
end

function Interior.pick(point: Vec, zones: { Zone }, entries: { [string]: Entry }, held: { Entry }?): Entry?
	local best: Entry? = nil
	for _, zone in zones do
		local entry = if zone.name ~= nil then entries[zone.name] else nil
		if entry ~= nil and Interior.inside(point, zone.pos, zone.x, zone.y, zone.z, zone.size) then
			if best == nil or darker(entry, best) then
				best = entry
			end
		end
	end
	if held ~= nil then
		for _, entry in held do
			if best == nil or darker(entry, best) then
				best = entry
			end
		end
	end
	return best
end

function Interior.shaped(entries: { [string]: Entry }, shape: string): { Entry }
	local out: { Entry } = {}
	for _, entry in entries do
		if entry.Shape == shape then
			table.insert(out, entry)
		end
	end
	return out
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- s's factor for group's prop: 1 where s leaves it out
local function factor(s: Scales?, group: string, prop: string): number
	local props = if s ~= nil then s[group] else nil
	local f = if props ~= nil then props[prop] else nil
	return if f ~= nil then f else KEEP
end

-- whether every factor in a is the same in b (1 where b leaves it out)
local function within(a: Scales?, b: Scales?): boolean
	if a == nil then
		return true
	end
	for group, props in a do
		for prop, f in props do
			if factor(b, group, prop) ~= f then
				return false
			end
		end
	end
	return true
end

-- whether two entries give the same look: every value, a factor left out being 1
local function same(a: Entry, b: Entry): boolean
	return a.AmbientScale == b.AmbientScale
		and a.Exposure == b.Exposure
		and within(a.Scale, b.Scale)
		and within(b.Scale, a.Scale)
end

-- a copy of s
local function copy(s: Scales): Scales
	local out: Scales = {}
	for group, props in s do
		out[group] = table.clone(props)
	end
	return out
end

-- s's group table, made when missing
local function groupOf(s: Scales, group: string): { [string]: number }
	local props = s[group]
	if props == nil then
		props = {}
		s[group] = props
	end
	return props
end

-- a fresh state: outside, at rest
function Interior.new(): State
	local o = Interior.OUTSIDE
	return {
		scale = o.AmbientScale,
		exposure = o.Exposure, -- the values shown
		scales = {}, -- the Scale factors shown: every factor an entry has eased, 1 again once eased back out
		fromScale = o.AmbientScale,
		fromExposure = o.Exposure, -- where the ease in force started
		fromScales = {},
		target = o, -- the entry eased toward
		p = 1, -- how far the ease has run, 0..1
	}
end

function Interior.step(state: State, entry: Entry?, dt: number, easeS: number): (number, number, boolean, Scales)
	local target = if entry ~= nil then entry else Interior.OUTSIDE
	-- the same entry read again (SkySync reloaded) is the same target
	if not same(target, state.target) then
		state.fromScale, state.fromExposure = state.scale, state.exposure
		state.fromScales = copy(state.scales)
		state.target = target
		state.p = 0
	end
	state.p = if easeS > 0 then math.min(1, state.p + dt / easeS) else 1
	local k = smooth(state.p)
	state.scale = state.fromScale + (target.AmbientScale - state.fromScale) * k
	state.exposure = state.fromExposure + (target.Exposure - state.fromExposure) * k
	-- every factor shown or wanted, from the one shown when the ease started toward the target's (1 where either has
	-- none)
	local from, to = state.fromScales, target.Scale
	for group, props in from do
		local shown = groupOf(state.scales, group)
		for prop, f in props do
			shown[prop] = f + (factor(to, group, prop) - f) * k
		end
	end
	if to ~= nil then
		for group, props in to do
			local shown = groupOf(state.scales, group)
			for prop, f in props do
				local f0 = factor(from, group, prop)
				shown[prop] = f0 + (f - f0) * k
			end
		end
	end
	return state.scale, state.exposure, state.p < 1, state.scales
end

return table.freeze(Interior)
