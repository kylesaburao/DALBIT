--!strict
-- A hotbar slot's ring (brief 37 answers 35, 38, 39, 44, 92): pure Luau on plain values and Kit.Food.Tools.Hotbar's
-- (`V`, passed in), so the offline test (studio/services/ReplicatedStorage/DalbitFood/tests/hotbar_ring.luau) checks
-- it. The slot's place in the bar is HotbarRules'.
--
-- The ring runs round the slot's rounded square (V.Slot square, V.Corner corners) and is split into one segment per
-- bite or sip the item had, V.SegmentGap px apart along the ring, with a gap centred at twelve o'clock (one segment is
-- the whole ring, no gap). Segments run clockwise from twelve o'clock and the eaten ones are the first, so the ring
-- empties clockwise from twelve as the away ring sweeps (AwayRing). Each is a strength (a transparency):
--   food or drink, equipped: the bites left lit (V.LitTransparency), the eaten V.EatenTransparency (answers 35, 38);
--   food or drink, at rest: the bites left at V.RestTransparency, the eaten V.EatenTransparency;
--   an empty glass or cup (a vessel with no sips left): every segment V.EatenTransparency, equipped or not, the model
--     at V.EmptyScale of full strength and V.EmptyText under it (answer 39);
--   gear: no bite segments, one whole ring lit when equipped and at rest otherwise, in the DANCE tone for glowsticks,
--     the WORK tone for a role kit's work tool (ToolNames.GEAR.Work) and the plain tone for the rest (answer 44).
-- Nothing marks a bite in progress: a segment drops when the server's bite lands and `left` falls (answer 92).
--   HotbarRing.TONE                                  the ring's tones: Plain (the LED white), Dance (V.DanceRing) or
--                                                    Work (the colour HotbarSlot's caller passes in, Kit.Food.Hand's
--                                                    GlowColor)
--   HotbarRing.perimeter(size, corner) -> number     px round a size-px square with corner-px rounded corners
--   HotbarRing.arcs(V, n) -> { Arc }                 n segments' spans along the ring, px from twelve o'clock
--   HotbarRing.ring(V, item, equipped, moment?) -> Ring   the slot's ring for `item` (Item's type). A bite's moment
--                                                    (brief 74 item 15; HotbarMoment gives its level) shows on a food or
--                                                    drink ring: a Flash lifts every segment, the eaten ones too, level of
--                                                    the way to V.LitTransparency; a Pulse dips each remaining segment
--                                                    level of the way to V.RestTransparency. Gear ignores it; nil is no moment
-- The caller maps a tool to an Item from its kind (ToolNames) and its bites; `bites` counts at least one segment.
-- ModuleScript at ReplicatedStorage.DalbitFood.HotbarRing. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HotbarRing.luau in the project folder.
local HotbarRing = {}

-- a bite's moment: its kind (Flash for a PERFECT bite or a NEW WRAP, Pulse for any other) and its level, 0 (over) to 1
export type MomentKind = "Flash" | "Pulse"
export type Moment = { kind: MomentKind, level: number }

HotbarRing.TONE = table.freeze({ Plain = "Plain", Dance = "Dance", Work = "Work" })
HotbarRing.MOMENT = table.freeze({ Flash = "Flash" :: MomentKind, Pulse = "Pulse" :: MomentKind })

-- Kit.Food.Tools.Hotbar's values read here
export type Config = {
	Slot: number,
	Corner: number,
	SegmentGap: number,
	LitTransparency: number,
	RestTransparency: number,
	EatenTransparency: number,
	EmptyScale: number,
	EmptyText: string,
}

export type Item = {
	bites: number, -- the bites or sips the item had (Kit.Food.Eat.Bites, answer 74's sips); 0 for gear
	left: number, -- the bites or sips left
	vessel: boolean, -- a glass or cup: empty, it stays in the bar
	gear: boolean, -- not food or drink (glowsticks and other gear): no bite segments
	dance: boolean, -- glowsticks: the DANCE tone
	work: boolean, -- a role kit's work tool: the WORK tone
}

export type Arc = { start: number, length: number } -- px along the ring, clockwise from twelve o'clock

export type Segment = {
	start: number,
	length: number,
	eaten: boolean,
	transparency: number,
}

export type Ring = {
	tone: string, -- a HotbarRing.TONE
	perimeter: number, -- px round the ring
	segments: { Segment },
	model: number, -- the model's strength, a share of full
	emptyText: string?, -- the word under an empty vessel's model, nil otherwise
}

function HotbarRing.perimeter(size: number, corner: number): number
	local r = math.clamp(corner, 0, size / 2)
	return 4 * (size - 2 * r) + 2 * math.pi * r
end

function HotbarRing.arcs(V: Config, n: number): { Arc }
	local around = HotbarRing.perimeter(V.Slot, V.Corner)
	if n <= 1 then
		return { { start = 0, length = around } }
	end
	local pitch = around / n
	local out: { Arc } = {}
	for i = 1, n do
		out[i] = { start = (i - 1) * pitch + V.SegmentGap / 2, length = pitch - V.SegmentGap }
	end
	return out
end

local function gearRing(V: Config, item: Item, equipped: boolean): Ring
	local around = HotbarRing.perimeter(V.Slot, V.Corner)
	return {
		tone = if item.dance
			then HotbarRing.TONE.Dance
			elseif item.work then HotbarRing.TONE.Work
			else HotbarRing.TONE.Plain,
		perimeter = around,
		segments = {
			{
				start = 0,
				length = around,
				eaten = false,
				transparency = if equipped then V.LitTransparency else V.RestTransparency,
			},
		},
		model = 1,
		emptyText = nil,
	}
end

local function blend(from: number, to: number, level: number): number
	local share = math.clamp(level, 0, 1)
	return from * (1 - share) + to * share
end

-- a segment's strength with the moment on it: a flash lifts any segment, a pulse dips a remaining one
local function moved(V: Config, base: number, eaten: boolean, moment: Moment?): number
	if moment == nil then
		return base
	end
	if moment.kind == HotbarRing.MOMENT.Flash then
		return blend(base, V.LitTransparency, moment.level)
	end
	return if eaten then base else blend(base, V.RestTransparency, moment.level)
end

function HotbarRing.ring(V: Config, item: Item, equipped: boolean, moment: Moment?): Ring
	if item.gear then
		return gearRing(V, item, equipped)
	end
	local n = math.max(1, math.floor(item.bites))
	local left = math.clamp(math.floor(item.left), 0, n)
	local isEmpty = item.vessel and left == 0
	local eaten = n - left
	local full = if equipped then V.LitTransparency else V.RestTransparency
	local segments: { Segment } = {}
	for i, arc in HotbarRing.arcs(V, n) do
		local gone = i <= eaten
		segments[i] = {
			start = arc.start,
			length = arc.length,
			eaten = gone,
			transparency = moved(V, if gone then V.EatenTransparency else full, gone, moment),
		}
	end
	return {
		tone = HotbarRing.TONE.Plain,
		perimeter = HotbarRing.perimeter(V.Slot, V.Corner),
		segments = segments,
		model = if isEmpty then V.EmptyScale else 1,
		emptyText = if isEmpty then V.EmptyText else nil,
	}
end

return table.freeze(HotbarRing)
