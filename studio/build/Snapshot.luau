-- Snapshot of a build: one line per BasePart and per Light under a root, without
-- names, sorted by the full line text, so two builds of the same geometry give the
-- same text whatever their instance names and hierarchy. The last line is
-- "count <n> checksum <sum>", where sum is the rolling checksum (docs/TOOLING.md)
-- over every byte before that line.
-- Mirror of studio/build/Snapshot.luau in the project folder.
local Snapshot = {}

-- Numbers are rounded to 0.001; -0 is written as 0.
local function num(v)
	local s = string.format("%.3f", v)
	if s == "-0.000" then
		s = "0.000"
	end
	return s
end

local function vec(v)
	return num(v.X) .. "," .. num(v.Y) .. "," .. num(v.Z)
end

local function rgb(c)
	local function i(v)
		return tostring(math.floor(v * 255 + 0.5))
	end
	return i(c.R) .. "," .. i(c.G) .. "," .. i(c.B)
end

local function partLine(p)
	local class = p.ClassName
	if p:IsA("Part") then
		class = class .. "/" .. p.Shape.Name
	end
	local s = table.concat({
		"part", class, p.Material.Name,
		"rgb", rgb(p.Color),
		"t", num(p.Transparency),
		"refl", num(p.Reflectance),
		"anchored", tostring(p.Anchored),
		"collide", tostring(p.CanCollide),
		"touch", tostring(p.CanTouch),
		"shadow", tostring(p.CastShadow),
		"pos", vec(p.Position),
		"size", vec(p.Size),
		"ori", vec(p.Orientation),
	}, " ")
	if p:IsA("UnionOperation") then
		s ..= " usePartColor " .. tostring(p.UsePartColor)
	end
	return s
end

local function lightLine(l)
	local spot = l:IsA("SpotLight") or l:IsA("SurfaceLight")
	local at = l.Parent:IsA("BasePart") and vec(l.Parent.Position) or "-"
	return table.concat({
		"light", l.ClassName,
		"rgb", rgb(l.Color),
		"brightness", num(l.Brightness),
		"range", num(l.Range),
		"angle", spot and num(l.Angle) or "-",
		"face", spot and l.Face.Name or "-",
		"shadows", tostring(l.Shadows),
		"at", at,
	}, " ")
end

-- Rolling checksum over the bytes of s (the recipe in docs/TOOLING.md).
function Snapshot.sum(s)
	local sum = 0
	for i = 1, #s do
		sum = (sum * 31 + string.byte(s, i)) % 1000000007
	end
	return sum
end

-- The sorted lines, without the count line.
function Snapshot.lines(root)
	local out = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(out, partLine(d))
		elseif d:IsA("Light") then
			table.insert(out, lightLine(d))
		end
	end
	table.sort(out)
	return out
end

-- Full snapshot text: the sorted lines, each ending in a newline, then the count line.
function Snapshot.take(root)
	local lines = Snapshot.lines(root)
	local body = table.concat(lines, "\n") .. "\n"
	return body .. "count " .. #lines .. " checksum " .. Snapshot.sum(body) .. "\n"
end

return Snapshot
