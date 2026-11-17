--!strict
-- The PlayKit's JSON (brief 70 item 2): every kit entry returns one compact JSON string, since the MCP mangles tables.
-- Pure Luau: the Roblox values below are recognised by typeof and need no service, so the offline test drives the rest
-- with plain values. One of the modules stageClient copies to the client (PlayKit's header).
--   PlayKitJson.encode(value, opts?) -> string   compact JSON of plain values. opts.keys (a list) keeps only those keys of
--                                  a top-level object, in that order; otherwise an object's keys are its scalar values'
--                                  keys sorted, then its table values' keys sorted, so a reply's short fields come before
--                                  its lists and survive a cut. When the text is longer than opts.maxChars (default
--                                  DEFAULT_MAX_CHARS) it is cut there and ends with TRIM_MARKER (the kept and whole
--                                  lengths), so a trimmed reply is visibly not valid JSON; each kit entry takes maxChars.
--   PlayKitJson.shape(kind, value) -> string?    the encoding of a Roblox value whose typeof is `kind` (the list below),
--                                  nil for another kind; it reads only the value's fields and methods, so the offline
--                                  test passes tables
--   PlayKitJson.round(n) -> number               n to DECIMALS places (the numbers' rounding)
--   PlayKitJson.DEFAULT_MAX_CHARS, DECIMALS, MAX_DEPTH, TRIM_MARKER
-- The encoding:
--   - a table whose keys are exactly 1..#t is an array, an empty table is [], any other table an object with its keys as
--     strings;
--   - a number is an integer when whole, else rounded to DECIMALS places; NaN and the infinities are null;
--   - Vector3 [x, y, z], Vector2 [x, y], CFrame [x, y, z, rx, ry, rz] (ToEulerAnglesYXZ in degrees), Color3 [r, g, b]
--     in 0 to 255, each number rounded; an Instance is its full name, an EnumItem its name, any other value its tostring;
--   - a table seen again on the same path is "<cycle>", one deeper than MAX_DEPTH "<depth>".
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_json.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitJson. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitJson.luau.

export type Options = { keys: { string }?, maxChars: number? }

-- the reply length an agent reads at once; a longer reply is cut and says so
local DEFAULT_MAX_CHARS = 4000
-- the decimals kept on a non-integer number (positions to a millimetre)
local DECIMALS = 3
local MAX_DEPTH = 12
local TRIM_MARKER = "...[trimmed at %d of %d chars]"
local CYCLE = "<cycle>"
local DEPTH = "<depth>"
-- integers above this are written with decimals rather than %d (doubles stay exact to 2^53)
local MAX_EXACT = 2 ^ 53
-- the byte range of a UTF-8 continuation byte, so a cut never splits a character
local CONT_LO, CONT_HI = 0x80, 0xBF

local ESCAPES: { [string]: string } = {
	['"'] = '\\"',
	["\\"] = "\\\\",
	["\n"] = "\\n",
	["\r"] = "\\r",
	["\t"] = "\\t",
}

local PlayKitJson = {}

function PlayKitJson.round(n: number): number
	local scale = 10 ^ DECIMALS
	local r = math.floor(n * scale + 0.5) / scale
	if r == 0 then
		return 0 -- no "-0"
	end
	return r
end

local function number(n: number): string
	if n ~= n or n == math.huge or n == -math.huge then
		return "null"
	end
	local r = PlayKitJson.round(n)
	if r == math.floor(r) and math.abs(r) < MAX_EXACT then
		return string.format("%d", r)
	end
	local text = string.format("%." .. DECIMALS .. "f", r)
	text = string.gsub(text, "0+$", "")
	return (string.gsub(text, "%.$", ""))
end

local function str(s: string): string
	local escaped = string.gsub(s, '[%c"\\]', function(c: string): string
		return ESCAPES[c] or string.format("\\u%04x", string.byte(c))
	end)
	return '"' .. escaped .. '"'
end

local function numbers(list: { number }): string
	local parts = table.create(#list)
	for i, n in list do
		parts[i] = number(n)
	end
	return "[" .. table.concat(parts, ",") .. "]"
end

function PlayKitJson.shape(kind: string, value: any): string?
	if kind == "Vector3" then
		return numbers({ value.X, value.Y, value.Z })
	elseif kind == "Vector2" then
		return numbers({ value.X, value.Y })
	elseif kind == "CFrame" then
		local rx, ry, rz = value:ToEulerAnglesYXZ()
		local p = value.Position
		return numbers({ p.X, p.Y, p.Z, math.deg(rx), math.deg(ry), math.deg(rz) })
	elseif kind == "Color3" then
		return numbers({ value.R * 255, value.G * 255, value.B * 255 })
	elseif kind == "Instance" then
		return str(value:GetFullName())
	elseif kind == "EnumItem" then
		return str(value.Name)
	end
	return nil
end

local function isArray(t: { [any]: any }): boolean
	local n = #t
	local count = 0
	for _ in t do
		count += 1
		if count > n then
			return false
		end
	end
	return count == n
end

local encodeValue: (value: any, seen: { [any]: boolean }, depth: number, keys: { string }?) -> string

local function object(t: { [any]: any }, seen: { [any]: boolean }, depth: number, keys: { string }?): string
	local names: { string } = {}
	local byName: { [string]: any } = {}
	local isList: { [string]: boolean } = {}
	for k, v in t do
		local name = tostring(k)
		byName[name] = v
		isList[name] = type(v) == "table"
		table.insert(names, name)
	end
	if keys ~= nil then
		names = {}
		for _, k in keys do
			if byName[k] ~= nil then
				table.insert(names, k)
			end
		end
	else
		table.sort(names, function(a: string, b: string): boolean
			if isList[a] ~= isList[b] then
				return not isList[a]
			end
			return a < b
		end)
	end
	local parts = table.create(#names)
	for i, name in names do
		parts[i] = str(name) .. ":" .. encodeValue(byName[name], seen, depth + 1, nil)
	end
	return "{" .. table.concat(parts, ",") .. "}"
end

function encodeValue(value: any, seen: { [any]: boolean }, depth: number, keys: { string }?): string
	local kind = type(value)
	if value == nil then
		return "null"
	elseif kind == "boolean" then
		return if value then "true" else "false"
	elseif kind == "number" then
		return number(value)
	elseif kind == "string" then
		return str(value)
	elseif kind ~= "table" then
		return PlayKitJson.shape(typeof(value), value) or str(tostring(value))
	end
	if seen[value] then
		return str(CYCLE)
	elseif depth > MAX_DEPTH then
		return str(DEPTH)
	end
	seen[value] = true
	local text
	if next(value) == nil then
		text = "[]"
	elseif isArray(value) then
		local parts = table.create(#value)
		for i, v in value do
			parts[i] = encodeValue(v, seen, depth + 1, nil)
		end
		text = "[" .. table.concat(parts, ",") .. "]"
	else
		text = object(value, seen, depth, keys)
	end
	seen[value] = nil
	return text
end

-- text cut to at most `limit` bytes without splitting a UTF-8 character
local function cut(text: string, limit: number): string
	local at = limit
	while at > 0 do
		local b = string.byte(text, at + 1)
		if b == nil or b < CONT_LO or b > CONT_HI then
			break
		end
		at -= 1
	end
	return string.sub(text, 1, at)
end

function PlayKitJson.encode(value: any, opts: Options?): string
	local keys = if opts ~= nil then opts.keys else nil
	local maxChars = if opts ~= nil and opts.maxChars ~= nil then opts.maxChars else DEFAULT_MAX_CHARS
	local text = encodeValue(value, {}, 0, keys)
	if #text <= maxChars then
		return text
	end
	local kept = cut(text, maxChars)
	return kept .. string.format(TRIM_MARKER, #kept, #text)
end

PlayKitJson.DEFAULT_MAX_CHARS = DEFAULT_MAX_CHARS
PlayKitJson.DECIMALS = DECIMALS
PlayKitJson.MAX_DEPTH = MAX_DEPTH
PlayKitJson.TRIM_MARKER = TRIM_MARKER

return table.freeze(PlayKitJson)
