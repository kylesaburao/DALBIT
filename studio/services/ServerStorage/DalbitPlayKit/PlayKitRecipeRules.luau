--!strict
-- The PlayKit play recipes' judgements (brief 83 item 5): pure Luau on the plain snapshots a recipe reads from live state
-- (PlayKitRecipeSnap), so the comparisons are tested offline (tests/playkit_recipe_rules.luau). No Roblox API; staged to
-- the client with the other recipe modules (PlayKitNames.ClientModules).
-- A snapshot (ModelSnap) is { found, item?, stage?, settled?, truncated?, why?, plain?, parts } (plain: the model's
-- BaseParts that are not meshes, so a parts version shows many and a meshed model few); a part (PartSnap) is its name,
-- class, size (3 numbers, the part's own axes), half (the half extents along the model pivot's axes), rel (its centre in
-- the pivot's frame), axis (the world-Y component of the part's X, Y and Z axes), tr (Transparency), stages (its
-- StagesAttribute, nil on a plain part), full (FullH), vessel, role (Kit.Food.Models.RoleAttribute: tone, fat, sear ...) and colour (SurfaceAppearance.Color, else Color, 3 numbers
-- 0..1). Axis indexes are 1 = X, 2 = Y, 3 = Z; the pivot's Y is up.
--   PlayKitRecipeRules.line(verdict, name, text) -> string   "<verdict> <name>: <text>" (PlayKitRecipeNames.Verdict)
--   PlayKitRecipeRules.near(a, b, tolerance) -> boolean      |a - b| <= tolerance
--   PlayKitRecipeRules.partNamed(snap, name) -> PartSnap?    the first part of that name that shows (tr below 1)
--   PlayKitRecipeRules.upright(part, axis) -> boolean, number   the part's axis stands along world Y: its world-Y
--                                            component within Tolerance.Upright of 1 (or -1); the value
--   PlayKitRecipeRules.heightShare(part) -> number?          size along X over full (FullH): how full a liquid stands
--   PlayKitRecipeRules.rank(order, stage) -> number?         a stage's place in an item's order (fullest first), nil unknown
--   PlayKitRecipeRules.steppedDown(order, before, after) -> boolean   after is later in the order than before
--   PlayKitRecipeRules.hiddenVisible(snap, showsAt) -> { string }   the parts that carry stages, are not shown at the
--                                            snapshot's stage (showsAt(stages, stage)) and yet have tr below 1
--   PlayKitRecipeRules.extent(snap, axis) -> number?         the shown stage's parts' extent along the pivot's axis
--   PlayKitRecipeRules.shortenedAlong(before, after, axis) -> boolean, string   the extent along `axis` fell by more than
--                                            Tolerance.Size and each other axis's changed by under Tolerance.Ratio of
--                                            its before; the evidence line
--   PlayKitRecipeRules.sizesUnchanged(before, after) -> { string }   the parts (matched by place in the list) whose size
--                                            changed by more than Tolerance.Size, or one line naming the count when the
--                                            two lists differ
--   PlayKitRecipeRules.riding(before, after, liquidName, foamName) -> boolean, string   a liquid and its foam through a
--                                            drop: the shown liquid's bottom stays, its top falls, and the gap from the
--                                            foam's bottom to the top is kept (each within Tolerance.Pos); the evidence line
--   PlayKitRecipeRules.colourChanged(before, after, name) -> boolean, string   the shown part's colour moved by more
--                                            than Tolerance.Size in some channel; the evidence line
--   PlayKitRecipeRules.meshParts(snap) -> number             the parts of class MeshPart
--   PlayKitRecipeRules.byRole(snap, role) -> { PartSnap }    the parts of that role, shown or not
--   PlayKitRecipeRules.snapOf(raw) -> ModelSnap              a client's reply (plain values off the wire) as a ModelSnap,
--                                            each field read by its type, a missing one given its empty value
--   PlayKitRecipeRules.guiOf(raw) -> GuiSnap                 a client's gui reply as { found, drawn }: drawn the surfaces
--                                            that are enabled and show words
--   PlayKitRecipeRules.orderOf(raw) -> OrderSnap             a client's order reply as { sent, answered, taken, why? }: the
--                                            order was fired, the server answered it, and the kitchen took it
--   PlayKitRecipeRules.tableFits(facts) -> boolean           a table the player may sit at for a recipe: it has a grill, a
--                                            seat the player may take (a free one, or the player's own) and no one else seated
--   PlayKitRecipeRules.tableChoice(tables) -> string?        the key of the first fitting table in key order (an order that
--                                            repeats from run to run), nil when none fits
--   PlayKitRecipeRules.nearestIndex(distances) -> number?    the place of the smallest distance (the first on a tie), nil when none
--   PlayKitRecipeRules.layShare(distance, limit) -> number   the share of the way from the seat to the grill an entry lies at:
--                                            the middle (Names.Lay.Middle), or less when the middle is past `limit` of the seat
--   PlayKitRecipeRules.reachNote(distance, reach, seated) -> string   the evidence a refused pick adds: how far the root is
--                                            from the entry against the game's reach, and whether the player is seated
--   PlayKitRecipeRules.spotOrder(facts, takes) -> { SpotFact }   the spots a held item may be placed on, as the hand's own
--                                            put back picks (HandStand.putBack: Spots.nearest): those of a kind in `takes`
--                                            (kind -> true, from Spots.accepts) with room above 0, the nearest first, a tie to
--                                            the lower id
--   PlayKitRecipeRules.spotTally(facts, takes, refused) -> string   what a put back found, a kind at a time in name order:
--                                            "Drink 4 full, Stand none, Ledge 2 refused: Reach" (refused: spot id -> the
--                                            game's reason for the spots tried)
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_recipe_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitRecipeRules. Mirror of
-- studio/services/ServerStorage/DalbitPlayKit/PlayKitRecipeRules.luau.

local Names = require("./PlayKitRecipeNames")

export type PartSnap = {
	name: string,
	class: string,
	size: { number },
	half: { number },
	rel: { number },
	axis: { number },
	tr: number,
	stages: string?,
	full: number?,
	vessel: boolean,
	role: string?,
	colour: { number }?,
}
export type ModelSnap = {
	found: boolean,
	item: string?,
	stage: string?,
	settled: boolean?,
	truncated: boolean?,
	why: string?,
	plain: number?,
	parts: { PartSnap },
}

export type GuiSnap = { found: boolean, drawn: number }

export type OrderSnap = { sent: boolean, answered: boolean, taken: boolean, why: string? }

-- what a recipe knows of a table: its grill key, whether a grill Part carries that key, how many others sit at it (a player
-- or an NPC; the recipe's own player not counted) and how many of its seats the recipe's player may take
export type TableFacts = { key: string, grill: boolean, others: number, free: number }

-- a spot of the table as a put back sees it: its id and kind, how far it lies from the player, and the room left on it
-- (capacity less what stands there)
export type SpotFact = { id: string, kind: string, away: number, room: number }

-- the axis indexes
local AXIS_X, AXIS_Y = 1, 2
-- the class name of a mesh
local MESH_PART = "MeshPart"
-- a fully hidden part's transparency
local HIDDEN = 1

local PlayKitRecipeRules = {}

function PlayKitRecipeRules.line(verdict: string, name: string, text: string): string
	return verdict .. " " .. name .. ": " .. text
end

function PlayKitRecipeRules.near(a: number, b: number, tolerance: number): boolean
	return math.abs(a - b) <= tolerance
end

function PlayKitRecipeRules.partNamed(snap: ModelSnap, name: string): PartSnap?
	for _, part in snap.parts do
		if part.name == name and part.tr < HIDDEN then
			return part
		end
	end
	return nil
end

function PlayKitRecipeRules.upright(part: PartSnap, axis: number): (boolean, number)
	local value = part.axis[axis]
	return math.abs(math.abs(value) - 1) <= Names.Tolerance.Upright, value
end

function PlayKitRecipeRules.heightShare(part: PartSnap): number?
	local full = part.full
	if full == nil or full <= 0 then
		return nil
	end
	return part.size[AXIS_X] / full
end

function PlayKitRecipeRules.rank(order: { string }, stage: string?): number?
	if stage == nil then
		return nil
	end
	return table.find(order, stage)
end

function PlayKitRecipeRules.steppedDown(order: { string }, before: string?, after: string?): boolean
	local a, b = PlayKitRecipeRules.rank(order, before), PlayKitRecipeRules.rank(order, after)
	return a ~= nil and b ~= nil and b > a
end

function PlayKitRecipeRules.hiddenVisible(snap: ModelSnap, showsAt: (string, string) -> boolean): { string }
	local out = {}
	local stage = snap.stage
	if stage == nil then
		return out
	end
	for _, part in snap.parts do
		local stages = part.stages
		if stages ~= nil and not showsAt(stages, stage) and part.tr < HIDDEN then
			table.insert(out, part.name .. " tr " .. tostring(part.tr))
		end
	end
	return out
end

function PlayKitRecipeRules.extent(snap: ModelSnap, axis: number): number?
	local lo, hi = math.huge, -math.huge
	for _, part in snap.parts do
		if part.tr < HIDDEN then
			lo = math.min(lo, part.rel[axis] - part.half[axis])
			hi = math.max(hi, part.rel[axis] + part.half[axis])
		end
	end
	if lo > hi then
		return nil
	end
	return hi - lo
end

function PlayKitRecipeRules.shortenedAlong(before: ModelSnap, after: ModelSnap, axis: number): (boolean, string)
	local tol = Names.Tolerance
	local ok, notes = true, {}
	for i = 1, 3 do
		local b, a = PlayKitRecipeRules.extent(before, i), PlayKitRecipeRules.extent(after, i)
		if b == nil or a == nil then
			return false, "no shown parts to measure"
		end
		table.insert(notes, string.format("axis%d %.3f>%.3f", i, b, a))
		if i == axis then
			ok = ok and (b - a) > tol.Size
		else
			ok = ok and math.abs(a - b) <= tol.Ratio * b
		end
	end
	return ok, table.concat(notes, " ")
end

function PlayKitRecipeRules.sizesUnchanged(before: ModelSnap, after: ModelSnap): { string }
	local out = {}
	if #before.parts ~= #after.parts then
		table.insert(out, string.format("part count %d>%d", #before.parts, #after.parts))
		return out
	end
	for i, b in before.parts do
		local a = after.parts[i]
		for axis = 1, 3 do
			if math.abs(a.size[axis] - b.size[axis]) > Names.Tolerance.Size then
				table.insert(out, string.format("%s axis%d %.3f>%.3f", b.name, axis, b.size[axis], a.size[axis]))
				break
			end
		end
	end
	return out
end

function PlayKitRecipeRules.riding(
	before: ModelSnap,
	after: ModelSnap,
	liquidName: string,
	foamName: string
): (boolean, string)
	local tol = Names.Tolerance.Pos
	local l0, l1 = PlayKitRecipeRules.partNamed(before, liquidName), PlayKitRecipeRules.partNamed(after, liquidName)
	if l0 == nil or l1 == nil then
		return false, "no shown " .. liquidName
	end
	local bottom0, bottom1 = l0.rel[AXIS_Y] - l0.half[AXIS_Y], l1.rel[AXIS_Y] - l1.half[AXIS_Y]
	local top0, top1 = l0.rel[AXIS_Y] + l0.half[AXIS_Y], l1.rel[AXIS_Y] + l1.half[AXIS_Y]
	local note = string.format("bottom %.3f>%.3f top %.3f>%.3f", bottom0, bottom1, top0, top1)
	local ok = PlayKitRecipeRules.near(bottom0, bottom1, tol) and top1 < top0 - tol
	local f0, f1 = PlayKitRecipeRules.partNamed(before, foamName), PlayKitRecipeRules.partNamed(after, foamName)
	if f0 ~= nil and f1 ~= nil then
		local gap0, gap1 = f0.rel[AXIS_Y] - f0.half[AXIS_Y] - top0, f1.rel[AXIS_Y] - f1.half[AXIS_Y] - top1
		note ..= string.format(" foamGap %.3f>%.3f", gap0, gap1)
		ok = ok and PlayKitRecipeRules.near(gap0, gap1, tol)
	elseif f0 ~= nil or f1 ~= nil then
		note ..= " foam shown in one of the two"
		ok = false
	end
	return ok, note
end

function PlayKitRecipeRules.colourChanged(before: ModelSnap, after: ModelSnap, name: string): (boolean, string)
	local a, b = PlayKitRecipeRules.partNamed(before, name), PlayKitRecipeRules.partNamed(after, name)
	if a == nil or b == nil or a.colour == nil or b.colour == nil then
		return false, "no shown " .. name .. " with a colour"
	end
	local moved = false
	for i = 1, 3 do
		if math.abs(a.colour[i] - b.colour[i]) > Names.Tolerance.Size then
			moved = true
		end
	end
	return moved,
		string.format(
			"%s colour %.2f,%.2f,%.2f>%.2f,%.2f,%.2f",
			name,
			a.colour[1],
			a.colour[2],
			a.colour[3],
			b.colour[1],
			b.colour[2],
			b.colour[3]
		)
end

function PlayKitRecipeRules.meshParts(snap: ModelSnap): number
	local n = 0
	for _, part in snap.parts do
		if part.class == MESH_PART then
			n += 1
		end
	end
	return n
end

local function text(value: any): string?
	return if type(value) == "string" then value else nil
end

local function number(value: any): number
	return if type(value) == "number" then value else 0
end

local function numbers(value: any, count: number): { number }
	local out = {}
	for i = 1, count do
		table.insert(out, if type(value) == "table" then number(value[i]) else 0)
	end
	return out
end

local function partOf(raw: { [string]: any }): PartSnap
	return {
		name = text(raw.name) or "",
		class = text(raw.class) or "",
		size = numbers(raw.size, 3),
		half = numbers(raw.half, 3),
		rel = numbers(raw.rel, 3),
		axis = numbers(raw.axis, 3),
		tr = number(raw.tr),
		stages = text(raw.stages),
		full = if type(raw.full) == "number" then raw.full else nil,
		vessel = raw.vessel == true,
		role = text(raw.role),
		colour = if type(raw.colour) == "table" then numbers(raw.colour, 3) else nil,
	}
end

function PlayKitRecipeRules.snapOf(raw: { [string]: any }): ModelSnap
	local parts = {}
	if type(raw.parts) == "table" then
		for _, p in raw.parts do
			if type(p) == "table" then
				table.insert(parts, partOf(p))
			end
		end
	end
	return {
		found = raw.found == true,
		item = text(raw.item),
		stage = text(raw.stage),
		settled = if type(raw.settled) == "boolean" then raw.settled else nil,
		truncated = if raw.truncated == true then true else nil,
		why = text(raw.why),
		plain = if type(raw.plain) == "number" then raw.plain else nil,
		parts = parts,
	}
end

function PlayKitRecipeRules.guiOf(raw: { [string]: any }): GuiSnap
	local drawn = 0
	if type(raw.surfaces) == "table" then
		for _, surface in raw.surfaces do
			if type(surface) == "table" and surface.enabled == true and number(surface.texts) > 0 then
				drawn += 1
			end
		end
	end
	return { found = raw.found == true, drawn = drawn }
end

function PlayKitRecipeRules.orderOf(raw: { [string]: any }): OrderSnap
	return {
		sent = raw.sent == true,
		answered = raw.answered == true,
		taken = raw.taken == true,
		why = text(raw.why),
	}
end

function PlayKitRecipeRules.tableFits(facts: TableFacts): boolean
	return facts.grill and facts.others == 0 and facts.free > 0
end

function PlayKitRecipeRules.tableChoice(tables: { TableFacts }): string?
	local best: string? = nil
	for _, facts in tables do
		if PlayKitRecipeRules.tableFits(facts) and (best == nil or facts.key < best) then
			best = facts.key
		end
	end
	return best
end

function PlayKitRecipeRules.nearestIndex(distances: { number }): number?
	local best: number? = nil
	for i, d in distances do
		if best == nil or d < distances[best] then
			best = i
		end
	end
	return best
end

function PlayKitRecipeRules.layShare(distance: number, limit: number): number
	if distance <= 0 then
		return 0
	end
	return math.min(Names.Lay.Middle, limit / distance)
end

function PlayKitRecipeRules.reachNote(distance: number?, reach: number, seated: boolean): string
	local where = if distance == nil then "an unknown distance" else string.format("%.1f studs", distance)
	return string.format(
		"the root is %s from the entry, the game's reach is %.1f, the player is %s",
		where,
		reach,
		if seated then "seated" else "not seated"
	)
end

function PlayKitRecipeRules.spotOrder(facts: { SpotFact }, takes: { [string]: boolean }): { SpotFact }
	local out: { SpotFact } = {}
	for _, fact in facts do
		if takes[fact.kind] == true and fact.room > 0 then
			table.insert(out, fact)
		end
	end
	table.sort(out, function(a, b)
		if a.away ~= b.away then
			return a.away < b.away
		end
		return a.id < b.id
	end)
	return out
end

function PlayKitRecipeRules.spotTally(
	facts: { SpotFact },
	takes: { [string]: boolean },
	refused: { [string]: string }
): string
	local kinds: { string } = {}
	for kind in takes do
		table.insert(kinds, kind)
	end
	table.sort(kinds)
	local parts: { string } = {}
	for _, kind in kinds do
		local total, full, tried, why = 0, 0, 0, nil
		local ids: { string } = {}
		for _, fact in facts do
			if fact.kind == kind then
				total += 1
				if fact.room <= 0 then
					full += 1
				end
				if refused[fact.id] ~= nil then
					tried += 1
					table.insert(ids, fact.id)
				end
			end
		end
		table.sort(ids)
		if #ids > 0 then
			why = refused[ids[1]]
		end
		local seen: { string } = {}
		if tried > 0 then
			table.insert(seen, tried .. " refused: " .. tostring(why))
		end
		if full > 0 then
			table.insert(seen, full .. " full")
		end
		if total == 0 then
			table.insert(seen, "none")
		elseif #seen == 0 then
			table.insert(seen, total .. " untried")
		end
		table.insert(parts, kind .. " " .. table.concat(seen, ", "))
	end
	return if #parts > 0 then table.concat(parts, ", ") else "no spot kind takes the held item"
end

function PlayKitRecipeRules.byRole(snap: ModelSnap, role: string): { PartSnap }
	local out = {}
	for _, part in snap.parts do
		if part.role == role then
			table.insert(out, part)
		end
	end
	return out
end

return table.freeze(PlayKitRecipeRules)
