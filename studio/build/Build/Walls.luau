-- Wall constructors: straight walls with door openings and head panels (optionally in
-- board-formed bands), hidden doors that read as wall, and static door leaves.
-- A wall runs along plan axis "x" or "y" from a0 to a1, between c0 and c1 across it.
-- Mirror of studio/build/Build/Walls.luau in the project folder.
local Kit = require(script.Parent.Parent.Kit)
local Plan, D = Kit.Plan, Kit.Detail

local Walls = {}

-- Studs. Wall z cuts come from different sums (board bands, door heads, slab faces), so
-- two that should coincide can differ by float rounding; cuts closer than this are one level.
local EPS = 1e-6

local function onAxis(m, name, axis, a0, a1, c0, c1, z0, z1, finish, opts)
	if axis == "x" then
		return Kit.box(m, name, a0, c0, z0, a1, c1, z1, finish, opts)
	end
	return Kit.box(m, name, c0, a0, z0, c1, a1, z1, finish, opts)
end

-- [a0, a1] minus the ranges in cuts (each {from, to}), as a list of {from, to}.
local function subtract(a0, a1, cuts)
	local out = { { a0, a1 } }
	for _, c in cuts do
		local rest = {}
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
-- same openings merge into one piece.
function Walls.wall(m, name, w, z0, z1, finish, openings, bands)
	local cuts = { z0, z1 }
	for _, b in bands or {} do
		table.insert(cuts, b[1])
		table.insert(cuts, b[2])
	end
	for _, o in openings do
		table.insert(cuts, o[3])
		table.insert(cuts, o[4])
	end
	table.sort(cuts)
	local levels = {}
	for i = 1, #cuts - 1 do
		local za, zb = math.max(cuts[i], z0), math.min(cuts[i + 1], z1)
		if zb - za > EPS then
			local tone = 0
			for _, b in bands or {} do
				if (za + zb) / 2 > b[1] and (za + zb) / 2 < b[2] then
					tone = b[3]
				end
			end
			local open, hidden = {}, {}
			for _, o in openings do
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
	local opts = function(decor, tone)
		local o = { decor = decor or nil }
		if tone ~= 0 then
			o.color = Kit.tone(finish[2], tone * D.TONE)
		end
		return o
	end
	for _, l in levels do
		for _, s in subtract(w.a0, w.a1, l.open) do
			for _, piece in subtract(s[1], s[2], l.hidden) do
				onAxis(m, name, w.axis, piece[1], piece[2], w.c0, w.c1, l.za, l.zb, finish, opts(false, l.tone))
			end
			for _, h in l.hidden do
				local p0, p1 = math.max(h[1], s[1]), math.min(h[2], s[2])
				if p1 > p0 then
					onAxis(m, name .. "_HiddenDoor", w.axis, p0, p1, w.c0, w.c1, l.za, l.zb, finish, opts(true, l.tone))
				end
			end
		end
	end
	return m
end

-- Kit.bands(zBand0, zBand1) with the first band reaching down to z0 and the last up to z1:
-- board bands aligned to the floor levels on a wall that runs past them into the slabs.
function Walls.bands(zBand0, zBand1, z0, z1)
	local b = Kit.bands(zBand0, zBand1)
	b[1][1] = z0
	b[#b][2] = z1
	return b
end

-- Static door leaves for an opening a0..a1 in wall w (as Walls.wall), floor zFloor, DOOR_H
-- high. kind:
--   "swing"   one leaf hinged at the `hinge` jamb ("a0"/"a1"), swung open all the way so
--             it lies flat against the wall face on `side` (+1/-1 across the wall)
--             beyond that jamb, clear of the opening and the route through it
--   "pocket"  two leaves slid into the wall beside the opening
--   "closed"  `leaves` leaves (default 1) filling the opening at the wall's centre line
function Walls.door(m, name, kind, w, a0, a1, zFloor, finish, opts)
	opts = opts or {}
	local t = D.LEAF_T
	local zTop = zFloor + Plan.DOOR_H
	local mid = (w.c0 + w.c1) / 2
	if kind == "swing" then
		local face = opts.side > 0 and math.max(w.c0, w.c1) or math.min(w.c0, w.c1)
		local h = opts.hinge == "a0" and a0 or a1
		local away = opts.hinge == "a0" and -1 or 1
		onAxis(m, name, w.axis, h, h + away * (a1 - a0), face, face + opts.side * t, zFloor, zTop, finish)
	elseif kind == "pocket" then
		local half = (a1 - a0) / 2
		onAxis(m, name, w.axis, a0 - half, a0, mid - t / 2, mid + t / 2, zFloor, zTop, finish)
		onAxis(m, name, w.axis, a1, a1 + half, mid - t / 2, mid + t / 2, zFloor, zTop, finish)
	else
		local n = opts.leaves or 1
		local step = (a1 - a0) / n
		for i = 0, n - 1 do
			onAxis(m, name, w.axis, a0 + i * step, a0 + (i + 1) * step - (i < n - 1 and D.JOINT or 0),
				mid - t / 2, mid + t / 2, zFloor, zTop, finish)
		end
	end
	return m
end

return Walls
