-- The empty setting's pieces during a sitting, the pure rules (brief 22 item 40, the user: "When a diner sits, only
-- their own place changes from the empty setting to their full place"). Setting runs them on the table's parts; the
-- offline tests tests/setting.luau drive them with stand-ins. No Roblox API. Points are the table top's (x, z).
--
--   SettingPieces.owners(pieces, anchors, reach, toward) -> { [key] = i }
--       Whose place each piece is. pieces { [key] = { x, z } }: each piece's centre; anchors { { x, z, fx, fz } }: a
--       seat's plate's centre and the unit direction from its seat to it (toward the grill). A piece is anchor i's when
--       i's plate is the nearest to it, its centre lies within reach of that plate's centre, and it lies at most
--       `toward` past it along (fx, fz). A piece no anchor takes is table-wide (no entry).
--   SettingPieces.hidden(owners, laid, under) -> { [key] = true }
--       The pieces hidden while the table is sat: every piece of an anchor in laid ({ [i] = true }: a diner's place is
--       laid at its seat), and the table-wide pieces in under ({ [key] = true }: they stand where the centre is laid).
--       Every other piece shows; when a place ends its anchor leaves laid and its pieces show again.
--   SettingPieces.circles(shape) -> { { x, z, r } }
--       Circles covering a piece's footprint: shape { x, z, r } a disc (one circle), or { x, z, ux, uz, l, w } a
--       rectangle (its centre, the unit direction of its length l, its width w), split along its length into squares
--       of at most w, each in its circle.
--   SettingPieces.meets(a, b) -> boolean
--       Whether any circle of a overlaps any circle of b.
-- Mirror of studio/services/ServerScriptService/DalbitFood/SettingPieces.luau in the project folder.
local SettingPieces = {}

function SettingPieces.owners(pieces: { [any]: { number } }, anchors: { { number } }, reach: number,
	toward: number): { [any]: number }
	local out = {}
	for key, c in pieces do
		local best, bestD = nil, math.huge
		for i, a in anchors do
			local d = math.sqrt((c[1] - a[1]) ^ 2 + (c[2] - a[2]) ^ 2)
			if d < bestD then
				best, bestD = i, d
			end
		end
		if best and bestD <= reach then
			local a = anchors[best]
			if (c[1] - a[1]) * a[3] + (c[2] - a[2]) * a[4] <= toward then
				out[key] = best
			end
		end
	end
	return out
end

function SettingPieces.hidden(owners: { [any]: number }, laid: { [number]: boolean }, under: { [any]: boolean })
	local out = {}
	for key, i in owners do
		if laid[i] then
			out[key] = true
		end
	end
	for key in under do
		if owners[key] == nil then
			out[key] = true
		end
	end
	return out
end

function SettingPieces.circles(shape: { number }): { { number } }
	if #shape == 3 then
		return { { shape[1], shape[2], shape[3] } }
	end
	local x, z, ux, uz, l, w = shape[1], shape[2], shape[3], shape[4], shape[5], shape[6]
	if w > l then
		-- its length is the longer side
		ux, uz, l, w = -uz, ux, w, l
	end
	local n = math.max(1, math.ceil(l / w))
	local step = l / n
	local r = math.sqrt((w / 2) ^ 2 + (step / 2) ^ 2)
	local out = {}
	for i = 1, n do
		local o = -l / 2 + step * (i - 0.5)
		table.insert(out, { x + ux * o, z + uz * o, r })
	end
	return out
end

function SettingPieces.meets(a: { { number } }, b: { { number } }): boolean
	for _, p in a do
		for _, q in b do
			local need = p[3] + q[3]
			if (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2 < need * need then
				return true
			end
		end
	end
	return false
end

return SettingPieces
