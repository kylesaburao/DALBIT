-- Kit's evaluated values, one line per value, for which_suites' Kit comparison (src/kitvalues). The Rust side puts
-- the sources in front of this text as long strings: KIT (the entry module), SIBLINGS (each sibling the entry requires,
-- by module name), PLAN (the plan module) and STUBS_HOST (studio/npc/tests/kit.luau, whose BEGIN STUBS to END STUBS
-- block is the Roblox stand-ins every offline load of Kit runs under). Kit runs as the place runs it: each sibling once,
-- the plan returned for `script.Parent.Plan`. The stubs' inexhaustible stand-ins (Enum, CFrame and the rest) are
-- replaced by ones that keep the path they were reached by, so `Enum.Material.Slate` and `Enum.Material.Wood` differ.
--
-- Each line is a path, a tab and a value. A path is its segments, each `s:<name>`, `n:<number>` or `o:<other>`,
-- joined by the unit separator. A value is `{}` (a table, its entries on their own lines), `<ref <path>>` (a table met
-- before, by the path it was first met at), `<function <module>:<line>>` (the module it is defined in, by name, and
-- the line its definition starts on), `<stub <path>>`, a number (`%.17g`), a quoted string, a
-- boolean, or `<type>` for anything else. Lines are sorted.
local STUBS_OPEN = "\n-- BEGIN STUBS"
local STUBS_CLOSE = "\n-- END STUBS"
local SEPARATOR = "\31"
local TAB = "\t"
local NUMBER_FORM = "%.17g"
local ROOT = "s:Kit"
local PLAN_NAME = "Plan"
-- a chunk name that is the module's name as written, so a function's source reads as the module it is in
local CHUNK_MARK = "="

local first = assert(string.find(STUBS_HOST, STUBS_OPEN, 1, true), "no BEGIN STUBS line")
local last = assert(string.find(STUBS_HOST, STUBS_CLOSE, first, true), "no END STUBS line")
local stubs = string.sub(STUBS_HOST, first + 1, last - 1)

local env = setmetatable({}, { __index = getfenv(1) })
local function run(text, name)
	local chunk, err = loadstring(text, CHUNK_MARK .. name)
	assert(chunk ~= nil, err)
	setfenv(chunk, env)
	return chunk()
end

run(stubs, "stubs")

-- a stand-in that keeps its path: every index and call gives another, one step longer
local named = setmetatable({}, { __mode = "k" })
local plainArgument
local function stand(path)
	local t = {}
	named[t] = path
	return setmetatable(t, {
		__index = function(_, k)
			return stand(path .. "." .. tostring(k))
		end,
		__call = function(_, ...)
			local parts = {}
			for i = 1, select("#", ...) do
				table.insert(parts, plainArgument((select(i, ...))))
			end
			return stand(path .. "(" .. table.concat(parts, ",") .. ")")
		end,
	})
end
function plainArgument(v)
	if named[v] ~= nil then
		return named[v]
	end
	if type(v) == "number" then
		return string.format(NUMBER_FORM, v)
	end
	if type(v) == "table" then
		local parts = {}
		for k, item in next, v do
			table.insert(parts, tostring(k) .. "=" .. plainArgument(item))
		end
		table.sort(parts)
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return string.format("%q", tostring(v))
end
for name, value in env do
	local mt = type(value) == "table" and getmetatable(value)
	if mt and rawget(mt, "__call") ~= nil and rawget(mt, "__index") ~= nil then
		env[name] = stand(name)
	end
end

local cache = {}
local plan
env.script = { Parent = setmetatable({}, {
	__index = function(_, name)
		return name
	end,
}) }
env.require = function(name)
	if name == PLAN_NAME then
		return plan
	end
	if cache[name] == nil then
		local text = SIBLINGS[name]
		assert(text ~= nil, "Kit requires " .. tostring(name) .. ", which is not one of its siblings")
		cache[name] = run(text, name)
	end
	return cache[name]
end
plan = run(PLAN, PLAN_NAME)
local Kit = run(KIT, "Kit")

-- a line break, tab or separator in a key or string, written as its byte so each line stays one path and value
local LINE_BREAKERS = "[\n\t\31]"
local function escaped(s)
	local out = string.gsub(s, LINE_BREAKERS, function(c)
		return string.format("\\%d", string.byte(c))
	end)
	return out
end
local function segment(k)
	if type(k) == "string" then
		return "s:" .. escaped(k)
	end
	if type(k) == "number" then
		return "n:" .. string.format(NUMBER_FORM, k)
	end
	return "o:" .. (named[k] or type(k))
end
local function leaf(v)
	local t = type(v)
	if t == "number" then
		return string.format(NUMBER_FORM, v)
	end
	if t == "string" then
		return escaped(string.format("%q", v))
	end
	if t == "boolean" then
		return tostring(v)
	end
	if t == "function" then
		local source, line = debug.info(v, "sl")
		return "<function " .. source .. ":" .. tostring(line) .. ">"
	end
	return "<" .. t .. ">"
end

local lines = {}
local seen = {}
local function walk(v, path)
	if type(v) ~= "table" then
		table.insert(lines, path .. TAB .. leaf(v))
		return
	end
	if named[v] ~= nil then
		table.insert(lines, path .. TAB .. "<stub " .. named[v] .. ">")
		return
	end
	if seen[v] ~= nil then
		table.insert(lines, path .. TAB .. "<ref " .. seen[v] .. ">")
		return
	end
	seen[v] = path
	table.insert(lines, path .. TAB .. "{}")
	local keys = {}
	for k in next, v do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return segment(a) < segment(b)
	end)
	for _, k in keys do
		walk(rawget(v, k), path .. SEPARATOR .. segment(k))
	end
end
walk(Kit, ROOT)
table.sort(lines)
print(table.concat(lines, "\n"))
