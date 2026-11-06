--!strict
-- The small fake Roblox studio/club/tests/show/laser_pin.luau drives ECLIPSE's lasers on. The Luau command line can't give
-- a required module globals (studio/npc/tests/kit.luau's header), so LaserPinMock.load runs each laser module from its
-- source text under this world's globals.
--   LaserPinMock.load(sources: { [string]: string }) -> (modules: { [string]: any }, world: World)
--     sources by module name (a sibling in studio/club/client); a sibling not named there comes through the native
--     require, so it has to be free of Roblox globals, except TYPE_ONLY below
--   World: v3(x, y, z), cframe(x, y, z, yaw), rgb(r, g, b)  the fake values; yaw turns about +y, in radians
--          part(name, values)                               an instance whose every later write is traced
--          model(name, children)                            a plain instance, FindFirstChild by name, never traced
--          player(name, character)                          joins Players (character a model, or nil)
--          params(name)                                     a stand-in for a RaycastParams
--          hits                                             the rays' scripted hits, cycled by cast: a share of the ray
--                                                           where it hits, or false for no hit; empty: no ray hits
--          begin(name), frame(label), text() -> string      a case's header, a new frame, the trace so far
-- The trace, one frame at a time: each written object's line in name order with the properties written, sorted by name,
-- each at its last value that frame (write order inside a frame can't be seen in the game), each
-- Raycast in the order cast (from, direction, the params' name and its filter by name), and how many ColorSequences and
-- NumberSequences the frame made. Numbers are rounded to ROUNDING. Nothing here reads a clock or writes a file.
local LaserPinMock = {}

local ROUNDING = "%.3f"
local NEGATIVE_ZERO = "-0.000"
local ZERO = "0.000"
local CURRENT_DIR = "./"
local NATIVE_DIR = "../../client/"
local BUILD_NAMES_PATH = "../DalbitShared/BuildNames"
local BUILD_NAMES_NATIVE = "../../../build/BuildNames"
local PLAYERS_SERVICE = "Players"
-- imported for their types only; their load needs paths that exist only in the place
local TYPE_ONLY: { [string]: boolean } = table.freeze({ ClubRigFixtures = true, ClubRigState = true })

export type World = {
	v3: (x: number, y: number, z: number) -> any,
	cframe: (x: number, y: number, z: number, yaw: number) -> any,
	rgb: (r: number, g: number, b: number) -> any,
	part: (name: string, values: { [string]: any }) -> any,
	model: (name: string, children: { any }?) -> any,
	player: (name: string, character: any?) -> (),
	params: (name: string) -> any,
	hits: { number | boolean },
	begin: (name: string) -> (),
	frame: (label: string) -> (),
	text: () -> string,
}

local function round(x: number): string
	local s = string.format(ROUNDING, x)
	return if s == NEGATIVE_ZERO then ZERO else s
end

local function show(value: any): string
	return if type(value) == "number" then round(value) else tostring(value)
end

local v3Meta: any = {}
local function v3(x: number, y: number, z: number): any
	return setmetatable({ X = x, Y = y, Z = z, Magnitude = math.sqrt(x * x + y * y + z * z) }, v3Meta)
end
v3Meta.__add = function(a: any, b: any): any
	return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
v3Meta.__sub = function(a: any, b: any): any
	return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
v3Meta.__mul = function(a: any, b: any): any
	if type(a) == "number" then
		return v3(a * b.X, a * b.Y, a * b.Z)
	end
	return v3(a.X * b, a.Y * b, a.Z * b)
end
v3Meta.__tostring = function(a: any): string
	return "v(" .. round(a.X) .. "," .. round(a.Y) .. "," .. round(a.Z) .. ")"
end

local cframeMeta: any = {}
cframeMeta.__index = {
	VectorToWorldSpace = function(cf: any, d: any): any
		local c, s = math.cos(cf.yaw), math.sin(cf.yaw)
		return v3(c * d.X + s * d.Z, d.Y, c * d.Z - s * d.X)
	end,
}
cframeMeta.__mul = function(cf: any, p: any): any
	return cf.Position + cf:VectorToWorldSpace(p)
end
local function cframe(x: number, y: number, z: number, yaw: number): any
	return setmetatable({ Position = v3(x, y, z), yaw = yaw }, cframeMeta)
end

local rgbMeta: any = {}
local function rgb(r: number, g: number, b: number): any
	return setmetatable({ R = r, G = g, B = b }, rgbMeta)
end
rgbMeta.__index = {
	Lerp = function(a: any, b: any, t: number): any
		return rgb(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
	end,
}
rgbMeta.__tostring = function(c: any): string
	return "c(" .. round(c.R) .. "," .. round(c.G) .. "," .. round(c.B) .. ")"
end

local namedMeta: any = {
	__tostring = function(n: any): string
		return n.Name
	end,
}
local modelMeta: any = {
	__index = {
		FindFirstChild = function(m: any, name: string): any
			for _, child in m.children do
				if child.Name == name then
					return child
				end
			end
			return nil
		end,
	},
	__tostring = namedMeta.__tostring,
}

local function makeWorld(): (World, { [string]: any })
	local out: { string } = {}
	local writes: { [string]: { [string]: string } } = {}
	local rays: { string } = {}
	local madeColours, madeLevels, cast = 0, 0, 0
	local players: { any } = {}
	local world: any = { v3 = v3, cframe = cframe, rgb = rgb, hits = {} }

	-- the open frame's lines, written once and emptied
	local function flush()
		local names: { string } = {}
		for name in writes do
			table.insert(names, name)
		end
		table.sort(names)
		for _, name in names do
			local fields: { string } = {}
			for key, value in writes[name] do
				table.insert(fields, key .. "=" .. value)
			end
			table.sort(fields)
			table.insert(out, name .. " " .. table.concat(fields, " "))
		end
		for _, ray in rays do
			table.insert(out, ray)
		end
		if madeColours > 0 or madeLevels > 0 then
			table.insert(out, "made colours=" .. madeColours .. " levels=" .. madeLevels)
		end
		table.clear(writes)
		table.clear(rays)
		madeColours, madeLevels = 0, 0
	end

	function world.begin(name: string)
		flush()
		table.insert(out, "== " .. name)
		world.hits = {}
		table.clear(players)
		cast = 0
	end

	function world.frame(label: string)
		flush()
		table.insert(out, "-- " .. label)
	end

	function world.text(): string
		flush()
		return table.concat(out, "\n")
	end

	function world.part(name: string, values: { [string]: any }): any
		local store = table.clone(values)
		store.Name = name
		return setmetatable({}, {
			__index = store,
			__newindex = function(_: any, key: string, value: any)
				local line = writes[name]
				if line == nil then
					line = {}
					writes[name] = line
				end
				line[key] = show(value)
				store[key] = value
			end,
			__tostring = namedMeta.__tostring,
		})
	end

	function world.model(name: string, children: { any }?): any
		return setmetatable({ Name = name, children = if children ~= nil then children else {} }, modelMeta)
	end

	function world.player(name: string, character: any?)
		table.insert(players, { Name = name, Character = character })
	end

	function world.params(name: string): any
		return setmetatable({ Name = name, FilterDescendantsInstances = {} }, namedMeta)
	end

	local function raycast(_: any, from: any, direction: any, params: any): any
		local names: { string } = {}
		for _, instance in params.FilterDescendantsInstances do
			table.insert(names, tostring(instance))
		end
		table.insert(
			rays,
			"ray from="
				.. show(from)
				.. " dir="
				.. show(direction)
				.. " "
				.. show(params)
				.. "["
				.. table.concat(names, ",")
				.. "]"
		)
		cast += 1
		local count = #world.hits
		local share = if count > 0 then world.hits[(cast - 1) % count + 1] else false
		if share == false then
			return nil
		end
		return { Position = from + direction * share }
	end

	local playersService = {
		GetPlayers = function(_: any): { any }
			return players
		end,
	}
	local globals: { [string]: any } = {
		assert = assert,
		error = error,
		ipairs = ipairs,
		math = math,
		next = next,
		pairs = pairs,
		select = select,
		setmetatable = setmetatable,
		string = string,
		table = table,
		tonumber = tonumber,
		tostring = tostring,
		type = type,
		game = {
			GetService = function(_: any, name: string): any
				assert(name == PLAYERS_SERVICE, "LaserPinMock: no service " .. name)
				return playersService
			end,
		},
		workspace = { Raycast = raycast },
		Vector3 = { new = v3, zero = v3(0, 0, 0) },
		CFrame = { new = cframe },
		Color3 = { new = rgb },
		-- a warning is no write: the trace leaves it out
		warn = function(_message: string) end,
		RaycastParams = {
			new = function(): any
				return world.params("unset")
			end,
		},
		NumberSequence = {
			new = function(value: number): any
				madeLevels += 1
				return setmetatable({ Name = "NS(" .. round(value) .. ")" }, namedMeta)
			end,
		},
		ColorSequence = {
			new = function(colour: any): any
				madeColours += 1
				return setmetatable({ Name = "CS" .. tostring(colour) }, namedMeta)
			end,
		},
	}
	return world, globals
end

function LaserPinMock.load(sources: { [string]: string }): ({ [string]: any }, World)
	local world, globals = makeWorld()
	local nativeRequire: any = require
	local loaded: { [string]: any } = {}
	local loadModule: (name: string) -> any

	local function resolve(path: string): any
		if path == BUILD_NAMES_PATH then
			return nativeRequire(BUILD_NAMES_NATIVE)
		end
		assert(string.sub(path, 1, #CURRENT_DIR) == CURRENT_DIR, "LaserPinMock: unexpected require " .. path)
		local name = string.sub(path, #CURRENT_DIR + 1)
		if sources[name] ~= nil then
			return loadModule(name)
		elseif TYPE_ONLY[name] then
			return {}
		end
		return nativeRequire(NATIVE_DIR .. name)
	end

	function loadModule(name: string): any
		local made = loaded[name]
		if made ~= nil then
			return made
		end
		local chunk, reason = loadstring(sources[name], name)
		assert(chunk ~= nil, reason)
		local env = table.clone(globals)
		env.require = resolve
		setfenv(chunk, env)
		made = chunk()
		loaded[name] = made
		return made
	end

	for name in sources do
		loadModule(name)
	end
	return loaded, world
end

return table.freeze(LaserPinMock)
