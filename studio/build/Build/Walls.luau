--!strict
-- Wall constructors: straight walls with door openings and head panels (optionally in
-- board-formed bands), hidden doors that read as wall, static door leaves, and swing doors
-- (a leaf built parked open, turned about its hinge, with the DoorSwing script).
-- A wall runs along plan axis "x" or "y" from a0 to a1, between c0 and c1 across it.
-- Mirror of studio/build/Build/Walls.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local BuildNames = require(script.Parent.Parent.BuildNames)
local Plan, D = Kit.Plan, Kit.Detail

local Walls = {}

-- Studs. Wall z cuts come from different sums (board bands, door heads, slab faces), so
-- two that should coincide can differ by float rounding; cuts closer than this are one level.
local EPS = 1e-6

type Finish = { [number]: Enum.Material | Color3, Transparency: number?, Reflectance: number? }
type PartOpts = { color: Color3?, decor: boolean? }
-- A wall {axis, a0, a1, c0, c1} (Walls.wall's).
type WallFace = { axis: string, a0: number, a1: number, c0: number, c1: number }
-- An opening {a0, a1, zBottom, zTop} in a wall, hidden = true for a hidden door.
type Opening = { [number]: number, hidden: boolean? }
-- A door's options (Walls.door's): h its height, side and hinge for "swing", leaves and seam for "closed".
type Seam = { name: string, w: number, d: number, finish: Finish }
type DoorOpts = { h: number?, side: number?, hinge: string?, leaves: number?, seam: Seam? }
-- A band of a wall: {za, zb, tone}.
type Band = { number }
-- A horizontal level of a wall between two cuts: the same openings all along it.
type Level = { za: number, zb: number, tone: number, open: { Band }, hidden: { Band }, key: string }

local function onAxis(
	m: Instance,
	name: string,
	axis: string,
	a0: number,
	a1: number,
	c0: number,
	c1: number,
	z0: number,
	z1: number,
	finish: Finish,
	opts: PartOpts?
)
	if axis == "x" then
		return Kit.box(m, name, a0, c0, z0, a1, c1, z1, finish, opts)
	end
	return Kit.box(m, name, c0, a0, z0, c1, a1, z1, finish, opts)
end

-- [a0, a1] minus the ranges in cuts (each {from, to}), as a list of {from, to}.
local function subtract(a0: number, a1: number, cuts: { Band }): { Band }
	local out = { { a0, a1 } }
	for _, c in cuts do
		local rest: { Band } = {}
		for _, s in out do
			if c[2] <= s[1] or c[1] >= s[2] then
				table.insert(rest, s)
			else
				if c[1] > s[1] then
					table.insert(rest, { s[1], c[1] })
				end
				if c[2] < s[2] then
					table.insert(rest, { c[2], s[2] })
				end
			end
		end
		out = rest
	end
	return out
end

-- Wall w = {axis, a0, a1, c0, c1} from z0 to z1 in `finish`, into model m. openings: list of
-- {a0, a1, zBottom, zTop, hidden = bool}. A plain opening is left empty; a hidden one is
-- built like the wall around it but without collision, so it reads as wall and can be
-- walked through (a hidden door). bands: optional list of {za, zb, tone} (Kit.bands) that
-- splits the wall into board bands toned +/-TONE; without bands, horizontal runs with the
-- same openings merge into one piece. Every wall is structure: each piece, hidden doors
-- included, is locked (Kit.structural); door leaves (Walls.door) are not.
function Walls.wall(
	m: Instance,
	name: string,
	w: WallFace,
	z0: number,
	z1: number,
	finish: Finish,
	openings: { Opening } | { Band },
	bands: { Band }?
)
	local cuts = { z0, z1 }
	local bandList: { Band } = bands or {}
	local openingList = openings :: { Opening }
	for _, b in bandList do
		table.insert(cuts, b[1])
		table.insert(cuts, b[2])
	end
	for _, o in openingList do
		table.insert(cuts, o[3])
		table.insert(cuts, o[4])
	end
	table.sort(cuts)
	local levels: { Level } = {}
	for i = 1, #cuts - 1 do
		local za, zb = math.max(cuts[i], z0), math.min(cuts[i + 1], z1)
		if zb - za > EPS then
			local tone = 0
			for _, b in bandList do
				if (za + zb) / 2 > b[1] and (za + zb) / 2 < b[2] then
					tone = b[3]
				end
			end
			local open: { Band }, hidden: { Band } = {}, {}
			for _, o in openingList do
				if o[3] <= za + EPS and o[4] >= zb - EPS then
					table.insert(o.hidden and hidden or open, { o[1], o[2] })
				end
			end
			local key = tone .. "|"
			for _, c in open do
				key ..= c[1] .. ":" .. c[2] .. ","
			end
			key ..= "|"
			for _, c in hidden do
				key ..= c[1] .. ":" .. c[2] .. ","
			end
			local last = levels[#levels]
			if not bands and last and last.key == key and math.abs(last.zb - za) < EPS then
				last.zb = zb
			else
				table.insert(levels, { za = za, zb = zb, tone = tone, open = open, hidden = hidden, key = key })
			end
		end
	end
	local opts = function(decor: boolean, tone: number): PartOpts
		local o: PartOpts = { decor = decor or nil }
		if tone ~= 0 then
			o.color = Kit.tone(finish[2], tone * D.TONE)
		end
		return o
	end
	for _, l in levels do
		for _, s in subtract(w.a0, w.a1, l.open) do
			for _, piece in subtract(s[1], s[2], l.hidden) do
				Kit.structural(
					onAxis(m, name, w.axis, piece[1], piece[2], w.c0, w.c1, l.za, l.zb, finish, opts(false, l.tone))
				)
			end
			for _, h in l.hidden do
				local p0, p1 = math.max(h[1], s[1]), math.min(h[2], s[2])
				if p1 > p0 then
					Kit.structural(
						onAxis(
							m,
							name .. "_HiddenDoor",
							w.axis,
							p0,
							p1,
							w.c0,
							w.c1,
							l.za,
							l.zb,
							finish,
							opts(true, l.tone)
						)
					)
				end
			end
		end
	end
	return m
end

-- Kit.bands(zBand0, zBand1) with the first band reaching down to z0 and the last up to z1:
-- board bands aligned to the floor levels on a wall that runs past them into the slabs.
function Walls.bands(zBand0: number, zBand1: number, z0: number, z1: number)
	local b = Kit.bands(zBand0, zBand1)
	b[1][1] = z0
	b[#b][2] = z1
	return b
end

-- Static door leaves for an opening a0..a1 in wall w (as Walls.wall), floor zFloor, opts.h
-- high (default DOOR_H). kind:
--   "swing"   one leaf hinged at the `hinge` jamb ("a0"/"a1"), swung open all the way so
--             it lies flat against the wall face on `side` (+1/-1 across the wall)
--             beyond that jamb, clear of the opening and the route through it
--   "pocket"  two leaves slid into the wall beside the opening, wholly in its pockets
--   "closed"  `leaves` leaves (default 1) filling the opening at the wall's centre line, JOINT
--             apart; with opts.seam (Kit.Lifts.Seam: name, w, d, finish) seam.w apart, each
--             gap filled by a seam.name strip of seam.finish on the leaf before it, seam.d back
--             from both of the leaves' faces: a dark reveal with no sightline through
-- Returns m and the list of leaves, then the seam strips.
function Walls.door(
	m: Instance,
	name: string,
	kind: string,
	w: WallFace,
	a0: number,
	a1: number,
	zFloor: number,
	finish: Finish,
	doorOpts: DoorOpts?
)
	local opts: DoorOpts = doorOpts or {}
	local t = D.LEAF_T
	local zTop = zFloor + (opts.h or Plan.DOOR_H)
	local mid = (w.c0 + w.c1) / 2
	local leaves = {}
	if kind == "swing" then
		local side = assert(opts.side, "a swing door needs a side")
		local face = side > 0 and math.max(w.c0, w.c1) or math.min(w.c0, w.c1)
		local h = opts.hinge == "a0" and a0 or a1
		local away = opts.hinge == "a0" and -1 or 1
		table.insert(
			leaves,
			onAxis(m, name, w.axis, h, h + away * (a1 - a0), face, face + side * t, zFloor, zTop, finish)
		)
	elseif kind == "pocket" then
		-- each leaf parked wholly in its pocket, its edge SEAM_W back from the reveal: an edge flush with the reveal
		-- face would z-fight it (the coplanar check, studio/gates/joints.luau)
		local half, e = (a1 - a0) / 2, D.SEAM_W
		table.insert(
			leaves,
			onAxis(m, name, w.axis, a0 - half - e, a0 - e, mid - t / 2, mid + t / 2, zFloor, zTop, finish)
		)
		table.insert(
			leaves,
			onAxis(m, name, w.axis, a1 + e, a1 + half + e, mid - t / 2, mid + t / 2, zFloor, zTop, finish)
		)
	else
		local n, seam = opts.leaves or 1, opts.seam
		local gap = if seam then seam.w else D.JOINT
		local step = (a1 - a0) / n
		for i = 0, n - 1 do
			table.insert(
				leaves,
				onAxis(
					m,
					name,
					w.axis,
					a0 + i * step,
					a0 + (i + 1) * step - (i < n - 1 and gap or 0),
					mid - t / 2,
					mid + t / 2,
					zFloor,
					zTop,
					finish
				)
			)
		end
		if seam then
			local c = t / 2 - seam.d
			for i = 1, n - 1 do
				local e = a0 + i * step
				table.insert(
					leaves,
					onAxis(
						m,
						seam.name,
						w.axis,
						e - gap,
						e,
						mid - c,
						mid + c,
						zFloor,
						zTop,
						seam.finish,
						{ decor = true }
					)
				)
			end
		end
	end
	return m, leaves
end

-- The transform that turns by plan yaw `yaw` degrees about the vertical axis through plan (hx, hy).
local function turn(hx: number, hy: number, yaw: number)
	local h = CFrame.new(Kit.world(hx, hy, 0))
	return h * Kit.yaw(yaw) * h:Inverse()
end

-- Turns every part of `target` (a Model, or a Part and what it holds) by plan yaw `yaw` degrees about
-- the vertical axis through plan (hx, hy): a leaf built closed, parked open about its hinge.
function Walls.park(target: Instance, hx: number, hy: number, yaw: number)
	local r = turn(hx, hy, yaw)
	local list = target:GetDescendants()
	table.insert(list, target)
	for _, p in list do
		if p:IsA("BasePart") then
			p.CFrame = r * p.CFrame
		end
	end
	return target
end

-- Makes `target` (a leaf Part, or a Model of leaf parts) a working swing door (Build.DoorSwing).
-- target is built parked open: swung by plan yaw openYaw degrees about the vertical hinge axis
-- through plan (hx, hy) from its closed position, `width` its leaf's width. Sets the script's
-- attributes (Hinge at zFloor, HingeAxis, OpenYaw, ClosedYaw 0, Reach = width, SwingTime,
-- AutoClose), puts one ProximityPrompt at `centre` (the plan point at the closed leaf's middle),
-- half the avatar's height above zFloor, in an Attachment of the part `carrier`, and clones the
-- script into target. The prompt needs no line of sight, so it shows from either side of the door
-- whatever the camera is behind. `sound` names the door's kind in Kit.Sound.Doors: an emitter on
-- carrier and two one-shot players in target, DoorOpen and DoorClose, which DoorSwing plays. The names are
-- BuildNames.Doors'.
function Walls.swing(
	target: Instance,
	hx: number,
	hy: number,
	zFloor: number,
	width: number,
	openYaw: number,
	centre: { number },
	carrier: BasePart,
	sound: string
)
	local A = BuildNames.Doors.Attr
	target:SetAttribute(A.Hinge, Kit.world(hx, hy, zFloor))
	target:SetAttribute(A.HingeAxis, Vector3.yAxis)
	target:SetAttribute(A.OpenYaw, openYaw)
	target:SetAttribute(A.ClosedYaw, 0)
	target:SetAttribute(A.Reach, width)
	target:SetAttribute(A.SwingTime, D.SWING_TIME)
	target:SetAttribute(A.AutoClose, D.AUTO_CLOSE)
	local r = turn(hx, hy, openYaw)
	local a = Instance.new("Attachment")
	a.Name = "Prompt"
	a.Position = carrier.CFrame:PointToObjectSpace(r * Kit.world(centre[1], centre[2], zFloor + Plan.AVATAR_H / 2))
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.RequiresLineOfSight = false
	prompt.Parent = a
	a.Parent = carrier
	local S = Kit.Sound.Doors
	local e = Kit.Audio.emitter(carrier, S)
	local names = BuildNames.Doors.Sounds
	for name, key in { [names.Open] = S[sound].open, [names.Close] = S[sound].close } do
		-- a one-shot DoorSwing plays
		local player = Kit.Audio.player(target, key, false, false, name)
		Kit.Audio.wire(player, player, e)
	end
	local s = script.Parent[BuildNames.Templates.DoorSwing]:Clone()
	s.Enabled = true
	s.Parent = target
	return target
end

return Walls
