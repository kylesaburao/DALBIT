--!strict
-- One listener's projection of server media state. All lengths are studs,
-- times seconds. Doors, deck epochs and gains come from their owners.
local Names = require("./Residence93Names")
local R = Names.Room
local D = Names.Device
local Rules = {
	-- The LOOP pad returns to the opening cue. The decks have no beat maps.
	CueSeconds = 8,
	-- Only the nearest visible mirror has a scene. Smaller fittings must
	-- leave enough of a shared scene budget for the dressed avatar.
	BodyParts = 40,
	RoomParts = 48,
	Screen = table.freeze({ [D.TV] = true, [D.Cinema] = true, [D.Karaoke] = true } :: { [string]: boolean }),
	Sealed = table.freeze({ [R.Cinema] = 1, [R.Karaoke] = 1, [R.Listening] = 2 } :: { [string]: number }),
	Windows = table.freeze({
		[R.Primary] = true,
		[R.Suite01] = true,
		[R.Suite02] = true,
		[R.Suite03] = true,
		[R.Suite04] = true,
		[R.Everyday] = true,
		[R.Garden] = true,
		[R.Library] = true,
		[R.West] = true,
		[R.Spa] = true,
		[R.Dining] = true,
		[R.Salon] = true,
	} :: { [string]: boolean }),
}

-- The two deck addresses survive independent stream-in. No advance, random
-- draws or shared playlist state. A device plays only after a manual start.
export type Library = { Dj: { string }, Dining: { string }, Umbra: { string }, Hwa: { string } }
function Rules.record(library: Library, kind: string, track: number?): string?
	if kind == D.Deck and track ~= nil then
		return library.Dj[track]
	elseif kind == D.Vinyl then
		return library.Umbra[1]
	elseif kind == D.Karaoke then
		return library.Hwa[1]
	elseif kind == D.Piano then
		-- The approved player-piano performance, selected by asset key.
		return "UmbraPianoBarJazz"
	elseif kind == D.Cinema then
		return library.Dining[1]
	end
	return nil
end

-- Late arrival, cue and sync share the same seek. LOOP narrows the range
-- without changing the underlying transport clock.
function Rules.seek(now: number, start: number, length: number, loop: boolean): (number, number)
	local span = if loop then math.min(length, Rules.CueSeconds) else length
	return if span > 0 then math.max(0, now - start) % span else 0, span
end

-- Signed travel is stamped on the moving leaf relative to the sensor.
function Rules.opening(closed: number, position: number, travel: number): number
	if travel == 0 then
		return 0
	end
	return math.clamp((position - closed) / travel, 0, 1)
end

-- A listener in the sound lock has crossed only the inner door. Beyond it,
-- both strokes contribute. Missing streamed boundaries are treated as shut.
function Rules.spill(inner: number, outer: number?, distance: number, reach: number, share: number): number
	local transmission = inner * share
	if outer ~= nil then
		transmission *= outer * share
	end
	return transmission * math.clamp(1 - distance / reach, 0, 1)
end

-- Coordinates in the mirror's front frame. Viewing a vertical mirror through
-- the glass centre needs an off-axis crop. Use a larger, centred frustum and
-- show only the physical aperture. Keep the implied camera within Roblox's
-- vertical FOV range and bound the overscan at oblique angles.
function Rules.projection(
	width: number,
	height: number,
	x: number,
	y: number,
	depth: number
): (number?, number, number, number, number)
	local halfHeight = height / 2 + math.abs(y)
	if depth <= 0 or math.abs(x) > width or math.abs(y) > height then
		return nil, 0, 0, 0, 0
	end
	local fov = math.deg(2 * math.atan(halfHeight / depth))
	if fov > 120 or fov < 1 then
		return nil, 0, 0, 0, 0
	end
	-- SurfaceGui Front's screen-right is local -X and down is -Y.
	return fov, 0.5 - x / width, 0.5 - y / height, 1 + 2 * math.abs(x) / width, 2 * halfHeight / height
end

-- Reflect a point or a direction through the local glass plane.
function Rules.reflect(x: number, y: number, z: number): (number, number, number)
	return x, y, -z
end

-- A parked screen's local Size rounds to float32. A sub-joint discrepancy
-- after the roller has stopped must never leave a sliver of picture.
function Rules.screenVisible(height: number, full: number, tolerance: number): boolean
	return height > full * Names.CurtainStack + tolerance
end

-- One complete crossing, both ends fully off screen. Reduce Motion holds
-- the subject in frame instead of freezing it somewhere outside the crop.
function Rules.crossing(age: number, period: number, width: number, reduce: boolean): number
	return if reduce then (1 - width) / 2 else (1 + width) * ((age / period) % 1) - width
end

function Rules.progress(position: number, length: number): number
	return if length > 0 then math.clamp(position / length, 0, 1) else 0
end

return table.freeze(Rules)
