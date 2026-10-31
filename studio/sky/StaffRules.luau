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
--                                           -- in any case, the title's spaces optional
--   StaffRules.banner(text, max)            -- the banner's text on one line (each run of white space one space, none
--                                           -- at the ends), if any is left and it is at most max characters
--   StaffRules.crowd(level, kept)           -- a crowd level asked for: ends the event mode first while it is on
--   StaffRules.crowdLit(level, eventOn, event)
--                                           -- the crowd row's one lit segment (a level, or EVENT)
--   StaffRules.event(want, state, kept, E, party)
--                                           -- the event mode: want true (on) or false (off); state what is in force
--                                           -- ({ sky, crowd, lists = { [zone] = keys }, club }), kept the state the
--                                           -- event saved (nil while it is off). Returns what to put in force and
--                                           -- what to keep: on, E's sky and crowd, the party lists and the club's
--                                           -- event, keeping a copy of state; off, what was kept, keeping nothing.
--                                           -- nil when it already is as wanted.
-- ModuleScript at ServerScriptService.DalbitSky.StaffRules. Mirror of studio/sky/StaffRules.luau in the project folder.
local StaffRules = {}

export type State = { sky: string?, crowd: string?, lists: { [string]: { string } }, club: boolean? }

function StaffRules.cue(cues: { string }, value: any): string?
	if type(value) == "string" and table.find(cues, value) then
		return value
	end
	return nil
end

-- the entry of `list` whose lower case is `word`'s
local function match(list: { string }, word: string?): string?
	if not word then
		return nil
	end
	word = string.lower(word)
	for _, entry in list do
		if string.lower(entry) == word then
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

function StaffRules.music(value: any, zones: { string }, verbs: { [string]: string },
	listOf: (string) -> { string }?): (string?, string?, string?)
	if type(value) ~= "string" then
		return nil
	end
	local words = string.split(value, " ")
	local zone, verb, key = words[1], verbOf(verbs, words[2]), words[3]
	if not (table.find(zones, zone) and verb) then
		return nil
	end
	if verb == "pick" then
		local list = listOf(zone)
		if #words ~= 3 or not (list and table.find(list, key)) then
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

function StaffRules.chatMusic(rest: string, zones: { string }, labels: { [string]: string }, verbs: { [string]: string },
	listOf: (string) -> { string }?, titles: { [string]: string }): string?
	local zoneWord, verbWord, track = string.match(rest, "^%s*(%S+)%s+(%S+)%s*(.-)%s*$")
	if not zoneWord then
		return nil
	end
	local zone = match(zones, zoneWord)
	for z, label in labels do
		if string.lower(label) == string.lower(zoneWord) then
			zone = z
		end
	end
	local words = {}
	for _, w in verbs do
		table.insert(words, w)
	end
	local verb = match(words, verbWord)
	if not (zone and verb) then
		return nil
	end
	if verb ~= verbs.pick then
		return if track == "" then zone .. " " .. verb else nil
	end
	local list = listOf(zone)
	for _, key in list or {} do
		if squash(key) == squash(track) or (titles[key] and squash(titles[key]) == squash(track)) then
			return zone .. " " .. verb .. " " .. key
		end
	end
	return nil
end

function StaffRules.banner(text: any, max: number): string?
	if type(text) ~= "string" then
		return nil
	end
	local line = string.match(string.gsub(text, "%s+", " "), "^ ?(.-) ?$")
	local length = utf8.len(line)
	if line == "" or not length or length > max then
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

function StaffRules.event(want: boolean, state: State, kept: State?, E: { sky: string, crowd: string },
	party: { [string]: { string } }): (State?, State?)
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
	if not kept then
		return nil, nil
	end
	local restore = copy(kept)
	restore.crowd = level
	return restore, nil
end

-- The crowd row's one lit segment: `event` (the EVENT segment's key) while the event mode is on, else the crowd level
-- in force (nil before it is known)
function StaffRules.crowdLit(level: string?, eventOn: boolean, event: string): string?
	return if eventOn then event else level
end

return StaffRules
