--!strict
-- Which evaluated Kit values the offline show compiler reads, for the saved numerics' fingerprint
-- (`tools/rs/bin/numerics generate`, tools/rs/numerics). A test helper, not a suite:
-- tools/rs/numerics/tests/kit_reads_luau.rs drives it.
--
--     local stand, frozen = KitReads.deferFreeze()
--     local Kit = KitLoad.load(kitSrc, stubsHostSrc, Plan, { table = stand })
--     local trace = KitReads.trace(Kit, Plan, frozen)    -- Kit's dict tables now record every read
--     ... compile ...
--     local rows = KitReads.evaluate(plainKit, Plan, trace.paths())
--
-- trace converts Kit's dict tables in place, so its functions' upvalues and local aliases are traced too: a table's
-- contents move to a shadow, its metatable records each read under every route to the table, and one trap entry stays
-- in the table itself so raw access (pairs, next) gets a value that errors when used. A table with any non-string key,
-- a metatable (the Roblox stubs) or no entries, and every table of Plan (hashed whole as a file), stays as it is and
-- is recorded whole where it is read.
--
-- Kit freezes tables as it loads and a frozen table can't be converted, so deferFreeze hands Kit a stand-in `table`
-- library that only notes each freeze; trace and prune apply them once the tables are ready, so the compiler still
-- sees them frozen.
--
-- A read path is `Kit.Seg.Seg`, or `Kit.Seg#keys` for a table's iteration: a string segment escapes `%`, `.`, `#`, `[`
-- and control characters as %XX, and a numeric key is `[n]`. evaluate resolves paths on a plain Kit and gives each a
-- canonical text: numbers %.17g, strings length-prefixed, a dict table the token `table` (its reads are their own
-- paths), any other table whole with sorted keys and its next order, Plan's tables the token `plan`, a function the
-- token `fn` with its path listed for the caller to add its source.
local KitReads = {}

export type Row = { path: string, value: string, functions: { string } }
export type Trace = { paths: () -> { string } }
type Routes = { [any]: { string } }

local MODULE = "KitReads"
local ROOT = "Kit"
local SEPARATOR = "."
local KEYS_SUFFIX = "#keys"
local ESCAPED = "[%%%.#%[%c]"
local NUMBER_FORMAT = "%.17g"
local TOKEN_TABLE = "table"
local TOKEN_PLAN = "plan"
local TOKEN_FUNCTION = "fn"
local TOKEN_NIL = "nil"
local TOKEN_STUB = "stub"
local TRAP_MESSAGE = MODULE .. ": raw access of a traced Kit table"
local TRAP_EVENTS = {
	"__index",
	"__newindex",
	"__call",
	"__concat",
	"__unm",
	"__add",
	"__sub",
	"__mul",
	"__div",
	"__idiv",
	"__mod",
	"__pow",
	"__len",
	"__eq",
	"__lt",
	"__le",
	"__iter",
	"__tostring",
}

local function segment(key: any): string
	if type(key) == "string" then
		return (
			string.gsub(key, ESCAPED, function(character: string): string
				return string.format("%%%02X", string.byte(character))
			end)
		)
	end
	assert(type(key) == "number", MODULE .. ": a traced table was indexed with a " .. type(key))
	return "[" .. string.format(NUMBER_FORMAT, key) .. "]"
end

local function decode(piece: string): any
	if string.sub(piece, 1, 1) == "[" then
		return tonumber(string.sub(piece, 2, -2))
	end
	return (
		string.gsub(piece, "%%(%x%x)", function(hex: string): string
			return string.char(tonumber(hex, 16) :: number)
		end)
	)
end

local function planTables(value: any, into: { [any]: boolean })
	if type(value) ~= "table" or into[value] ~= nil then
		return
	end
	into[value] = true
	for key, child in next, value do
		planTables(key, into)
		planTables(child, into)
	end
end

local function isDict(t: any, plan: { [any]: boolean }): boolean
	if plan[t] ~= nil or getmetatable(t) ~= nil or next(t) == nil then
		return false
	end
	for key in next, t do
		if type(key) ~= "string" then
			return false
		end
	end
	return true
end

-- Every route from the root to each dict table; a route stops where it would re-enter a table it is inside.
local function routesOf(kit: any, plan: { [any]: boolean }): Routes
	local routes: Routes = {}
	local inside: { [any]: boolean } = {}
	local function visit(t: any, path: string)
		if not isDict(t, plan) then
			return
		end
		local own = routes[t]
		if own == nil then
			own = {}
			routes[t] = own
		end
		table.insert(own, path)
		inside[t] = true
		for key, child in next, t do
			if type(child) == "table" and inside[child] == nil then
				visit(child, path .. SEPARATOR .. segment(key))
			end
		end
		inside[t] = nil
	end
	visit(kit, ROOT)
	return routes
end

local function newTrap(): any
	local trap = newproxy(true)
	local events = getmetatable(trap)
	for _, event in TRAP_EVENTS do
		events[event] = function()
			error(TRAP_MESSAGE, 2)
		end
	end
	return trap
end

local function applyFreezes(frozen: { [any]: boolean })
	for t in frozen do
		if not table.isfrozen(t) then
			table.freeze(t)
		end
	end
end

-- A `table` library for Kit to load with: freeze only notes the table in the set it returns second.
function KitReads.deferFreeze(): (any, { [any]: boolean })
	local frozen: { [any]: boolean } = {}
	local stand = setmetatable({
		freeze = function(t: any): any
			frozen[t] = true
			return t
		end,
		isfrozen = function(t: any): boolean
			return frozen[t] ~= nil or table.isfrozen(t)
		end,
	}, { __index = table })
	return stand, frozen
end

local function convert(t: any, routes: { string }, reads: { [string]: boolean }, trap: any)
	local shadow = table.clone(t)
	table.clear(t)
	rawset(t, trap, trap)
	local seen: { [any]: boolean } = {}
	local function note(key: any)
		if seen[key] == nil then
			seen[key] = true
			local piece = segment(key)
			for _, route in routes do
				reads[route .. SEPARATOR .. piece] = true
			end
		end
	end
	setmetatable(t, {
		__index = function(_: any, key: any): any
			note(key)
			return shadow[key]
		end,
		-- table.clone keeps this metatable, so a clone reads through it; a write stays on the clone
		__newindex = function(self: any, key: any, value: any)
			assert(not rawequal(self, t), MODULE .. ": the compiler wrote to a Kit table: " .. tostring(key))
			assert(value ~= nil or shadow[key] == nil, MODULE .. ": a clone removed a traced key: " .. tostring(key))
			rawset(self, key, value)
		end,
		__iter = function(self: any): (any, any)
			for key in next, self do
				assert(rawequal(key, trap), MODULE .. ": iterated a written clone of a traced Kit table")
			end
			for _, route in routes do
				reads[route .. KEYS_SUFFIX] = true
			end
			for key in next, shadow do
				note(key)
			end
			return next, shadow
		end,
		__len = function(): number
			return rawlen(shadow)
		end,
	})
end

-- Converts Kit's dict tables in place, applies its deferred freezes, and returns the read recorder.
function KitReads.trace(kit: any, plan: any, frozen: { [any]: boolean }): Trace
	local planSet: { [any]: boolean } = {}
	planTables(plan, planSet)
	local reads: { [string]: boolean } = { [ROOT] = true }
	local trap = newTrap()
	for t, routes in routesOf(kit, planSet) do
		convert(t, routes, reads, trap)
	end
	applyFreezes(frozen)
	return {
		paths = function(): { string }
			local out: { string } = {}
			for path in reads do
				table.insert(out, path)
			end
			table.sort(out)
			return out
		end,
	}
end

-- Removes in place every dict-table key no route reads, applies the deferred freezes, and returns how many went.
function KitReads.prune(kit: any, plan: any, frozen: { [any]: boolean }, paths: { string }): number
	local planSet: { [any]: boolean } = {}
	planTables(plan, planSet)
	local read: { [string]: boolean } = {}
	for _, path in paths do
		read[path] = true
	end
	local removed = 0
	for t, routes in routesOf(kit, planSet) do
		local doomed: { any } = {}
		for key in next, t do
			local piece = segment(key)
			local kept = false
			for _, route in routes do
				kept = kept or read[route .. SEPARATOR .. piece] == true or read[route .. KEYS_SUFFIX] == true
			end
			if not kept then
				table.insert(doomed, key)
			end
		end
		for _, key in doomed do
			t[key] = nil
		end
		removed += #doomed
	end
	applyFreezes(frozen)
	return removed
end

local function keyOrder(a: any, b: any): boolean
	if type(a) ~= type(b) then
		return type(a) < type(b)
	end
	return a < b
end

local function keyText(key: any): string
	if type(key) == "string" then
		return "s" .. #key .. ":" .. key
	end
	assert(type(key) == "number" or type(key) == "boolean", MODULE .. ": a whole table has a " .. type(key) .. " key")
	return if type(key) == "number" then string.format(NUMBER_FORMAT, key) else tostring(key)
end

local function nextOrder(t: any): string
	local parts: { string } = {}
	for key in next, t do
		table.insert(parts, keyText(key))
	end
	return table.concat(parts, ",")
end

-- The canonical text of a value; a table is written whole, its functions noted at their paths.
local function whole(
	value: any,
	path: string,
	plan: { [any]: boolean },
	inside: { [any]: boolean },
	fns: { string }
): string
	local kind = type(value)
	if kind == "nil" then
		return TOKEN_NIL
	elseif kind == "boolean" then
		return tostring(value)
	elseif kind == "number" then
		return string.format(NUMBER_FORMAT, value)
	elseif kind == "string" then
		return keyText(value)
	elseif kind == "function" then
		table.insert(fns, path)
		return TOKEN_FUNCTION
	end
	assert(kind == "table", MODULE .. ": a " .. kind .. " at " .. path .. " has no canonical text")
	if plan[value] ~= nil then
		return TOKEN_PLAN
	end
	assert(inside[value] == nil, MODULE .. ": a cycle in a whole table at " .. path)
	inside[value] = true
	local keys: { any } = {}
	for key in next, value do
		table.insert(keys, key)
	end
	table.sort(keys, keyOrder)
	local parts: { string } = {}
	for _, key in keys do
		local child = whole(rawget(value, key), path .. SEPARATOR .. segment(key), plan, inside, fns)
		table.insert(parts, keyText(key) .. "=" .. child)
	end
	inside[value] = nil
	local prefix = if getmetatable(value) ~= nil then TOKEN_STUB else ""
	return prefix .. "{" .. table.concat(parts, ";") .. "}" .. nextOrder(value)
end

local function resolve(kit: any, path: string): any
	local value = kit
	local pieces = string.split(path, SEPARATOR)
	for i = 2, #pieces do
		if type(value) ~= "table" then
			return nil
		end
		value = value[decode(pieces[i])]
	end
	return value
end

-- Each read path's canonical text on a plain (untraced) Kit, in the paths' order.
function KitReads.evaluate(kit: any, plan: any, paths: { string }): { Row }
	local planSet: { [any]: boolean } = {}
	planTables(plan, planSet)
	local rows: { Row } = {}
	for _, path in paths do
		local fns: { string } = {}
		local iterated = string.sub(path, -#KEYS_SUFFIX) == KEYS_SUFFIX
		local target = if iterated then string.sub(path, 1, -#KEYS_SUFFIX - 1) else path
		local value = resolve(kit, target)
		local text: string
		if type(value) == "table" and isDict(value, planSet) then
			text = if iterated then nextOrder(value) else TOKEN_TABLE
		else
			text = whole(value, target, planSet, {}, fns)
		end
		table.insert(rows, { path = path, value = text, functions = fns })
	end
	return rows
end

return table.freeze(KitReads)
