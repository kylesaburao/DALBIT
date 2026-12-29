--!strict
-- The Build's last step (docs/detail-notes/66/move-plan.md section 8): sets a finished Building, built in
-- construction space (Kit.world's), on its building frame (studio/build/BuildingFrame.luau, Kit.Building). Owned by
-- gust-sky (studio/build).
--   OnFrame.set(root, frame, constructionY0)
--     For a frame that is not the identity, in one pass: every BasePart under root moves to F * its CFrame, every
--     Model (root too) gets F * the pivot it had before anything moved as its WorldPivot, and every attribute CARRY
--     names is carried through the frame by its kind. F is BuildingFrame.cframe(frame, constructionY0), and
--     constructionY0 is the construction datum (Kit.Y0). The Building has no welds or other joints (the Build makes
--     none; the joints gate's parts are anchored and unjointed), so moving each part moves nothing twice; attachments,
--     lights and emitters sit in their parts' space and follow them.
--     At the identity frame it returns at once and touches nothing: in Studio a CFrame is float32 and an identity
--     multiply can flip the sign of a zero in a rotation entry, turning an Orientation of 180 into -180, so the
--     unmoved Building's empty trial diff holds only if its parts are left alone.
--   OnFrame.CARRY: { [string]: Kind }    each Build-stamped attribute that holds a place, by its BuildNames name, and
--                                        its kind:
--       "CFrame"     F * value
--       "point"      the world point of the construction point (a Vector3)
--       "direction"  the direction turned by the frame (a Vector3)
--       "height"     a world Y: raised by the frame's y0 less constructionY0
--   OnFrame.CARRY_PREFIXES: { [string]: Kind }  the same, for names that are a prefix and a number (the music rooms'
--                                        Room<i>)
--   OnFrame.kind(name): Kind?            the kind CARRY or CARRY_PREFIXES gives name, nil when it holds no place
--   OnFrame.box(lo, hi): (CFrame, Vector3)  a box the Build stamps, from its corners lo and hi on construction space's
--                                        axes: its centre (lo + hi) / 2 as a CFrame (carried as a CFrame, so it keeps
--                                        the box's axes on a turned frame) and its size hi - lo along those axes
--                                        (placeless). A reader tests a point p with cf:PointToObjectSpace(p) against
--                                        half the size, and places a point at cf * a local offset.
--   OnFrame.PLACELESS: { string }        the other attributes the Build sets: names, ids, counts, times, levels,
--                                        colours, sizes and angles in their own part's or box's axes
--   OnFrame.PLACELESS_PREFIXES: { string }  the same, for names that are a prefix and a number (the rooms' RoomSize<i>)
--                                        With Kit.Motion's keys (the Ambient script's attributes) and
--                                        Build.CLUB_RIG_TUNING's keys (the ClubRig script's), every attribute the Build
--                                        sets is in exactly one of the carried names and the placeless names; the
--                                        offline test studio/build/tests/on_frame.luau checks it on the built Building.
-- Not covered: a part of the Building rebuilt later on its own (Build.zone, Build.props or Build.sizzle after the
-- set) is built in construction space and needs the set again for what it built.
-- ModuleScript at ServerStorage.DalbitBuild.Build.OnFrame. Mirror of studio/build/Build/OnFrame.luau in the project
-- folder.
local BuildNames = require("../BuildNames")
local Kit = require("../Kit")
local BuildingFrame = require("../BuildingFrame")

export type Kind = "CFrame" | "point" | "direction" | "height"

local DOOR, MUSIC, RIG = BuildNames.Doors.Attr, BuildNames.MusicRooms, BuildNames.Rig
local BASE_PART = "BasePart"
local MODEL = "Model"
local CFRAME_TYPE = "CFrame"
local VECTOR_TYPE = "Vector3"
local NUMBER_TYPE = "number"
local MODULE = "OnFrame"

local CARRY: { [string]: Kind } = {
	[BuildNames.Motion.Pivot] = "CFrame",
	[BuildNames.Grills.TabletAt] = "CFrame",
	[RIG.VipBox] = "CFrame",
	[RIG.PitBox] = "CFrame",
	[DOOR.Hinge] = "point",
	[BuildNames.GrillTables.SizzleAt] = "point",
	[MUSIC.At] = "point",
	[DOOR.HingeAxis] = "direction",
	[MUSIC.FloorLow] = "height",
	[MUSIC.FloorHigh] = "height",
	[RIG.LaserMinY] = "height",
}
table.freeze(CARRY)

local CARRY_PREFIXES: { [string]: Kind } = table.freeze({ [MUSIC.RoomPrefix] = "CFrame" :: Kind } :: { [string]: Kind })

local PLACELESS: { string } = table.freeze({
	-- the doors (Walls.swing) and UMBRA's bookcase lever
	DOOR.OpenYaw,
	DOOR.ClosedYaw,
	DOOR.Reach,
	DOOR.SwingTime,
	DOOR.AutoClose,
	BuildNames.Doors.Opens,
	-- GUST doors use portal-relative pivots, dimensions in studs and fixed mechanism options.
	BuildNames.OperationsDoor.Attr.Open,
	BuildNames.OperationsDoor.Attr.Travel,
	BuildNames.OperationsDoor.Attr.Clear,
	BuildNames.OperationsDoor.Attr.Radius,
	BuildNames.OperationsDoor.Attr.Enclosed,
	BuildNames.OperationsDoor.Attr.Single,
	BuildNames.OperationsDoor.Attr.Stair,
	BuildNames.OperationsDoor.Attr.Rise,
	BuildNames.OperationsDoor.Attr.TurnDepth,
	-- the music rooms' script and its zone and door references
	MUSIC.Interval,
	MUSIC.Fade,
	MUSIC.InsideFrequency,
	MUSIC.InsideVolume,
	MUSIC.OpenFrequency,
	MUSIC.OpenVolume,
	MUSIC.OpenReach,
	MUSIC.Floor,
	MUSIC.Rest,
	MUSIC.DoorRoom,
	-- the grills and the tablet places
	BuildNames.Grills.Key,
	BuildNames.Grills.Size,
	BuildNames.Grills.SettingOf,
	BuildNames.TabletPlace.Place,
	BuildNames.TabletPlace.Key,
	BuildNames.TabletPlace.Title,
	BuildNames.TabletPlace.Tablet,
	Kit.Food.Table.ClassAttribute,
	Kit.Food.Table.SurfaceAttribute,
	Kit.Food.Table.SurfaceSizeAttribute,
	Kit.Food.Table.SurfaceFrameAttribute, -- relative to its attachment
	-- the set-down anchors' key and Ledge spot area (a size in the anchor's own axes)
	BuildNames.SetDown.Key,
	BuildNames.SetDown.Size,
	-- the rig: its cue and venue, the LED wall's grid, the lasers' targets and the glass lines' chase
	RIG.Cue,
	RIG.Venue,
	RIG.Col,
	RIG.Row,
	RIG.Cols,
	RIG.Rows,
	RIG.Index,
	RIG.Order,
	-- the VIP sweeps' and the pit's sizes along their boxes' axes
	RIG.VipSize,
	RIG.PitSize,
	-- the display anchors (Room: a size in the anchor's own axes), the private rooms' plates (Room: an id)
	BuildNames.Display.Display,
	BuildNames.Display.Index,
	BuildNames.Display.Room,
	-- the day's lights and the interior zones
	BuildNames.DayNight.OnAt,
	BuildNames.Interior.Entry,
	-- the joints gate's structural flag, the hall's kerb segments' order and its pulsing panels (Kit's names)
	Kit.STRUCTURAL,
	Kit.HallLights.Names.Segment,
	Kit.HallLights.Names.Panel,
})

local PLACELESS_PREFIXES: { string } = table.freeze({ MUSIC.RoomSizePrefix })

-- a numbered name's prefix: the name less its trailing digits
local NUMBERED = "^(.-)%d+$"

local OnFrame = {}
OnFrame.CARRY = CARRY
OnFrame.CARRY_PREFIXES = CARRY_PREFIXES
OnFrame.PLACELESS = PLACELESS
OnFrame.PLACELESS_PREFIXES = PLACELESS_PREFIXES

function OnFrame.kind(name: string): Kind?
	local kind: Kind? = CARRY[name]
	if kind ~= nil then
		return kind
	end
	local prefix = string.match(name, NUMBERED)
	return if prefix ~= nil then CARRY_PREFIXES[prefix] else nil
end

function OnFrame.box(lo: Vector3, hi: Vector3): (CFrame, Vector3)
	return CFrame.new((lo + hi) / 2), hi - lo
end

-- The value v of attribute name, of kind, carried through the frame f (F its CFrame, y0c the construction datum).
local function carried(kind: Kind, v: any, name: string, f: BuildingFrame.Frame, F: CFrame, y0c: number): any
	local t = typeof(v)
	if kind == "CFrame" then
		assert(t == CFRAME_TYPE, MODULE .. ": " .. name .. " is a " .. t .. ", not a CFrame")
		return F * v
	elseif kind == "height" then
		assert(t == NUMBER_TYPE, MODULE .. ": " .. name .. " is a " .. t .. ", not a number")
		return f.y0 + (v - y0c)
	end
	assert(t == VECTOR_TYPE, MODULE .. ": " .. name .. " is a " .. t .. ", not a Vector3")
	if kind == "point" then
		return BuildingFrame.toWorld(f, v.X, -v.Z, v.Y - y0c)
	end
	return BuildingFrame.toWorldVector(f, v.X, -v.Z, v.Y)
end

function OnFrame.set(root: Instance, f: BuildingFrame.Frame, constructionY0: number)
	if BuildingFrame.isIdentity(f) then
		-- nothing moves; and touching the parts could flip a signed zero in Studio's float32 CFrames (header)
		return
	end
	local F = BuildingFrame.cframe(f, constructionY0)
	local all = root:GetDescendants()
	table.insert(all, root)
	local pivots: { [Model]: CFrame } = {}
	for _, d in all do
		if d:IsA(MODEL) then
			pivots[d :: Model] = (d :: Model):GetPivot()
		end
	end
	for _, d in all do
		if d:IsA(BASE_PART) then
			local p = d :: BasePart
			p.CFrame = F * p.CFrame
		end
	end
	for m, pivot in pivots do
		m.WorldPivot = F * pivot
	end
	for _, d in all do
		for name, v in d:GetAttributes() do
			local kind: Kind? = OnFrame.kind(name)
			if kind ~= nil then
				d:SetAttribute(name, carried(kind, v, name, f, F, constructionY0))
			end
		end
	end
end

return table.freeze(OnFrame)
