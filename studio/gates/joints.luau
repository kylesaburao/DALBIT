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
--   offenders: an end gap, an out-of-plane offset or an out-of-height offset over JOINT_TOL, unless
--     another part fills the gap (a post, a mullion, a corner piece)
-- Each root's report: its full name; parts, members, families; joints by kind; offenders by kind and
-- by zone (the first two folders under the root); up to MAX_LISTED offenders, worst first, with the
-- kind, gap, plane and height in studs, the joint's plan point and both full names; PASS or FAIL.
-- Exceptions: EXEMPT below (each one also a row in DECISIONS). Roots parameter: to gate other builds
-- (e.g. sibling rebuilds), set _G.gateRoots to a list of their folders before running; it is cleared
-- on use, so a later run gates the default again.
local MAX_LISTED = 20 -- offenders named per root: enough to find the constructor at fault; the counts cover the rest
local roots = _G.gateRoots or { workspace.Dalbit.Building }
_G.gateRoots = nil
-- Kit requires its sibling Plan, so copy the whole kit folder (a fresh require, as clearances.luau)
local Kit = require(game.ServerStorage.DalbitBuild:Clone().Kit)
assert(Kit.Joint and Kit.Joint.member,
	"DalbitBuild.Kit has no Joint.member: push the Kit with the joint helper and its scope first")
local tol = Kit.Detail.JOINT_TOL

-- Accepted exceptions: { Lua pattern on the part's full name, reason (with its DECISIONS row) }. A
-- part that matches is left out of the pairing; it still fills other joints as a solid. Each pattern
-- is anchored at the end of the full name, on the part's own name (and, for the LED walls, its
-- model's), so it can't take in a run by its folder.
local EXEMPT = {
	-- door leaves (Walls.door's leaves, named <...>Door: LiftDoor, ServiceLiftDoor, FireDoor): they
	-- move, and a pair meets at a SEAM_W seam by design
	{ "%.%a*Door$", "door leaves: a working seam between leaves that move (DECISIONS 5j)" },
	-- parked sliding panels' bottom rails (Facade.glassLine's panel(): Panel<tag>FrameB, tag a line end
	-- letter with an optional stack digit): the panel stands PANEL_OFFSET off the glass line, parked
	-- beside the opening, and its bottom rail passes the free feet of the line's mullions without
	-- meeting them. The panel's stiles, top rail and glass stay gated (their crossings with the jambs
	-- and head are apart and each end meets its own frame in line).
	{ "%.Panel%u%d?FrameB$", "parked sliding panel bottom rails: off the line by PANEL_OFFSET (DECISIONS 5j)" },
	-- the LED walls' panels (Club.ledWall into the Rig's LedWall and LedFace): a screen's grid of tiles
	-- LED_GAP apart, not a run
	{ "%.Led%a+%.Panel$", "LED wall grid: panels LED_GAP apart by design (DECISIONS 5j)" },
	-- floor tiles (Surfaces.tileField: "Tile", or "Tile_<x0>_<y0>" when named): each piece JOINT smaller
	-- than its cell, a grout joint; a tile trimmed to a strip reads as a member
	{ "%.Tile$", "floor tiles: a JOINT grout joint between pieces (DECISIONS 5j)" },
	{ "%.Tile_[%d%.%-]+_[%d%.%-]+$", "floor tiles: a JOINT grout joint between pieces (DECISIONS 5j)" },
}

local function vec(v)
	return { v.X, v.Y, v.Z }
end
local function exempt(r)
	for _, e in EXEMPT do
		if string.find(r.path, e[1]) then
			return true
		end
	end
	return false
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
				})
			end
		end
	end
	local res = Kit.Joint.audit(records, { up = { 0, 1, 0 }, skip = function(r)
		return not Kit.Joint.member(r) or exempt(r)
	end })
	local j = res.joints
	table.insert(out, "root " .. root:GetFullName())
	table.insert(out, string.format("parts %d  members %d  families %d", res.records, res.members, res.families))
	table.insert(out, string.format("joints: corner %d  tee %d  end %d  lap %d  (gaps filled by another part %d)",
		j.corner, j.tee, j["end"], j.lap, res.met))
	local byKind, byZone, zones = { corner = 0, tee = 0, ["end"] = 0, lap = 0 }, {}, {}
	local prefix = root:GetFullName() .. "."
	for _, o in res.offenders do
		byKind[o.kind] += 1
		local rel = string.sub(o.a, #prefix + 1)
		local first, second = string.match(rel, "^([^%.]+)%.([^%.]+)%.")
		local zone: string = first and (first .. "/" .. second) or (string.match(rel, "^([^%.]+)") or rel)
		if not byZone[zone] then
			byZone[zone] = 0
			table.insert(zones, zone)
		end
		byZone[zone] += 1
	end
	table.insert(out, string.format("offenders %d: corner %d  tee %d  end %d  lap %d", #res.offenders, byKind.corner,
		byKind.tee, byKind["end"], byKind.lap))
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
		-- world -> plan (Kit.world inverted)
		local x, y, z = o.at[1], -o.at[3], o.at[2] - Kit.Y0
		table.insert(out, string.format("  %-6s gap %.3f plane %.3f height %.3f at (%.2f, %.2f, %.2f) %s | %s", o.kind,
			o.gap, o.plane, o.height, x, y, z, o.a, o.b))
	end
	if #res.offenders > MAX_LISTED then
		table.insert(out, string.format("  ... and %d more", #res.offenders - MAX_LISTED))
	end
	table.insert(out, string.format("tolerance %.3f (Kit.Detail.JOINT_TOL)", tol))
	table.insert(out, #res.offenders == 0 and "PASS" or "FAIL")
end
return table.concat(out, "\n")
