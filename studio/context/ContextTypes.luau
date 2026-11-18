--!strict
-- The context kit's shared types (Context and its sibling modules ContextGeom, ContextMembers, ContextShaft,
-- ContextJunction, ContextCrown, ContextStack, ContextGarden, ContextTower, ContextOwnTower, ContextTaxi and the
-- ContextDesigns* recipes). Types only, no values.
--
-- Contract:
--   Finish, Finishes     a Kit finish ({ material, colour, ... }) and Context.Finish by name: Context builds the table
--                        and hands it to each sibling that builds with it (a sibling can't require Context)
--   Opts                 a part's options (Kit.finish's opts)
--   Pt, Pts              a plan point { x, y } and a list of them
--   Piece                an outline piece { c, hx, hy, yaw?, faces?, clear? }, or a glass prism
--                        { c, hx, hy, prism = { A, B, C } } (a prism piece's c, hx and hy are placeholders: the
--                        outline's centre and 0)
--   Face                 one face of an outline: a frame (origin o, along unit u, outward unit n) and its half length h
--   Tier                 a tower's detail values (ContextPlan.TIER)
--   ShaftTier            the detail values a floor line reads (Tier's, and the own tower's)
--   SegmentTier          ShaftTier and the step of the finer members (0: none) a shaft segment reads (the own tower's)
--   Design               one design's values (ContextPlan.DESIGNS[name]); the recipes read their own fields
--   TowerPlan            a skyline tower's ContextPlan entry
--   TowerBuild           the state a tower's design recipe builds with (k)
--   Crown                one slab tower's crown values (kind, height and the kind's own values)
--   SegmentSpec, JunctionSpec, GardenSpec, StackSpec   the specs of the shared constructors
-- ModuleScript at ServerStorage.DalbitContext.ContextTypes. Mirror of studio/context/ContextTypes.luau in the project
-- folder.

export type Finish = { any }
export type Finishes = { [string]: Finish }
export type Opts = { [string]: any }
export type Pt = { number }
export type Pts = { Pt }

export type Piece = {
	c: Pt,
	hx: number,
	hy: number,
	yaw: number?,
	faces: { boolean }?,
	clear: number?,
	prism: Pts?,
}

export type Face = { o: Pt, u: Pt, n: Pt, h: number, ux: boolean, yaw: number? }

export type ShaftTier = {
	fin_step: number,
	fin_d: number,
	fin_w: number,
	fin2_d: number,
	fin2_w: number,
	glass_in: number,
	slab_out: number,
	spandrel: number,
	lit: number,
	people: number,
}
export type SegmentTier = ShaftTier & { fin2_step: number }
export type Tier = ShaftTier & { cols: number, trees: number }

export type Design = { [string]: any }

export type TowerPlan = {
	name: string,
	c: Pt,
	s: Pt,
	top: number,
	tier: string,
	design: string,
	seed: number,
	junctions: { number }?,
	greens: { number }?,
	bridge: { to: string, z: { number } }?,
}

export type TowerBuild = {
	model: Model,
	t: TowerPlan,
	T: Tier,
	rng: Random,
	c: Pt,
	hx: number,
	hy: number,
	m: Model,
	dm: Model,
	mflush: (Instance) -> Model,
	dflush: (Instance) -> Model,
	open: (string) -> (),
	flush: () -> (),
}

export type Crown = { [string]: any }

-- s = {c, hx, hy, z0, z1, T, rng, dm}
export type SegmentSpec = {
	c: Pt,
	hx: number,
	hy: number,
	z0: number,
	z1: number,
	T: SegmentTier,
	rng: Random,
	dm: Model,
}

-- j = {c, hx, hy, z0, z1, deck, out, cols, room_in, trees, green, rng}
export type JunctionSpec = {
	c: Pt,
	hx: number,
	hy: number,
	z0: number,
	z1: number,
	deck: number,
	out: number,
	cols: { Pt },
	room_in: number,
	trees: number,
	green: boolean,
	rng: Random,
}

-- g = {p, z0, z1, deck, core, cols, col_r, trees, tree, sides, roof, rng}
export type GardenSpec = {
	p: Piece,
	z0: number,
	z1: number,
	deck: number,
	core: number?,
	cols: number,
	col_r: number,
	trees: number,
	tree: Pt,
	sides: { [number]: boolean }?,
	roof: number?,
	rng: Random,
}

-- s = {zs, shape, floor, glass, grid, skip}
export type StackSpec = {
	zs: { number },
	shape: (number) -> { Piece },
	floor: (false | ((number) -> { Piece }))?,
	glass: Finish,
	grid: number?,
	skip: number?,
}

return {}
