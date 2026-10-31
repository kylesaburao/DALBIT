-- ECLIPSE's cue maps (docs/detail-notes/eclipse-cues/README.md): pure Luau, plain numbers and strings, so ClubRig
-- fires its looks from it on each client and the offline tests (studio/club/tests/cues.luau) drive it. A track's cue
-- map is a string of comma-separated entries "t kind" (the form of cues.md, copied verbatim), t in seconds of the
-- track's TimePosition (two decimals), kind one of ClubCues.KINDS, a drop optionally flagged "peak" after its kind
-- ("76.10 drop peak"); spaces round an entry are allowed, and the entries need not be in order.
--   ClubCues.parse(map)        -- the map's cues sorted by time (equal times keep their order), and the entries it
--                              -- could not read (each trimmed)
--   ClubCues.new(warn)         -- a reader: the track it follows, that track's cues and the next cues due; warn
--                              -- (ClubRig passes Roblox's warn) takes "ClubCues: <key> entry '<text>' skipped" for
--                              -- each entry of a track's map that doesn't read, once per track key and map
--   ClubCues.step(r, track, map, pos, prev, dt, lead, seekJump, peakWindow)
--                              -- one frame: the kinds coming due within the lead (early), the kinds reaching their
--                              -- time (due), each in time order, and which of the loudness detector's events the map
--                              -- holds off: its drops while the map has any cue, its peaks while pos is within
--                              -- peakWindow of a burst cue's time (either side), so a cued burst never doubles with
--                              -- one of the detector's. track is the player's Track attribute, map its cue string (nil
--                              -- or "" for none), pos and prev its TimePosition this frame and last (prev nil on the
--                              -- first), dt the playback this frame should have advanced it, lead the CueLead,
--                              -- seekJump the SeekJump and peakWindow the CuePeakWindow (Kit.ClubLife.Client).
-- A cue is early once pos + lead reaches its time and due once pos does, each once. A new track, a changed map, the
-- first frame and a jump (pos moved more than seekJump off prev + dt: a seek, a loop) re-index the reader: the cues the
-- music has already passed (time under pos) are skipped unfired, and those still ahead fire as they come, early at
-- once if already inside the lead.
-- ModuleScript at ReplicatedStorage.DalbitClub.ClubCues. Mirror of studio/club/client/ClubCues.luau in the project folder.
local ClubCues = {}

-- the kinds a cue may be (ClubRig: drop, the drop look; break, the drop and burst looks end; burst, a peak's
-- burst; build, accepted and ignored: the rig has no look for it)
ClubCues.KINDS = { drop = true, ["break"] = true, build = true, burst = true }
-- the flag a drop entry may carry after its kind: a peak, the set's biggest drops ("76.10 drop peak"); each cue's
-- peak is true for those and false for every other
ClubCues.PEAK = "peak"

export type Cue = { t: number, kind: string, peak: boolean }
export type Reader = {
	track: string?,
	map: string?,
	cues: { Cue },
	early: number,
	due: number,
	bursts: { number },
	warn: (string) -> (),
	warned: { [string]: string },
}

function ClubCues.parse(map: string?): ({ Cue }, { string })
	local cues, bad = {}, {}
	for entry in string.gmatch(map or "", "[^,]+") do
		-- "t kind", or a drop's "t drop peak" (ClubCues.PEAK)
		local t, kind, flag = string.match(entry, "^%s*(%S+)%s+(%a+)%s*(%a*)%s*$")
		local time = tonumber(t)
		local peak = flag == ClubCues.PEAK and kind == "drop"
		if time and time >= 0 and time < math.huge and ClubCues.KINDS[kind] and (flag == "" or peak) then
			-- after every cue at or before its time, so equal times keep their order
			local at = #cues + 1
			while at > 1 and cues[at - 1].t > time do
				at -= 1
			end
			table.insert(cues, at, { t = time, kind = kind, peak = peak })
		elseif string.match(entry, "%S") then
			table.insert(bad, string.match(entry, "^%s*(.-)%s*$"))
		end
	end
	return cues, bad
end

function ClubCues.new(warn: (string) -> ()): Reader
	return { track = nil, map = nil, cues = {}, early = 1, due = 1, bursts = {}, warn = warn, warned = {} }
end

-- the index of the first cue at or after time
local function from(cues: { Cue }, time: number): number
	local i = 1
	while cues[i] and cues[i].t < time do
		i += 1
	end
	return i
end

function ClubCues.step(r: Reader, track: string?, map: string?, pos: number, prev: number?, dt: number,
	lead: number, seekJump: number, peakWindow: number): ({ string }, { string }, boolean, boolean)
	local early, due = {}, {}
	local moved = track ~= r.track or map ~= r.map
	if moved then
		r.track, r.map = track, map
		local bad
		r.cues, bad = ClubCues.parse(map)
		r.bursts = {}
		for _, c in r.cues do
			if c.kind == "burst" then
				table.insert(r.bursts, c.t)
			end
		end
		if track and #bad > 0 and r.warned[track] ~= map then
			r.warned[track] = map :: string
			for _, entry in bad do
				r.warn("ClubCues: " .. track .. " entry '" .. entry .. "' skipped")
			end
		end
	end
	if moved or prev == nil or math.abs(pos - prev - dt) > seekJump then
		-- skip what the music has passed
		r.early = from(r.cues, pos)
		r.due = r.early
	end
	while r.cues[r.early] and r.cues[r.early].t <= pos + lead do
		table.insert(early, r.cues[r.early].kind)
		r.early += 1
	end
	while r.cues[r.due] and r.cues[r.due].t <= pos do
		table.insert(due, r.cues[r.due].kind)
		r.due += 1
	end
	local holdPeaks = false
	for _, t in r.bursts do
		holdPeaks = holdPeaks or math.abs(pos - t) < peakWindow
	end
	return early, due, #r.cues > 0, holdPeaks
end

return ClubCues
