--!strict
-- Real district and Sky Garden builds for SeoulGraft's root-level proofs (seoul_graft_roots.luau, seoul_graft_roots_replay.luau),
-- on build_mock_test's mock: the one mock that runs the real Kit and every real constructor (Shophouse, Shops, Traffic,
-- StreetKit, the sounds, SkyCeiling, Build's modules). Not a suite: its callers are. A caller is a build_mock harness, which
-- gets this file's text from its driver (seoul_graft_roots.py) and loads it with loadstring.
--   Lib.install(ctx): teaches the mock what SeoulFingerprint and Snapshot read that the mock leaves out: a part's Orientation
--     (from its CFrame), Roblox's class defaults for the properties they read and no constructor set (DEFAULTS), UDim2,
--     Rect, NumberRange, NumberSequence, ColorSequence and Font as Roblox holds them, typeof's EnumItem and warn's list. Call it
--     first, before anything is loaded.
--   Lib.warnings: every warn's message since install, in order.
--   Lib.tree(ctx, sources) -> Tree { folder, build, context, require }: a fresh tree, as Build5o.fresh makes in Studio: a
--     Folder holding a new DalbitBuild and a new DalbitContext from sources (build_mock_test.entries' table), so no module's
--     state carries over from another build. Each ModuleScript and template holds its text as Source.
--   Lib.tools(ctx, sources) -> Tools { Snapshot, SeoulTree, SeoulFingerprint, SeoulNames, SeoulRewire, SeoulGraft, SwapMover }: one tree's
--     graft modules, from a table holding those modules' text by name.
--   Lib.district(ctx, tree, name) -> Folder: District.build into a new unparented Folder of that name.
--   Lib.garden(ctx, tree) -> Model: SkyGarden.build's model, in a new unparented Folder.
--   Lib.districtName(ctx, tree) -> string: the district root's name, from Kit.Lifts' street lobby path.
--   Lib.districtCap(tree), Lib.gardenCap(tree) -> number: DistrictPlan.GROUND.D.chunk and SkyGardenPlan.CHUNK.
--   Lib.overCap(ctx, tree) -> number: Kit.SeoulSwap.overCap.
--   Lib.measured(root, Snapshot) -> { rows, parts, lights, locked }.
local Lib = {}

export type Tree = { folder: any, build: any, context: any, require: (string) -> any }

local FOLDER, MODULE, SCRIPT = "Folder", "ModuleScript", "Script"
local BUILD_MODULE, BUILD_KEY = "Build", "Build/init.luau"
local BUILD_NAME, CONTEXT_NAME = "DalbitBuild", "DalbitContext"
local ROOT_KEY = "^(%w+)%.luau$"
local BUILD_CHILD_KEY = "^Build/(%w+)%.?(%a*)%.luau$"
local CONTEXT_KEY = "^%.%./context/([%w_]+)%.?(%a*)%.luau$"
local INIT = "init"
local KIND = "__kind"
local SEQUENCE_ENVELOPE = 0
local PART_CLASS, LIGHT_CLASS = "BasePart", "Light"
local MODEL_CLASS = "Model"
local PRIMARY, STREAMING, ORIENTATION = "PrimaryPart", "ModelStreamingMode", "Orientation"

Lib.warnings = {} :: { string }

local function kinded(kind: string, value: any): any
	value[KIND] = kind
	return value
end

local function udim2(xs: number, xo: number, ys: number, yo: number): any
	return kinded("UDim2", { X = { Scale = xs, Offset = xo }, Y = { Scale = ys, Offset = yo } })
end

local function sequence(kind: string, first: any, last: any, point: (number, any) -> any): any
	if type(first) == "table" and rawget(first, KIND) == nil then
		return kinded(kind, { Keypoints = first })
	end
	return kinded(kind, { Keypoints = { point(0, first), point(1, if last ~= nil then last else first) } })
end

local function numberPoint(time: number, value: number, envelope: number?): any
	return { Time = time, Value = value, Envelope = envelope or SEQUENCE_ENVELOPE }
end

local function colourPoint(time: number, value: any): any
	return { Time = time, Value = value }
end

local function installValues(env: any, Enum: any)
	env.Rect = {
		new = function(a: any, b: any, c: any, d: any): any
			if c == nil then
				return kinded("Rect", { Min = a, Max = b })
			end
			return kinded("Rect", { Min = env.Vector2.new(a, b), Max = env.Vector2.new(c, d) })
		end,
	}
	env.UDim2 = {
		new = udim2,
		fromScale = function(x: number, y: number): any
			return udim2(x, 0, y, 0)
		end,
		fromOffset = function(x: number, y: number): any
			return udim2(0, x, 0, y)
		end,
	}
	env.NumberRange = {
		new = function(a: number, b: number?): any
			return kinded("NumberRange", { Min = a, Max = if b ~= nil then b else a })
		end,
	}
	env.NumberSequence = {
		new = function(first: any, last: any): any
			return sequence("NumberSequence", first, last, numberPoint)
		end,
	}
	env.NumberSequenceKeypoint = { new = numberPoint }
	env.ColorSequence = {
		new = function(first: any, last: any): any
			return sequence("ColorSequence", first, last, colourPoint)
		end,
	}
	env.ColorSequenceKeypoint = { new = colourPoint }
	env.Font = {
		new = function(family: string, weight: any, style: any): any
			return kinded("Font", {
				Family = family,
				Weight = if weight ~= nil then weight else Enum.FontWeight.Regular,
				Style = if style ~= nil then style else Enum.FontStyle.Normal,
			})
		end,
	}
	local mockTypeof = env.typeof
	env.typeof = function(v: any): string
		if type(v) == "table" and rawget(v, "FromName") ~= nil then
			return "EnumItem"
		end
		return mockTypeof(v)
	end
	env.warn = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			table.insert(parts, tostring((select(i, ...))))
		end
		table.insert(Lib.warnings, table.concat(parts, " "))
	end
end

-- Roblox's Orientation of a CFrame's rotation, as SeoulFingerprint's mock reads it: R = Ry * Rx * Rz, in degrees.
local function orientation(env: any, c: any): any
	local rx, ry, rz = c.RightVector, c.UpVector, c.ZVector
	return env.Vector3.new(
		math.deg(math.asin(math.clamp(-rz.Y, -1, 1))),
		math.deg(math.atan2(rz.X, rz.Z)),
		math.deg(math.atan2(rx.Y, ry.Y))
	)
end

local function installReads(ctx: any)
	local env, Enum = ctx.env, ctx.Enum
	-- Roblox's class defaults for what the two modules read and the mock doesn't answer
	local partDefaults: { [string]: any } = {
		TopSurface = Enum.SurfaceType.Smooth,
		BottomSurface = Enum.SurfaceType.Smooth,
		AudioCanCollide = true,
		CanQuery = true,
		PivotOffset = env.CFrame.new(),
		UsePartColor = false,
		Duration = 0,
	}
	local lightDefaults: { [string]: any } = {
		Color = env.Color3.new(1, 1, 1),
		Brightness = 1,
		Range = 16,
		Angle = 90,
		Face = Enum.NormalId.Front,
		Shadows = false,
	}
	-- an audio instance's, by class
	local audioDefaults: { [string]: { [string]: any } } = {
		AudioFader = { Volume = 1 },
		AudioPlayer = { Volume = 1, Looping = false, AutoPlay = false },
		AudioFilter = { Frequency = 2000 },
	}
	local probe = env.Instance.new(FOLDER)
	local meta: any = getmetatable(probe)
	local original = meta.__index
	meta.__index = function(o: any, k: any): any
		local props: any = rawget(o, "__props")
		local value = props[k]
		if value ~= nil then
			return value
		end
		local methods = ctx.methods
		if methods[k] == nil then
			if methods.IsA(o, PART_CLASS) then
				if k == ORIENTATION then
					return orientation(env, original(o, "CFrame"))
				elseif partDefaults[k] ~= nil then
					return partDefaults[k]
				end
			elseif methods.IsA(o, LIGHT_CLASS) and lightDefaults[k] ~= nil then
				return lightDefaults[k]
			elseif o.ClassName == MODEL_CLASS then
				if k == PRIMARY then
					return nil
				elseif k == STREAMING then
					return Enum.ModelStreamingMode.Default
				end
			end
		end
		local found = original(o, k)
		if found == nil then
			local audio = audioDefaults[o.ClassName]
			return if audio ~= nil then audio[k] else nil
		end
		return found
	end
	ctx.methods.IsDescendantOf = function(o: any, ancestor: any): boolean
		local at = o.Parent
		while at ~= nil do
			if at == ancestor then
				return true
			end
			at = at.Parent
		end
		return false
	end
end

function Lib.install(ctx: any)
	installValues(ctx.env, ctx.Enum)
	installReads(ctx)
end

local function moduleOf(ctx: any, name: string, source: string, parent: any, class: string): any
	local m = ctx.env.Instance.new(class)
	m.Name = name
	rawset(m, "__source", source)
	m.Source = source
	m.Parent = parent
	return m
end

local function folderOf(ctx: any, name: string, parent: any): any
	local f = ctx.env.Instance.new(FOLDER)
	f.Name = name
	f.Parent = parent
	return f
end

-- A script class for a template's kind in its file name, a module for none.
local function classOf(kind: string): string
	return if kind == "" then MODULE else SCRIPT
end

function Lib.tree(ctx: any, sources: { [string]: string }): Tree
	local folder = folderOf(ctx, "Tree", nil)
	local build = folderOf(ctx, BUILD_NAME, folder)
	local context = folderOf(ctx, CONTEXT_NAME, folder)
	local buildModule = moduleOf(ctx, BUILD_MODULE, sources[BUILD_KEY], build, MODULE)
	for key, source in sources do
		local base = string.match(key, ROOT_KEY)
		if base ~= nil then
			moduleOf(ctx, base, source, build, MODULE)
		else
			local child, kind = string.match(key, BUILD_CHILD_KEY)
			if child ~= nil and child ~= INIT then
				moduleOf(ctx, child, source, buildModule, classOf(kind))
			end
			local name, contextKind = string.match(key, CONTEXT_KEY)
			if name ~= nil then
				moduleOf(ctx, name, source, context, classOf(contextKind))
			end
		end
	end
	return {
		folder = folder,
		build = build,
		context = context,
		require = function(name: string): any
			local m = ctx.methods.FindFirstChild(context, name)
			assert(m ~= nil, `seoul_graft_roots_lib: no {name} in the tree's context`)
			return ctx.requireModule(m)
		end,
	}
end

function Lib.tools(ctx: any, sources: { [string]: string }): any
	local folder = folderOf(ctx, "Tools", nil)
	local out = {}
	for name, source in sources do
		out[name] = moduleOf(ctx, name, source, folder, MODULE)
	end
	local loaded = {}
	for name, m in out do
		loaded[name] = ctx.requireModule(m)
	end
	return loaded
end

local function kitOf(ctx: any, tree: Tree): any
	return ctx.requireModule(ctx.methods.FindFirstChild(tree.build, "Kit"))
end

function Lib.overCap(ctx: any, tree: Tree): number
	return kitOf(ctx, tree).SeoulSwap.overCap
end

function Lib.districtName(ctx: any, tree: Tree): string
	local L = kitOf(ctx, tree).Lifts
	return string.split(L.Floors[L.STREET].lobby, ".")[1]
end

function Lib.district(ctx: any, tree: Tree, name: string): any
	local folder = folderOf(ctx, name, nil)
	tree.require("District").build(folder)
	return folder
end

function Lib.garden(ctx: any, tree: Tree): any
	return tree.require("SkyGarden").build(folderOf(ctx, "Built", nil))
end

function Lib.districtCap(tree: Tree): number
	return tree.require("DistrictPlan").GROUND.D.chunk
end

function Lib.gardenCap(tree: Tree): number
	return tree.require("SkyGardenPlan").CHUNK
end

function Lib.measured(root: any, Snapshot: any): any
	local parts, lights, locked = 0, 0, 0
	for _, d in root:GetDescendants() do
		if d:IsA(PART_CLASS) then
			parts += 1
			locked += if d.Locked then 1 else 0
		elseif d:IsA(LIGHT_CLASS) then
			lights += 1
		end
	end
	return { rows = Snapshot.rows(root, false), parts = parts, lights = lights, locked = locked }
end

return Lib
