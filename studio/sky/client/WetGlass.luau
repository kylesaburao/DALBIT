--!strict
-- The wet glass (brief 66 answer 21.15, the user: "drops streak down any glass whose outside faces open sky"; answer
-- 21.31: "Windward and near open sky"): the vertical glass faces that face into the wind with open sky near outside
-- them, which the Edit-time skymask build finds and stores beside the sky mask, and the lookups the rain's client reads
-- them through. Pure Luau, no Roblox API (the `buffer` library only):
-- the constructor (ServerStorage.DalbitContext.SkyMask) passes plain numbers and the just-built mask's lookup, the
-- client passes the place's strings, and the offline tests (studio/sky/tests/wetglass.luau) pass synthetic scenes.
--   WetGlass.facesOf(components, size, heightAt, exposure) -> { Face }
--       the wet faces of one glass part: components are its CFrame's 12 (CFrame:GetComponents' order: the position,
--       then the rotation matrix by rows), size its Size, heightAt(x, z) the sky mask's height there (SkyMaskGrid.height:
--       the world Y of the highest blocking surface, nil for none), exposure the wind and the reach (Exposure below). A
--       part whose thinnest axis is more than MAX_TILT off horizontal (a roof pane, a skylight) has none. Otherwise each
--       of its two broad faces is a Face, wet when both hold:
--         windward: its level normal points into the wind (its dot with exposure.wind below 0). A face along the wind
--         (dot 0) is lee, so a zero wind makes every face lee; Kit's wind is a bearing, never calm or vertical;
--         near open sky: some read's heightAt is nil or at or below the read point's Y. The reads: the read point,
--         OUTSIDE studs out from the face along its normal at the face's top centre (always read); then every
--         exposure.step studs further out along the normal, no further than exposure.reach past the read point and
--         short of the first solid on the pane's own level: exposure.clearTo's distance from the read point lowered
--         RAY_BELOW (or half the pane's height when that is less), along the normal. So an overhang over open air reads
--         wet, and a room's far wall or a wall before the open street ends the walk dry. clearTo is called only when
--         the read point itself is covered, at most once a face.
--       Raises an error naming the module on a step that isn't above 0 or a reach below 0
--   Exposure: { wind, reach, step, clearTo }: wind the level direction the wind blows toward ({ x, z }, a unit:
--       Kit.windToward's X and Z), reach the studs open sky may lie past the read point (Kit.Atmosphere.Rain.Drop.reach),
--       step the studs between reads (the mask's Cell), clearTo(x, y, z, nx, nz, reach) the distance from world (x, y, z)
--       along the level unit direction (nx, nz) to the first solid, nil when none is within reach (the build's level
--       ray; a test's fake)
--   WetGlass.encode(h, faces) -> ({ [index] = string }, number)
--       the faces bucketed by the mask tile (SkyMaskGrid's index, tz * TilesX + tx + 1) holding each face's centre, each
--       bucket one string, and how many faces were dropped because their centre is outside the grid. Canonical: equal
--       faces give equal strings whatever their order. Raises an error naming the module on a face that doesn't fit
--       the encoding (below Base, past the top or wider than the size step allows)
--   WetGlass.count(s) -> number          the faces in one encoded bucket, from its length alone
--   WetGlass.decodeTile(h, index, s) -> { Face }
--       one bucket decoded; raises an error on bad base64 or a length that isn't whole faces
--   WetGlass.new(h, glass) -> Glass
--       the faces over the encoded buckets, indexed as encode's. Each bucket is decoded on its first lookup and kept
--   WetGlass.near(g, x, y, z, radius, cap) -> { Face }
--       the faces whose centres are within radius of world (x, y, z), nearest first, at most cap of them, looking only
--       in the buckets whose tiles overlap the square round (x, z) of side 2 * radius. A new list each call (its faces
--       are the Glass's own, so treat them as read-only): call it when the reader rebuilds, not every frame
-- A Face is { center, right, normal, width, height }: center the middle of the face, on the glass; normal the unit
-- horizontal direction out of the face; right the unit horizontal direction along it, up x normal, so a viewer outside
-- facing the glass has right on their right; width the pane's side along its more horizontal edge axis and height
-- along the other. A face on a tilted pane is stored as its upright rectangle through center.
-- The data: a bucket is base64 (SkyMaskGrid's) of FACE_BYTES per face, sorted bytewise, each a u16 little-endian of:
-- the centre's X and Z from the tile's low corner (OriginX + tx * Tile * Cell, Z alike) in POS_STEP, its Y above Base in
-- Y_STEP, the normal's heading atan2(nz, nx) in HEADING_STEPS steps of a turn from 0, then width and height in
-- SIZE_STEP.
-- Each Glass owns its decoded buckets; the module holds no state. ModuleScript at ReplicatedStorage.DalbitSky.WetGlass.
-- Mirror of studio/sky/client/WetGlass.luau in the project folder.
local N = require("./SkyNames")
local SkyMaskGrid = require("./SkyMaskGrid")

local WetGlass = {}

export type Vec = { x: number, y: number, z: number }
export type Face = { center: Vec, right: Vec, normal: Vec, width: number, height: number }
export type Level = { x: number, z: number }
export type ClearTo = (x: number, y: number, z: number, nx: number, nz: number, reach: number) -> number?
export type Exposure = { wind: Level, reach: number, step: number, clearTo: ClearTo }
export type Glass = {
	header: SkyMaskGrid.Header,
	glass: { [number]: string },
	decoded: { [number]: { Face } },
}

local WHO = N.Module.WetGlass
-- the user's rule as briefed (answer 21.15): a pane counts as vertical while its thinnest axis is within this many
-- degrees of horizontal
local MAX_TILT = 45
-- studs out from a face where its sky is read: past the glass and its frame, into the mask's next cell
local OUTSIDE = 1
-- studs below a face's top where its level ray runs: under the frame's head and the slab or soffit over it, which sit
-- at the top and would end every walk at once
local RAY_BELOW = 0.5
local POS_STEP = 1 / 64 -- studs per step of a centre's X and Z within its tile (Cell * Tile studs; encode raises past the u16)
local Y_STEP = 1 / 8 -- studs per step of a centre's height above Base: the u16 reaches 8192 studs
local SIZE_STEP = 1 / 16 -- studs per step of a width or height: the u16 reaches 4096 studs
local HEADING_STEPS = 65536 -- a heading's steps in one turn, the u16's whole range
local U16 = 2 -- bytes in a u16
local FIELDS = 6 -- x, z, y, heading, width, height
local FACE_BYTES = FIELDS * U16
local B64_GROUP = 3 -- base64 writes each 3 bytes as 4 characters; FACE_BYTES is a multiple of 3, so no padding
local B64_CHARS = 4
local FACE_CHARS = FACE_BYTES // B64_GROUP * B64_CHARS
local U16_MAX = 65535
local TURN = 2 * math.pi
local SIDES = table.freeze({ 1, -1 }) -- a pane's two broad faces, along its thinnest axis and against it

local HORIZONTAL = math.sin(math.rad(MAX_TILT)) -- the most an axis's unit Y may be and still count as horizontal

local function vec(x: number, y: number, z: number): Vec
	return table.freeze({ x = x, y = y, z = z })
end

-- whether the sky is open at height y over world (x, z)
local function isOpen(heightAt: (x: number, z: number) -> number?, x: number, y: number, z: number): boolean
	local top = heightAt(x, z)
	return top == nil or top <= y
end

-- whether some read along the level normal (nx, nz) from the read point (x, y, z) has open sky at y: the read point,
-- then every step studs out to reach and short of the first solid on the level `below` studs under y
local function openNear(
	x: number,
	y: number,
	z: number,
	nx: number,
	nz: number,
	below: number,
	heightAt: (x: number, z: number) -> number?,
	exposure: Exposure
): boolean
	if isOpen(heightAt, x, y, z) then
		return true
	end
	local reach = exposure.reach
	local hit = exposure.clearTo(x, y - below, z, nx, nz, reach)
	for k = 1, math.floor(reach / exposure.step) do
		local d = k * exposure.step
		if hit ~= nil and d >= hit then
			return false
		end
		if isOpen(heightAt, x + nx * d, y, z + nz * d) then
			return true
		end
	end
	return false
end

-- the face of the pane centred at p with broad axis a (unit, outward) on side `side`, or nil when it is dry
local function faceOn(
	p: Vec,
	a: Vec,
	thick: number,
	up: Vec,
	tall: number,
	wide: number,
	heightAt: (x: number, z: number) -> number?,
	exposure: Exposure
): Face?
	local flat = math.sqrt(a.x * a.x + a.z * a.z)
	local nx, nz = a.x / flat, a.z / flat
	if nx * exposure.wind.x + nz * exposure.wind.z >= 0 then
		return nil -- lee: the wind blows away from the face, or along it
	end
	local cx, cy, cz = p.x + a.x * thick / 2, p.y + a.y * thick / 2, p.z + a.z * thick / 2
	-- the top centre: up the pane's upright edge axis, turned to point up
	local sign = if up.y < 0 then -1 else 1
	local half = tall / 2 * sign
	local qx, qy, qz = cx + up.x * half + nx * OUTSIDE, cy + up.y * half, cz + up.z * half + nz * OUTSIDE
	if not openNear(qx, qy, qz, nx, nz, math.min(RAY_BELOW, tall / 2), heightAt, exposure) then
		return nil
	end
	return table.freeze({
		center = vec(cx, cy, cz),
		right = vec(nz, 0, -nx),
		normal = vec(nx, 0, nz),
		width = wide,
		height = tall,
	})
end

function WetGlass.facesOf(
	components: { number },
	size: Vec,
	heightAt: (x: number, z: number) -> number?,
	exposure: Exposure
): { Face }
	if not (exposure.step > 0) then
		error(`{WHO}: an exposure step of {exposure.step} is not above 0`, 2)
	elseif not (exposure.reach >= 0) then
		error(`{WHO}: an exposure reach of {exposure.reach} is below 0`, 2)
	end
	local c = components
	local p = vec(c[1], c[2], c[3])
	-- the part's axes in the world: the rotation matrix's columns
	local axes = { vec(c[4], c[7], c[10]), vec(c[5], c[8], c[11]), vec(c[6], c[9], c[12]) }
	local sizes = { size.x, size.y, size.z }
	local thin = 1
	for i = 2, 3 do
		if sizes[i] < sizes[thin] then
			thin = i
		end
	end
	local a = axes[thin]
	if math.abs(a.y) > HORIZONTAL then
		return {}
	end
	local b, d = thin % 3 + 1, (thin + 1) % 3 + 1
	-- the upright edge axis is the one of the other two that rises more
	local up, side = b, d
	if math.abs(axes[d].y) > math.abs(axes[b].y) then
		up, side = d, b
	end
	local out: { Face } = {}
	for _, s in SIDES do
		local outward = vec(a.x * s, a.y * s, a.z * s)
		local face = faceOn(p, outward, sizes[thin], axes[up], sizes[up], sizes[side], heightAt, exposure)
		if face ~= nil then
			table.insert(out, face)
		end
	end
	return out
end

-- a value in steps of `step` from `from`, as a u16, raising when it doesn't fit
local function steps(v: number, from: number, step: number, what: string): number
	local q = math.floor((v - from) / step + 0.5)
	if q < 0 or q > U16_MAX then
		error(`{WHO}: {what} {v} does not fit {U16_MAX} steps of {step} from {from}`, 3)
	end
	return q
end

-- the tile holding world (x, z): its index and low corner, or nil outside the grid
local function tileOf(h: SkyMaskGrid.Header, x: number, z: number): (number?, number, number)
	local side = h.Cell * h.Tile
	local tx = math.floor((x - h.OriginX) / side)
	local tz = math.floor((z - h.OriginZ) / side)
	if tx < 0 or tx >= h.TilesX or tz < 0 or tz >= h.TilesZ then
		return nil, 0, 0
	end
	return tz * h.TilesX + tx + 1, h.OriginX + tx * side, h.OriginZ + tz * side
end

local function faceBytes(h: SkyMaskGrid.Header, f: Face, x0: number, z0: number): string
	local b = buffer.create(FACE_BYTES)
	local heading = math.atan2(f.normal.z, f.normal.x) % TURN
	buffer.writeu16(b, 0, steps(f.center.x, x0, POS_STEP, "a centre's X"))
	buffer.writeu16(b, U16, steps(f.center.z, z0, POS_STEP, "a centre's Z"))
	buffer.writeu16(b, 2 * U16, steps(f.center.y, h.Base, Y_STEP, "a centre's Y"))
	buffer.writeu16(b, 3 * U16, math.floor(heading / TURN * HEADING_STEPS + 0.5) % HEADING_STEPS)
	buffer.writeu16(b, 4 * U16, steps(f.width, 0, SIZE_STEP, "a width"))
	buffer.writeu16(b, 5 * U16, steps(f.height, 0, SIZE_STEP, "a height"))
	return buffer.tostring(b)
end

function WetGlass.encode(h: SkyMaskGrid.Header, faces: { Face }): ({ [number]: string }, number)
	local records: { [number]: { string } } = {}
	local dropped = 0
	for _, f in faces do
		local index, x0, z0 = tileOf(h, f.center.x, f.center.z)
		if index == nil then
			dropped += 1
			continue
		end
		local list = records[index]
		if list == nil then
			list = {}
			records[index] = list
		end
		table.insert(list, faceBytes(h, f, x0, z0))
	end
	local out: { [number]: string } = {}
	for index, list in records do
		table.sort(list)
		out[index] = SkyMaskGrid.base64Encode(buffer.fromstring(table.concat(list)))
	end
	return out, dropped
end

function WetGlass.count(s: string): number
	return #s // FACE_CHARS
end

function WetGlass.decodeTile(h: SkyMaskGrid.Header, index: number, s: string): { Face }
	local b = SkyMaskGrid.base64Decode(s)
	local n = buffer.len(b)
	if n % FACE_BYTES ~= 0 then
		error(`{WHO}: bucket {index} is {n} bytes, not whole faces of {FACE_BYTES}`, 2)
	end
	local side = h.Cell * h.Tile
	local x0 = h.OriginX + (index - 1) % h.TilesX * side
	local z0 = h.OriginZ + (index - 1) // h.TilesX * side
	local out: { Face } = table.create(n // FACE_BYTES)
	for o = 0, n - FACE_BYTES, FACE_BYTES do
		local heading = buffer.readu16(b, o + 3 * U16) / HEADING_STEPS * TURN
		local nx, nz = math.cos(heading), math.sin(heading)
		table.insert(
			out,
			table.freeze({
				center = vec(
					x0 + buffer.readu16(b, o) * POS_STEP,
					h.Base + buffer.readu16(b, o + 2 * U16) * Y_STEP,
					z0 + buffer.readu16(b, o + U16) * POS_STEP
				),
				right = vec(nz, 0, -nx),
				normal = vec(nx, 0, nz),
				width = buffer.readu16(b, o + 4 * U16) * SIZE_STEP,
				height = buffer.readu16(b, o + 5 * U16) * SIZE_STEP,
			})
		)
	end
	return out
end

function WetGlass.new(h: SkyMaskGrid.Header, glass: { [number]: string }): Glass
	return { header = h, glass = glass, decoded = {} }
end

-- bucket index's faces, decoded on first use
local function bucket(g: Glass, index: number): { Face }?
	local faces = g.decoded[index]
	if faces == nil then
		local s = g.glass[index]
		if s == nil then
			return nil
		end
		faces = WetGlass.decodeTile(g.header, index, s)
		g.decoded[index] = faces
	end
	return faces
end

function WetGlass.near(g: Glass, x: number, y: number, z: number, radius: number, cap: number): { Face }
	local h = g.header
	local side = h.Cell * h.Tile
	local tx0 = math.max(0, math.floor((x - radius - h.OriginX) / side))
	local tx1 = math.min(h.TilesX - 1, math.floor((x + radius - h.OriginX) / side))
	local tz0 = math.max(0, math.floor((z - radius - h.OriginZ) / side))
	local tz1 = math.min(h.TilesZ - 1, math.floor((z + radius - h.OriginZ) / side))
	local found: { Face } = {}
	local dist: { [Face]: number } = {}
	local reach = radius * radius
	for tz = tz0, tz1 do
		for tx = tx0, tx1 do
			local faces = bucket(g, tz * h.TilesX + tx + 1)
			if faces == nil then
				continue
			end
			for _, f in faces do
				local dx, dy, dz = f.center.x - x, f.center.y - y, f.center.z - z
				local d = dx * dx + dy * dy + dz * dz
				if d <= reach then
					dist[f] = d
					table.insert(found, f)
				end
			end
		end
	end
	table.sort(found, function(p: Face, q: Face): boolean
		return dist[p] < dist[q]
	end)
	for i = #found, cap + 1, -1 do
		found[i] = nil
	end
	return found
end

return table.freeze(WetGlass)
