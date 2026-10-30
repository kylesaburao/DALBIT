-- ECLIPSE's cue maps (docs/detail-notes/eclipse-cues/README.md): pure Luau, plain numbers and strings, so ClubRig
-- fires its looks from it on each client and the offline tests (studio/club/tests/cues.luau) drive it. A track's cue
-- map is a string of comma-separated entries "t:kind", t in seconds of the track's TimePosition (two decimals), kind
-- one of ClubCues.KINDS; spaces round an entry or its parts are allowed, and the entries need not be in order.
--   ClubCues.parse(map)        -- the map's cues sorted by time (equal times keep their order), and the entries it
--                              -- could not read (each as written)
--   ClubCues.new()             -- a reader: the track it follows, that track's cues and the next cue due
--   ClubCues.step(r, track, map, pos, prev, dt, lead, seekJump)
--                              -- one frame: the kinds to fire now, in time order, and whether the track has a map
--                              -- (at least one cue). track is the player's Track attribute, map its cue string (nil or
--                              -- "" for none), pos and prev its TimePosition this frame and last (prev nil on the
--                              -- first), dt the playback this frame should have advanced it, lead the CueLead and
--                              -- seekJump the SeekJump (Kit.ClubLife.Client).
-- A cue is due once pos + lead reaches its time. A new track, a changed map, the first frame and a jump (pos moved
-- more than seekJump off prev + dt: a seek, a loop) re-index the reader: the cues the music has already passed (time
-- under pos) are skipped unfired, and those still ahead fire as they come due, the nearest at once if inside the lead.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubCues. Mirror of studio/club/ClubCues.luau in the project folder.
local ClubCues = {}

-- the kinds a cue may be (ClubRig: drop, the drop look; break, the drop and burst looks end; burst, a peak's
-- burst; build, accepted and ignored: the rig has no look for it)
ClubCues.KINDS = { drop = true, ["break"] = true, build = true, burst = true }

export type Cue = { t: number, kind: string }
export type Reader = { track: string?, map: string?, cues: { Cue }, index: number }

function ClubCues.parse(map: string?): ({ Cue }, { string })
	local cues, bad = {}, {}
	for entry in string.gmatch(map or "", "[^,]+") do
		local t, kind = string.match(entry, "^%s*([^:%s]+)%s*:%s*(%a+)%s*$")
		local time = tonumber(t)
		if time and time >= 0 and time < math.huge and ClubCues.KINDS[kind] then
			-- after every cue at or before its time, so equal times keep their order
			local at = #cues + 1
			while at > 1 and cues[at - 1].t > time do
				at -= 1
			end
			table.insert(cues, at, { t = time, kind = kind })
		elseif string.match(entry, "%S") then
			table.insert(bad, entry)
		end
	end
	return cues, bad
end

function ClubCues.new(): Reader
	return { track = nil, map = nil, cues = {}, index = 1 }
end

function ClubCues.step(r: Reader, track: string?, map: string?, pos: number, prev: number?, dt: number,
	lead: number, seekJump: number): ({ string }, boolean)
	local fired = {}
	local moved = track ~= r.track or map ~= r.map
	if moved then
		r.track, r.map = track, map
		r.cues = ClubCues.parse(map)
	end
	if moved or prev == nil or math.abs(pos - prev - dt) > seekJump then
		-- skip what the music has passed
		r.index = 1
		while r.cues[r.index] and r.cues[r.index].t < pos do
			r.index += 1
		end
	end
	while r.cues[r.index] and r.cues[r.index].t <= pos + lead do
		table.insert(fired, r.cues[r.index].kind)
		r.index += 1
	end
	return fired, #r.cues > 0
end

return ClubCues
