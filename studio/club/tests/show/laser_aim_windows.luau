--!strict
-- The laser aim windows' derivation (brief 51 items 69, 78, 84, 89, 93 and 94): each aim class's window in Kit's
-- ShowVenues Rig.Aims comes from the rules, not from a picked angle. It prints each class's derived window beside Kit's
-- and asserts one thing per value: Kit's window equals the derivation. The failure it catches: a Kit window that drifted
-- from its rule (an edited number, or a shape, plan or rig change that moves the derived value), so the windows keep one
-- source.
--
-- The stadium's classes (every live set's but a stage set's: Towers' Out, Down, Wall and Speaker, and Edge's Rim): Pan,
-- each lens's Low and High from studio/club/tests/show/fixtures/laseraims.luau (its header gives each rule) on the real
-- SeoulShowPlan's laser rows and anchors as LaserVenueInput.stadium builds them (RigRows.stadium over every row: the
-- whole live rig in one layout, as the runtime lays it out, so the deck's lenses set the group order, the pairs and the
-- core with the rest) and Kit's Rig and LaserEngine. Kit names the Low's rule (LowRule Clearance) and the runtime works
-- each lens's Low out at its own height (LaserAimWorld); each lens's runtime span must carry its derived Low. Kit writes
-- each High to six decimals rounded up, so it stands at most ROUND over the derived one, never under.
--
-- ECLIPSE's classes (Booth, Sheet, Stack: brief 55 items 5 and 12): Pan, each lens's Low and High from the same fixture on
-- the real Plan's tuples and anchors (RigRows.eclipse, as LaserVenueInput.eclipse builds them) with every set live (the
-- state the windows serve: the booth and wall sets go live at their rebuild), Kit's Rig and LaserEngine, and the venue
-- with no Under as the fixture's uncapped layout. Kit's Pan is the front half's; the Stack's Low (one lens height, Kit's
-- Lens) is the most restrictive lens's derived Low written to six decimals rounded up, so it stands at most ROUND over it;
-- each High is the menu's highest aim written the same way. A class whose High the fixture can't show exact (Under's cap
-- binds it: Window.inexact) is printed with its bounds, and its Kit High is asserted as the uncapped maximum (the bound
-- Window.inexact names) written the same way: a window wider than any target asks is safe.
--
-- Every other set's Low, by item 69's clearance (Rig.Clearance.OverFloor over the crowd's floor) on its set (Rig.Sets):
--   - a set whose window names a LowRule (the stadium's Edge, Rim): each lens's own, worked out at its real height (the
--     plan's lens, which stands at or over LensMin), which the stadium block above asserts;
--   - a set whose lenses stand at or over LensMin (studs over the floor): its lowest lens stands LensMin - OverFloor
--     over the clearance plane. At the plane (no height over it) the lowest tilt whose whole ray stays at or over the
--     plane over the crowd is level: any dip from the plane toward the floor it faces runs under it;
--   - pending, printed and not asserted: a lens set over the plane (its lowest dip depends on the far edge of the crowd
--     inside its facing half-space, item 93), a stage set (item 84's deck lens, whose Low the plan generator derives,
--     brief 55 item 29, and item 78's DJs' heads), and a set with one fixed Lens (ECLIPSE's stacks: the block above
--     derives it). Their High and Pan are printed as Kit's.
-- Run from the repo root:
--     python3 studio/gates/luau_bundle.py studio/club/tests/show/laser_aim_windows.luau kit studio/npc/tests/kit.luau
-- It prints one INFO line per class and per stadium shape, one line per check and the totals; it exits with an error
-- when a check fails.
local kitSrc, stubsSrc = ...
local LaserAimWorld = require("../../client/Show/Laser/LaserAimWorld")
local LaserAims = require("./fixtures/laseraims")
local LaserField = require("../../client/Show/Laser/LaserField")
local RigRows = require("../../client/RigRows")
local RigTypes = require("../../client/RigTypes")
local SeoulPlan = require("../../../services/ReplicatedStorage/DalbitShared/SeoulShowPlan")
local Kit, Plan = require("../KitShim")(kitSrc, stubsSrc)

-- degrees: a derived angle and Kit's agree when they differ by float rounding only
local EPS = 1e-9
-- degrees: the last of the six decimals Kit writes a stadium window to (the header)
local ROUND = 1e-6
-- the stadium lines' figures: past ROUND, so a rounding shows
local LONG = "%.9f"

type Derived = { low: number?, why: string }

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
		print("PASS " .. what)
	else
		failed += 1
		print("FAIL " .. what)
	end
end

-- a set's Low by item 69's clearance (the header), or nil with the reason it is pending or asserted elsewhere
local function lowOf(set: RigTypes.KitSet, window: RigTypes.KitWindow?, overFloor: number): Derived
	if window ~= nil and window.LowRule ~= nil then
		return { low = nil, why = "each lens's own by its LowRule, at its real height: the stadium block above" }
	end
	if set.Stage then
		return { low = nil, why = "pending: a stage set (item 84's deck lens, item 78's DJs' heads)" }
	end
	if set.Lens ~= nil then
		return { low = nil, why = "one fixed lens height: the fixture's per-lens Low, asserted above" }
	end
	local lensMin = set.LensMin
	if lensMin == nil then
		return { low = nil, why = "pending: no LensMin" }
	end
	local over = lensMin - overFloor
	if over < 0 then
		return { low = nil, why = `its LensMin stands {-over} studs under the clearance plane` }
	end
	if over > 0 then
		return { low = nil, why = "pending: a lens over the plane dips by its facing half-space (item 93)" }
	end
	return { low = 0, why = "its lowest lens stands at the clearance plane: level" }
end

local function fmt(v: number?): string
	return if v ~= nil then string.format("%.6g", v) else "-"
end

local names: RigTypes.KitNames = Kit.LaserRigNames

-- the stadium: laseraims's derivation on its whole live rig, the classes it derives (every live set's but a stage
-- set's), and each lens's span as the runtime builds it (LaserAimWorld.spans, as LaserVenueInput.stadium calls it)
local function stadium(): ({ [string]: LaserAims.Window }, { string }, { RigTypes.Emitter }, { LaserAimWorld.Span? })
	local P = SeoulPlan.Production
	local rig: RigTypes.KitRig = Kit.ShowVenues.hanmadang.Rig
	local function warn(reason: string, detail: string?)
		print(`INFO warned: {reason} {detail or ""}`)
	end
	local production: RigTypes.StadiumProduction =
		{ Names = { Family = { Laser = P.Names.Family.Laser } }, Fixtures = P.Fixtures, Anchors = P.Anchors }
	local emitters = RigRows.stadium(production, rig, names, warn)
	local seen: { [string]: boolean } = {}
	local classes: { string } = {}
	for _, e in emitters do
		local set = rig.Sets[e.set]
		if set ~= nil and set.Live and not e.stage and not seen[e.aim] then
			seen[e.aim] = true
			table.insert(classes, e.aim)
		end
	end
	table.sort(classes)
	local anchors = RigRows.stadiumAnchors(P.Anchors)
	-- the same anchors with no fit bounds (laseraims's raw layout)
	local open: RigTypes.Anchors = table.clone(anchors)
	open.stands, open.ringGaps, open.ceiling = nil, nil, -math.huge
	local tuning = Kit.LaserEngine.Shapes
	local derived = LaserAims.derive({
		layout = LaserField.layout(emitters, anchors, rig, names, tuning, warn),
		raw = LaserField.layout(emitters, open, rig, names, tuning, warn),
		barBeats = Kit.LaserEngine.Sections.BarBeats,
	})
	return derived, classes, emitters, LaserAimWorld.spans(emitters, rig, names, anchors, warn)
end

-- a Kit value written up from its derivation (the header): at or over it, by at most ROUND
local function roundedUp(kit: number?, derived: number): boolean
	return kit ~= nil and kit >= derived - EPS and kit <= derived + ROUND
end

-- every lens of a class: its runtime span's low (degrees) is its derived Low; the worst gap, and the lenses counted
local function lensLows(
	d: LaserAims.Window,
	emitters: { RigTypes.Emitter },
	spans: { LaserAimWorld.Span? },
	class: string
)
	local worst, count, ok = 0, 0, true
	for i, e in emitters do
		if e.aim == class then
			local want, span = d.lenses[e.id], spans[i]
			ok = ok and want ~= nil and span ~= nil
			if want ~= nil and span ~= nil then
				worst = math.max(worst, math.abs(math.deg(span.low) - want))
				count += 1
			end
		end
	end
	return ok and worst <= EPS, worst, count
end

do
	local rig: RigTypes.KitRig = Kit.ShowVenues.hanmadang.Rig
	local derived, classes, emitters, spans = stadium()
	check(#classes > 0, `hanmadang: the live rig has {#classes} classes to derive`)
	for _, class in classes do
		local d = derived[class]
		local w = rig.Aims[class]
		check(d ~= nil and w ~= nil, `hanmadang {class}: a live class, derived, with a Kit window`)
		if d ~= nil and w ~= nil then
			local list: { string } = {}
			for shape in d.shapes do
				table.insert(list, shape)
			end
			table.sort(list)
			for _, shape in list do
				local m = d.shapes[shape]
				print(
					`INFO hanmadang {class} {shape}: {string.format("%.6f", m.value)} `
						.. (if m.bound then `(a bound, {m.id})` else `({m.id}, meeting hop {m.hop})`)
				)
			end
			local ok, worst, count = lensLows(d, emitters, spans, class)
			print(
				`INFO hanmadang {class}: Pan derived {fmt(d.pan)} Kit {fmt(w.Pan)}; Low per lens, {count} lenses, the `
					.. `most restrictive {string.format(LONG, d.low)} ({d.lowId}); High derived `
					.. `{string.format(LONG, d.high)} ({d.highShape}, {d.highId}, meeting hop {d.highHop}) Kit `
					.. string.format(LONG, w.High)
			)
			check(math.abs(w.Pan - d.pan) <= EPS, `hanmadang {class}: Kit's Pan is the front half's ({fmt(d.pan)})`)
			check(
				w.Low == nil and w.LowRule == names.LowRule.Clearance,
				`hanmadang {class}: Kit's window names item 69's clearance rule for its Low, with no number`
			)
			check(
				ok and count > 0,
				`hanmadang {class}: every lens's runtime Low is its derived Low (worst {worst} degrees)`
			)
			check(roundedUp(w.High, d.high), `hanmadang {class}: Kit's High is the menu's highest aim, rounded up`)
		end
	end
end

-- a rig with every set live (the windows' state) and, with noUnder, no Clearance.Under
local function liveRig(rig: RigTypes.KitRig, noUnder: boolean): RigTypes.KitRig
	local sets: { [string]: RigTypes.KitSet } = {}
	for name, set in rig.Sets do
		local live = table.clone(set)
		live.Live = true
		sets[name] = live
	end
	local out = table.clone(rig)
	out.Sets = sets
	if noUnder then
		out.Clearance = { OverFloor = rig.Clearance.OverFloor }
	end
	return out
end

-- ECLIPSE's classes: laseraims's derivation on the plan's tuples (the header)
local function eclipse(): ({ [string]: LaserAims.Window }, { RigTypes.Emitter })
	local base: RigTypes.KitRig = Kit.ShowVenues.eclipse.Rig
	local rig, open = liveRig(base, false), liveRig(base, true)
	local function warn(reason: string, detail: string?)
		print(`INFO warned: {reason} {detail or ""}`)
	end
	local plan = Plan :: RigTypes.EclipsePlan
	local emitters = RigRows.eclipse(plan, rig, names, warn)
	local anchors = RigRows.eclipseAnchors(plan, warn)
	assert(anchors ~= nil, "laser_aim_windows: ECLIPSE's plan has no laser anchors")
	local raw: RigTypes.Anchors = table.clone(anchors)
	raw.ceiling = -math.huge
	local tuning = Kit.LaserEngine.Shapes
	local derived = LaserAims.derive({
		layout = LaserField.layout(emitters, anchors, rig, names, tuning, warn),
		raw = LaserField.layout(emitters, raw, open, names, tuning, warn),
		uncapped = LaserField.layout(emitters, anchors, open, names, tuning, warn),
		barBeats = Kit.LaserEngine.Sections.BarBeats,
	})
	return derived, emitters
end

do
	local rig: RigTypes.KitRig = Kit.ShowVenues.eclipse.Rig
	local derived = eclipse()
	for _, class in { names.Aim.Booth, names.Aim.Sheet, names.Aim.Stack } do
		local d = derived[class]
		local w = rig.Aims[class]
		check(d ~= nil and w ~= nil, `eclipse {class}: a class with a Kit window`)
		if d ~= nil and w ~= nil then
			local list: { string } = {}
			for shape in d.shapes do
				table.insert(list, shape)
			end
			table.sort(list)
			for _, shape in list do
				local m = d.shapes[shape]
				print(
					`INFO eclipse {class} {shape}: {string.format("%.6f", m.value)} `
						.. (if m.bound then `(a bound, {m.id})` else `({m.id}, meeting hop {m.hop})`)
				)
			end
			print(
				`INFO eclipse {class}: Pan derived {fmt(d.pan)} Kit {fmt(w.Pan)}; Low the most restrictive `
					.. `{string.format(LONG, d.low)} ({d.lowId}) Kit {fmt(w.Low)}; High derived {string.format(
						LONG,
						d.high
					)} `
					.. `({d.highShape}, {d.highId}, meeting hop {d.highHop}) Kit {string.format(LONG, w.High)}`
			)
			local inexact = d.inexact
			check(math.abs(w.Pan - d.pan) <= EPS, `eclipse {class}: Kit's Pan is the front half's ({fmt(d.pan)})`)
			if inexact ~= nil then
				print(
					`INFO eclipse {class}: High not exact: Under's cap binds it; it lies between `
						.. `{string.format(LONG, d.high)} and {inexact.shape}'s uncapped {string.format(
							LONG,
							inexact.value
						)}`
				)
				check(
					roundedUp(w.High, inexact.value),
					`eclipse {class}: Kit's High is the menu's uncapped highest aim ({inexact.shape}), rounded up`
				)
			else
				check(roundedUp(w.High, d.high), `eclipse {class}: Kit's High is the menu's highest aim, rounded up`)
				if class == names.Aim.Stack then
					check(
						roundedUp(w.Low, d.low),
						`eclipse {class}: Kit's Low is the most restrictive lens's clearance Low, rounded up`
					)
				end
			end
		end
	end
end

local venueIds: { string } = {}
for id in Kit.ShowVenues do
	table.insert(venueIds, id)
end
table.sort(venueIds)
for _, id in venueIds do
	local rig: RigTypes.KitRig? = Kit.ShowVenues[id].Rig
	if rig ~= nil then
		local setNames: { string } = {}
		for name in rig.Sets do
			table.insert(setNames, name)
		end
		table.sort(setNames)
		for _, name in setNames do
			local set = rig.Sets[name]
			-- the Towers set carries no Aim (each row carries its own class): the stadium block above derives them
			local classes: { string } = if set.Aim ~= nil then { set.Aim } else {}
			for _, class in classes do
				local window = rig.Aims[class]
				local d = lowOf(set, window, rig.Clearance.OverFloor)
				local low = if window ~= nil then window.Low else nil
				local high = if window ~= nil then window.High else nil
				local pan = if window ~= nil then window.Pan else nil
				print(
					`INFO {id} {name} {class}: Low derived {fmt(d.low)} Kit {fmt(low)}, High Kit {fmt(high)}, `
						.. `Pan Kit {fmt(pan)} ({d.why})`
				)
				local derived = d.low
				if derived ~= nil then
					check(
						low ~= nil and math.abs(low - derived) <= EPS,
						`{id} {class}: Kit's Low is the clearance rule's ({fmt(derived)})`
					)
				end
			end
		end
	end
end

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	error(`laser_aim_windows: {failed} check(s) failed`)
end
