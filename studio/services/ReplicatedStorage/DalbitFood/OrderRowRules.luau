--!strict
-- The order row's pure rules (brief 71; docs/detail-notes/71/order-row-design.md sections 5 and 7). A row of item icons,
-- each in a progress ring, floats over every ordering tablet. The server publishes each tablet's entries as one JSON
-- string attribute on the tablet Model (ATTR.Row); the client decodes it, merges it into icons (row) and draws each
-- icon's ring from fraction and alpha. Pure Luau: no Roblox services, no requires; times and the look's numbers are
-- passed in (Config, from Kit.Food.OrderRow), so the offline test drives it.
--
-- Entry (one ticket's one item), the array in row order, oldest ticket first:
--   id      "<ticket>:<item>", stable for the entry's life
--   item    the MenuData item key
--   count   how many of the item the ticket holds
--   phase   PHASE.Waiting | Cooking | Carrying | Landed
--   start   when the phase began, in workspace:GetServerTimeNow() terms
--   length  the phase's seconds as estimated by the server (0 when it has none)
--   done    Cooking only: the kitchen has plated it, the ring stands full until the pickup
--
-- Icon (what one item shows, merged across the table's tickets): the item, its count over every open ticket, and the
-- phase, start, length and done of the OLDEST open ticket holding it. `flash` is the start of a ticket of the item that
-- just landed, while others are still open, so the icon flashes and its ring moves on to the next ticket.
--
-- API
--   OrderRowRules.ATTR, FIELD, PHASE         frozen name tables
--   OrderRowRules.encode(entries) -> string  the attribute's value
--   OrderRowRules.decode(raw) -> ({ Entry }?, string?)   the entries, or nil and why; a bad entry is dropped, and the
--                                            reason says how many
--   OrderRowRules.row(entries, cap) -> Row   the first cap icons in order, and the count folded into +N
--   OrderRowRules.fraction(icon, now, cfg) -> number     the ring's fill, 0 to 1
--   OrderRowRules.alpha(icon, now, cfg) -> number        the icon's opacity, 1 until a landed icon fades
--   OrderRowRules.gone(icon, now, cfg) -> boolean        a landed icon past its fade
--   OrderRowRules.fillHalves(f) -> Halves                the two half rings' gradient rotations for a ring filling
--                                                        clockwise from twelve o'clock
--   OrderRowRules.viewYaw(reduce, rest, turned) -> number  the models' yaw: `rest` while reduce motion is on, else `turned`
--   row merges by item (Q5): the icon's ring is the oldest open ticket's; landed tickets beside open ones set `flash`;
--   an item with only landed tickets shows the last to land. fraction is 1 for a plated Cooking icon (done).

local OrderRowRules = {}

export type Phase = "Waiting" | "Cooking" | "Carrying" | "Landed"

OrderRowRules.ATTR = table.freeze({ Row = "OrderRow" })
OrderRowRules.FIELD = table.freeze({
	Id = "id",
	Item = "item",
	Count = "count",
	Phase = "phase",
	Start = "start",
	Length = "length",
	Done = "done",
})
OrderRowRules.PHASE = table.freeze({
	Waiting = "Waiting" :: Phase,
	Cooking = "Cooking" :: Phase,
	Carrying = "Carrying" :: Phase,
	Landed = "Landed" :: Phase,
})

export type Entry = {
	id: string,
	item: string,
	count: number,
	phase: Phase,
	start: number,
	length: number,
	done: boolean,
}
export type Icon = {
	item: string,
	count: number,
	phase: Phase,
	start: number,
	length: number,
	done: boolean,
	flash: number?,
}
export type Row = { shown: { Icon }, more: number }
-- the Kit.Food.OrderRow numbers the rules read
export type Config = { Hold: number, LandedFlash: number, FadeSeconds: number, MaxIcons: number }
-- AwayRing.Halves' shape: the two UIGradient rotations in degrees
export type Halves = { right: number, left: number }

local F, P = OrderRowRules.FIELD, OrderRowRules.PHASE

local PHASES: { [string]: boolean } = { [P.Waiting] = true, [P.Cooking] = true, [P.Carrying] = true, [P.Landed] = true }

-- JSON of one flat record: strings, numbers and booleans only (the shape's whole vocabulary)
local ESCAPES: { [string]: string } = { ['"'] = '\\"', ["\\"] = "\\\\" }
local UNESCAPES: { [string]: string } = { ['"'] = '"', ["\\"] = "\\" }

local function quote(s: string): string
	return '"' .. (s:gsub('["\\]', ESCAPES)) .. '"'
end

local function encodeEntry(e: Entry): string
	return table.concat({
		"{",
		quote(F.Id),
		":",
		quote(e.id),
		",",
		quote(F.Item),
		":",
		quote(e.item),
		",",
		quote(F.Count),
		":",
		string.format("%.17g", e.count),
		",",
		quote(F.Phase),
		":",
		quote(e.phase),
		",",
		quote(F.Start),
		":",
		string.format("%.17g", e.start),
		",",
		quote(F.Length),
		":",
		string.format("%.17g", e.length),
		",",
		quote(F.Done),
		":",
		if e.done then "true" else "false",
		"}",
	})
end

function OrderRowRules.encode(entries: { Entry }): string
	local parts = table.create(#entries)
	for i, e in entries do
		parts[i] = encodeEntry(e)
	end
	return "[" .. table.concat(parts, ",") .. "]"
end

type Value = string | number | boolean
type Record = { [string]: Value }

-- a string starting at `from` (its opening quote): the text and the index after the closing quote, or nil
local function readString(raw: string, from: number): (string?, number)
	if raw:sub(from, from) ~= '"' then
		return nil, from
	end
	local out, j = {}, from + 1
	while j <= #raw do
		local c = raw:sub(j, j)
		if c == "\\" then
			table.insert(out, UNESCAPES[raw:sub(j + 1, j + 1)] or "")
			j += 2
		elseif c == '"' then
			return table.concat(out), j + 1
		else
			table.insert(out, c)
			j += 1
		end
	end
	return nil, from
end

-- one value starting at `at`: a string, a boolean or a number, and the index after it, or nil
local function readValue(raw: string, at: number): (Value?, number)
	local s, afterS = readString(raw, at)
	if s ~= nil then
		return s, afterS
	elseif raw:sub(at, at + 3) == "true" then
		return true, at + 4
	elseif raw:sub(at, at + 4) == "false" then
		return false, at + 5
	end
	local num, afterN = raw:match("^(-?[%d.eE+-]+)()", at)
	if num == nil then
		return nil, at
	end
	return tonumber(num), afterN :: number
end

-- one record starting at `at` (a "{"): its fields and the index after its "}", or nil and where it went wrong
local function parseRecord(raw: string, at: number): (Record?, number)
	local rec: Record = {}
	local i = at + 1
	while true do
		local name, afterName = readString(raw, i)
		if name == nil or raw:sub(afterName, afterName) ~= ":" then
			return nil, i
		end
		local value, afterValue = readValue(raw, afterName + 1)
		if value == nil then
			return nil, afterName + 1
		end
		rec[name] = value
		local sep = raw:sub(afterValue, afterValue)
		i = afterValue + 1
		if sep == "}" then
			return rec, i
		elseif sep ~= "," then
			return nil, afterValue
		end
	end
end

local function toEntry(rec: Record): Entry?
	local id, item, count = rec[F.Id], rec[F.Item], rec[F.Count]
	local phase, start, length, done = rec[F.Phase], rec[F.Start], rec[F.Length], rec[F.Done]
	if type(id) ~= "string" or type(item) ~= "string" or type(count) ~= "number" then
		return nil
	end
	if type(phase) ~= "string" or PHASES[phase] ~= true then
		return nil
	end
	if type(start) ~= "number" or type(length) ~= "number" or type(done) ~= "boolean" then
		return nil
	end
	return { id = id, item = item, count = count, phase = phase :: Phase, start = start, length = length, done = done }
end

function OrderRowRules.decode(raw: string): ({ Entry }?, string?)
	if raw:sub(1, 1) ~= "[" then
		return nil, "not an array"
	end
	local entries: { Entry } = {}
	local dropped = 0
	local i = 2
	if raw:sub(i, i) == "]" then
		return entries, nil
	end
	while true do
		if raw:sub(i, i) ~= "{" then
			return nil, "malformed at " .. i
		end
		local rec, nextAt = parseRecord(raw, i)
		if rec == nil then
			return nil, "malformed at " .. nextAt
		end
		local entry = toEntry(rec)
		if entry ~= nil then
			table.insert(entries, entry)
		else
			dropped += 1
		end
		local sep = raw:sub(nextAt, nextAt)
		i = nextAt + 1
		if sep == "]" then
			break
		elseif sep ~= "," then
			return nil, "malformed at " .. nextAt
		end
	end
	return entries, if dropped > 0 then dropped .. " bad entries dropped" else nil
end

-- One item's icon from its entries (oldest ticket first): the oldest open (not Landed) entry stands for the ring and
-- the open entries' counts add up; `flash` is the latest landed entry's start while some are still open. An item with
-- only landed entries shows the last to land, with their total.
local function iconOf(item: string, group: { Entry }): Icon
	local rep: Entry? = nil
	local lastLanded: Entry? = nil
	local openCount, landedCount = 0, 0
	for _, e in group do
		if e.phase == P.Landed then
			landedCount += e.count
			if lastLanded == nil or e.start > lastLanded.start then
				lastLanded = e
			end
		else
			openCount += e.count
			rep = rep or e
		end
	end
	if rep ~= nil then
		return {
			item = item,
			count = openCount,
			phase = rep.phase,
			start = rep.start,
			length = rep.length,
			done = rep.done,
			flash = if lastLanded ~= nil then lastLanded.start else nil,
		}
	end
	local last = lastLanded :: Entry
	return {
		item = item,
		count = landedCount,
		phase = last.phase,
		start = last.start,
		length = last.length,
		done = last.done,
	}
end

function OrderRowRules.row(entries: { Entry }, cap: number): Row
	local order: { string } = {}
	local groups: { [string]: { Entry } } = {}
	for _, e in entries do
		local group = groups[e.item]
		if group == nil then
			group = {}
			groups[e.item] = group
			table.insert(order, e.item)
		end
		table.insert(group :: { Entry }, e)
	end
	local limit = math.max(0, cap)
	local shown: { Icon } = {}
	for i = 1, math.min(limit, #order) do
		shown[i] = iconOf(order[i], groups[order[i]])
	end
	return { shown = shown, more = #order - #shown }
end

local function landedAge(icon: Icon, now: number): number
	return math.max(0, now - icon.start)
end

-- the ring's fill: Waiting empty; a Cooking icon the kitchen has plated, and a Landed one, full; else the share of
-- the estimate gone, held at cfg.Hold when it overruns (or has no length) until the real event
function OrderRowRules.fraction(icon: Icon, now: number, cfg: Config): number
	if icon.phase == P.Waiting then
		return 0
	elseif icon.phase == P.Landed or (icon.phase == P.Cooking and icon.done) then
		return 1
	elseif icon.length <= 0 then
		return cfg.Hold
	end
	return math.min(cfg.Hold, math.max(0, now - icon.start) / icon.length)
end

-- 1 until a Landed icon's flash has run, then linear to 0 over cfg.FadeSeconds
function OrderRowRules.alpha(icon: Icon, now: number, cfg: Config): number
	if icon.phase ~= P.Landed then
		return 1
	end
	local past = landedAge(icon, now) - cfg.LandedFlash
	if past <= 0 then
		return 1
	elseif cfg.FadeSeconds <= 0 then
		return 0
	end
	return math.max(0, 1 - past / cfg.FadeSeconds)
end

function OrderRowRules.gone(icon: Icon, now: number, cfg: Config): boolean
	return icon.phase == P.Landed and landedAge(icon, now) >= cfg.LandedFlash + cfg.FadeSeconds
end

local FULL, HALF = 360, 180 -- degrees round, and in a half ring

-- A gradient's rotation r shows the points p with p . (cos r, sin r) > 0 (AwayRing's header): the right half fills
-- clockwise from twelve to six as r runs 180 to 360, then the left half from six up to twelve as r runs 0 to 180.
function OrderRowRules.fillHalves(f: number): Halves
	local fill = math.clamp(f, 0, 1)
	return { right = HALF + FULL * math.min(fill, 0.5), left = FULL * math.max(fill - 0.5, 0) }
end

function OrderRowRules.viewYaw(reduce: boolean, rest: number, turned: number): number
	return if reduce then rest else turned
end

return table.freeze(OrderRowRules)
