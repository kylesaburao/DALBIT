-- Snapshot of a build: one line per BasePart, per Light and per audio instance (AudioPlayer,
-- AudioEmitter, AudioFader, AudioFilter, Wire) under a root, without names, sorted by the full
-- line text, so two builds of the same geometry give the same text whatever their instance names
-- and hierarchy. The last line is "count <n> checksum <sum>", where sum is the rolling checksum
-- (docs/TOOLING.md) over every byte before that line.
-- Gates use rows (a count and checksum per row of the hierarchy, and the total) and diff (the
-- changed lines between two roots), so only numbers and changed lines leave Studio.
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

-- What a wire end is: a player by its asset, an emitter by its part's position, else its class.
local function audioEnd(a)
	if not a then
		return "-"
	elseif a:IsA("AudioPlayer") then
		return a.Asset
	elseif a:IsA("AudioEmitter") then
		return "emitter@" .. (a.Parent:IsA("BasePart") and vec(a.Parent.Position) or "-")
	end
	return a.ClassName
end

local function audioLine(a)
	local s
	if a:IsA("AudioPlayer") then
		s = { "AudioPlayer", a.Asset, "volume", num(a.Volume), "looping", tostring(a.Looping), "autoplay", tostring(a.AutoPlay) }
	elseif a:IsA("AudioEmitter") then
		local b = a.DistanceAttenuationBounds
		s = { "AudioEmitter", a.DistanceAttenuationMode.Name, "bounds", num(b.Min) .. "," .. num(b.Max), "at", audioEnd(a) }
	elseif a:IsA("AudioFader") then
		s = { "AudioFader", "volume", num(a.Volume) }
	elseif a:IsA("AudioFilter") then
		s = { "AudioFilter", a.FilterType.Name, "frequency", num(a.Frequency) }
	else
		s = { "Wire", audioEnd(a.SourceInstance), "->", audioEnd(a.TargetInstance) }
	end
	return "audio " .. table.concat(s, " ")
end

local function isAudio(d)
	return d:IsA("AudioPlayer") or d:IsA("AudioEmitter") or d:IsA("AudioFader") or d:IsA("AudioFilter") or d:IsA("Wire")
end

-- Rolling checksum over the bytes of s (the recipe in docs/TOOLING.md).
function Snapshot.sum(s)
	local sum = 0
	for i = 1, #s do
		sum = (sum * 31 + string.byte(s, i)) % 1000000007
	end
	return sum
end

-- The snapshot line of d, or nil when d is not a part, light or audio instance.
local function lineOf(d)
	if d:IsA("BasePart") then
		return partLine(d)
	elseif d:IsA("Light") then
		return lightLine(d)
	elseif isAudio(d) then
		return audioLine(d)
	end
	return nil
end
Snapshot.line = lineOf

-- Sorted lines as one text, each line ending in a newline.
local function body(sorted)
	return table.concat(sorted, "\n") .. "\n"
end

-- The sorted lines, without the count line.
function Snapshot.lines(root)
	local out = {}
	for _, d in root:GetDescendants() do
		local line = lineOf(d)
		if line then
			table.insert(out, line)
		end
	end
	table.sort(out)
	return out
end

-- Full snapshot text: the sorted lines, each ending in a newline, then the count line.
function Snapshot.take(root)
	local lines = Snapshot.lines(root)
	local text = body(lines)
	return text .. "count " .. #lines .. " checksum " .. Snapshot.sum(text) .. "\n"
end

-- Row keys. ROOT holds lines with no Folder (or row Model) above them; TOTAL is the whole root.
-- A name on a key path is not empty, has no "/" (the separator), "|" (diff's separator) or newline,
-- and does not start with "(", so neither sentinel can match a real path.
local ROOT, TOTAL = "(root)", "(total)"

-- Most diff lines one call returns, so the result stays small enough for one execute_luau return.
Snapshot.DIFF_CAP = 200

-- The row key of instances whose parent is p: the names of the Folders from root down to p,
-- joined by "/", stopping at the first ancestor that is not a Folder; with modelRows, when that
-- ancestor is a Model its name ends the key. Cached per parent.
local function rowKey(root, p, modelRows, cache)
	local key = cache[p]
	if key then
		return key
	end
	local chain = {}
	local a = p
	while a ~= root do
		table.insert(chain, 1, a)
		a = a.Parent
	end
	local names = {}
	for _, c in chain do
		local isFolder = c:IsA("Folder")
		if isFolder or (modelRows and c:IsA("Model")) then
			assert(c.Name ~= "" and not c.Name:find("[/|\n]") and c.Name:sub(1, 1) ~= "(", "Snapshot: bad name for a row key: " .. c:GetFullName())
			table.insert(names, c.Name)
		end
		if not isFolder then
			break
		end
	end
	key = #names > 0 and table.concat(names, "/") or ROOT
	cache[p] = key
	return key
end

-- Every line under root, and the lines of each row key (unsorted).
local function collect(root, modelRows)
	assert(type(modelRows) == "boolean", "Snapshot: modelRows must be true or false")
	local all, byKey, cache = {}, {}, {}
	for _, d in root:GetDescendants() do
		local line = lineOf(d)
		if line then
			local key = rowKey(root, d.Parent, modelRows, cache)
			byKey[key] = byKey[key] or {}
			table.insert(byKey[key], line)
			table.insert(all, line)
		end
	end
	return all, byKey
end

local function sortedKeys(...)
	local seen, keys = {}, {}
	for _, t in { ... } do
		for k in t do
			if not seen[k] then
				seen[k] = true
				table.insert(keys, k)
			end
		end
	end
	table.sort(keys)
	return keys
end

local function row(key, lines)
	table.sort(lines)
	return key .. " count " .. #lines .. " checksum " .. Snapshot.sum(body(lines)) .. "\n"
end

-- Element sums: one row per Model under root whose name is a key of `ids` (a set of element names, such as
-- Kit.HallGear.Names.Model's values), in name order, each "<name> count <n> checksum <sum>\n" over the lines of every part
-- and light inside that Model. An element rebuilds when its row changes, and a deploy's expected diff is the rows that
-- differ. A name in `ids` with no Model under root is an error (a unit that was never built).
function Snapshot.elements(root, ids)
	local found = {}
	for _, d in root:GetDescendants() do
		if d:IsA("Model") and ids[d.Name] then
			assert(not found[d.Name], "Snapshot.elements: two Models named " .. d.Name)
			found[d.Name] = Snapshot.lines(d)
		end
	end
	local names = {}
	for name in ids do
		assert(found[name], "Snapshot.elements: no Model named " .. name)
		table.insert(names, name)
	end
	table.sort(names)
	local out = {}
	for _, name in names do
		table.insert(out, row(name, found[name]))
	end
	return table.concat(out)
end

-- One row per key in key order, then the total row (equal to take's count line), each
-- "<key> count <n> checksum <sum>\n". Building and the slice pass modelRows false (a row per
-- system, zone and Props folder); the context passes true (a row per tower, OwnTower, Taxis).
function Snapshot.rows(root, modelRows)
	local all, byKey = collect(root, modelRows)
	local out = {}
	for _, key in sortedKeys(byKey) do
		table.insert(out, row(key, byKey[key]))
	end
	table.insert(out, row(TOTAL, all))
	return table.concat(out)
end

-- The lines that differ between reference a and candidate b, row by row: both totals, then
-- "rows changed <k> removed <r> added <s>", then at most cap (DIFF_CAP) lines
-- "- <key> | <line>" (only in a) or "+ <key> | <line>" (only in b), in key order.
function Snapshot.diff(a, b, modelRows, cap)
	cap = cap or Snapshot.DIFF_CAP
	local allA, rowsA = collect(a, modelRows)
	local allB, rowsB = collect(b, modelRows)
	local out, changed, removed, added = {}, 0, 0, 0
	local function emit(sign, key, line)
		if #out < cap then
			table.insert(out, sign .. " " .. key .. " | " .. line .. "\n")
		end
	end
	for _, key in sortedKeys(rowsA, rowsB) do
		local x, y = rowsA[key] or {}, rowsB[key] or {}
		table.sort(x)
		table.sort(y)
		local i, j, before = 1, 1, removed + added
		while i <= #x or j <= #y do
			local p, q = x[i], y[j]
			if q == nil or (p ~= nil and p < q) then
				emit("-", key, p)
				removed += 1
				i += 1
			elseif p == nil or q < p then
				emit("+", key, q)
				added += 1
				j += 1
			else
				i += 1
				j += 1
			end
		end
		if removed + added > before then
			changed += 1
		end
	end
	return "a " .. row(TOTAL, allA) .. "b " .. row(TOTAL, allB)
		.. "rows changed " .. changed .. " removed " .. removed .. " added " .. added .. "\n"
		.. table.concat(out)
end

return Snapshot
