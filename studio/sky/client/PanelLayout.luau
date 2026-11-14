--!strict
-- The STAFF panel's categories and states, its pure half (README section 15; brief 54 items 6 to 12): the categories and
-- their rail groups, which pane a press opens, which venue chip a pane opens on, and what each list, rail row and
-- control shows (the MUSIC zones' tracks and PAUSED, MUSIC's rail state over its zones, VISIT's acts with ON STAGE,
-- DRONES' START or STOP, BANNER's time left, LASERS' forced level or AUTO). Pure Luau on plain values, no Roblox API,
-- so SkyPanel's parts draw from it and the offline test (studio/sky/tests/panellayout.luau) drives it.
--   PanelLayout.Section, PanelLayout.Group   the categories' names and the rail groups' names
--   PanelLayout.GROUPS             the rail: each group's name and its categories, top to bottom (EVERYWHERE: TIME, RAIN,
--                                  DRONES, SKY CARS, BANNER; VENUES: MUSIC, CROWD, LIGHTS, LASERS; PEOPLE: VISIT, TELEPORT)
--   PanelLayout.toggle(open, pressed) -> string?   the category open after a press on `pressed` with `open` open (nil
--                                  for none): the pressed one, or none when it was the one open
--   PanelLayout.venueStart(ids, here) -> number   the venue chip a pane opens on: `here`'s place in ids (the venue the
--                                  staff member stands in, nil outside every one), else the first
--   PanelLayout.index(list, value) -> number?   value's place in list
--   PanelLayout.music(keys, titles, track, paused, words, pause, resume) -> MusicView
--     a MUSIC zone from SoundSync: keys its list in force, titles each key's title (the Panel's TrackTitles), track the
--     playing key, paused the zone's pause; pause and resume the hold pill's labels (the Panel's MusicPause and
--     MusicResume). items (a title per key, the key where none), selected (the playing one's place), rowState (PLAYING
--     or PAUSED on it), heading (PAUSED as the alert while paused, else the playing title in its own case), hold
--     (pause, or resume while paused) and holdLit (resume lit).
--   PanelLayout.musicRail(zones, words) -> string   MUSIC's rail state over its zones (each { playing, paused }: a
--     track in force, and its pause): the count playing and PLAYING while any plays, PAUSED while only paused ones
--     stand, else ""
--   PanelLayout.skipPends(keys, track, paused) -> boolean
--     whether SKIP's press starts its pending outline (brief 49 item 7): keys the zone's list in force, track the
--     playing key, paused its pause. The server plays the list's track after the playing one (wrapping, Shuffle.after)
--     and every start clears the pause, so it pends unless nothing would come back: no list, or one track that is the
--     one playing, unpaused (it starts again as the same track).
--   PanelLayout.bannerClears(text, sent, answer, taken) -> boolean
--     whether BANNER's field clears on the server's answer: only when the answer is `taken` (the banner is up) and the
--     field still holds the text sent (`sent`, nil when none waits), so a refused banner, or words typed since, stay
--   PanelLayout.visit(keys, labels, random, visiting, waiting, words) -> VisitView
--     VISIT from DalbitCeleb's State (VisitRow.state): keys and labels the Panel's VisitKeys and VisitLabels, random
--     RANDOM's key (the action above the list, not in it). The list's keys and items (ON STAGE on an act in, the only
--     tag a row shows), selected (the first act in, else the first waiting), rowState, heading (the selected act's label
--     while one is in, WAITING while only waits stand, else "") and randomLit (RANDOM's VIP waiting).
--   PanelLayout.states(items) -> string   the rows' states as one key, to tell when a list's items need setting
--   PanelLayout.drones(live, words, on, off) -> Drones   while a show is live STOP asking for off and LIVE as its state,
--     else START asking for on and READY as its state (on and off: DroneConfig's request values)
--   PanelLayout.bannerLeft(at, now, hold, fade) -> number?   seconds the banner sent at `at` still shows, nil if none
--   PanelLayout.laserState(active, labels, auto) -> string
--     LASERS' rail state for its chosen venue: the label of the forced level in force there (active, one of
--     ClubLightsNames.Laser.LEVELS; labels its Label table), else auto (AUTO); a level with no label is none. The panel
--     reads no forced level yet (the club's client publishes none), so its caller passes nil and the rail shows AUTO.
-- Types: Item, Heading, MusicView, MusicZone, VisitView, Drones, Words, RailGroup.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelLayout. Mirror of studio/sky/client/PanelLayout.luau in the project
-- folder.
local VisitRow = require("./VisitRow")

local PanelLayout = {}

-- a list row's option (PanelControls.Item): its name, its state, and its key (the track's or act's)
export type Item = { name: string, state: string?, key: string? }
-- a heading's state: its words, whether it is the alert (Primary), whether it is a track's title (its own case)
export type Heading = { text: string, alert: boolean, track: boolean }
export type MusicView = {
	items: { Item },
	selected: number?,
	rowState: string?,
	heading: Heading,
	hold: string,
	holdLit: boolean,
}
export type VisitView = {
	keys: { string },
	items: { Item },
	selected: number?,
	rowState: string?,
	heading: string,
	randomLit: boolean,
}
export type Drones = { text: string, heading: string, value: string }
-- a MUSIC zone's state for the rail: a track in force, and its pause
export type MusicZone = { playing: boolean, paused: boolean }
-- a rail group: its name (PanelLayout.Group) and its categories (PanelLayout.Section), top to bottom
export type RailGroup = { name: string, sections: { string } }
-- the panel's words these states show
export type Words = {
	Paused: string,
	Playing: string,
	OnStage: string,
	Waiting: string,
	Live: string,
	Ready: string,
	Start: string,
	Stop: string,
}

PanelLayout.Section = table.freeze({
	Time = "Time",
	Rain = "Rain",
	Drones = "Drones",
	SkyCars = "SkyCars",
	Music = "Music",
	Crowd = "Crowd",
	Lights = "Lights",
	Lasers = "Lasers",
	Banner = "Banner",
	Visit = "Visit",
	Teleport = "Teleport",
})

PanelLayout.Group = table.freeze({
	Everywhere = "Everywhere",
	Venues = "Venues",
	People = "People",
})

local S, G = PanelLayout.Section, PanelLayout.Group
PanelLayout.GROUPS = table.freeze({
	table.freeze({ name = G.Everywhere, sections = table.freeze({ S.Time, S.Rain, S.Drones, S.SkyCars, S.Banner }) }),
	table.freeze({ name = G.Venues, sections = table.freeze({ S.Music, S.Crowd, S.Lights, S.Lasers }) }),
	table.freeze({ name = G.People, sections = table.freeze({ S.Visit, S.Teleport }) }),
}) :: { RailGroup }

local STATE_SEPARATOR = "," -- between the rows' states in PanelLayout.states' key
local COUNT_SEPARATOR = " " -- between MUSIC's rail count and its word

function PanelLayout.toggle(open: string?, pressed: string): string?
	return if open == pressed then nil else pressed
end

function PanelLayout.venueStart(ids: { string }, here: string?): number
	local at = if here ~= nil then table.find(ids, here) else nil
	return if at ~= nil then at else 1
end

function PanelLayout.index(list: { string }, value: unknown): number?
	if type(value) ~= "string" then
		return nil
	end
	return table.find(list, value)
end

function PanelLayout.music(
	keys: { string },
	titles: { [string]: string },
	track: unknown,
	paused: boolean,
	words: Words,
	pause: string,
	resume: string
): MusicView
	local items: { Item } = {}
	for _, key in keys do
		local title = titles[key]
		table.insert(items, { name = if title ~= nil then title else key, key = key })
	end
	local selected = PanelLayout.index(keys, track)
	local title = if selected ~= nil then items[selected].name else ""
	return {
		items = items,
		selected = selected,
		rowState = if selected == nil then nil elseif paused then words.Paused else words.Playing,
		heading = if paused
			then { text = words.Paused, alert = true, track = false }
			else { text = title, alert = false, track = true },
		hold = if paused then resume else pause,
		holdLit = paused,
	}
end

function PanelLayout.skipPends(keys: { string }, track: unknown, paused: boolean): boolean
	if #keys == 0 then
		return false
	end
	return paused or #keys > 1 or keys[1] ~= track
end

function PanelLayout.musicRail(zones: { MusicZone }, words: Words): string
	local playing, paused = 0, false
	for _, zone in zones do
		if zone.playing and not zone.paused then
			playing += 1
		elseif zone.paused then
			paused = true
		end
	end
	if playing > 0 then
		return tostring(playing) .. COUNT_SEPARATOR .. words.Playing
	end
	return if paused then words.Paused else ""
end

function PanelLayout.bannerClears(text: string, sent: string?, answer: unknown, taken: string): boolean
	return answer == taken and sent ~= nil and text == sent
end

function PanelLayout.visit(
	keys: { string },
	labels: { string },
	random: string,
	visiting: string?,
	waiting: string?,
	words: Words
): VisitView
	local looks = VisitRow.state(keys, visiting, waiting)
	local L = VisitRow.LOOK
	local listKeys, items, labelOf = {}, {} :: { Item }, {} :: { string }
	local firstIn, firstWait: number? = nil, nil
	local anyWait = looks[random] == L.Waiting
	for i, key in keys do
		if key ~= random then
			local look = looks[key]
			table.insert(listKeys, key)
			table.insert(labelOf, labels[i])
			local state = if look == L.Lit then words.OnStage else nil -- the active state only; no WAITING tag
			table.insert(items, { name = labels[i], state = state, key = key })
			if look == L.Lit and firstIn == nil then
				firstIn = #items
			elseif look == L.Waiting then
				anyWait = true
				firstWait = if firstWait == nil then #items else firstWait
			end
		end
	end
	local selected = if firstIn ~= nil then firstIn else firstWait
	return {
		keys = listKeys,
		items = items,
		selected = selected,
		rowState = if selected ~= nil then items[selected].state else nil,
		heading = if firstIn ~= nil then labelOf[firstIn] elseif anyWait then words.Waiting else "",
		randomLit = looks[random] ~= L.Rest,
	}
end

function PanelLayout.states(items: { Item }): string
	local parts: { string } = {}
	for _, item in items do
		table.insert(parts, if item.state ~= nil then item.state else "")
	end
	return table.concat(parts, STATE_SEPARATOR)
end

function PanelLayout.drones(live: boolean, words: Words, on: string, off: string): Drones
	if live then
		return { text = words.Stop, heading = words.Live, value = off }
	end
	return { text = words.Start, heading = words.Ready, value = on }
end

function PanelLayout.bannerLeft(at: unknown, now: number, hold: number, fade: number): number?
	if type(at) ~= "number" then
		return nil
	end
	local left = at + fade + hold + fade - now
	return if left > 0 then left else nil
end

function PanelLayout.laserState(active: string?, labels: { [string]: string }, auto: string): string
	local label = if active ~= nil then labels[active] else nil
	return if label ~= nil then label else auto
end

return table.freeze(PanelLayout)
