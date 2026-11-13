--!strict
-- WorkPropsRules: the shared work props as rules (brief 61 item 88, mech-design.md sections 2 and 3, slice 1): from a
-- snapshot of the jobs' server state to the props wanted, each with its key, kind, place, words and pick box. Pure Luau on
-- plain values, no Roblox API; requires WorkPropsConfig, WorkGearConfig, WorkGearNames, WorkGearRules, WorkNames and
-- WorkConfig (types), DalbitLine's LineConfig and LineRules and DalbitFood's GrillPiece, so the offline test drives it
-- (studio/services/ReplicatedStorage/DalbitWork/tests/workpropsrules.luau). ModuleScript at
-- ReplicatedStorage.DalbitWork.WorkPropsRules. WorkProps (the server) builds what it returns.
--
--   WorkPropsRules.wanted(snap, ctx) -> { Prop }
--       every prop the snapshot wants, keys unique:
--       - the rail (snap.rail, Kitchen.rail's order) left to right at WorkPropsConfig.Slip.Pitch, closed up to the rail's
--         length over the count: a Held or Rail ticket is a Slip (a Rail one its Slip pick box), a Cooking one a player
--         has goes to a Clip over its station (snap.cooks), a Ready one with a slot is a PassTicket (its Ticket pick box);
--         one being plated, or Ready past the pass's slots, hangs with no box
--       - a player cook's Clip (the steps with their tools, the current step lit, the done ones struck) and Dish (the
--         Food pick box, its stage from the current step) at its method's station, two cooks on one station apart
--       - the pass's plates at WorkGearConfig.Pass.SlotPitch along snap.plates, at their slots (snap.slots, the Plate pick
--         box while Ready); the bell at the far end of the tray row (Bell pick box); the carry-ready trays (snap.lamps)
--         from the hot end (PassTray pick box, called while their CALL glows); the racks (LiftRack) and the delivery
--         tables (Table pick box, by the table's key)
--   WorkPropsRules.slots(prev, plates, count) -> { [number]: number }
--       the pass's plate slots (1..count): a plate keeps its slot (prev) from the moment it is placed until it leaves the
--       pass (plates, Jobs.floor().plates, no longer lists it); a new one takes the first free slot, in plates' order; past
--       count it has none and waits as a slip, taking the next slot to free up
--   WorkPropsRules.stage(method, i, work) -> (step?, stage?)   the current step (i, 1 for 0) and the dish's stage
--   WorkPropsRules.clipLines(method, i, work) -> { ClipLine }   the step words with their tools (SLICE KNIFE) and states
--   WorkPropsRules.holdCues(band, elapsed) -> HoldCues   a held step's cues from its begin: the ramp share now (0 to 1 at
--       greenFrom), the seconds left to it, whether the steam is thick, and the cues still to come with their delays
--   WorkPropsRules.flipLook(fryAt, now, cookSeconds) -> (stage, fraction, share)   FLIP's piece by GrillPiece.look on
--       LineRules.flipConfig's class: its up side's FoodTone stage and fraction, and its sizzle's sharpness 0..1
--   WorkPropsRules.cookSeconds(dish, menu, food) -> number?   a dish's kitchen cook seconds (Kit.Food.Kitchen.Classes'
--       cook of its menu class's kitchen class, or of the dish key when it is a kitchen class)
--   WorkPropsRules.dishWord(dish, names, work) -> string?   a dish's MENU word (MenuData's name), else its class word
-- Vectors are { x, y, z } lists in world studs. Types: Vec, Line, Station, RailTicket, Cook, Lamp, Carry, Snapshot, Ctx,
-- ClipLine, Prop, HoldCues.
local GrillPiece = require("../DalbitFood/GrillPiece")
local LineConfig = require("../DalbitLine/LineConfig")
local LineRules = require("../DalbitLine/LineRules")
local WorkConfig = require("./WorkConfig")
local WorkGearConfig = require("./WorkGearConfig")
local WorkGearNames = require("./WorkGearNames")
local WorkGearRules = require("./WorkGearRules")
local WorkNames = require("./WorkNames")
local WorkPropsConfig = require("./WorkPropsConfig")

local C, Kind, Stage, Target = WorkPropsConfig, WorkPropsConfig.Kind, WorkPropsConfig.Stage, WorkGearNames.Target
local HALF = 0.5 -- a centre, as a share of a span

export type Vec = { number }
export type Line = { from: Vec, along: Vec, length: number }
export type Station = { top: Vec, along: Vec, facing: Vec }
export type RailTicket = { id: number, state: string, dish: string?, number: number?, perfect: boolean? }
export type Cook = { ticket: number, method: string, i: number, dish: string?, holdAt: number?, stepAt: number? }
export type Lamp = { id: number }
export type Carry = { key: string, at: Vec }
export type Snapshot = {
	rail: { RailTicket },
	cooks: { Cook },
	lamps: { Lamp },
	called: { [number]: boolean },
	carries: { Carry },
	slots: { [number]: number },
	railLine: Line?,
	railFacing: Vec,
	stations: { [string]: Station },
	plates: Line?,
	trays: Line?,
	trayPitch: number,
	rackLoad: Vec?,
	rackPickup: Vec?,
}
export type Ctx = {
	work: WorkConfig.Config,
	states: { [string]: string }, -- Kitchen.STATE
	names: { [string]: string }, -- a menu item's key to its MENU word
	cookSeconds: (dish: string?) -> number?,
}
export type ClipLine = { word: string, state: string }
export type Prop = {
	key: string,
	kind: string,
	at: Vec,
	along: Vec?,
	facing: Vec?,
	target: string?,
	targetId: string?,
	words: { string }?,
	lines: { ClipLine }?,
	ticket: number?,
	dish: string?,
	stage: string?,
	step: string?,
	holdAt: number?,
	stepAt: number?,
	cookSeconds: number?,
	called: boolean?,
	perfect: boolean?,
	tray: boolean?,
	sig: string,
}
export type HoldCues = {
	ramp: number,
	rampLeft: number,
	thick: boolean,
	events: { { cue: string, after: number } },
}

local WorkPropsRules = {}

local function add(a: Vec, b: Vec, s: number): Vec
	return { a[1] + b[1] * s, a[2] + b[2] * s, a[3] + b[3] * s }
end

local UP: Vec = { 0, 1, 0 }

local function vecSig(v: Vec?): string
	if v == nil then
		return ""
	end
	return string.format("%.2f,%.2f,%.2f", v[1], v[2], v[3])
end

-- what a prop shows: any change of it rebuilds the prop
local function sign(p: Prop): Prop
	local lines: { string } = {}
	local clip = p.lines
	if clip ~= nil then
		for _, l in clip do
			table.insert(lines, l.word .. l.state)
		end
	end
	p.sig = table.concat({
		p.kind,
		vecSig(p.at),
		vecSig(p.facing),
		p.target or "",
		p.targetId or "",
		table.concat(p.words or {}, C.Sep),
		table.concat(lines, C.Sep),
		p.dish or "",
		p.stage or "",
		tostring(p.holdAt),
		tostring(p.stepAt),
		tostring(p.called == true),
		tostring(p.tray == true),
	}, C.Sep)
	return p
end

local function keyOf(kind: string, id: string?): string
	return if id ~= nil then kind .. C.Sep .. id else kind
end

function WorkPropsRules.dishWord(dish: string?, names: { [string]: string }, work: WorkConfig.Config): string?
	if dish == nil then
		return nil
	end
	return names[dish] or work.ClassWords[dish]
end

local function tableWord(n: number?, work: WorkConfig.Config): string?
	return if n ~= nil then string.format(work.Client.TableFormat :: string, tostring(n)) else nil
end

function WorkPropsRules.cookSeconds(dish: string?, menu: { [string]: string }, food: any): number?
	if dish == nil then
		return nil
	end
	local mc = menu[dish]
	local class = if mc ~= nil then food.Table.KitchenClass[mc] else dish
	local spec = if class ~= nil then food.Kitchen.Classes[class] else nil
	return if spec ~= nil then spec.cook else nil
end

-- each kitchen class's representative menu item: the first key, sorted, whose menu class (classOf) maps to that kitchen
-- class by kitchenClass (Kit.Food.Table.KitchenClass); an NPC party's ticket carries a kitchen class, not an item
function WorkPropsRules.representatives(
	classOf: { [string]: string },
	kitchenClass: { [string]: string }
): { [string]: string }
	local keys = {}
	for key in classOf do
		table.insert(keys, key)
	end
	table.sort(keys)
	local out: { [string]: string } = {}
	for _, key in keys do
		local kitchen = kitchenClass[classOf[key]]
		if kitchen ~= nil and out[kitchen] == nil then
			out[kitchen] = key
		end
	end
	return out
end

function WorkPropsRules.stage(method: string, i: number, work: WorkConfig.Config): (string?, string?)
	local m = work.Cook.Methods[method]
	local step = if m ~= nil then m.steps[math.max(i, 1)] else nil
	if step == nil then
		return nil, nil
	end
	return step, C.StepStage[step] or Stage.Dish
end

function WorkPropsRules.clipLines(method: string, i: number, work: WorkConfig.Config): { ClipLine }
	local out: { ClipLine } = {}
	local m = work.Cook.Methods[method]
	if m == nil then
		return out
	end
	for j, step in m.steps do
		local tool = WorkGearRules.toolFor(WorkNames.Offer.Step, step, method)
		local spec = if tool ~= nil then WorkGearConfig.Tools[tool] else nil
		local word = work.Cook.Words[step] or string.upper(step)
		if spec ~= nil then
			word = word .. " " .. spec.word
		end
		local state = if j < i then C.Line.Done elseif j == i then C.Line.Lit else C.Line.Ahead
		table.insert(out, { word = word, state = state })
	end
	return out
end

function WorkPropsRules.holdCues(band: LineConfig.HoldBand, elapsed: number): HoldCues
	local e = math.max(elapsed, 0)
	local events: { { cue: string, after: number } } = {}
	local cues = { C.Cue.Rattle, C.Cue.Steam, C.Cue.Hiss }
	local times = { band.greenFrom, band.greenTo, band.amberTo }
	for k, cue in cues do
		if times[k] > e then
			table.insert(events, { cue = cue, after = times[k] - e })
		end
	end
	return {
		ramp = if band.greenFrom > 0 then math.min(e / band.greenFrom, 1) else 1,
		rampLeft = math.max(band.greenFrom - e, 0),
		thick = e >= band.greenTo,
		events = events,
	}
end

function WorkPropsRules.flipLook(fryAt: number, now: number, cookSeconds: number): (string, number, number)
	local cfg = LineRules.flipConfig(cookSeconds)
	local piece: GrillPiece.Piece = {
		id = 0,
		cut = LineConfig.FlipClass,
		cls = LineConfig.FlipClass,
		down = 1,
		downAt = fryAt,
		secs = { 0, 0 },
		frozen = false,
		strip = 0,
		cutIndex = 0,
		len = 1,
		slots = 1,
	}
	local t = math.max(now, fryAt)
	local look = GrillPiece.look(piece, t, cfg)
	local last = #GrillPiece.STAGES - 1 -- the tone's top: burnt's stage index
	return look.top, look.topFraction, math.clamp(GrillPiece.tone(piece, 1, t, cfg) / last, 0, 1)
end

function WorkPropsRules.slots(prev: { [number]: number }, plates: { number }, count: number): { [number]: number }
	local out: { [number]: number } = {}
	local used: { [number]: boolean } = {}
	local on: { [number]: boolean } = {}
	for _, id in plates do
		on[id] = true
	end
	for id, slot in prev do
		if on[id] and slot <= count then
			out[id], used[slot] = slot, true
		end
	end
	local free = 1
	for _, id in plates do
		if out[id] == nil then
			while free <= count and used[free] do
				free += 1
			end
			if free > count then
				break -- the pass is full: the rest wait as slips
			end
			out[id], used[free] = free, true
		end
	end
	return out
end

-- the rail's row: every ticket not on a clip, its slip or pass ticket
local function railProps(snap: Snapshot, ctx: Ctx, onClip: { [number]: boolean }, out: { Prop })
	local line = snap.railLine
	if line == nil then
		return
	end
	local S, slip = ctx.states, C.Slip
	local row: { RailTicket } = {}
	for _, t in snap.rail do
		if not onClip[t.id] then
			table.insert(row, t)
		end
	end
	local pitch = math.min(slip.Pitch, line.length / math.max(#row, 1))
	for j, t in row do
		local at = add(add(line.from, line.along, (j - HALF) * pitch), UP, -(slip.Drop + slip.Height * HALF))
		local ready = t.state == S.Ready or t.state == S.Plating
		local p: Prop = {
			sig = "",
			key = keyOf(if ready then Kind.PassTicket else Kind.Slip, tostring(t.id)),
			kind = if ready then Kind.PassTicket else Kind.Slip,
			at = at,
			facing = snap.railFacing,
			ticket = t.id,
			words = {
				WorkPropsRules.dishWord(t.dish, ctx.names, ctx.work) or "",
				tableWord(t.number, ctx.work) or "",
			},
		}
		if t.state == S.Rail then
			p.target, p.targetId = Target.Slip, tostring(t.id)
		elseif t.state == S.Ready and snap.slots[t.id] ~= nil then
			p.target, p.targetId = Target.Ticket, tostring(t.id)
		end
		table.insert(out, sign(p))
	end
end

-- a cook's clip and dish at the station, the k-th of n there
local function cookProps(c: Cook, t: RailTicket?, st: Station, k: number, n: number, ctx: Ctx, out: { Prop })
	local at = add(st.top, st.along, (k - (n + 1) * HALF) * C.Dish.Gap)
	local id = tostring(c.ticket)
	local step, stage = WorkPropsRules.stage(c.method, c.i, ctx.work)
	table.insert(
		out,
		sign({
			sig = "",
			key = keyOf(Kind.Clip, id),
			kind = Kind.Clip,
			at = add(at, UP, C.Clip.Lift),
			facing = st.facing,
			ticket = c.ticket,
			words = { WorkPropsRules.dishWord(if t ~= nil then t.dish else c.dish, ctx.names, ctx.work) or "" },
			lines = WorkPropsRules.clipLines(c.method, c.i, ctx.work),
		})
	)
	table.insert(
		out,
		sign({
			sig = "",
			key = keyOf(Kind.Dish, id),
			kind = Kind.Dish,
			at = at,
			along = st.along,
			facing = st.facing,
			target = Target.Food,
			targetId = id,
			ticket = c.ticket,
			dish = c.dish,
			stage = stage,
			step = step,
			holdAt = if stage == Stage.Hold then c.holdAt else nil,
			stepAt = if stage == Stage.Griddle then c.stepAt else nil,
			cookSeconds = if stage == Stage.Griddle then ctx.cookSeconds(c.dish) else nil,
		})
	)
end

-- the players' cooks, grouped by station in ticket order
local function cooksProps(
	snap: Snapshot,
	ctx: Ctx,
	byId: { [number]: RailTicket },
	out: { Prop }
): { [number]: boolean }
	local onClip: { [number]: boolean } = {}
	local groups: { [string]: { Cook } } = {}
	for _, c in snap.cooks do
		local m = ctx.work.Cook.Methods[c.method]
		if m ~= nil and snap.stations[m.station] ~= nil then
			groups[m.station] = groups[m.station] or {}
			table.insert(groups[m.station], c)
			onClip[c.ticket] = true
		end
	end
	for key, list in groups do
		table.sort(list, function(a: Cook, b: Cook): boolean
			return a.ticket < b.ticket
		end)
		for k, c in list do
			cookProps(c, byId[c.ticket], snap.stations[key], k, #list, ctx, out)
		end
	end
	return onClip
end

local function plateProps(snap: Snapshot, ctx: Ctx, out: { Prop })
	local line = snap.plates
	if line == nil then
		return
	end
	local S, pitch = ctx.states, WorkGearConfig.Pass.SlotPitch
	for _, t in snap.rail do
		local slot = snap.slots[t.id]
		if slot ~= nil and (t.state == S.Ready or t.state == S.Plating) then
			table.insert(
				out,
				sign({
					sig = "",
					key = keyOf(Kind.Plate, tostring(t.id)),
					kind = Kind.Plate,
					at = add(line.from, line.along, (slot - HALF) * pitch),
					along = line.along,
					target = if t.state == S.Ready then Target.Plate else nil,
					targetId = if t.state == S.Ready then tostring(t.id) else nil,
					ticket = t.id,
					dish = t.dish,
					perfect = t.perfect,
				})
			)
		end
	end
end

-- the tray row: the bell at its far end, the carry-ready trays from its hot end
local function trayProps(snap: Snapshot, out: { Prop })
	local line = snap.trays
	if line == nil then
		return
	end
	local bellAt = add(line.from, line.along, line.length - C.Bell.Radius)
	table.insert(out, sign({ sig = "", key = Kind.Bell, kind = Kind.Bell, at = bellAt, target = Target.Bell }))
	local room = line.length - 2 * C.Bell.Radius - C.Tray.Gap
	local most = math.max(math.floor(room / snap.trayPitch), 0)
	for k, lamp in snap.lamps do
		if k > most then
			break
		end
		local id = tostring(lamp.id)
		table.insert(
			out,
			sign({
				sig = "",
				key = keyOf(Kind.Tray, id),
				kind = Kind.Tray,
				at = add(line.from, line.along, (k - HALF) * snap.trayPitch),
				along = line.along,
				target = Target.PassTray,
				targetId = id,
				ticket = lamp.id,
				called = if snap.called[lamp.id] then true else nil,
			})
		)
	end
end

local function rackProp(at: Vec?, id: string, tray: boolean, out: { Prop })
	if at ~= nil then
		local p: Prop = {
			sig = "",
			key = keyOf(Kind.Rack, id),
			kind = Kind.Rack,
			at = add(at, UP, C.Rack.Lift),
			target = Target.LiftRack,
			tray = if tray then true else nil,
		}
		table.insert(out, sign(p))
	end
end

-- the racks (the 151 load point while a player holds a Lift; the 150 pickup while an arrived tray waits there, its tray
-- shown) and the delivery tables
local function placeProps(snap: Snapshot, out: { Prop })
	rackProp(snap.rackLoad, C.RackId.Load, false, out)
	rackProp(snap.rackPickup, C.RackId.Pickup, true, out)
	local seen: { [string]: boolean } = {}
	for _, c in snap.carries do
		if not seen[c.key] then
			seen[c.key] = true
			table.insert(
				out,
				sign({
					sig = "",
					key = keyOf(Kind.Table, c.key),
					kind = Kind.Table,
					at = add(c.at, UP, C.Table.Lift),
					target = Target.Table,
					targetId = c.key,
				})
			)
		end
	end
end

function WorkPropsRules.wanted(snap: Snapshot, ctx: Ctx): { Prop }
	local out: { Prop } = {}
	local byId: { [number]: RailTicket } = {}
	for _, t in snap.rail do
		byId[t.id] = t
	end
	local onClip = cooksProps(snap, ctx, byId, out)
	railProps(snap, ctx, onClip, out)
	plateProps(snap, ctx, out)
	trayProps(snap, out)
	placeProps(snap, out)
	return out
end

return table.freeze(WorkPropsRules)
