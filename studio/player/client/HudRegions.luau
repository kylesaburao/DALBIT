--!strict
-- HudRegions: the one owner of the HUD's screen space (docs/ops/rules.md "Code quality", "screen space has one owner";
-- brief 61 item 174, docs/reviews/61-state-audit.md findings 2, 3 and 9). Every HUD element claims a place in one named
-- region; HudRegions.solve returns each shown element's box, or nil where it hides. Pure Luau on plain numbers, no
-- Roblox API: the glue passes the screen, the claims and Kit.Display's spacing. Tested by
-- studio/player/tests/hud_regions.luau over the screen-size matrix (studio/player/tests/screen_matrix.luau).
-- Every box is screen px from the screen's top left (a ScreenGui with IgnoreGuiInset on and ScreenInsets None).
--
-- The area. Every placed element stays inside the screen's safe area (screen.safe: the device's insets and the topbar's
-- inset on top) less Kit.Display.ScreenMargin at the HUD scale on each side. An element Roblox places (the jump button,
-- the thumbstick, the chat window) or its own pure layout places (the rail by EdgeSlot, the DJ panel by MixPanelLayout,
-- the MOON panel by MoonLayout) is pinned: its claim carries that box (`at`), which never moves. The rail's right edge
-- stands at EdgeSlot.margin: flush to the safe inset at the right where the inset is larger than ScreenMargin at the HUD
-- scale, else ScreenMargin in from the screen's edge, so on a notch phone it has no ScreenMargin inside the safe area.
-- The regions. Each region is an anchor in that area and a slide away from it (HudRegions.Spec):
--   Panel      top right, sliding left       an open edge panel (MENU, MOON, DANCE, settings, emote, STAFF, DESK, DJ)
--   Rail       right middle, sliding up         the right-edge disc column (EdgeSlot's box of the present discs)
--   TopStack   top centre, sliding down         the top status pills and passing messages
--   LeftStack  top left, sliding down           the chat window (pinned) and the cards under it
--   Action     bottom centre, up and sideways   the emergency action pill (item 173.1); it alone may cover a Panel
--   Hotbar     bottom centre, up and sideways   the tools' hotbar
--   Touch      bottom right, sliding left       Roblox's jump button and thumbstick (pinned), the RUN disc; on touch only
--   Band       top centre, down (warnings may also slide sideways)         the MOON toast and the staff banner
--   Corner     bottom left, sliding up          the shift pill (item 173.2) and the tipsy indicator
-- and the gap (a Kit.Display spacing name) of the region, at the HUD scale and never under TargetSpacing device px (ui-loop
-- metric 6): two placed boxes keep the larger of their regions' gaps, a placed box beside a pinned one its own region's,
-- and two pinned boxes only stay apart (their owners space them).
-- The one rule. Claims are placed highest priority first (ties by name). Each takes the nearest place to its anchor
-- (along its region's slide, and for the pill and the hotbar sideways too: the least move in all) that is inside the
-- area and keeps its region's gap from every element already placed; it
-- also keeps clear of the places the lower claims of other regions would take at their own anchors, as many of them as
-- it can: highest priority first, each kept while a place clear of it and of those kept before remains. So a higher element occludes a lower one,
-- which then slides further along its own region or, with no place left, hides; and a higher element leaves a lower one
-- its place where room allows (an open panel stands beside the rail on a wide screen, and on a phone, too wide for that,
-- takes the rail's room and the rail hides). A pinned claim keeps its box, or hides when a higher element holds it; its
-- owner spaces it from the other pinned boxes, so between two pinned boxes only an intersection counts.
-- Touch claims take part only on a touch screen. A claim with `keep` holds its place while hidden (`visible` false): it
-- is placed and cleared like a shown one but returns nil, so the elements round it never move when it comes and goes.
-- The one overlay (item 180.1): a region may name one region it covers (HudRegions.Spec's `covers`), and boxes of the
-- two never count against each other; only the emergency pill's Action region does, over a Panel, so it stays on top of
-- an open panel. Every other pair of shown boxes never overlaps. A shown claim with `hides` hides every claim in those
-- regions, whether or not they would fit (item 180.2: the open DJ panel hides the hotbar, the top stack, the corner and
-- the left cards, item 155.2). The solve also names each pinned claim it hid, so the glue hides it or, for a Roblox
-- control (the jump button, the thumbstick), disables it until it shows again (item 180.4). On a phone (screen.phone)
-- every shown Panel claim keeps only its own disc on the rail (its `disc`, a Rail claim's name): every other Rail claim
-- hides, whatever the panel (item 186.1; the glue stands the kept disc alone by EdgeSlot.alone).
--   HudRegions.Region                       the regions' names (above)
--   HudRegions.Align, HudRegions.Slide      the anchors' names (Start, Centre, End) and the slides' (Left, Right, Up, Down)
--   HudRegions.Spec                         each region's anchor (across, down: Start, Centre, End), slide (Left, Right,
--                                           Up, Down), gap (a Spacing name), sideways and covers
--   HudRegions.area(screen, spacing) -> Rect                the area every placed element stays inside
--   HudRegions.solve(screen, claims, spacing) -> ({ [string]: Rect }, { string })   each shown claim's box by name (a
--                                           hidden one absent), and the names of the shown pinned claims it hid, sorted
--   HudRegions.mayCover(a, b) -> boolean                    boxes of regions a and b may overlap (the one overlay)
--   HudRegions.overlaps(a, b, gap) -> boolean               two boxes come nearer than `gap` (0: they intersect)
--   HudRegions.inside(r, area) -> boolean                   `r` lies within `area`
-- Kit values (read by name from Kit.Display by the caller): ScreenMargin, ButtonGap and RowGap, px at ReferenceHeight
-- scaled by screen.scale (the HUD scale, SettingsRules.scale), and TargetSpacing, device px, never scaled.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.HudRegions. Mirror of studio/player/client/HudRegions.luau.

export type Region = "Panel" | "Rail" | "TopStack" | "LeftStack" | "Action" | "Hotbar" | "Touch" | "Band" | "Corner"
export type Align = "Start" | "Centre" | "End"
export type Slide = "Left" | "Right" | "Up" | "Down"
export type GapName = "ScreenMargin" | "ButtonGap" | "RowGap" | "TargetSpacing"

-- a box, screen px: x and y its top left, w and h across and down
export type Rect = { x: number, y: number, w: number, h: number }
-- a width and height, screen px
export type Size = { w: number, h: number }
-- the screen's safe insets, screen px (top includes the topbar's inset)
export type Insets = { left: number, top: number, right: number, bottom: number }
-- the screen: its size, the HUD scale, whether the touch controls show, and its safe insets
-- `phone`: the screen is a phone (EdgeSlot.phone), nil for not
export type Screen = { w: number, h: number, scale: number, touch: boolean, safe: Insets, phone: boolean? }
-- Kit.Display's spacing (read by name), px at ReferenceHeight
export type Spacing = { ScreenMargin: number, ButtonGap: number, RowGap: number, TargetSpacing: number }
-- one element's claim: its region, its size, its priority (higher occludes lower), whether it shows; `at` pins it to a
-- box its owner places; `keep` holds its place while it hides; `hides` the regions whose claims all hide while it shows;
-- `disc` a Panel claim's own disc on the rail (the Rail claim's name), the one a phone keeps while the panel shows
export type Claim = {
	region: Region,
	size: Size,
	priority: number,
	visible: boolean,
	at: Rect?,
	keep: boolean?,
	hides: { Region }?,
	disc: string?,
	startX: number?, -- horizontal extent measured by stack owners
	minTop: number?, -- minimum start for a stack below a reserved band
	bandSides: boolean?, -- let an entry warning use the strip beside a pinned panel
	reservation: boolean?, -- external pinned geometry participates even where two reservations intersect
}
-- a region's anchor (across, down), its slide, its gap, whether it also slides sideways, and the one region it may cover
export type RegionSpec = {
	across: Align,
	down: Align,
	slide: Slide,
	gap: GapName,
	sideways: boolean,
	covers: Region?,
}

local EPS = 1e-6

local HudRegions = {}

HudRegions.Region = table.freeze({
	Panel = "Panel" :: "Panel",
	Rail = "Rail" :: "Rail",
	TopStack = "TopStack" :: "TopStack",
	LeftStack = "LeftStack" :: "LeftStack",
	Action = "Action" :: "Action",
	Hotbar = "Hotbar" :: "Hotbar",
	Touch = "Touch" :: "Touch",
	Band = "Band" :: "Band",
	Corner = "Corner" :: "Corner",
})

-- the anchors' and slides' names
local A = table.freeze({ Start = "Start" :: "Start", Centre = "Centre" :: "Centre", End = "End" :: "End" })
local S =
	table.freeze({ Left = "Left" :: "Left", Right = "Right" :: "Right", Up = "Up" :: "Up", Down = "Down" :: "Down" })
local G = table.freeze({
	ScreenMargin = "ScreenMargin" :: "ScreenMargin",
	ButtonGap = "ButtonGap" :: "ButtonGap",
	RowGap = "RowGap" :: "RowGap",
	TargetSpacing = "TargetSpacing" :: "TargetSpacing",
})
-- the gaps given in device px, never scaled (Kit.Display.TargetSpacing: after the HUD scale); the rest scale
local DEVICE_PX: { [GapName]: boolean } = table.freeze({ [G.TargetSpacing] = true })
HudRegions.Align = A
HudRegions.Slide = S

local function regionSpec(
	across: Align,
	down: Align,
	slide: Slide,
	gap: GapName,
	sideways: boolean?,
	covers: Region?
): RegionSpec
	return table.freeze({
		across = across,
		down = down,
		slide = slide,
		gap = gap,
		sideways = sideways == true,
		covers = covers,
	})
end

-- the gaps: a panel ButtonGap from the rail (a disc and the panel it opens); the rail ScreenMargin over the jump button
-- (EdgeSlot's floor); the touch controls and the corner TargetSpacing (the RUN disc beside the jump button, the shift
-- pill over the thumbstick area); the rows of the stacks, the pill and the hotbar RowGap (control to control). The pill
-- and the hotbar also slide sideways (item 180.3); the pill alone may cover a panel (item 180.1)
local SPEC: { [Region]: RegionSpec } = table.freeze({
	Panel = regionSpec(A.End, A.Start, S.Left, G.ButtonGap),
	Rail = regionSpec(A.End, A.Centre, S.Up, G.ScreenMargin),
	TopStack = regionSpec(A.Centre, A.Start, S.Down, G.RowGap),
	LeftStack = regionSpec(A.Start, A.Start, S.Down, G.RowGap),
	Action = regionSpec(A.Centre, A.End, S.Up, G.RowGap, true, HudRegions.Region.Panel),
	Hotbar = regionSpec(A.Centre, A.End, S.Up, G.RowGap, true),
	Touch = regionSpec(A.End, A.End, S.Left, G.TargetSpacing),
	Band = regionSpec(A.Centre, A.Start, S.Down, G.RowGap),
	Corner = regionSpec(A.Start, A.End, S.Up, G.TargetSpacing),
})
HudRegions.Spec = SPEC

function HudRegions.area(screen: Screen, spacing: Spacing): Rect
	local m = spacing.ScreenMargin * screen.scale
	local safe = screen.safe
	return {
		x = safe.left + m,
		y = safe.top + m,
		w = screen.w - safe.left - safe.right - 2 * m,
		h = screen.h - safe.top - safe.bottom - 2 * m,
	}
end

function HudRegions.overlaps(a: Rect, b: Rect, gap: number): boolean
	return a.x < b.x + b.w + gap - EPS
		and b.x < a.x + a.w + gap - EPS
		and a.y < b.y + b.h + gap - EPS
		and b.y < a.y + a.h + gap - EPS
end

function HudRegions.inside(r: Rect, area: Rect): boolean
	return r.x >= area.x - EPS
		and r.y >= area.y - EPS
		and r.x + r.w <= area.x + area.w + EPS
		and r.y + r.h <= area.y + area.h + EPS
end

function HudRegions.mayCover(a: Region, b: Region): boolean
	return SPEC[a].covers == b or SPEC[b].covers == a
end

-- where along one axis a box `size` long stands in the area's stretch from `from`, `length` long
local function along(align: Align, from: number, length: number, size: number): number
	if align == A.Start then
		return from
	elseif align == A.End then
		return from + length - size
	end
	return from + (length - size) / 2
end

-- the claim's place at its region's anchor
local function anchored(claim: Claim, area: Rect): Rect
	local at = claim.at
	if at ~= nil then
		return at
	end
	local r = SPEC[claim.region]
	local w, h = claim.size.w, claim.size.h
	local y = along(r.down, area.y, area.h, h)
	return { x = claim.startX or along(r.across, area.x, area.w, w), y = math.max(y, claim.minTop or y), w = w, h = h }
end

-- the box `start` moved `d` px along `slide` and `side` px across (left negative)
local function moved(start: Rect, slide: Slide, d: number, side: number): Rect
	local r = { x = start.x, y = start.y, w = start.w, h = start.h }
	if slide == S.Left then
		r.x -= d
		r.y += side
	elseif slide == S.Right then
		r.x += d
		r.y += side
	elseif slide == S.Up then
		r.y -= d
		r.x += side
	else
		r.y += d
		r.x += side
	end
	return r
end

-- how far along `slide` the box `start` moves to stand `gap` past `o`
local function past(start: Rect, o: Rect, slide: Slide, gap: number): number
	if slide == S.Left then
		return start.x + start.w - (o.x - gap)
	elseif slide == S.Right then
		return o.x + o.w + gap - start.x
	elseif slide == S.Up then
		return start.y + start.h - (o.y - gap)
	end
	return o.y + o.h + gap - start.y
end

-- the moves across the slide that stand the box `start` `gap` to either side of `o` (negative: left or up)
local function aside(start: Rect, o: Rect, slide: Slide, gap: number): (number, number)
	if slide == S.Up or slide == S.Down then
		return o.x - gap - (start.x + start.w), o.x + o.w + gap - start.x
	end
	return o.y - gap - (start.y + start.h), o.y + o.h + gap - start.y
end

-- a box placed or held, with its region and whether its owner placed it (pinned)
type Placed = { rect: Rect, region: Region, pinned: boolean }
-- a candidate move: `d` along the slide and `side` across it
type Move = { d: number, side: number }

-- `r` (of `region`, pinned or not) keeps `gap` from every box of `others` it may not cover; between two pinned boxes only
-- an intersection counts (their owners space them)
-- the gaps by region, px
type Gaps = { [Region]: number }

-- the gap between a box of region a and one of region b (each pinned or not): none between two pinned boxes (their
-- owners space them), the unpinned one's region gap beside a pinned box, else the larger of the two regions' gaps
local function between(gaps: Gaps, a: Region, aPinned: boolean, b: Region, bPinned: boolean): number
	if aPinned and bPinned then
		return 0
	elseif aPinned then
		return gaps[b]
	elseif bPinned then
		return gaps[a]
	end
	return math.max(gaps[a], gaps[b])
end

local function clears(r: Rect, region: Region, pinned: boolean, others: { Placed }, gaps: Gaps): boolean
	for _, o in others do
		if not HudRegions.mayCover(region, o.region) then
			local g = between(gaps, region, pinned, o.region, o.pinned)
			if HudRegions.overlaps(r, o.rect, g) then
				return false
			end
		end
	end
	return true
end

-- every move worth trying from `start`, nearest first: along the slide to the anchor or `gap` past each box of `others`,
-- and, for a region that also slides sideways, across it to the anchor or `gap` beside each box
local function moves(start: Rect, region: Region, others: { Placed }, gaps: Gaps, bandSides: boolean?): { Move }
	local spec = SPEC[region]
	local ds, sides = { 0 }, { 0 }
	for _, o in others do
		local gap = between(gaps, region, false, o.region, o.pinned)
		local d = past(start, o.rect, spec.slide, gap)
		if d > 0 then
			table.insert(ds, d)
		end
		if spec.sideways or (bandSides and region == HudRegions.Region.Band) then
			local a, b = aside(start, o.rect, spec.slide, gap)
			table.insert(sides, a)
			table.insert(sides, b)
		end
	end
	local out: { Move } = {}
	for _, d in ds do
		for _, side in sides do
			table.insert(out, { d = d, side = side })
		end
	end
	table.sort(out, function(m: Move, n: Move): boolean
		local a, b = m.d + math.abs(m.side), n.d + math.abs(n.side)
		if a ~= b then
			return a < b
		end
		return math.abs(m.side) < math.abs(n.side)
	end)
	return out
end

-- the claims that take part, highest priority first (ties by name): shown or kept, on touch or not a Touch claim, and
-- not in a region a shown claim hides (Claim.hides)
-- the Rail claims a phone keeps while a Panel claim shows (item 186.1): each shown panel's own disc; nil, no panel shows
-- or not a phone (every Rail claim stays)
local function keptDiscs(claims: { [string]: Claim }, phone: boolean): { [string]: boolean }?
	if not phone then
		return nil
	end
	local kept: { [string]: boolean }? = nil
	for _, claim in claims do
		if claim.visible and claim.region == HudRegions.Region.Panel then
			local set: { [string]: boolean } = if kept ~= nil then kept else {}
			local disc = claim.disc
			if disc ~= nil then
				set[disc] = true
			end
			kept = set
		end
	end
	return kept
end

local function ordered(claims: { [string]: Claim }, screen: Screen): { string }
	local touch = screen.touch
	local hidden: { [Region]: boolean } = {}
	for _, claim in claims do
		local hides = claim.hides
		if claim.visible and hides ~= nil and (touch or claim.region ~= HudRegions.Region.Touch) then
			for _, region: Region in hides do
				hidden[region] = true
			end
		end
	end
	local kept = keptDiscs(claims, screen.phone == true)
	local names = {}
	for name, claim in claims do
		local takesPart = claim.visible or claim.keep == true
		local onScreen = touch or claim.region ~= HudRegions.Region.Touch
		local onRail = claim.region ~= HudRegions.Region.Rail or kept == nil or kept[name] == true
		if takesPart and onScreen and onRail and hidden[claim.region] ~= true then
			table.insert(names, name)
		end
	end
	table.sort(names, function(a: string, b: string): boolean
		local pa, pb = claims[a].priority, claims[b].priority
		if pa ~= pb then
			return pa > pb
		end
		return a < b
	end)
	return names
end

-- the place of claim i of `names`: clear of `placed` and of as many of the lower claims' anchored places in other
-- regions as it can (highest first, each kept while a place clear of it remains); nil when it hides
local function placeOne(
	names: { string },
	i: number,
	claims: { [string]: Claim },
	starts: { [string]: Rect },
	placed: { Placed },
	area: Rect,
	gaps: Gaps
): Rect?
	local claim = claims[names[i]]
	local start = starts[names[i]]
	if claim.at ~= nil then
		return if claim.reservation == true or clears(start, claim.region, true, placed, gaps) then start else nil
	end
	local lower: { Placed } = {}
	for j = i + 1, #names do
		local other = claims[names[j]]
		if other.region ~= claim.region then
			table.insert(lower, { rect = starts[names[j]], region = other.region, pinned = other.at ~= nil })
		end
	end
	local spec = SPEC[claim.region]
	local all = table.clone(placed)
	table.move(lower, 1, #lower, #all + 1, all)
	local tries = moves(start, claim.region, all, gaps, claim.bandSides)
	-- the first move that fits among `others`, from index `from`; nil when none
	local function first(from: number, others: { Placed }): number?
		for k = from, #tries do
			local r = moved(start, spec.slide, tries[k].d, tries[k].side)
			if HudRegions.inside(r, area) and clears(r, claim.region, false, others, gaps) then
				return k
			end
		end
		return nil
	end
	local kept = table.clone(placed)
	local at = first(1, kept)
	if at == nil then
		return nil
	end
	for _, o in lower do
		table.insert(kept, o)
		local further = first(at, kept)
		if further ~= nil then
			at = further
		else
			table.remove(kept)
		end
	end
	return moved(start, spec.slide, tries[at].d, tries[at].side)
end

function HudRegions.solve(
	screen: Screen,
	claims: { [string]: Claim },
	spacing: Spacing
): ({ [string]: Rect }, { string })
	local area = HudRegions.area(screen, spacing)
	local names = ordered(claims, screen)
	local starts: { [string]: Rect } = {}
	for _, name in names do
		starts[name] = anchored(claims[name], area)
	end
	local gaps: Gaps = {}
	for region: Region, spec in SPEC do
		local gapName: GapName = spec.gap
		local scaled = if DEVICE_PX[gapName] == true then spacing[gapName] else spacing[gapName] * screen.scale
		gaps[region] = math.max(scaled, spacing.TargetSpacing)
	end
	local placed: { Placed } = {}
	local out: { [string]: Rect } = {}
	for i, name in names do
		local claim = claims[name]
		local r = placeOne(names, i, claims, starts, placed, area, gaps)
		if r ~= nil then
			table.insert(placed, { rect = r, region = claim.region, pinned = claim.at ~= nil })
			if claim.visible then
				out[name] = r
			end
		end
	end
	-- the pinned controls the glue disables (item 180.4): shown on this screen, but hidden by the solve
	local disabled: { string } = {}
	for name, claim in claims do
		local onScreen = screen.touch or claim.region ~= HudRegions.Region.Touch
		if claim.at ~= nil and claim.visible and onScreen and out[name] == nil then
			table.insert(disabled, name)
		end
	end
	table.sort(disabled)
	return out, disabled
end

return table.freeze(HudRegions)
