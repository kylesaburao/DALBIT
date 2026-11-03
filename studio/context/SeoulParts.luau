--!strict
-- The Seoul 2100 section constructors' shared helpers (brief 42), so no section writes its own:
--   SeoulParts.parts(kit, plan) -> Parts: Kit's part helpers (box, boxAt, cylinder, segment, tube, world) at heights
--     above the street: every z a constructor passes is SeoulPlan's (studs above the street), placed at world height
--     plan.Root.z + z. Plan x and y are Kit's plan frame as they are.
--   SeoulParts.stamp(inst, sourceId, group, component, placement) -> inst: the attributes every built object carries
--     (SeoulNames.Attr: SourceObjectId the archive id, SemanticGroup its parent_group, ComponentType, PlacementGroup).
--   SeoulParts.model(parent, name, persistent) -> Model: a streaming model, Persistent (the towers, as the city's) or
--     Atomic (everything else, streamed near the player), parented last.
--   SeoulParts.chunker(kit, plan, parent, prefix, persistent) -> Chunker: chunked building over Kit.chunk. take(n)
--     gives the chunk model to put n more parts in, flushing the current one (parent and yield, Kit.chunk's flush)
--     when n would take it past plan.Root.chunk; finish() flushes the last. Chunks are named
--     <prefix><SeoulNames.ChunkSeparator><n> and stream as model() makes them.
-- Types: SeoulPlan (the generated module's), SeoulKit (what a constructor receives: Kit; Context.Finish, the
-- finishes besides Kit.Palette, answer 20; Walls, the house's swing doors (Build.Walls), which SeoulRows' gates
-- need; and VenueNames, the show venues' names (ReplicatedStorage.DalbitClub.VenueNames), which SeoulShow applies;
-- an offline kit may leave Walls and VenueNames out), VenueNamesApi, Constructor ((parent, plan, kit) -> ()),
-- SectionModule ({ build }), Swatch, PartOpts (Kit.finish's options), Parts and Chunker. The kit record is passed in,
-- never required here, so offline tests inject theirs.
-- ModuleScript at ServerStorage.DalbitContext.SeoulParts. Mirror of studio/context/SeoulParts.luau in the project
-- folder.
local SeoulNames = require("./SeoulNames")

-- Kit's and Context's types, from their fixed paths (types only, never run here)
type KitApi = typeof(require(script.Parent.Parent.DalbitBuild.Kit))
type ContextFinish = typeof(require("./Context").Finish)
type WallsApi = typeof(require(script.Parent.Parent.DalbitBuild.Build.Walls))
export type VenueNamesApi = typeof(require(game:GetService("ReplicatedStorage").DalbitClub.VenueNames))

export type SeoulPlan = typeof(require("./SeoulPlan"))

export type SeoulKit = {
	Kit: KitApi,
	Finish: ContextFinish,
	Walls: WallsApi?,
	VenueNames: VenueNamesApi?,
}

export type Constructor = (parent: Model, plan: SeoulPlan, kit: SeoulKit) -> ()

export type SectionModule = {
	build: Constructor,
}

-- a finish: Kit.Palette's swatch shape, { material, colour, Transparency?, Reflectance? } (a Context.Finish entry too)
export type Swatch = { [number]: Enum.Material | Color3, Transparency: number?, Reflectance: number? }

-- Kit.finish's options
export type PartOpts = {
	className: string?,
	Transparency: number?,
	Reflectance: number?,
	CastShadow: boolean?,
	CanCollide: boolean?,
	decor: boolean?,
	color: Color3?,
	material: Enum.Material?,
}

export type Parts = {
	world: (x: number, y: number, z: number) -> Vector3,
	box: (
		parent: Instance,
		name: string,
		x0: number,
		y0: number,
		z0: number,
		x1: number,
		y1: number,
		z1: number,
		finish: Swatch,
		opts: PartOpts?
	) -> BasePart,
	boxAt: (
		parent: Instance,
		name: string,
		cx: number,
		cy: number,
		cz: number,
		sx: number,
		sy: number,
		sz: number,
		yaw: number,
		finish: Swatch,
		opts: PartOpts?
	) -> BasePart,
	cylinder: (
		parent: Instance,
		name: string,
		cx: number,
		cy: number,
		z0: number,
		z1: number,
		r: number,
		finish: Swatch,
		opts: PartOpts?
	) -> BasePart,
	segment: (
		parent: Instance,
		name: string,
		x0: number,
		y0: number,
		z0: number,
		x1: number,
		y1: number,
		z1: number,
		w: number,
		finish: Swatch,
		opts: PartOpts?
	) -> BasePart,
	tube: (
		parent: Instance,
		name: string,
		x0: number,
		y0: number,
		z0: number,
		x1: number,
		y1: number,
		z1: number,
		r: number,
		finish: Swatch,
		opts: PartOpts?
	) -> BasePart,
}

export type Chunker = {
	take: (n: number) -> Model,
	finish: () -> (),
}

local SeoulParts = {}

function SeoulParts.parts(kit: SeoulKit, plan: SeoulPlan): Parts
	local K = kit.Kit
	local gz = plan.Root.z
	return {
		world = function(x, y, z)
			return K.world(x, y, gz + z)
		end,
		box = function(parent, name, x0, y0, z0, x1, y1, z1, finish, opts)
			return K.box(parent, name, x0, y0, gz + z0, x1, y1, gz + z1, finish, opts)
		end,
		boxAt = function(parent, name, cx, cy, cz, sx, sy, sz, yaw, finish, opts)
			return K.boxAt(parent, name, cx, cy, gz + cz, sx, sy, sz, yaw, finish, opts)
		end,
		cylinder = function(parent, name, cx, cy, z0, z1, r, finish, opts)
			return K.cylinder(parent, name, cx, cy, gz + z0, gz + z1, r, finish, opts)
		end,
		segment = function(parent, name, x0, y0, z0, x1, y1, z1, w, finish, opts)
			return K.segment(parent, name, x0, y0, gz + z0, x1, y1, gz + z1, w, finish, opts)
		end,
		tube = function(parent, name, x0, y0, z0, x1, y1, z1, r, finish, opts)
			return K.tube(parent, name, x0, y0, gz + z0, x1, y1, gz + z1, r, finish, opts)
		end,
	}
end

function SeoulParts.stamp<T>(inst: T & Instance, sourceId: string, group: string, component: string, placement: string): T
	local A = SeoulNames.Attr
	inst:SetAttribute(A.SourceObjectId, sourceId)
	inst:SetAttribute(A.SemanticGroup, group)
	inst:SetAttribute(A.ComponentType, component)
	inst:SetAttribute(A.PlacementGroup, placement)
	return inst
end

local function streaming(m: Model, persistent: boolean)
	m.ModelStreamingMode = if persistent then Enum.ModelStreamingMode.Persistent else Enum.ModelStreamingMode.Atomic
end

function SeoulParts.model(parent: Instance?, name: string, persistent: boolean): Model
	local m = Instance.new("Model")
	m.Name = name
	streaming(m, persistent)
	m.Parent = parent
	return m
end

function SeoulParts.chunker(kit: SeoulKit, plan: SeoulPlan, parent: Model, prefix: string, persistent: boolean): Chunker
	local cap = plan.Root.chunk
	local index, count = 0, 0
	local current: Model? = nil
	local flush: ((Instance) -> Model)? = nil

	local function close()
		if current ~= nil and flush ~= nil then
			flush(parent)
		end
		current, flush, count = nil, nil, 0
	end

	local function take(n: number): Model
		local open = current
		if open ~= nil and count + n <= cap then
			count += n
			return open
		end
		close()
		index += 1
		local m, f = kit.Kit.chunk(prefix .. SeoulNames.ChunkSeparator .. index)
		streaming(m, persistent)
		current, flush, count = m, f, n
		return m
	end

	return { take = take, finish = close }
end

return table.freeze(SeoulParts)
