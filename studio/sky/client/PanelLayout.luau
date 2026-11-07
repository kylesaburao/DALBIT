--!strict
-- The STAFF panel's layout and states, its pure half (README section 15; the HUD spec's 04 Staff): the content width,
-- the scrolling list's geometry, the sections' order, the action rows two to a row, and what each list and heading
-- shows (the MUSIC zones' tracks and PAUSED, VISIT's acts with ON STAGE or WAITING, DRONES' START or STOP, BANNER's
-- time left). Pure Luau on plain values, no Roblox API, so SkyPanel's parts draw from it and the offline test
-- (studio/sky/tests/panellayout.luau) drives it.
--   PanelLayout.contentWidth(width, padding, ring, scrollPad) -> number
--     the content's width in a panel `width` wide: its hairline (ring) and padding each side, scrollPad more right.
--   PanelLayout.scroll(contentW, padding, scrollPad, barW, clip) -> Scroll
--     the list's geometry: the ScrollingFrame stands clip px left of the content and is listW wide, its scroll bar
--     (barW) centred in the right space (padding + scrollPad); its UIPadding's left and right keep the children
--     exactly contentW wide whether the bar shows or not; barW the bar's width as passed.
--   PanelLayout.Section, PanelLayout.ORDER   the sections' names and the panel's order of them
--   PanelLayout.pairs(n) -> { { number } }   n actions' indices two to a row; an odd last one alone
--   PanelLayout.index(list, value) -> number?   value's place in list
--   PanelLayout.music(keys, titles, track, paused, words, pause, resume) -> MusicView
--     a MUSIC zone from SoundSync: keys its list in force, titles each key's title (the Panel's TrackTitles), track the
--     playing key, paused the zone's pause; pause and resume the hold half's labels (the Panel's MusicPause and
--     MusicResume). items (a title per key, the key where none), selected (the playing one's place), rowState (PLAYING
--     or PAUSED on it), heading (PAUSED as the alert while paused, else the playing title in its own case), hold
--     (pause, or resume while paused) and holdLit (resume lit).
--   PanelLayout.skipPends(keys, track, paused) -> boolean
--     whether SKIP's press starts its pending outline (brief 49 item 7): keys the zone's list in force, track the
--     playing key, paused its pause. The server plays the list's track after the playing one (wrapping, Shuffle.after)
--     and every start clears the pause, so it pends unless nothing would come back: no list, or one track that is the
--     one playing, unpaused (it starts again as the same track).
--   PanelLayout.keepInView(index, rows, total, y, span) -> number?
--     a list box of `total` like rows, `rows` of them in its window, scrolled y down a range of span (y and span in the
--     list's own scroll units, the range its canvas less its window): nil while row `index` stands wholly in the
--     window, else the y that scrolls the least to bring it in (its top at the window's top from above, its bottom at
--     the window's bottom from below), clamped to the canvas (0 to span). nil when nothing scrolls (span 0 or less, or
--     every row fits) or `index` is no row. HudTracks.scrollTo places a row the same way.
--   PanelLayout.bannerClears(text, sent, answer, taken) -> boolean
--     whether BANNER's field clears on the server's answer: only when the answer is `taken` (the banner is up) and the
--     field still holds the text sent (`sent`, nil when none waits), so a refused banner, or words typed since, stay
--   PanelLayout.scrollNow(scrolled, selected) -> boolean
--     whether a list box scrolls its selected row into view now: only when there is one and it isn't the row it last
--     scrolled to (`scrolled`, nil after its items change), so a refresh never moves a list the staff are scrolling
--   PanelLayout.visit(keys, labels, random, visiting, waiting, words) -> VisitView
--     VISIT from DalbitCeleb's State (VisitRow.state): keys and labels the Panel's VisitKeys and VisitLabels, random
--     RANDOM's key (the action above the list, not in it). The list's keys and items (ON STAGE on an act in, WAITING on
--     one waiting for a table), selected (the first act in, else the first waiting), rowState, heading (the selected
--     act's label while one is in, WAITING while only waits stand, else "") and randomLit (RANDOM's VIP waiting).
--   PanelLayout.states(items) -> string   the rows' states as one key, to tell when a list's items need setting
--   PanelLayout.drones(live, words, on, off) -> Drones   while a show is live STOP asking for off and LIVE in the
--     heading, else START asking for on (on and off: DroneConfig's request values)
--   PanelLayout.bannerLeft(at, now, hold, fade) -> number?   seconds the banner sent at `at` still shows, nil if none
--   PanelLayout.musicSlots(zones, venueZones) -> { MusicSlot }
--     the MUSIC sections and the show venues' CROWD rows in the panel's order: each staff zone (the Panel's MusicZones)
--     with, right after it, the rows of the venues whose music zone it is (venueZones, in Kit.ShowCrowd.Venues' order);
--     then the rows of the venues whose zone has no MUSIC section, after the last one, each marked placed false (its
--     maker warns). A slot names its zone or its venue's index.
-- Types: Scroll, Item, Heading, MusicView, VisitView, Drones, Words, MusicSlot.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelLayout. Mirror of studio/sky/client/PanelLayout.luau in the project
-- folder.
local VisitRow = require("./VisitRow")

local PanelLayout = {}

export type Scroll = { listW: number, left: number, right: number, barW: number }
-- a list box's option (HudTracks' Item): its name, its state, and its key (the track's or act's), which keeps its row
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
-- a MUSIC section (zone) or a venue's CROWD row (venue: its index), and whether the row stands after its own zone
export type MusicSlot = { zone: string?, venue: number?, placed: boolean }
-- the panel's words these states show
export type Words = {
	Paused: string,
	Playing: string,
	OnStage: string,
	Waiting: string,
	Live: string,
	Start: string,
	Stop: string,
}

PanelLayout.Section = table.freeze({
	Time = "Time",
	Rain = "Rain",
	Drones = "Drones",
	Music = "Music",
	Crowd = "Crowd",
	Lights = "Lights",
	Lasers = "Lasers",
	Banner = "Banner",
	Visit = "Visit",
	Teleport = "Teleport",
})

local S = PanelLayout.Section
PanelLayout.ORDER = table.freeze({
	S.Time,
	S.Rain,
	S.Drones,
	S.Music,
	S.Crowd,
	S.Lights,
	-- S.Lasers joins here, right after LIGHTS, once the laser engine reads its force (brief 51 slice 5)
	S.Banner,
	S.Visit,
	S.Teleport,
})

local PAIR = 2 -- actions to a row
-- the part of a row a scroll may leave hidden and still count it in view: absorbs the px rounding of a scroll range
local IN_VIEW_SLACK = 0.01
local STATE_SEPARATOR = "," -- between the rows' states in PanelLayout.states' key

function PanelLayout.contentWidth(width: number, padding: number, ring: number, scrollPad: number): number
	return width - (padding + ring) * 2 - scrollPad
end

function PanelLayout.scroll(contentW: number, padding: number, scrollPad: number, barW: number, clip: number): Scroll
	local space = padding + scrollPad
	local barRight = contentW + (space + barW) / 2 -- the bar's right edge, from the content's left
	local listW = barRight + clip
	return { listW = listW, left = clip, right = listW - barW - clip - contentW, barW = barW }
end

function PanelLayout.pairs(n: number): { { number } }
	local rows: { { number } } = {}
	for i = 1, n, PAIR do
		table.insert(rows, if i + 1 <= n then { i, i + 1 } else { i })
	end
	return rows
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

function PanelLayout.bannerClears(text: string, sent: string?, answer: unknown, taken: string): boolean
	return answer == taken and sent ~= nil and text == sent
end

function PanelLayout.scrollNow(scrolled: number?, selected: number?): boolean
	return selected ~= nil and selected ~= scrolled
end

function PanelLayout.keepInView(index: number, rows: number, total: number, y: number, span: number): number?
	local last = total - rows -- the last first row, less one
	if span <= 0 or last <= 0 or index < 1 or index > total then
		return nil
	end
	local first = 1 + math.clamp(y / span, 0, 1) * last
	if index >= first - IN_VIEW_SLACK and index <= first + rows - 1 + IN_VIEW_SLACK then
		return nil
	end
	local want = if index < first then index else index - rows + 1
	return math.clamp((want - 1) / last, 0, 1) * span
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
			local state = if look == L.Lit then words.OnStage elseif look == L.Waiting then words.Waiting else nil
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
	return { text = words.Start, heading = "", value = on }
end

function PanelLayout.bannerLeft(at: unknown, now: number, hold: number, fade: number): number?
	if type(at) ~= "number" then
		return nil
	end
	local left = at + fade + hold + fade - now
	return if left > 0 then left else nil
end

function PanelLayout.musicSlots(zones: { string }, venueZones: { string }): { MusicSlot }
	local slots: { MusicSlot } = {}
	for _, zone in zones do
		table.insert(slots, { zone = zone, venue = nil, placed = true })
		for i, venueZone in venueZones do
			if venueZone == zone then
				table.insert(slots, { zone = nil, venue = i, placed = true })
			end
		end
	end
	for i, venueZone in venueZones do
		if table.find(zones, venueZone) == nil then
			table.insert(slots, { zone = nil, venue = i, placed = false })
		end
	end
	return slots
end

return table.freeze(PanelLayout)
