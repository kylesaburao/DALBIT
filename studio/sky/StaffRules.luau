--!strict
-- The staff tools' rules (phase 5q, brief 18 §1 item 3; README section 15): pure Luau, plain strings and tables, so
-- ServerScriptService.DalbitSky.Sky reads every request through them and the offline tests
-- (studio/sky/tests/staff.luau) drive them. Nothing here trusts the client: each returns nil for anything it can't read.
--   StaffRules.cue(cues, value)             -- value if it is one of cues
--   StaffRules.word(cues, rest)             -- the cue whose lower case is rest's first word's (a chat command's)
--   StaffRules.music(value, zones, verbs, listOf)
--                                           -- a MUSIC request "<zone> <verb>" or "<zone> <pick verb> <key>": its
--                                           -- zone, the verb's name in verbs (skip, pause, resume or pick) and, for a
--                                           -- pick, the key; zone one of zones, key on listOf(zone), the zone's list
--                                           -- in force
--   StaffRules.chatMusic(rest, zones, labels, verbs, listOf, titles)
--                                           -- /music's words as such a request: the zone by its key or label, the
--                                           -- verb, and a pick's track by its key or its title (titles[key]), each
--                                           -- in any case, the title's spaces optional; the zone also by one of
--                                           -- StaffRules.ZoneAliases' hidden words, when its zone is one of zones
--   StaffRules.ZoneAliases                  -- /music's hidden zone words (lower case), each to a Kit.Sound.Staff.zones
--                                           -- key: words a zone's label no longer shows (brief 54 item 14)
--   StaffRules.chatVisit(rest, keys, labels) -- /visit's words as a VISIT chip's key: one of keys (Kit.Celeb.Random, a
--                                           -- group's key or a star's id) or its chip's label (labels, in keys'
--                                           -- order), in any case, spaces and underscores optional ("seoah", "oda
--                                           -- ryu", "han_seoah", "random")
--   StaffRules.visitAnswer(ok, reason, texts)
--                                           -- the STAFF panel's answer to a VISIT press (the celebrity runtime's
--                                           -- visit: ok, and reason a CelebRules.REASON): "" for a press it took,
--                                           -- texts[reason] (Kit.Celeb.ReasonText) for one it refused, nil for a
--                                           -- refusal whose reason texts lacks
--   StaffRules.venue(value, ids, words, separator) -> (string?, string?)
--                                           -- a show venue's request ("VenueCrowd" "<id> <setting>" or "VenueEvent"
--                                           -- "<id> On|Off"; VenueCrowdRules.value): its id, one of ids
--                                           -- (Kit.ShowCrowd.Venues' ids, or only those with their own event), and its
--                                           -- word, one of words, exactly two words `separator` apart; else nil
--   StaffRules.banner(text, max)            -- the banner's text on one line (each run of white space one space, none
--                                           -- at the ends), if any is left and it is at most max characters
--   StaffRules.crowd(level, kept)           -- a crowd level asked for: ends the event mode first while it is on
--   StaffRules.event(want, state, kept, E, party)
--                                           -- the event mode: want true (on) or false (off); state what is in force
--                                           -- ({ sky, crowd, lists = { [zone] = keys }, club }), kept the state the
--                                           -- event saved (nil while it is off). Returns what to put in force and
--                                           -- what to keep: on, E's sky and crowd, the party lists and the club's
--                                           -- event, keeping a copy of state; off, what was kept, keeping nothing.
--                                           -- nil when it already is as wanted.
--   StaffRules.refused(attribute, mode, N)  -- N.LockReason when a staff request for `attribute` is refused: an event
--                                           -- night's own event is on (mode.source AUTO) and the attribute is one of
--                                           -- N.Locks (Kit.Atmosphere.EventNights); nil when it may go ahead
--   StaffRules.staffEvent(want, mode, state, E, party)
--                                           -- a staff event request as StaffRules.event, on the event's mode
--                                           -- ({ kept, source, night }): source STAFF while it is on. Returns what to
--                                           -- put in force (nil for nothing) and the new mode; nothing while locked.
--   StaffRules.staffCrowd(level, mode)      -- a staff crowd level on the event's mode: false while locked (nothing
--                                           -- changes); else true, StaffRules.crowd's state to put in force (nil:
--                                           -- only the crowd changes) and the new mode
--   StaffRules.nightEvent(night, mode, state, E, party)
--                                           -- the clock's step on the night (NightCount.night: { number, event,
--                                           -- dark }): at an event night's dusk (dark, its number not yet taken) the
--                                           -- event goes on as AUTO, through StaffRules.event but with the sky left
--                                           -- as it is, or a staff event already on is taken over (its kept state
--                                           -- kept, the party put back in force); when the sky leaves that night (its
--                                           -- dawn, or a jump into the day) an AUTO event ends, putting back what it
--                                           -- kept but the sky, which stays as it is. Returns what to put in force (or
--                                           -- nil), the new mode, and true at the dusk (the banner's time). A STAFF
--                                           -- event started on another night is never ended here.
--   StaffRules.press(control, now, gap, value, sequence?) -> (string?, number?, Control)
--                                           -- one press of a control (a request kind, or an independent action
--                                           -- inside it; never a setting's value, so a newer value takes the
--                                           -- place of an older one). Controls by kind: CUE, RAINCUE, TELEPORT,
--                                           -- CROWD, BANNER, EVENT and DRONES one each (one setting); LIGHTS the
--                                           -- cue kinds together, FOG and CONFETTI each (own channels); MUSIC
--                                           -- zone and verb; VISIT each chip's key; VENUECROWD and VENUEEVENT
--                                           -- each venue's id. Control is { free, pending, sequence }: free the time the
--                                           -- control's gap ends, pending the one value waiting (nil: none). Returns
--                                           -- the value to apply now (nil: none), the seconds to wait before
--                                           -- StaffRules.release (nil: no new wait; a wait is already set or none is
--                                           -- needed) and the control's new state. A press outside the gap applies
--                                           -- at once and starts the gap; one inside it becomes the pending value,
--                                           -- replacing any pending one (latest wins). At most one value waits per
--                                           -- control, and none is dropped but by being replaced. control nil: free
--   StaffRules.release(control, now, gap)  -- the gap's end: the pending value to apply (nil: none) and the control's
--                                           -- new state (the gap restarts when a value is applied)
--   StaffRules.admit(attribute, value, known, max, allow, who, now) -> (string?, string?, string?)
--                                           -- a request's front checks, before the staff check or any parse: both
--                                           -- strings, attribute a key of known (the requests' names, so no client
--                                           -- string reaches the limiter as an act), value at most max bytes
--                                           -- (Kit.Atmosphere.Staff.valueMax), then allow(who, attribute, now) (the
--                                           -- sender's Limiter). Returns the two, or nil, nil and the reason (one of
--                                           -- StaffRules.Refusal)
--   StaffRules.requestGaps(known, gap)     -- the Limiter's gaps: gap for every key of known
--   StaffRules.checkDue(failedAt, now, retry)
--                                           -- whether a player's group check may be asked: none failed (failedAt
--                                           -- nil), or retry seconds have passed since the last failed
-- ModuleScript at ServerScriptService.DalbitSky.StaffRules. Mirror of studio/sky/StaffRules.luau in the project folder.
local StaffRules = {}

-- the music verb (a key of Kit.Sound.Staff.verbs) whose request names a track
local PICK = "pick"

-- /music's hidden zone words, each to its Kit.Sound.Staff.zones key (studio/sky/tests/staff.luau holds them to Kit's
-- zones): the venue's old name, kept for staff who still type it
StaffRules.ZoneAliases = table.freeze({ stadium = "Hanmadang" }) :: { [string]: string }

-- a zone's list in force, nil where the playlists aren't running
export type ListOf = (string) -> { string }?

export type State = { sky: string?, crowd: string?, lists: { [string]: { string } }, club: boolean? }

function StaffRules.cue(cues: { string }, value: any): string?
	if type(value) == "string" and table.find(cues, value) ~= nil then
		return value
	end
	return nil
end

-- the entry of `list` whose lower case is `word`'s
local function match(list: { string }, word: string?): string?
	if word == nil then
		return nil
	end
	local lower = string.lower(word)
	for _, entry in list do
		if string.lower(entry) == lower then
			return entry
		end
	end
	return nil
end

function StaffRules.word(cues: { string }, rest: string): string?
	return match(cues, string.match(rest, "^%s*(%S+)"))
end

-- verbs' names (skip, pause, resume, pick) by their request words
local function verbOf(verbs: { [string]: string }, word: string?): string?
	for name, w in verbs do
		if w == word then
			return name
		end
	end
	return nil
end

function StaffRules.music(
	value: any,
	zones: { string },
	verbs: { [string]: string },
	listOf: ListOf
): (string?, string?, string?)
	if type(value) ~= "string" then
		return nil
	end
	local words = string.split(value, " ")
	local zone, verb, key = words[1], verbOf(verbs, words[2]), words[3]
	if table.find(zones, zone) == nil or verb == nil then
		return nil
	end
	if verb == PICK then
		local list = listOf(zone)
		if #words ~= 3 or list == nil or table.find(list, key) == nil then
			return nil
		end
		return zone, verb, key
	end
	if #words ~= 2 then
		return nil
	end
	return zone, verb, nil
end

-- text in lower case without its spaces, for a title typed either way
local function squash(text: string): string
	return string.lower((string.gsub(text, "%s+", "")))
end

function StaffRules.chatMusic(
	rest: string,
	zones: { string },
	labels: { [string]: string },
	verbs: { [string]: string },
	listOf: ListOf,
	titles: { [string]: string }
): string?
	local zoneWord, verbWord, trackWord = string.match(rest, "^%s*(%S+)%s+(%S+)%s*(.-)%s*$")
	if zoneWord == nil or trackWord == nil then
		return nil
	end
	local track: string = trackWord
	local zone = match(zones, zoneWord)
	for z, label in labels do
		if string.lower(label) == string.lower(zoneWord) then
			zone = z
		end
	end
	local aliased = StaffRules.ZoneAliases[string.lower(zoneWord)]
	if zone == nil and aliased ~= nil and table.find(zones, aliased) ~= nil then
		zone = aliased
	end
	local words = {}
	for _, w in verbs do
		table.insert(words, w)
	end
	local verb = match(words, verbWord)
	if zone == nil or verb == nil then
		return nil
	end
	if verb ~= verbs[PICK] then
		return if track == "" then zone .. " " .. verb else nil
	end
	local list = listOf(zone)
	if list == nil then
		return nil
	end
	for _, key in list do
		local title = titles[key]
		if squash(key) == squash(track) or (title ~= nil and squash(title) == squash(track)) then
			return zone .. " " .. verb .. " " .. key
		end
	end
	return nil
end

-- text in lower case without its spaces and underscores, for a chip's key or label typed either way
local function squashKey(text: string): string
	return string.lower((string.gsub(text, "[%s_]+", "")))
end

function StaffRules.chatVisit(rest: string, keys: { string }, labels: { string }): string?
	local typed = squashKey(rest)
	if typed == "" then
		return nil
	end
	for i, key in keys do
		local label = labels[i]
		if squashKey(key) == typed or (label ~= nil and squashKey(label) == typed) then
			return key
		end
	end
	return nil
end

function StaffRules.visitAnswer(ok: boolean, reason: string, texts: { [string]: string }): string?
	if ok then
		return ""
	end
	return texts[reason]
end

function StaffRules.venue(value: unknown, ids: { string }, words: { string }, separator: string): (string?, string?)
	if type(value) ~= "string" then
		return nil, nil
	end
	local parts = string.split(value, separator)
	local id, word = parts[1], parts[2]
	if #parts ~= 2 or table.find(ids, id) == nil or table.find(words, word) == nil then
		return nil, nil
	end
	return id, word
end

function StaffRules.banner(text: any, max: number): string?
	if type(text) ~= "string" then
		return nil
	end
	local line = string.match(string.gsub(text, "%s+", " "), "^ ?(.-) ?$")
	if line == nil then
		return nil
	end
	local length = utf8.len(line)
	if line == "" or length == nil or length > max then
		return nil
	end
	return line
end

local function copy(state: State): State
	local lists = {}
	for zone, keys in state.lists do
		lists[zone] = table.clone(keys)
	end
	return { sky = state.sky, crowd = state.crowd, lists = lists, club = state.club }
end

function StaffRules.event(
	want: boolean,
	state: State,
	kept: State?,
	E: { sky: string, crowd: string },
	party: { [string]: { string } }
): (State?, State?)
	if want == (kept ~= nil) then
		return nil, kept
	end
	if not want then
		return copy(kept :: State), nil
	end
	local lists = {}
	for zone, keys in party do
		lists[zone] = table.clone(keys)
	end
	return { sky = E.sky, crowd = E.crowd, lists = lists, club = true }, copy(state)
end

-- A crowd level asked for (the panel's LOW, NORMAL or BUSY, or /crowd): while the event mode is on (kept, what it
-- saved), it ends it first, so the state to put in force is what it kept with the crowd at `level`, and nothing stays
-- kept; while it is off, nil (only the crowd changes) and kept as it is.
function StaffRules.crowd(level: string, kept: State?): (State?, State?)
	if kept == nil then
		return nil, nil
	end
	local restore = copy(kept)
	restore.crowd = level
	return restore, nil
end

-- who started the event mode while it is on (the mode's source)
StaffRules.AUTO, StaffRules.STAFF = "Auto", "Staff"
local AUTO, STAFF = StaffRules.AUTO, StaffRules.STAFF

export type Night = { number: number, event: boolean, dark: boolean }
export type Mode = { kept: State?, source: string?, night: number? }

function StaffRules.refused(attribute: string, mode: Mode, N: { Locks: { string }, LockReason: string }): string?
	if mode.source == AUTO and table.find(N.Locks, attribute) ~= nil then
		return N.LockReason
	end
	return nil
end

function StaffRules.staffEvent(
	want: boolean,
	mode: Mode,
	state: State,
	E: { sky: string, crowd: string },
	party: { [string]: { string } }
): (State?, Mode)
	if mode.source == AUTO then
		return nil, mode -- locked
	end
	local target, kept = StaffRules.event(want, state, mode.kept, E, party)
	if target == nil then
		return nil, mode
	end
	return target, { kept = kept, source = if kept ~= nil then STAFF else nil, night = mode.night }
end

function StaffRules.staffCrowd(level: string, mode: Mode): (boolean, State?, Mode)
	if mode.source == AUTO then
		return false, nil, mode -- locked
	end
	local restore, kept = StaffRules.crowd(level, mode.kept)
	if restore == nil then
		return true, nil, mode
	end
	return true, restore, { kept = kept, source = nil, night = mode.night }
end

function StaffRules.nightEvent(
	night: Night,
	mode: Mode,
	state: State,
	E: { sky: string, crowd: string },
	party: { [string]: { string } }
): (State?, Mode, boolean)
	if mode.source == AUTO and not (night.dark and night.number == mode.night) then
		-- the dawn: what was kept, but the sky as it is (the sky's own move ended the night)
		local back = copy(mode.kept :: State)
		back.sky = state.sky
		return back, { kept = nil, source = nil, night = mode.night }, false
	end
	if night.dark and night.event and night.number ~= mode.night then
		-- the dusk: the event's state with the sky as it is; a staff event's kept state carries on
		local target, kept = StaffRules.event(true, state, nil, { sky = state.sky :: string, crowd = E.crowd }, party)
		return target,
			{ kept = if mode.kept ~= nil then mode.kept else kept, source = AUTO, night = night.number },
			true
	end
	return nil, mode, false
end

export type Control = { free: number, pending: string?, sequence: number? }

function StaffRules.press(
	control: Control?,
	now: number,
	gap: number,
	value: string,
	sequence: number?
): (string?, number?, Control)
	if control == nil or control.free <= now then
		return value, nil, { free = now + gap, pending = nil }
	end
	local wait = if control.pending == nil then control.free - now else nil
	return nil, wait, { free = control.free, pending = value, sequence = sequence }
end

function StaffRules.release(control: Control, now: number, gap: number): (string?, Control)
	local value = control.pending
	if value == nil then
		return nil, control
	end
	return value, { free = now + gap, pending = nil }
end

-- why StaffRules.admit refused a request
StaffRules.Refusal = table.freeze({
	Malformed = "Malformed", -- the attribute or the value isn't a string
	Unknown = "Unknown", -- the attribute names no request
	Long = "Long", -- the value is longer than the cap
	Limited = "Limited", -- the sender's rate limit refused it
})
local Refusal = StaffRules.Refusal

function StaffRules.admit<K>(
	attribute: unknown,
	value: unknown,
	known: { [string]: unknown },
	max: number,
	allow: (who: K, act: string, now: number) -> boolean,
	who: K,
	now: number
): (string?, string?, string?)
	if type(attribute) ~= "string" or type(value) ~= "string" then
		return nil, nil, Refusal.Malformed
	end
	if known[attribute] == nil then
		return nil, nil, Refusal.Unknown
	end
	if #value > max then
		return nil, nil, Refusal.Long
	end
	if not allow(who, attribute, now) then
		return nil, nil, Refusal.Limited
	end
	return attribute, value, nil
end

function StaffRules.requestGaps(known: { [string]: unknown }, gap: number): { [string]: number }
	local gaps = {}
	for name in known do
		gaps[name] = gap
	end
	return gaps
end

function StaffRules.checkDue(failedAt: number?, now: number, retry: number): boolean
	return failedAt == nil or now - failedAt >= retry
end

return table.freeze(StaffRules)
