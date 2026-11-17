--!strict
-- The laser rig-data contract (brief 51 items 58 and 62): the records the level engine consumes for each venue's rig,
-- Kit's shape for a venue's Rig, and the shapes the plan generators emit for it. Venue-neutral: no Roblox API, no Kit;
-- the names these records hold are Kit.LaserRigNames' strings, passed in. Adapters from plan data to these records are
-- RigRows'.
--
-- Frames and units:
--   - every position and anchor is in its venue's plan frame, studs: x east, y north, z up. The stadium's are
--     SeoulShowPlan's (z over the street; the floor at Spots.Floor.Z), ECLIPSE's are Plan's (z over Plan.Z_LOWER's
--     datum). The venue's runtime glue maps that frame to the world;
--   - the engine's records (Emitter, Anchors) carry radians: yaw counter-clockwise from +x (east), tilt and pitch up
--     from level; the plan rows and Kit carry degrees, in the same senses.
--
-- The engine's records:
--   Emitter  -- one laser: id (its plan key: the stadium row's BindingKey), set (a LaserRigNames.Set name), cluster (its
--            -- neighbour group's key, item 10), position, yaw and tilt (its lens as built), aim (its aim class, a
--            -- LaserRigNames.Aim name: a new set's, or one of today's stadium classes Out, Wall, Speaker and Down), beams
--            -- (rays in its fan), partner (its mirror partner's id; nil: none), stage (true: a stage set's emitter,
--            -- aiming only upward)
--   Anchors  -- the shapes' world anchors (item 58, LaserRigNames.Anchor): stage (the point the star meets at),
--            -- floorCentre, halo (the ring round the bowl or floor: an ellipse, round where rx equals ry), ceiling (the
--            -- clearance plane's height), ringGaps and stands (the stadium's; nil in ECLIPSE)
--   Gap      -- one clear window through the ring rig: the radial band innerR to outerR about the floor's centre and the
--            -- azimuths from..to (counter-clockwise), at the height zBuilt (the rings at their built height) and zLowest
--            -- (the rings at the ripple's lowest)
--
-- Kit's shape (Kit.ShowVenues.<id>.Rig; each field's meaning beside STADIUM_RIG in Kit): KitRig, KitSet, KitWindow, and
-- KitNames for Kit.LaserRigNames. A KitWindow carries a Low, or a LowRule (a KitNames.LowRule name) where each lens's
-- Low comes from a rule at span build time (today's stadium classes, Out, Wall, Speaker and Down: LaserAimWorld);
-- KitNames.Aim holds those classes and the new sets'.
--
-- The stadium plan's shapes (SeoulShowPlan.Production, emitted by the seoul_production generators):
--   PlanRow        -- a Fixtures row of today's sets (Towers): StadiumRow without Set and Cluster
--   StadiumRow     -- a Fixtures row: today's fields, and for a new set's row Set (its LaserRigNames.Set name) and
--                  -- Cluster (its neighbour group's key, by the set's Cluster rule: the set's name in lower case, a dot
--                  -- and the group's number; Zone's number is the row's Sector, Half's its side of the DJ sets' axis).
--                  -- Today's rows carry neither: their set is Towers and their cluster their Zone. A new set's row has
--                  -- Pylon 0 (a ring row, so RigRows.partners pairs it half a turn round in its class) and its set's Aim;
--                  -- the generator numbers a set's rows round its ring counter-clockwise, so partners follow the ids
--   StadiumAnchors -- Production.Anchors: Stage and FloorCentre points; Halo { Centre, Radius, Z }; Ceiling { Z };
--                  -- RingGaps, StadiumGap rows { InnerR, OuterR, From, To (degrees), Z { Built, Lowest } }; Stands
--                  -- { InnerR, OuterR, ZMin, ZMax }, the concourse roof band inside the bowl about the floor's
--                  -- centre (r washR to the glazing's outer face, z the concourse roof's top to the drum's top)
--
-- ECLIPSE's plan shapes (Plan, from render_plan.py): tuples of numbers, read by RigTypes.TUPLE and RigTypes.HALO:
--   CLUB_LASERS          -- today's stacks: { x, y } each (their lens height is the stacks set's Lens in Kit's Rig, their
--                        -- yaw the build's)
--   CLUB_LASERS_BOOTH    -- the booth set: { x, y, z, yaw, partner } each
--   CLUB_LASERS_WALL     -- the wall set: { x, y, z, yaw, partner, face } each; face is the Plan.FACE_* value of the
--                        -- wall's inner face (the way it looks, as CLUB_ACOUSTIC_RUNS'), the emitter's cluster
--   partner              -- the place in the same list of the emitter's mirror partner (the venue's Mirror rule, Across:
--                        -- reflected across the line through the stage point and the floor's centre); partners are
--                        -- mutual
--   CLUB_LASER_STAGE     -- { x, y, z }; CLUB_LASER_FLOOR { x, y, z }; CLUB_LASER_HALO { cx, cy, rx, ry, z };
--   CLUB_LASER_CEILING   -- z
--   Each emitter list is in the plan's order, which is the set's id order (place k is id k, RigRows.eclipseId).
-- Allocation: none. State: none. ModuleScript at ReplicatedStorage.DalbitClub.RigTypes. Mirror of
-- studio/club/client/RigTypes.luau. Test: studio/club/tests/show/laser_rig.luau.

export type Point = { x: number, y: number, z: number }
export type Point2 = { x: number, y: number }

export type Emitter = {
	id: string,
	set: string,
	cluster: string,
	position: Point,
	yaw: number,
	tilt: number,
	aim: string,
	beams: number,
	partner: string?,
	stage: boolean,
}
export type Halo = { centre: Point2, rx: number, ry: number, z: number }
export type Gap = { innerR: number, outerR: number, from: number, to: number, zBuilt: number, zLowest: number }
export type Stands = { innerR: number, outerR: number, zMin: number, zMax: number }
export type Anchors = {
	stage: Point,
	floorCentre: Point,
	halo: Halo,
	ceiling: number,
	ringGaps: { Gap }?,
	stands: Stands?,
	-- a centre stage's front (its point over the floor's centre): the plan yaw, radians, its main DJ set faces
	-- (LaserVenueInput.stageFront); nil where the stage point itself gives the front
	front: number?,
}

export type KitSet = {
	Count: number?,
	Aim: string?,
	Cluster: string,
	Beams: number,
	Live: boolean,
	Stage: boolean,
	On: string?,
	LensMin: number?,
	-- studs over the venue's floor every lens stands at, for a set whose lenses all stand at one height and whose
	-- positions aren't in the plan's tuples (ECLIPSE's stacks, CLUB_LASERS); nil where the plan carries each lens's z
	Lens: number?,
	-- degrees between the deck's slot centres, for a set on the deck's slot grid (the stadium's Centre); nil elsewhere
	Slot: number?,
	MastShare: number?,
}
export type KitWindow = { Pan: number, Low: number?, LowRule: string?, High: number }
export type KitRig = {
	Sets: { [string]: KitSet },
	Aims: { [string]: KitWindow },
	Mirror: { Rule: string, Default: boolean },
	Clearance: { OverFloor: number, Under: number? },
	Anchors: { string },
}
export type KitNames = {
	Set: { Towers: string, Centre: string, Edge: string, Stacks: string, Booth: string, Walls: string },
	Aim: {
		Out: string,
		Wall: string,
		Speaker: string,
		Down: string,
		Deck: string,
		Rim: string,
		Stack: string,
		Booth: string,
		Sheet: string,
	},
	Cluster: { Zone: string, Half: string, Set: string, Wall: string },
	Mirror: { Round: string, Across: string },
	On: { Deck: string, Rim: string, Booth: string, Walls: string },
	LowRule: { Clearance: string },
	Anchor: {
		Stage: string,
		FloorCentre: string,
		Halo: string,
		Ceiling: string,
		RingGaps: string,
		Stands: string,
	},
}

-- a Fixtures row as the plan types it today
export type PlanRow = {
	Id: string,
	Family: string,
	Group: string,
	Sector: number,
	Station: number,
	Pylon: number,
	Position: Point,
	Yaw: number,
	Tilt: number,
	Azimuth: number,
	Mount: string,
	BindingKey: string,
	Zone: string,
	Aim: string,
	Fan: number,
	Rise: number,
	Reach: number,
	AimSpeaker: string,
}
-- a Fixtures row with the new sets' fields
export type StadiumRow = {
	Id: string,
	Family: string,
	Group: string,
	Sector: number,
	Station: number,
	Pylon: number,
	Position: Point,
	Yaw: number,
	Tilt: number,
	Azimuth: number,
	Mount: string,
	BindingKey: string,
	Zone: string,
	Aim: string,
	Fan: number,
	Rise: number,
	Reach: number,
	AimSpeaker: string,
	Set: string?,
	Cluster: string?,
}
export type StadiumGap = {
	InnerR: number,
	OuterR: number,
	From: number,
	To: number,
	Z: { Built: number, Lowest: number },
}
export type StadiumAnchors = {
	Stage: Point,
	FloorCentre: Point,
	Halo: { Centre: Point2, Radius: number, Z: number },
	Ceiling: { Z: number },
	RingGaps: { StadiumGap },
	Stands: { InnerR: number, OuterR: number, ZMin: number, ZMax: number },
}
-- the plan fields the stadium adapter reads: the laser family's name and the rows, as the plan types them (Set and
-- Cluster optional, set on a new set's rows)
export type StadiumProduction = {
	Names: { Family: { Laser: string } },
	Fixtures: { StadiumRow },
	Anchors: StadiumAnchors?,
}

-- ECLIPSE's Plan fields for the rig: today's stacks and, once render_plan emits them, the new sets and the anchors
export type EclipsePlan = {
	CLUB_LASERS: { { number } },
	CLUB_LASERS_BOOTH: { { number } }?,
	CLUB_LASERS_WALL: { { number } }?,
	CLUB_LASER_STAGE: { number }?,
	CLUB_LASER_FLOOR: { number }?,
	CLUB_LASER_HALO: { number }?,
	CLUB_LASER_CEILING: number?,
}

local RigTypes = {}

-- an ECLIPSE emitter or point tuple's places: x, y, z, then an emitter's yaw (degrees) and mirror partner's place, and a
-- wall emitter's face
RigTypes.TUPLE = table.freeze({ X = 1, Y = 2, Z = 3, Yaw = 4, Partner = 5, Face = 6 })
-- the ECLIPSE halo tuple's places: its centre, its two semi-axes and its height
RigTypes.HALO = table.freeze({ X = 1, Y = 2, RX = 3, RY = 4, Z = 5 })

return table.freeze(RigTypes)
