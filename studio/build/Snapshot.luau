--!strict
-- Snapshot of a build: one line per BasePart, per Light and per audio instance (AudioPlayer,
-- AudioEmitter, AudioFader, AudioFilter, Wire) under a root, without names, sorted by the full
-- line text, so two builds of the same geometry give the same text whatever their instance names
-- and hierarchy. The last line is "count <n> checksum <sum>", where sum is the rolling checksum
-- (docs/TOOLING.md) over every byte before that line.
-- Gates use rows (a count and checksum per row of the hierarchy, and the total) and diff (the
-- changed lines between two roots), so only numbers and changed lines leave Studio.
-- The Building's own frame: take, lines, rows, diff and elements take an optional last argument, a building frame
-- (studio/build/BuildingFrame.luau's Frame; for the Building pass Kit.Building, for any other root nothing). With it,
-- each part's pos, a light's at and an emitter's at are the point in construction space (Kit.world's: the world point
-- taken back through the frame to plate terms, then mapped as Kit.world maps them), and ori is the Orientation with
-- the frame's yaw taken off its Y (BuildingFrame.worldYawToPlate: a yaw-only frame turns R = Ry(Y)Rx(X)Rz(Z) to
-- Ry(Y + yaw)Rx(X)Rz(Z)), so the rows read the same wherever the Building stands. At the identity frame the lines are
-- the plain lines byte for byte. Snapshot.line and Snapshot.sum take no frame. The frame's module and Kit (for
-- Kit.Y0) are required only when a frame is passed, so a caller that loads Snapshot alone (the Seoul tools' tests)
-- needs neither.
-- Snapshot.diffPages(a,b,modelRows,cap?,frame?) captures one immutable comparison. Read every page in order.
-- Mirror of studio/build/Snapshot.luau in the project folder.
local Snapshot = {}

-- BuildingFrame.Frame's shape (studio/build/BuildingFrame.luau, its one definition), named here because the module is
-- required only when a frame is passed; a field that drifts fails the type check where the frame is handed on.
type Frame = {
	plateX: number,
	plateY: number,
	siteX: number,
	siteY: number,
	yaw: number,
	y0: number,
}

-- Numbers are rounded to 0.001; -0 is written as 0.
local function num(v: number): string
	local s = string.format("%.3f", v)
	if s == "-0.000" then
		s = "0.000"
	end
	return s
end

local function vec(v: Vector3): string
	return num(v.X) .. "," .. num(v.Y) .. "," .. num(v.Z)
end

-- How a point and an orientation are written: as they are (no frame), or in the building's frame.
type Place = { point: (Vector3) -> string, orientation: (Vector3) -> string }

local PLAIN: Place = table.freeze({ point = vec, orientation = vec })

local function placeOf(frame: Frame?): Place
	if frame == nil then
		return PLAIN
	end
	local f: Frame = frame
	local BuildingFrame = require("./BuildingFrame")
	local construction: Frame = table.freeze({
		plateX = 0,
		plateY = 0,
		siteX = 0,
		siteY = 0,
		yaw = 0,
		y0 = require("./Kit").Y0,
	})
	return table.freeze({
		point = function(v: Vector3): string
			local x, y, z = BuildingFrame.worldToPlate(f, v.X, v.Y, v.Z)
			local cx, cy, cz = BuildingFrame.plateToWorld(construction, x, y, z)
			return num(cx) .. "," .. num(cy) .. "," .. num(cz)
		end,
		orientation = function(v: Vector3): string
			return num(v.X) .. "," .. num(BuildingFrame.worldYawToPlate(f, v.Y)) .. "," .. num(v.Z)
		end,
	})
end

local function rgb(c: Color3): string
	local function i(v: number): string
		return tostring(math.floor(v * 255 + 0.5))
	end
	return i(c.R) .. "," .. i(c.G) .. "," .. i(c.B)
end

local function partLine(p: BasePart, place: Place): string
	local class = p.ClassName
	if p:IsA("Part") then
		class = class .. "/" .. (p :: Part).Shape.Name
	end
	local s = table.concat({
		"part",
		class,
		p.Material.Name,
		"rgb",
		rgb(p.Color),
		"t",
		num(p.Transparency),
		"refl",
		num(p.Reflectance),
		"anchored",
		tostring(p.Anchored),
		"collide",
		tostring(p.CanCollide),
		"touch",
		tostring(p.CanTouch),
		"shadow",
		tostring(p.CastShadow),
		"pos",
		place.point(p.Position),
		"size",
		vec(p.Size),
		"ori",
		place.orientation(p.Orientation),
	}, " ")
	if p:IsA("UnionOperation") then
		s ..= " usePartColor " .. tostring((p :: UnionOperation).UsePartColor)
	end
	return s
end

-- The point of the part an instance sits in, or "-".
local function partAt(d: Instance, place: Place): string
	local parent = d.Parent
	if parent ~= nil and parent:IsA("BasePart") then
		return place.point((parent :: BasePart).Position)
	end
	return "-"
end

local function lightLine(l: Light, place: Place): string
	local spot = l:IsA("SpotLight") or l:IsA("SurfaceLight")
	-- every light kind here has a Range; SpotLight and SurfaceLight share Angle and Face too
	local cone = l :: SpotLight
	local at = partAt(l, place)
	return table.concat({
		"light",
		l.ClassName,
		"rgb",
		rgb(l.Color),
		"brightness",
		num(l.Brightness),
		"range",
		num(cone.Range),
		"angle",
		if spot then num(cone.Angle) else "-",
		"face",
		if spot then cone.Face.Name else "-",
		"shadows",
		tostring(l.Shadows),
		"at",
		at,
	}, " ")
end

-- What a wire end is: a player by its asset, an emitter by its part's position, else its class.
local function audioEnd(a: Instance?, place: Place): string
	if a == nil then
		return "-"
	elseif a:IsA("AudioPlayer") then
		return (a :: AudioPlayer).Asset
	elseif a:IsA("AudioEmitter") then
		return "emitter@" .. partAt(a, place)
	end
	return a.ClassName
end

local function audioLine(a: Instance, place: Place): string
	local s: { string }
	if a:IsA("AudioPlayer") then
		local player = a :: AudioPlayer
		s = {
			"AudioPlayer",
			player.Asset,
			"volume",
			num(player.Volume),
			"looping",
			tostring(player.Looping),
			"autoplay",
			tostring(player.AutoPlay),
		}
	elseif a:IsA("AudioEmitter") then
		local emitter = a :: AudioEmitter
		local b = emitter.DistanceAttenuationBounds
		s = {
			"AudioEmitter",
			emitter.DistanceAttenuationMode.Name,
			"bounds",
			num(b.Min) .. "," .. num(b.Max),
			"at",
			audioEnd(a, place),
		}
	elseif a:IsA("AudioFader") then
		s = { "AudioFader", "volume", num((a :: AudioFader).Volume) }
	elseif a:IsA("AudioFilter") then
		local filter = a :: AudioFilter
		s = { "AudioFilter", filter.FilterType.Name, "frequency", num(filter.Frequency) }
	else
		local wire = a :: Wire
		s = { "Wire", audioEnd(wire.SourceInstance, place), "->", audioEnd(wire.TargetInstance, place) }
	end
	return "audio " .. table.concat(s, " ")
end

local function isAudio(d: Instance): boolean
	return d:IsA("AudioPlayer") or d:IsA("AudioEmitter") or d:IsA("AudioFader") or d:IsA("AudioFilter") or d:IsA("Wire")
end

-- Rolling checksum over the bytes of s (the recipe in docs/TOOLING.md).
function Snapshot.sum(s: string): number
	local sum = 0
	for i = 1, #s do
		sum = (sum * 31 + string.byte(s, i)) % 1000000007
	end
	return sum
end

-- The snapshot line of d (written as `place` writes points and orientations), or nil when d is not a part, light or
-- audio instance.
local function placedLine(d: Instance, place: Place): string?
	if d:IsA("BasePart") then
		return partLine(d :: BasePart, place)
	elseif d:IsA("Light") then
		return lightLine(d :: Light, place)
	elseif isAudio(d) then
		return audioLine(d, place)
	end
	return nil
end

-- The snapshot line of d as it stands, or nil.
function Snapshot.line(d: Instance): string?
	return placedLine(d, PLAIN)
end

-- Sorted lines as one text, each line ending in a newline.
local function body(sorted: { string }): string
	return table.concat(sorted, "\n") .. "\n"
end

-- The sorted lines, without the count line.
local function placedLines(root: Instance, place: Place): { string }
	local out = {}
	for _, d in root:GetDescendants() do
		local line = placedLine(d, place)
		if line then
			table.insert(out, line)
		end
	end
	table.sort(out)
	return out
end

function Snapshot.lines(root: Instance, frame: Frame?): { string }
	return placedLines(root, placeOf(frame))
end

-- Full snapshot text: the sorted lines, each ending in a newline, then the count line.
function Snapshot.take(root: Instance, frame: Frame?): string
	local lines = Snapshot.lines(root, frame)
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
local function rowKey(root: Instance, p: Instance, modelRows: boolean, cache: { [Instance]: string }): string
	local key = cache[p]
	if key then
		return key
	end
	local chain: { Instance } = {}
	local a: Instance? = p
	while a ~= nil and a ~= root do
		table.insert(chain, 1, a)
		a = a.Parent
	end
	local names = {}
	for _, c in chain do
		local isFolder = c:IsA("Folder")
		if isFolder or (modelRows and c:IsA("Model")) then
			assert(
				#c.Name > 0 and not c.Name:find("[/|\n]") and c.Name:sub(1, 1) ~= "(",
				"Snapshot: bad name for a row key: " .. c:GetFullName()
			)
			table.insert(names, c.Name)
		end
		if not isFolder then
			break
		end
	end
	local found = if #names > 0 then table.concat(names, "/") else ROOT
	cache[p] = found
	return found
end

-- Every line under root, and the lines of each row key (unsorted).
local function collect(root: Instance, modelRows: boolean, place: Place): ({ string }, { [string]: { string } })
	assert(type(modelRows) == "boolean", "Snapshot: modelRows must be true or false")
	local all: { string }, byKey: { [string]: { string } }, cache: { [Instance]: string } = {}, {}, {}
	for _, d in root:GetDescendants() do
		local line = placedLine(d, place)
		local parent = d.Parent
		if line and parent ~= nil then
			local key = rowKey(root, parent, modelRows, cache)
			byKey[key] = byKey[key] or {}
			table.insert(byKey[key], line)
			table.insert(all, line)
		end
	end
	return all, byKey
end

local function sortedKeys(...: { [string]: any }): { string }
	local seen: { [string]: boolean }, keys: { string } = {}, {}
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

local function row(key: string, lines: { string }): string
	table.sort(lines)
	return key .. " count " .. #lines .. " checksum " .. Snapshot.sum(body(lines)) .. "\n"
end

-- Element sums: one row per Model under root whose name is a key of `ids` (a set of element names, such as
-- Kit.HallGear.Names.Model's values), in name order, each "<name> count <n> checksum <sum>\n" over the lines of every part
-- and light inside that Model. An element rebuilds when its row changes, and a deploy's expected diff is the rows that
-- differ. A name in `ids` with no Model under root is an error (a unit that was never built).
function Snapshot.elements(root: Instance, ids: { [string]: any }, frame: Frame?): string
	local place = placeOf(frame)
	local found: { [string]: { string } } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("Model") and ids[d.Name] then
			assert(not found[d.Name], "Snapshot.elements: two Models named " .. d.Name)
			found[d.Name] = placedLines(d, place)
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
function Snapshot.rows(root: Instance, modelRows: boolean, frame: Frame?): string
	local all, byKey = collect(root, modelRows, placeOf(frame))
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
-- With a frame, both roots are read in it (two builds on the same frame, such as a backup and its sibling build).
local function compare(a: Instance, b: Instance, modelRows: boolean, most: number, frame: Frame?): (string, { string })
	local place = placeOf(frame)
	local allA, rowsA = collect(a, modelRows, place)
	local allB, rowsB = collect(b, modelRows, place)
	local out: { string }, changed, removed, added = {}, 0, 0, 0
	local function emit(sign: string, key: string, line: string)
		if #out < most then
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
	return "a "
		.. row(TOTAL, allA)
		.. "b "
		.. row(TOTAL, allB)
		.. "rows changed "
		.. changed
		.. " removed "
		.. removed
		.. " added "
		.. added
		.. "\n",
		out
end

function Snapshot.diff(a: Instance, b: Instance, modelRows: boolean, cap: number?, frame: Frame?): string
	local summary, lines = compare(a, b, modelRows, cap or Snapshot.DIFF_CAP, frame)
	return summary .. table.concat(lines)
end

function Snapshot.diffPages(a: Instance, b: Instance, modelRows: boolean, cap: number?, frame: Frame?): { string }
	local size = cap or Snapshot.DIFF_CAP
	assert(size >= 1 and size % 1 == 0, "Snapshot.diffPages needs a positive integer page size")
	local summary, lines = compare(a, b, modelRows, math.huge, frame)
	local count = math.max(1, math.ceil(#lines / size))
	local pages: { string } = {}
	for i = 1, count do
		local first = (i - 1) * size + 1
		local last = math.min(i * size, #lines)
		pages[i] = summary .. `page {i} of {count}\n` .. table.concat(lines, "", first, last)
	end
	return table.freeze(pages)
end

return Snapshot
