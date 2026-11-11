-- Offline tests for the interior ambient zones (brief 13 item 24: the pure module studio/sky/client/Interior.luau).
-- Run from the repo root:
--     luau studio/sky/tests/interior.luau
-- It prints one line per test and ends with the totals; it exits with an error when a test fails. The zones, entries
-- and ease time below are the tests' own (Kit.Atmosphere.Interiors' shape, not its numbers), so the expectations
-- don't move when Kit is tuned.
local Interior = require("../client/Interior")

local passed, failed = 0, {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print("PASS  " .. name)
	else
		table.insert(failed, name)
		print("FAIL  " .. name .. ": " .. tostring(err))
	end
end

local function near(actual: number, expected: number, what: string)
	if math.abs(actual - expected) > 1e-9 then
		error(string.format("%s: expected %s, got %s", what, tostring(expected), tostring(actual)), 2)
	end
end

local function truthy(v, what: string)
	if not v then
		error(what, 2)
	end
end

local function v3(x, y, z)
	return { X = x, Y = y, Z = z }
end

-- an axis-aligned zone: centre (0, 5, 0), 20 x 10 x 30
local X, Y, Z = v3(1, 0, 0), v3(0, 1, 0), v3(0, 0, 1)
local hall = { pos = v3(0, 5, 0), x = X, y = Y, z = Z, size = v3(20, 10, 30), name = "Hall" }
-- the same box turned 45 degrees about Y, its centre at (100, 5, 0)
local r = math.sqrt(0.5)
local turned = { pos = v3(100, 5, 0), x = v3(r, 0, -r), y = Y, z = v3(r, 0, r), size = v3(10, 10, 2), name = "Hall" }
-- a darker zone overlapping the hall's east end
local cab = { pos = v3(8, 5, 0), x = X, y = Y, z = Z, size = v3(6, 10, 6), name = "Cab" }
local entries = {
	Hall = { AmbientScale = 0.5, Exposure = 0 },
	Cab = { AmbientScale = 0.2, Exposure = -0.1 },
	Dim = { AmbientScale = 0.5, Exposure = -0.3 },
}

test("inside: the centre, a face and a corner are in", function()
	truthy(Interior.inside(v3(0, 5, 0), hall.pos, X, Y, Z, hall.size), "centre")
	truthy(Interior.inside(v3(10, 5, 0), hall.pos, X, Y, Z, hall.size), "on the +X face")
	truthy(Interior.inside(v3(-10, 0, 15), hall.pos, X, Y, Z, hall.size), "a corner")
end)

test("inside: past any face is out", function()
	truthy(not Interior.inside(v3(10.01, 5, 0), hall.pos, X, Y, Z, hall.size), "past +X")
	truthy(not Interior.inside(v3(0, 10.01, 0), hall.pos, X, Y, Z, hall.size), "over the top")
	truthy(not Interior.inside(v3(0, -0.01, 0), hall.pos, X, Y, Z, hall.size), "under the floor")
	truthy(not Interior.inside(v3(0, 5, -15.01), hall.pos, X, Y, Z, hall.size), "past -Z")
end)

test("inside: a turned box tests along its own axes", function()
	-- 4 along its x axis (inside its half-width 5), 0 along z
	truthy(Interior.inside(v3(100 + 4 * r, 5, -4 * r), turned.pos, turned.x, turned.y, turned.z, turned.size),
		"along x")
	-- 4 along world X is 4r along both its x and its z: past its z half-depth 1
	truthy(not Interior.inside(v3(104, 5, 0), turned.pos, turned.x, turned.y, turned.z, turned.size),
		"world X past its depth")
end)

test("pick: inside one zone, its entry; outside all, nil", function()
	truthy(Interior.pick(v3(0, 5, 0), { hall, cab }, entries) == entries.Hall, "the hall")
	truthy(Interior.pick(v3(0, 50, 0), { hall, cab }, entries) == nil, "outside")
end)

test("pick: overlapping zones give the darkest, in either order", function()
	truthy(Interior.pick(v3(8, 5, 0), { hall, cab }, entries) == entries.Cab, "hall then cab")
	truthy(Interior.pick(v3(8, 5, 0), { cab, hall }, entries) == entries.Cab, "cab then hall")
	-- equal scales: the lower exposure
	local dim = { pos = hall.pos, x = X, y = Y, z = Z, size = hall.size, name = "Dim" }
	truthy(Interior.pick(v3(0, 5, 0), { hall, dim }, entries) == entries.Dim, "the lower exposure")
end)

test("pick: a zone naming no entry is ignored", function()
	local stray = { pos = hall.pos, x = X, y = Y, z = Z, size = hall.size, name = "Nowhere" }
	truthy(Interior.pick(v3(0, 5, 0), { stray }, entries) == nil, "no entry")
end)

test("step: going in eases to the entry over easeS, smoothstep", function()
	local s = Interior.new()
	local scale, exposure, moving = Interior.step(s, entries.Cab, 0.5, 1)
	-- half way: smoothstep(0.5) is 0.5
	near(scale, 1 + (0.2 - 1) * 0.5, "half-way scale")
	near(exposure, -0.1 * 0.5, "half-way exposure")
	truthy(moving, "still moving at half way")
	scale, exposure, moving = Interior.step(s, entries.Cab, 0.5, 1)
	near(scale, 0.2, "scale at easeS")
	near(exposure, -0.1, "exposure at easeS")
	truthy(not moving, "at rest at easeS")
	scale, exposure, moving = Interior.step(s, entries.Cab, 5, 1)
	near(scale, 0.2, "held")
	truthy(not moving, "at rest")
end)

test("step: going out eases back to the look unchanged", function()
	local s = Interior.new()
	Interior.step(s, entries.Hall, 2, 1)
	local scale, exposure, moving = Interior.step(s, nil, 0.25, 1)
	near(scale, 0.5 + (1 - 0.5) * (0.25 * 0.25 * (3 - 2 * 0.25)), "quarter-way out")
	truthy(moving, "moving")
	scale, exposure, moving = Interior.step(s, nil, 1, 1)
	near(scale, Interior.OUTSIDE.AmbientScale, "out")
	near(exposure, Interior.OUTSIDE.Exposure, "out exposure")
	truthy(not moving, "at rest")
end)

test("step: a change of target mid-ease starts from the values shown", function()
	local s = Interior.new()
	local mid = Interior.step(s, entries.Hall, 0.5, 1) -- 0.75
	local scale = Interior.step(s, nil, 0, 1) -- turned back: nothing has run yet
	near(scale, mid, "no jump on turning back")
	scale = Interior.step(s, nil, 1, 1)
	near(scale, 1, "back out after easeS")
end)

test("step: moving between two entries is smooth", function()
	local s = Interior.new()
	Interior.step(s, entries.Hall, 1, 1)
	local scale = Interior.step(s, entries.Cab, 0.5, 1)
	near(scale, 0.5 + (0.2 - 0.5) * 0.5, "half way from the hall to the cab")
end)

test("step: the same entry read again keeps its ease", function()
	local s = Interior.new()
	Interior.step(s, entries.Hall, 0.5, 1)
	local again = { AmbientScale = entries.Hall.AmbientScale, Exposure = entries.Hall.Exposure }
	local scale, _, moving = Interior.step(s, again, 0.5, 1)
	near(scale, 0.5, "finished, not restarted")
	truthy(not moving, "at rest")
end)

test("step: an ease time of 0 cuts", function()
	local s = Interior.new()
	local scale, _, moving = Interior.step(s, entries.Hall, 0, 0)
	near(scale, 0.5, "cut")
	truthy(not moving, "at rest")
end)

-- a shaped entry with Scale factors (Kit.Atmosphere.Interiors' Stadium shape, the tests' own numbers)
local bowl = {
	AmbientScale = 0.1,
	Exposure = -0.2,
	Scale = { Atmosphere = { Density = 0.2 }, Lighting = { EnvironmentSpecularScale = 0.5 } },
	Shape = "Round",
}
local haze = { AmbientScale = 1, Exposure = 0, Scale = { Atmosphere = { Density = 0.6 } } }

test("pick: a held entry counts with the boxes, the darkest winning", function()
	truthy(Interior.pick(v3(0, 50, 0), { hall }, entries, { bowl }) == bowl, "held alone, outside every box")
	truthy(Interior.pick(v3(0, 5, 0), { hall }, entries, { bowl }) == bowl, "darker than the hall")
	truthy(Interior.pick(v3(8, 5, 0), { hall, cab }, entries, { entries.Hall }) == entries.Cab, "the cab still wins")
	truthy(Interior.pick(v3(0, 5, 0), { hall }, entries, {}) == entries.Hall, "none held")
end)

test("shaped: the entries naming the shape", function()
	local all: { [string]: Interior.Entry } = { Hall = entries.Hall, Bowl = bowl :: Interior.Entry }
	local got = Interior.shaped(all, "Round")
	truthy(#got == 1 and got[1] == bowl, "the bowl")
	truthy(#Interior.shaped(all, "Square") == 0, "no other shape")
end)

test("step: Scale factors ease in from 1 and back out to 1", function()
	local s = Interior.new()
	local _, _, moving, scales = Interior.step(s, bowl, 0.5, 1)
	near(scales.Atmosphere.Density, 1 + (0.2 - 1) * 0.5, "half-way density")
	near(scales.Lighting.EnvironmentSpecularScale, 1 + (0.5 - 1) * 0.5, "half-way specular")
	truthy(moving, "moving")
	_, _, moving, scales = Interior.step(s, bowl, 0.5, 1)
	near(scales.Atmosphere.Density, 0.2, "in")
	truthy(not moving, "at rest in")
	_, _, moving, scales = Interior.step(s, nil, 0.5, 1)
	near(scales.Atmosphere.Density, 0.2 + (1 - 0.2) * 0.5, "half-way out")
	truthy(moving, "moving out")
	_, _, moving, scales = Interior.step(s, nil, 0.5, 1)
	near(scales.Atmosphere.Density, 1, "out")
	near(scales.Lighting.EnvironmentSpecularScale, 1, "specular out")
	truthy(not moving, "at rest out")
end)

test("step: an entry differing only in its Scale is a new target", function()
	local s = Interior.new()
	Interior.step(s, haze, 1, 1)
	local other = { AmbientScale = 1, Exposure = 0, Scale = { Atmosphere = { Density = 0.4 } } }
	local _, _, moving, scales = Interior.step(s, other, 0.5, 1)
	near(scales.Atmosphere.Density, 0.6 + (0.4 - 0.6) * 0.5, "half way to the new density")
	truthy(moving, "moving")
end)

test("step: the same Scale read again keeps its ease; a factor of 1 is a factor left out", function()
	local s = Interior.new()
	Interior.step(s, haze, 0.5, 1)
	local again = { AmbientScale = 1, Exposure = 0, Scale = { Atmosphere = { Density = 0.6, Haze = 1 } } }
	local _, _, moving, scales = Interior.step(s, again, 0.5, 1)
	near(scales.Atmosphere.Density, 0.6, "finished, not restarted")
	truthy(not moving, "at rest")
end)

test("step: moving between two Scale entries eases each factor from the one shown", function()
	local s = Interior.new()
	Interior.step(s, bowl, 1, 1)
	local _, _, _, scales = Interior.step(s, haze, 0.5, 1)
	near(scales.Atmosphere.Density, 0.2 + (0.6 - 0.2) * 0.5, "density toward the haze's")
	near(scales.Lighting.EnvironmentSpecularScale, 0.5 + (1 - 0.5) * 0.5, "specular toward 1, the haze has none")
end)

print(string.format("%d passed, %d failed", passed, #failed))
if #failed > 0 then
	error(#failed .. " test(s) failed: " .. table.concat(failed, ", "))
end
