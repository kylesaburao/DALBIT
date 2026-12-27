--!strict
-- The rain's carrier pool (brief 66 answers 21.5 and 21.15; docs/builders/sky-rain.md "The plan" item 3): what the
-- client's rain (StreetRain) shows, as carriers of three looks, and which of its pooled carrier parts shows each, so it
-- reuses its parts and never destroys and recreates them. Pure Luau, no Roblox API: vectors are plain { X, Y, Z }
-- tables, and the offline test (studio/sky/tests/rainpool.luau) drives it.
--   RainPool.Look                      -- the looks (SkyNames.Kind's Streak, Splash and Drop), also the parts' names:
--                                      -- Streak, rain falling; Splash, drops off the surface it lands on; Drop, a drop
--                                      -- on wet glass
--   RainPool.fall(wind, lean) -> Vec3  -- the unit direction the rain falls: straight down turned lean degrees toward
--                                      -- the level unit vector wind (world up is +Y)
--   RainPool.fromBox(box, cfg) -> Carrier
--                                      -- a RainPlan box as a carrier of its look: its frame, size and rate as
--                                      -- planned; a streak lives the box's lifetime, a splash cfg.splashLife (whose
--                                      -- max is the box's)
--   RainPool.prefix(boxes, cfg, last?) -> Prefix
--                                      -- reuse only the same immutable boxes array and config. Treat the returned
--                                      -- carriers as immutable too. Clone the array before appending fresh glass.
--   RainPool.changedRate(base, factor, requested?) -> number?
--                                      -- the scaled rate if different from the last request, nil otherwise
--   RainPool.fromFace(face, drop) -> Carrier
--                                      -- a wet glass face (WetGlass's) as a Drop carrier: drop.depth thick, its back
--                                      -- drop.off out from the glass along the face's normal, as wide and tall as the
--                                      -- face, its look vector the normal, drop.rate per square stud of face, living
--                                      -- drop.life
--   RainPool.new() -> Pool             -- an empty pool
--   RainPool.reconcile(pool, carriers) -> Changes
--                                      -- the carriers onto the pool: per look, the n carriers of that look in order
--                                      -- take its slots 1 to n. make lists the slots to add (those past the look's
--                                      -- count so far, in order), show only new, changed or redisplayed slots, and hide the slots
--                                      -- the last reconcile showed that this one doesn't. A slot, once made, is never
--                                      -- removed. shown counts all visible slots. Carriers retained by the pool
--                                      -- must stay immutable.
-- A Carrier's part is CFrame.fromMatrix(center, right, up) with Size (size.X, size.Y, size.Z), size.X along right,
-- size.Y along up and size.Z along its look vector (right x up negated), the way a Front emitter flies its particles;
-- rate is at full rain, before the level and storm factors the client applies, and life its Lifetime range.
-- Each Pool is its caller's own; the module holds no state. ModuleScript at ReplicatedStorage.DalbitSky.RainPool.
-- Mirror of studio/sky/client/RainPool.luau in the project folder.
local N = require("./SkyNames")
local RainPlan = require("./RainPlan")
local WetGlass = require("./WetGlass")

local RainPool = {}

export type Vec3 = RainPlan.Vec3
export type Range = RainPlan.Range
export type Look = string -- one of RainPool.Look's values
export type Carrier = { look: Look, center: Vec3, right: Vec3, up: Vec3, size: Vec3, rate: number, life: Range }
-- the Drop values fromFace reads (Kit.Atmosphere.Rain.Drop's)
export type DropFit = { off: number, depth: number, rate: number, life: Range }
export type Slot = { look: Look, index: number }
export type Show = { look: Look, index: number, carrier: Carrier }
export type Changes = { make: { Slot }, show: { Show }, hide: { Slot } }
export type Prefix = { boxes: { RainPlan.Box }, cfg: RainPlan.Config, carriers: { Carrier } }
export type Pool = {
	made: { [Look]: number },
	shown: { [Look]: number },
	visible: { [Look]: { [number]: Carrier? } },
}

RainPool.Look = table.freeze({
	Streak = N.Kind.Streak,
	Splash = N.Kind.Splash,
	Drop = N.Kind.Drop,
})
local LOOK = RainPool.Look
local LOOKS: { Look } = table.freeze({ LOOK.Streak, LOOK.Splash, LOOK.Drop })
local OF_KIND: { [RainPlan.Kind]: Look } = table.freeze({
	[RainPlan.Kind.Streak] = LOOK.Streak,
	[RainPlan.Kind.Splash] = LOOK.Splash,
})
local UP: Vec3 = table.freeze({ X = 0, Y = 1, Z = 0 }) -- world up (Kit.world)

function RainPool.fall(wind: Vec3, lean: number): Vec3
	local a = math.rad(lean)
	local s, c = math.sin(a), math.cos(a)
	return { X = wind.X * s, Y = -c, Z = wind.Z * s }
end

function RainPool.fromBox(box: RainPlan.Box, cfg: RainPlan.Config): Carrier
	local look = OF_KIND[box.kind]
	return {
		look = look,
		center = box.center,
		right = box.right,
		up = box.up,
		size = box.size,
		rate = box.rate,
		life = if look == LOOK.Splash then cfg.splashLife else { min = box.lifetime, max = box.lifetime },
	}
end

function RainPool.prefix(boxes: { RainPlan.Box }, cfg: RainPlan.Config, last: Prefix?): Prefix
	if last ~= nil and last.boxes == boxes and last.cfg == cfg then
		return last
	end
	local carriers: { Carrier } = table.create(#boxes)
	for _, b in boxes do
		table.insert(carriers, RainPool.fromBox(b, cfg))
	end
	return { boxes = boxes, cfg = cfg, carriers = carriers }
end

function RainPool.changedRate(base: number, factor: number, requested: number?): number?
	local rate = base * factor
	return if rate == requested then nil else rate
end

function RainPool.fromFace(face: WetGlass.Face, drop: DropFit): Carrier
	local c, n, r = face.center, face.normal, face.right
	local out = drop.off + drop.depth / 2
	return {
		look = LOOK.Drop,
		center = { X = c.x + n.x * out, Y = c.y + n.y * out, Z = c.z + n.z * out },
		right = { X = -r.x, Y = -r.y, Z = -r.z }, -- so right x up is into the glass and the look vector the normal
		up = UP,
		size = { X = face.width, Y = face.height, Z = drop.depth },
		rate = drop.rate * face.width * face.height,
		life = drop.life,
	}
end

function RainPool.new(): Pool
	local made: { [Look]: number } = {}
	local shown: { [Look]: number } = {}
	local visible: { [Look]: { [number]: Carrier? } } = {}
	for _, look in LOOKS do
		made[look] = 0
		shown[look] = 0
		visible[look] = {}
	end
	return { made = made, shown = shown, visible = visible }
end

local function sameVector(a: Vec3, b: Vec3): boolean
	return a.X == b.X and a.Y == b.Y and a.Z == b.Z
end

local function sameCarrier(a: Carrier, b: Carrier): boolean
	return a == b
		or (
			a.rate == b.rate
			and a.life.min == b.life.min
			and a.life.max == b.life.max
			and sameVector(a.center, b.center)
			and sameVector(a.right, b.right)
			and sameVector(a.up, b.up)
			and sameVector(a.size, b.size)
		)
end

function RainPool.reconcile(pool: Pool, carriers: { Carrier }): Changes
	local out: Changes = { make = {}, show = {}, hide = {} }
	local used: { [Look]: number } = {}
	for _, look in LOOKS do
		used[look] = 0
	end
	for _, c in carriers do
		local index = used[c.look] + 1
		used[c.look] = index
		if index > pool.made[c.look] then
			pool.made[c.look] = index
			table.insert(out.make, { look = c.look, index = index })
		end
		local visible = pool.visible[c.look]
		local previous = visible[index]
		if previous == nil or not sameCarrier(previous, c) then
			table.insert(out.show, { look = c.look, index = index, carrier = c })
		end
		visible[index] = c
	end
	for _, look in LOOKS do
		for index = used[look] + 1, pool.shown[look] do
			pool.visible[look][index] = nil
			table.insert(out.hide, { look = look, index = index })
		end
		pool.shown[look] = used[look]
	end
	return out
end

return table.freeze(RainPool)
