-- The interior ambient zones' pure part (brief 13 item 24; Kit.Atmosphere.Interiors), for SkyCycle: which zone a
-- point is in and the ease between zones. A zone is an oriented box: its centre `pos`, its unit axes `x`, `y` and `z`
-- (a CFrame's XVector, YVector and ZVector) and its `size` along them, with `name`, its entry's name. Vectors are any
-- tables with X, Y and Z (Vector3 in the client, plain tables in the tests). An entry is { AmbientScale, Exposure }:
-- the factor on Ambient and OutdoorAmbient and the step added to ExposureCompensation at full weight.
-- pick(point, zones, entries): of the entries whose zones hold the point, the darkest (the lowest AmbientScale, then
-- the lowest Exposure), or nil outside every zone.
-- step(state, entry, dt, easeS): eases state's values toward entry's (or toward OUTSIDE's with no entry) and returns
-- the scale, the exposure step and whether they still move. Each change of target starts a smoothstep ease of easeS
-- seconds from the values shown, so going in, going out and moving between two entries are all smooth.
-- ModuleScript at ReplicatedStorage.DalbitSky.Interior. Mirror of studio/sky/client/Interior.luau in the project folder.
local Interior = {}

-- outside every zone: the look as the cycle made it (a factor of 1 and a step of 0 change nothing)
Interior.OUTSIDE = { AmbientScale = 1, Exposure = 0 }

-- point p inside the oriented box at pos with unit axes x, y, z and size (faces included)
function Interior.inside(p, pos, x, y, z, size): boolean
	local dx, dy, dz = p.X - pos.X, p.Y - pos.Y, p.Z - pos.Z
	local function along(a)
		return math.abs(dx * a.X + dy * a.Y + dz * a.Z)
	end
	return along(x) <= size.X / 2 and along(y) <= size.Y / 2 and along(z) <= size.Z / 2
end

-- the darker of two entries
local function darker(a, b)
	if a.AmbientScale ~= b.AmbientScale then
		return a.AmbientScale < b.AmbientScale
	end
	return a.Exposure < b.Exposure
end

function Interior.pick(point, zones, entries)
	local best = nil
	for _, zone in zones do
		local entry = entries[zone.name]
		if entry and Interior.inside(point, zone.pos, zone.x, zone.y, zone.z, zone.size) then
			if not best or darker(entry, best) then
				best = entry
			end
		end
	end
	return best
end

local function smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- a fresh state: outside, at rest
function Interior.new()
	local o = Interior.OUTSIDE
	return {
		scale = o.AmbientScale, exposure = o.Exposure, -- the values shown
		fromScale = o.AmbientScale, fromExposure = o.Exposure, -- where the ease in force started
		target = o, -- the entry eased toward
		p = 1, -- how far the ease has run, 0..1
	}
end

function Interior.step(state, entry, dt: number, easeS: number): (number, number, boolean)
	local target = entry or Interior.OUTSIDE
	-- the same entry read again (SkySync reloaded) is the same target
	if target.AmbientScale ~= state.target.AmbientScale or target.Exposure ~= state.target.Exposure then
		state.fromScale, state.fromExposure = state.scale, state.exposure
		state.target = target
		state.p = 0
	end
	state.p = if easeS > 0 then math.min(1, state.p + dt / easeS) else 1
	local k = smooth(state.p)
	state.scale = state.fromScale + (target.AmbientScale - state.fromScale) * k
	state.exposure = state.fromExposure + (target.Exposure - state.fromExposure) * k
	return state.scale, state.exposure, state.p < 1
end

return Interior
