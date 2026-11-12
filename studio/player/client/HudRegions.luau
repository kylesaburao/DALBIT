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
-- the MOON panel by MoonLayout) is pinned: its claim carries that box (`at`), which never moves.
-- The regions. Each region is an anchor in that area and a slide away from it (HudRegions.Spec):
--   Panel      bottom right, sliding left       an open edge panel (MENU, MOON, DANCE, settings, emote, STAFF, DESK, DJ)
--   Rail       right middle, sliding up         the right-edge disc column (EdgeSlot's box of the present discs)
--   TopStack   top centre, sliding down         the top status pills and passing messages
--   LeftStack  top left, sliding down           the chat window (pinned) and the cards under it
--   Action     bottom centre, sliding up        the emergency action pill (item 173.1)
--   Hotbar     bottom centre, sliding up        the tools' hotbar
--   Touch      bottom right, sliding left       Roblox's jump button and thumbstick (pinned), the RUN disc; on touch only
--   Band       top centre, sliding down         the MOON toast and the staff banner
--   Corner     bottom left, sliding up          the shift pill (item 173.2) and the tipsy indicator
-- and the gap (a Kit.Display spacing name) an element of the region keeps from whatever it clears.
-- The one rule. Claims are placed highest priority first (ties by name). Each takes the first place along its region's
-- slide, from the anchor, that is inside the area and keeps its region's gap from every element already placed; it
-- also keeps clear of the places the lower claims of other regions would take at their own anchors, as many of them as
-- it can: highest priority first, each kept while a place clear of it and of those kept before remains. So a higher element occludes a lower one,
-- which then slides further along its own region or, with no place left, hides; and a higher element leaves a lower one
-- its place where room allows (an open panel stands beside the rail on a wide screen, and on a phone, too wide for that,
-- takes the rail's room and the rail hides). A pinned claim keeps its box, or hides when a higher element holds it; its
-- owner spaces it from the other pinned boxes, so between two pinned boxes only an intersection counts.
-- Touch claims take part only on a touch screen. A claim with `keep` holds its place while hidden (`visible` false): it
-- is placed and cleared like a shown one but returns nil, so the elements round it never move when it comes and goes.
--   HudRegions.Region                       the regions' names (above)
--   HudRegions.Align, HudRegions.Slide      the anchors' names (Start, Centre, End) and the slides' (Left, Right, Up, Down)
--   HudRegions.Spec                         each region's anchor (across, down: Start, Centre, End), slide (Left, Right,
--                                           Up, Down) and gap (a Spacing name)
--   HudRegions.area(screen, spacing) -> Rect                the area every placed element stays inside
--   HudRegions.solve(screen, claims, spacing) -> { [string]: Rect }   each shown claim's box by name; a hidden one absent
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
export type Screen = { w: number, h: number, scale: number, touch: boolean, safe: Insets }
-- Kit.Display's spacing (read by name), px at ReferenceHeight
export type Spacing = { ScreenMargin: number, ButtonGap: number, RowGap: number, TargetSpacing: number }
-- one element's claim: its region, its size, its priority (higher occludes lower), whether it shows; `at` pins it to a
-- measured box (an element Roblox places); `keep` holds its place while it hides
export type Claim = {
	region: Region,
	size: Size,
	priority: number,
	visible: boolean,
	at: Rect?,
	keep: boolean?,
}
export type RegionSpec = { across: Align, down: Align, slide: Slide, gap: GapName }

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

local function spec(across: Align, down: Align, slide: Slide, gap: GapName): RegionSpec
	return table.freeze({ across = across, down = down, slide = slide, gap = gap })
end

-- the gaps: a panel ButtonGap from the rail (a disc and the panel it opens); the rail ScreenMargin over the jump button
-- (EdgeSlot's floor); the touch controls and the corner TargetSpacing (the RUN disc beside the jump button, the shift
-- pill over the thumbstick area); the rows of the stacks, the pill and the hotbar RowGap (control to control)
local SPEC: { [Region]: RegionSpec } = table.freeze({
	Panel = spec(A.End, A.End, S.Left, G.ButtonGap),
	Rail = spec(A.End, A.Centre, S.Up, G.ScreenMargin),
	TopStack = spec(A.Centre, A.Start, S.Down, G.RowGap),
	LeftStack = spec(A.Start, A.Start, S.Down, G.RowGap),
	Action = spec(A.Centre, A.End, S.Up, G.RowGap),
	Hotbar = spec(A.Centre, A.End, S.Up, G.RowGap),
	Touch = spec(A.End, A.End, S.Left, G.TargetSpacing),
	Band = spec(A.Centre, A.Start, S.Down, G.RowGap),
	Corner = spec(A.Start, A.End, S.Up, G.TargetSpacing),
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
	return { x = along(r.across, area.x, area.w, w), y = along(r.down, area.y, area.h, h), w = w, h = h }
end

-- the box `start` moved `d` px along `slide`
local function moved(start: Rect, slide: Slide, d: number): Rect
	if slide == S.Left then
		return { x = start.x - d, y = start.y, w = start.w, h = start.h }
	elseif slide == S.Right then
		return { x = start.x + d, y = start.y, w = start.w, h = start.h }
	elseif slide == S.Up then
		return { x = start.x, y = start.y - d, w = start.w, h = start.h }
	end
	return { x = start.x, y = start.y + d, w = start.w, h = start.h }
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

-- the boxes of `all` that are not in `pinned`
local function unpinned(all: { Rect }, pinned: { Rect }): { Rect }
	local out: { Rect } = {}
	for _, r in all do
		if table.find(pinned, r) == nil then
			table.insert(out, r)
		end
	end
	return out
end

local function clears(r: Rect, obstacles: { Rect }, gap: number): boolean
	for _, o in obstacles do
		if HudRegions.overlaps(r, o, gap) then
			return false
		end
	end
	return true
end

-- the first place along the slide from `start` inside `area` that keeps `gap` from every obstacle; nil when none
local function slideTo(start: Rect, slide: Slide, gap: number, area: Rect, obstacles: { Rect }): Rect?
	local steps = { 0 }
	for _, o in obstacles do
		local d = past(start, o, slide, gap)
		if d > 0 then
			table.insert(steps, d)
		end
	end
	table.sort(steps)
	for _, d in steps do
		local r = moved(start, slide, d)
		if HudRegions.inside(r, area) and clears(r, obstacles, gap) then
			return r
		end
	end
	return nil
end

-- the claims that take part, highest priority first (ties by name)
local function ordered(claims: { [string]: Claim }, touch: boolean): { string }
	local names = {}
	for name, claim in claims do
		local takesPart = claim.visible or claim.keep == true
		if takesPart and (touch or claim.region ~= HudRegions.Region.Touch) then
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

-- the place of claim i of `names`, clear of `placed` and of as many of the lower claims' anchored places in other
-- regions as it can (highest first); nil when it hides
local function placeOne(
	names: { string },
	i: number,
	claims: { [string]: Claim },
	starts: { [string]: Rect },
	placed: { Rect },
	pinnedPlaced: { Rect },
	area: Rect,
	gap: number
): Rect?
	local claim = claims[names[i]]
	local start = starts[names[i]]
	if claim.at ~= nil then
		-- a pinned box's owner spaces it from the other pinned boxes; from the rest it keeps its region's gap
		local ok = clears(start, pinnedPlaced, 0) and clears(start, unpinned(placed, pinnedPlaced), gap)
		return if ok then start else nil
	end
	local lower: { Rect } = {}
	for j = i + 1, #names do
		if claims[names[j]].region ~= claim.region then
			table.insert(lower, starts[names[j]])
		end
	end
	local slide: Slide = SPEC[claim.region].slide
	-- the lower places it can keep clear of, highest first: each one kept only while a place clear of it remains
	local obstacles = table.clone(placed)
	for _, r in lower do
		table.insert(obstacles, r)
		if slideTo(start, slide, gap, area, obstacles) == nil then
			table.remove(obstacles)
		end
	end
	return slideTo(start, slide, gap, area, obstacles)
end

function HudRegions.solve(screen: Screen, claims: { [string]: Claim }, spacing: Spacing): { [string]: Rect }
	local area = HudRegions.area(screen, spacing)
	local names = ordered(claims, screen.touch)
	local starts: { [string]: Rect } = {}
	for _, name in names do
		starts[name] = anchored(claims[name], area)
	end
	local placed: { Rect } = {}
	local pinnedPlaced: { Rect } = {}
	local out: { [string]: Rect } = {}
	for i, name in names do
		local claim = claims[name]
		local gapName: GapName = SPEC[claim.region].gap
		local gap = if DEVICE_PX[gapName] == true then spacing[gapName] else spacing[gapName] * screen.scale
		local r = placeOne(names, i, claims, starts, placed, pinnedPlaced, area, gap)
		if r ~= nil then
			table.insert(placed, r)
			if claim.at ~= nil then
				table.insert(pinnedPlaced, r)
			end
			if claim.visible then
				out[name] = r
			end
		end
	end
	return out
end

return table.freeze(HudRegions)
