--!strict
-- Joints gate (run with execute_luau, datamodel "Edit"; read-only). Linear members that meet build
-- through the Kit joint helper (Kit.run) and pass this gate (phase 5j). Under each root (default
-- Workspace.Dalbit.Building) every visible Part (block or cylinder) and WedgePart becomes a plain
-- record, and Kit.Joint.audit does the geometry (pure, tested offline by
-- studio/gates/tests/joints_test.luau):
--   scope: Kit.Joint.member: structural parts, every Glass and Neon part, and the trim families
--     Kit.Joint.TRIMS names (brass lines, cap rails, nosings, foot rails, skirtings), outside Props
--     folders; every other part still fills joints as a solid
--   linear members: blocks at least Kit.Detail.JOINT_ASPECT times as long as their section's larger
--     side (bars), or upright panels at least that many times as tall as thick (glass, dividers,
--     walls); level plates (floors, tops, tiles), wedges and cylinders are not members but still fill
--     joints as solids
--   families: one Material and Color, one kind (a run, or panels stacked), sections within
--     JOINT_SECTION of each other
--   joints: each member end paired with every family member within JOINT_REACH of it: end to end,
--     lapped, a corner or a T
--   apart: members whose sections clear each other across the pair don't meet (parallel: two runs
--     side by side; angled: the next course of a stack, when the end already meets one in line)
--   depth across: an angled pair whose depths along their common normal differ by more than
--     JOINT_SECTION is a shallower member dying into a deeper one's face, not one run turning
--   offenders: an end gap, an out-of-plane offset or an out-of-height offset over JOINT_TOL, unless
--     another part fills the gap (a post, a mullion, a corner piece); a pair that ACCEPT lists is
--     counted as accepted, not failed
--   coplanar overlaps (Kit.Joint.coplanar, z-fighting): every visible block not EXEMPT, two faces
--     facing the same way in one plane within Kit.Detail.COPLANAR_TOL and overlapping in area; counted
--     by class (the two parts' names) and failed unless ACCEPT_COPLANAR lists the pair (an entry with down = true
--     only where the shared faces face down)
-- Each root's report: its full name; parts, members, families; joints by kind; offenders by kind and
-- by zone (the first two folders under the root); up to MAX_LISTED offenders, worst first, with the
-- kind, gap, plane and height in studs, the joint's plan point and both full names; the accepted pairs
-- by entry; the coplanar overlaps by class with up to MAX_LISTED named; PASS or FAIL.
-- Exceptions: EXEMPT below (each one also a row in DECISIONS). Roots parameter: to gate other builds
-- (e.g. sibling rebuilds), set _G.gateRoots to a list of their folders before running; it is cleared
-- on use, so a later run gates the default again.
-- A joint's plan point is the world point taken back through the building frame (Kit.Building, converted by
-- BuildingFrame): the Building's plan terms. For a root off the Building (a lift folder, a context shop) it is the
-- same point in the Building's plan terms, which are the site's while the frame is the identity.
type KitApi = typeof(require(game.ServerStorage.DalbitBuild.Kit))
type FrameApi = typeof(require(game.ServerStorage.DalbitBuild.BuildingFrame))
type NamesApi = typeof(require(game.ServerStorage.DalbitBuild.BuildNames))
local MAX_LISTED = 20 -- offenders named per root: enough to find the constructor at fault; the counts cover the rest
local roots: { Instance } = _G.gateRoots or { workspace.Dalbit.Building }
_G.gateRoots = nil
-- Kit requires its sibling Plan, so copy the whole kit folder (a fresh require, as clearances.luau)
local kit = game.ServerStorage.DalbitBuild:Clone()
local Kit = require(kit.Kit) :: KitApi
local BuildingFrame = require(kit.BuildingFrame) :: FrameApi
local OPEN_YAW = (require(kit.BuildNames) :: NamesApi).Doors.Attr.OpenYaw
assert(
	Kit.Joint and Kit.Joint.member,
	"DalbitBuild.Kit has no Joint.member: push the Kit with the joint helper and its scope first"
)
local tol = Kit.Detail.JOINT_TOL

-- Accepted exceptions: { Lua pattern on the part's full name, reason (with its DECISIONS row), joints = true when
-- only the joint pairing leaves it out (the coplanar check still compares its faces) }. A part that matches is
-- left out of the pairing; it still fills other joints as a solid. Each pattern
-- is anchored at the end of the full name, on the part's own name (and, for the LED walls, its
-- model's), so it can't take in a run by its folder.
local EXEMPT = {
	-- door leaves (Walls.door's leaves, named <...>Door: LiftDoor, ServiceLiftDoor, FireDoor): they
	-- move, and a pair meets at a SEAM_W seam by design
	{ "%.%a*Door$", "door leaves: a working seam between leaves that move (DECISIONS 5j-20)" },
	-- parked sliding panels' bottom rails (Facade.glassLine's panel(): Panel<tag>FrameB, tag a line end
	-- letter with an optional stack digit): the panel stands PANEL_OFFSET off the glass line, parked
	-- beside the opening, and its bottom rail passes the free feet of the line's mullions without
	-- meeting them. The panel's stiles, top rail and glass stay gated (their crossings with the jambs
	-- and head are apart and each end meets its own frame in line).
	{ "%.Panel%u%d?FrameB$", "parked sliding panel bottom rails: off the line by PANEL_OFFSET (DECISIONS 5j-21)" },
	-- the LED walls' panels (Club.ledWall into the Rig's LedWall and LedFace): a screen's grid of tiles
	-- LED_GAP apart, not a run
	{ "%.Led%a+%.Panel$", "LED wall grid: panels LED_GAP apart by design (DECISIONS 5j-22)" },
	-- floor tiles (Surfaces.tileField: "Tile", or "Tile_<x0>_<y0>" when named): each piece JOINT smaller
	-- than its cell, a grout joint; a tile trimmed to a strip reads as a member
	{ "%.Tile$", "floor tiles: a JOINT grout joint between pieces (DECISIONS 5j-23)" },
	{ "%.Tile_[%d%.%-]+_[%d%.%-]+$", "floor tiles: a JOINT grout joint between pieces (DECISIONS 5j-23)" },
	-- the context towers' window figures (Context's Person parts, in the lit windows): scattered silhouettes in
	-- Glass or Neon, not runs; their faces against the glazing stay in the coplanar check
	{ "%.Person$", "window figures: silhouettes, not runs (DECISIONS 5j-49)", joints = true },
	-- roof tiles (the Sky Garden jeongja's Giwa courses): each course laps the one below, as roof tiles do
	{ "%.Giwa$", "roof tile courses: lapping by design (DECISIONS 5j-49)", joints = true },
	-- the district's road markings (District: Zebra bars, StopLine, LaneLine, CentreLine): painted pieces, separate by
	-- design, not runs
	{ "%.Zebra$", "road markings: painted pieces, separate by design (DECISIONS 5j-50)", joints = true },
	{ "%.StopLine$", "road markings: painted pieces, separate by design (DECISIONS 5j-50)", joints = true },
	{ "%.LaneLine$", "road markings: painted pieces, separate by design (DECISIONS 5j-50)", joints = true },
	{ "%.CentreLine$", "road markings: painted pieces, separate by design (DECISIONS 5j-50)", joints = true },
	-- the moon's mosaic (Build/Moon's MoonTile in its MoonDisc): rectangles of one tone meet as a picture's cells do
	-- (a row's run ending where the next row's starts, a run beside a stack), all faces in one plane; moon_test.luau
	-- checks they cover the jar without gap or overlap. Their faces stay in the coplanar check
	{
		"%.MoonDisc%.MoonTile$",
		"the moon's mosaic: a picture's cells, not runs (brief 15 items 32 and 33)",
		joints = true,
	},
}

-- Accepted joints: { pattern a, pattern b (either order), reason with its DECISIONS row }: an offender whose two
-- parts' full names match is counted under its entry, not failed. For a design the gate reads as a misfit where no
-- general rule tells it apart; each pattern ends on the part's own name, and names the run's model where the part's
-- name alone is too wide.
local ACCEPT = {
	{
		"%.Corona%.Glow$",
		"%.Corona%.Glow$",
		"ECLIPSE corona: chords of its oval, neighbours lapping at the sag angle (DECISIONS 5j-27)",
	},
	{
		"_Trim%.PanelRail$",
		"_Trim%.PanelRail$",
		"HWA panelling: two fields' frames either side of a field too narrow for a slat, left bare (DECISIONS 5j-28)",
	},
	{
		"%.Mullion_%d+$",
		"%.ShadePocket$",
		"shade pocket: butts the north head; it touches the corner post only along an edge (DECISIONS 5j-29)",
	},
	{
		"Envelope%.Glass%a+%.Glass$",
		"Portal%.Glass%a+%.Glass$",
		"facade glass from the finished floor against glass down to the slab: the 0.1 is in the floor (DECISIONS 5j-30)",
	},
	{
		"Envelope%.Glass%a+%.Glass$",
		"GlassBar%.Glass%a+%.Glass$",
		"facade glass from the finished floor against glass down to the slab: the 0.1 is in the floor (DECISIONS 5j-30)",
	},
	{
		"AgingCabinet%.VitrineGlass$",
		"SojuFridge%.VitrineGlass$",
		"two lit cases side by side a piece gap apart on the core's south face: two pieces, not one glass run (DECISIONS b21-8)",
	},
	{
		"Booth_%d+%.CapRail$",
		"Booth_%d+%.CapRail$",
		"booths side by side: each back's cap rail overhangs CAP_OVER over the shared line (DECISIONS 5j-31)",
	},
	{
		"Duct%.DuctSide$",
		"Duct%.DuctEnd$",
		"duct box: the end panel stands on the underside panel, the side runs past it (DECISIONS 5j-32)",
	},
	{
		"LoungeNosings%.Nosing$",
		"GlassLines%.Line$",
		"the lounge step's nosing and the glass line's strip 0.3 above it: two elements (DECISIONS 5j-33)",
	},
	{ "Ceiling%.Coffer$", "Ceiling%.Coffer$", "UMBRA's coffer grid at its two spots (5j-14 O5) (DECISIONS 5j-34)" },
	{
		"Ceiling%.CofferReveal$",
		"Ceiling%.CofferReveal$",
		"UMBRA's coffer grid at its two spots (5j-14 O5) (DECISIONS 5j-34)",
	},
	{
		"%.WindowHead$",
		"%.WindowHead$",
		"shophouse punched windows: per-window heads in line over a pier (DECISIONS 5j-50)",
	},
	{
		"%.PanelGlow$",
		"%.PanelGlow$",
		"UMBRA banquette: two backlit panels either side of its sections' gap (DECISIONS 5j-35)",
	},
}
-- Accepted coplanar overlaps, as ACCEPT (each with its DECISIONS row).
local ACCEPT_COPLANAR = {
	-- glazing members sharing their line's faces: moving them moves the footprints 5j's proof pins
	{
		"Envelope%.Glass%a+%.Mullion[_%d%.]*$",
		"Envelope%.Glass%a+%.Sill$",
		"facade mullion through its sill (DECISIONS 5j-44)",
	},
	{
		"Envelope%.Glass%a+%.Mullion[_%d%.]*$",
		"Envelope%.Glass%a+%.Head$",
		"facade mullion through its head (DECISIONS 5j-44)",
	},
	{
		"Envelope%.GlassLower%a+%.Glass$",
		"Envelope%.GlassLower%a+%.Head$",
		"lower facade glass up into its head (DECISIONS 5j-44)",
	},
	{
		"Envelope%.GlassLower%a+%.Glass$",
		"Envelope%.GlassLower%a+%.Mullion[_%d%.]*$",
		down = true,
		"lower facade glass and its mullions' undersides, over the slot above the deck (DECISIONS j0-2)",
	},
	{
		"Envelope%.GlassLower%a+%.Glass$",
		"Envelope%.GlassLower%a+%.Sill$",
		down = true,
		"lower facade glass and its sill's undersides, over the slot above the deck (DECISIONS j0-2)",
	},
	{
		"GlassBar%.Glass%a+%.Glass$",
		"GlassBar%.Glass%a+%.MullionEnd$",
		"glass bar glass into its end mullion (DECISIONS 5j-44)",
	},
	{
		"VoidBalustrade%.Glass$",
		"VoidBalustrade%.Shoe$",
		"void balustrade glass ending with its shoe (DECISIONS 5j-44)",
	},
	{ "RimRail%.Glass$", "RimRail%.Shoe$", "dance pit rim rail's glass ending with its shoe (DECISIONS 5j-44)" },
	{
		"VipLedge%.Rail%.Glass$",
		"VipLedge%.Rail%.Shoe$",
		"VIP ledge rail's glass ending with its shoe (DECISIONS 5j-44)",
	},
	-- undersides resting on the floor: down-facing at the floor, never seen
	{ "%.Toe$", "%.Rug%.RugTip$", "seat toe and rug tip on the floor (DECISIONS 5j-45)" },
	{ "%.Sabot$", "%.Rug%.RugField$", "sabot and rug on the floor (DECISIONS 5j-45)" },
	{ "%.LampBase$", "%.Rug%.Rug%a+$", "lamp base and rug on the floor (DECISIONS 5j-45)" },
	{
		"%.ByeongFrame$",
		"%.ByeongFrame$",
		down = true,
		"folding screen's bottom rails at a fold, on the floor over a tile or board joint (DECISIONS j0-3)",
	},
	-- room wall junctions built from the plan (render_plan.py's walls)
	{
		"PrivateRooms%.WestRoom%d_Front$",
		"PrivateRooms%.WestRoom%d_[NS]$",
		"west room front over its side wall's end (DECISIONS 5j-46)",
	},
	{
		"Ceilings%.CeilingHwa$",
		"Walls%.Perimeter%a+_Hwa$",
		"HWA ceiling's edge on the perimeter wall's face (DECISIONS 5j-46)",
	},
	-- furniture details, each a design overlap of one piece (DECISIONS 5j-47)
	{ "%.Foliage$", "%.Foliage$", "a tree's seeded foliage clumps (DECISIONS 5j-47)" },
	{ "%.%a+Leaves$", "%.%a+Leaves$", "a tree's seeded leaf clumps (maples, bamboo) (DECISIONS 5j-49)" },
	{ "LivingWall%.Clump$", "LivingWall%.Clump$", "the living wall's seeded clumps (DECISIONS 5j-47)" },
	{ "%.UmbrellaCanopy$", "%.UmbrellaValance$", "umbrella valance hung from its canopy's edge (DECISIONS 5j-47)" },
	{ "CoatRack_[%d%._]+%.Coat$", "CoatRack_[%d%._]+%.Coat$", "coats hung side by side (DECISIONS 5j-47)" },
	{ "Booth_%d+%.Welt$", "Booth_%d+%.Welt$", "booth seat welts meeting at the corner seat (DECISIONS 5j-47)" },
	{ "Sofa_%d+%.Welt$", "Sofa_%d+%.BackFrame$", "neighbouring sofas' welt and back frame (DECISIONS 5j-47)" },
	{ "Sofa_%d+%.Welt$", "Sofa_%d+%.Arm$", "neighbouring sofas' welt and arm (DECISIONS 5j-47)" },
	{
		"Chair_%u%d+%.BackWelt$",
		"Booster_%u%d+%.Tenon$",
		"a booster's tenon against its chair's back welt (DECISIONS 5j-47)",
	},
	{
		"Chair_%u%d+%.BackRail$",
		"Booster_%u%d+%.BoosterBoard$",
		"a booster's board on its chair's back rail (DECISIONS 5j-47)",
	},
	{ "%.SpeedRail$", "%.SpeedRailLip$", "speed rail and its lip (DECISIONS 5j-47)" },
	{ "Monitor_%d+%.Cabinet$", "Monitor_%d+%.Foot$", "stage monitor's foot (DECISIONS 5j-47)" },
	{
		"VipRailStrips%.RailStrip$",
		"AcousticPanels%.AcousticPanel$",
		"VIP rail strip's end at an acoustic panel (DECISIONS 5j-47)",
	},
	{
		"ChampagneWall%.WallDivider$",
		"ChampagneWall%.WallGlow$",
		"champagne wall glow's end on a divider (DECISIONS 5j-47)",
	},
	{ "%.Top$", "Props%.TableTop_%d+%.Card$", "a menu card (prop) on a table (DECISIONS 5j-47)" },
	{ "Platform%.PlatformNosing$", "Platform%.PlatformRiser$", "platform nosing over its riser (DECISIONS 5j-47)" },
	{ "%.LampCollar$", "%.LampStem$", "lamp collar at its stem's top (DECISIONS 5j-47)" },
}
-- One-finish overlaps in an untextured material are accepted by rule: Roblox draws these materials with no texture,
-- so two faces of one colour in one plane render the same pixel whichever wins (DECISIONS 5j-42). Textured
-- materials map their texture per part, so one-finish faces there still shimmer and are fixed.
local UNTEXTURED = { SmoothPlastic = true, Neon = true, Glass = true }

-- normal (coplanar overlaps): the shared faces' outward normal, for entries with down = true (facing down within
-- COPLANAR_TOL, as the coplanar check matches normals)
local function accepted(list: { any }, a: string, b: string, normal: { number }?): number?
	for i, e in list do
		local facing = not e.down or (normal ~= nil and normal[2] <= Kit.Detail.COPLANAR_TOL - 1)
		local named = (string.find(a, e[1]) and string.find(b, e[2])) or (string.find(a, e[2]) and string.find(b, e[1]))
		if facing and named then
			return i
		end
	end
	return nil
end

local function vec(v)
	return { v.X, v.Y, v.Z }
end
local function exempt(r, forJoints)
	for _, e in EXEMPT do
		if (forJoints or not e.joints) and string.find(r.path, e[1]) then
			return true
		end
	end
	return false
end

-- The working swing door (Walls.swing: the part or model carrying OpenYaw) a part belongs to, if any: the door is
-- built parked open, so pairs across its boundary exist only in that state and are not judged (DECISIONS 5j-41)
local function doorOf(p: Instance, root: Instance): string?
	local x: Instance? = p
	while x and x ~= root do
		if x:GetAttribute(OPEN_YAW) ~= nil then
			return x:GetFullName()
		end
		x = x.Parent
	end
	return nil
end

local out = {}
for _, root in roots do
	local records = {}
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local shape
			if p:IsA("WedgePart") then
				shape = "Wedge"
			elseif p:IsA("Part") and p.Shape == Enum.PartType.Block then
				shape = "Block"
			elseif p:IsA("Part") and p.Shape == Enum.PartType.Cylinder then
				shape = "Cylinder"
			end
			if shape then
				local cf = p.CFrame
				table.insert(records, {
					path = p:GetFullName(),
					shape = shape,
					pos = vec(cf.Position),
					axes = { vec(cf.XVector), vec(cf.YVector), vec(cf.ZVector) },
					size = vec(p.Size),
					key = p.Material.Name .. " " .. p.Color:ToHex(),
					structural = p:GetAttribute(Kit.STRUCTURAL) == true,
					material = p.Material.Name,
					door = doorOf(p, root),
				})
			end
		end
	end
	local res = Kit.Joint.audit(records, {
		up = { 0, 1, 0 },
		skip = function(r)
			return not Kit.Joint.member(r) or exempt(r, true)
		end,
	})
	-- accepted pairs out of the offenders, counted by entry
	local kept, byEntry = {}, {}
	for _, o in res.offenders do
		local i = accepted(ACCEPT, o.a, o.b)
		if i then
			byEntry[i] = (byEntry[i] or 0) + 1
		else
			table.insert(kept, o)
		end
	end
	res.offenders = kept
	local j = res.joints
	table.insert(out, "root " .. root:GetFullName())
	table.insert(out, string.format("parts %d  members %d  families %d", res.records, res.members, res.families))
	table.insert(
		out,
		string.format(
			"joints: corner %d  tee %d  end %d  lap %d  (gaps filled by another part %d)",
			j.corner,
			j.tee,
			j["end"],
			j.lap,
			res.met
		)
	)
	local byKind, byZone, zones = { corner = 0, tee = 0, ["end"] = 0, lap = 0 }, {}, {}
	local prefix = root:GetFullName() .. "."
	for _, o in res.offenders do
		byKind[o.kind] += 1
		local rel = string.sub(o.a, #prefix + 1)
		local first, second = string.match(rel, "^([^%.]+)%.([^%.]+)%.")
		local zone: string = first and second and (first .. "/" .. second) or (string.match(rel, "^([^%.]+)") or rel)
		if not byZone[zone] then
			byZone[zone] = 0
			table.insert(zones, zone)
		end
		byZone[zone] += 1
	end
	table.insert(
		out,
		string.format(
			"offenders %d: corner %d  tee %d  end %d  lap %d",
			#res.offenders,
			byKind.corner,
			byKind.tee,
			byKind["end"],
			byKind.lap
		)
	)
	table.sort(zones)
	for _, z in zones do
		table.insert(out, string.format("  zone %-32s %d", z, byZone[z]))
	end
	local function worst(o)
		return math.max(o.gap, o.plane, o.height)
	end
	table.sort(res.offenders, function(x, y)
		if worst(x) ~= worst(y) then
			return worst(x) > worst(y)
		end
		return x.a < y.a
	end)
	for i = 1, math.min(MAX_LISTED, #res.offenders) do
		local o = res.offenders[i]
		local x, y, z = BuildingFrame.worldToPlate(Kit.Building, o.at[1], o.at[2], o.at[3])
		table.insert(
			out,
			string.format(
				"  %-6s gap %.3f plane %.3f height %.3f at (%.2f, %.2f, %.2f) %s | %s",
				o.kind,
				o.gap,
				o.plane,
				o.height,
				x,
				y,
				z,
				o.a,
				o.b
			)
		)
	end
	if #res.offenders > MAX_LISTED then
		table.insert(out, string.format("  ... and %d more", #res.offenders - MAX_LISTED))
	end
	for i, e in ACCEPT do
		if byEntry[i] then
			table.insert(out, string.format("  accepted %4d  %s", byEntry[i], e[3]))
		end
	end
	table.insert(out, string.format("tolerance %.3f (Kit.Detail.JOINT_TOL)", tol))
	-- coplanar overlaps
	local cp = Kit.Joint.coplanar(records, { skip = exempt })
	local classes, names, nOpen, cpAccepted, cpOpen = {}, {}, 0, {}, {}
	local function base(path)
		return (string.gsub(string.match(path, "([^%.]+)$") or path, "[_%d%.%-]+$", ""))
	end
	local untextured = 0
	for _, o in cp.overlaps do
		local i = accepted(ACCEPT_COPLANAR, o.a, o.b, o.normal)
		if i then
			cpAccepted[i] = (cpAccepted[i] or 0) + 1
		elseif o.same and UNTEXTURED[string.match(o.ka, "^(%S+)")] then
			untextured += 1
		else
			nOpen += 1
			table.insert(cpOpen, o)
			local x, y = base(o.a), base(o.b)
			local k = (x < y and (x .. " | " .. y) or (y .. " | " .. x)) .. (o.same and "  (one finish)" or "")
			if not classes[k] then
				classes[k] = 0
				table.insert(names, k)
			end
			classes[k] += 1
		end
	end
	table.sort(names, function(p, q)
		return classes[p] > classes[q] or (classes[p] == classes[q] and p < q)
	end)
	table.insert(out, string.format("coplanar overlaps %d (faces %d)", nOpen, cp.faces))
	for _, k in names do
		table.insert(out, string.format("  %5d  %s", classes[k], k))
	end
	table.sort(cpOpen, function(p, q)
		return p.area > q.area
	end)
	for i = 1, math.min(MAX_LISTED, #cpOpen) do
		local o = cpOpen[i]
		local x, y, z = BuildingFrame.worldToPlate(Kit.Building, o.at[1], o.at[2], o.at[3])
		table.insert(out, string.format("  area %.3f at (%.2f, %.2f, %.2f) %s | %s", o.area, x, y, z, o.a, o.b))
	end
	table.insert(out, string.format("  accepted %4d  one finish, untextured (DECISIONS 5j-42)", untextured))
	for i, e in ACCEPT_COPLANAR do
		if cpAccepted[i] then
			table.insert(out, string.format("  accepted %4d  %s", cpAccepted[i], e[3]))
		end
	end
	table.insert(out, string.format("tolerance %.3f (Kit.Detail.COPLANAR_TOL)", Kit.Detail.COPLANAR_TOL))
	table.insert(
		out,
		"joints " .. (#res.offenders == 0 and "PASS" or "FAIL") .. "  coplanar " .. (nOpen == 0 and "PASS" or "FAIL")
	)
	table.insert(out, (#res.offenders == 0 and nOpen == 0) and "PASS" or "FAIL")
end
return table.concat(out, "\n")
