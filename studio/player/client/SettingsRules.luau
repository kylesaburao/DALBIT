--!strict
-- The player settings' rules (phase 5q; Kit.Settings, README section 29): pure Luau on plain values, shared by the
-- server (ServerScriptService.DalbitPlayer.Settings: what a change may be, what the store holds) and the panel
-- (ReplicatedStorage.DalbitPlayer.Settings: a slider's value from its share and its snaps, its readout, where the panel
-- stands beside its disc),
-- and driven by the offline tests (studio/player/tests/settings.luau). A Rules table is read from Kit.Settings.Client's
-- names (fromConfig): an attribute reader of ReplicatedStorage.DalbitPlayer.Config.Settings on a client, the table
-- itself on the server. The panel's slider arithmetic: SettingsRules.fromShare(r, v) (a slider's share to its volume,
-- on a step), SettingsRules.snaps(r) (every step's share) and SettingsRules.readout(r, v, format) ("80%").
-- A flag (Kit.Settings.Client.Flags: FlashNotice's per-venue seen marks) is stored and carried as a setting but is no
-- setting's row: it stays out of kinds and order, so the panel neither draws nor follows it. It starts false and a
-- change may only turn it on.
-- The panel's test entry (SettingsNames.Inst.Hook): SettingsRules.hookChange(r, ready, name, value) -> (ok, value),
-- whether the panel takes a change asked through it (only once the server's values have arrived, ready; only a setting
-- the panel draws, a name in kinds, never a flag; then check's rule) and the value it becomes.
-- Exports: KIND (a setting's kind, the type of its value: Slider, Toggle), the types Rules,
-- Sizes (the HUD sizes scale and panel read), Bar and Gear (gear's answer), and Scheduler.
-- The server's change and save scheduler, one Scheduler per player, its verbs taking the clock (os.clock) as `now` so
-- the server keeps only the timers and the store: queue a change (applied at once, or after the change gap with each
-- setting's latest), flush the queued changes, and whether a save is due and may run.
--   SettingsRules.scheduler()                     -- a new Scheduler: nothing queued, never applied, nothing unsaved
--   SettingsRules.queue(s, name, v, now, gap)     -- queues v for name; nil when a flush already waits for the gap's
--                                                 -- end, 0 to flush now, else the seconds to wait (the flush is due)
--   SettingsRules.gapEnded(s)                     -- the gap's wait is over (the caller flushes next)
--   SettingsRules.flush(s, now, apply)            -- apply(name, v) for each setting's latest queued value, then a save
--                                                 -- is due: the save's token, or nil when nothing was queued
--   SettingsRules.isLatest(s, token)              -- whether the save of token is still the latest one due
--   SettingsRules.save(s, canSave, write, final?) -- one writer, joining a timed save on finalization. A Final
--                                                 -- drains the last applied revision and reports completion once.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.SettingsRules. Mirror of
-- studio/player/client/SettingsRules.luau in the project folder.
local SettingsNames = require("./SettingsNames")

local SettingsRules = {}

-- a setting's kind: the type of its value (KIND.Slider a volume, KIND.Toggle a switch)
SettingsRules.KIND = table.freeze({
	Slider = "number",
	Toggle = "boolean",
})

export type Rules = {
	kinds: { [string]: string }, -- a setting's name -> its KIND
	order: { string }, -- the sliders, then the toggles: the panel's order
	defaults: { [string]: any },
	min: number, -- a volume's range and step
	max: number,
	step: number,
	labels: { [string]: string }, -- a setting's own label where its name's words are not its words (LEFT-HANDED)
	flags: { [string]: boolean }, -- the hidden flags, as a set
}

-- the HUD sizes scale and panel read by name (Kit.Settings.Client's spacing system)
export type Sizes = {
	ReferenceHeight: number,
	MinScale: number,
	MaxScale: number,
	ScreenMargin: number,
	ButtonGap: number,
}

-- a player's change and save schedule on the server (the scheduler's verbs below write it)
export type Final = { attempts: number, retry: () -> (), done: (boolean) -> () }
export type Scheduler = {
	writing: boolean,
	due: boolean,
	final: Final?,
	pending: { [string]: any }, -- changes waiting for the gap: each setting's latest
	waiting: boolean, -- a flush is due at the gap's end
	last: number, -- the clock of the last applied change
	dirty: boolean, -- unsaved
	token: number, -- the latest save due
}

-- the gear's teeth (gear): a radial bar each
export type Bar = { x: number, y: number, length: number, width: number, rotation: number }
export type Gear = { ring: number, bars: { Bar } }

-- The rules from `get`, which reads Kit.Settings.Client's values by name (Sliders, Toggles, SettingsNames.DefaultPrefix
-- .. <name>, SettingsNames.LabelPrefix .. <name> where a setting has one, Min, Max, Step), and the hidden flags where
-- it has any (SettingsNames.Attr.Flags).
function SettingsRules.fromConfig(get: (string) -> any): Rules
	local kinds: { [string]: string }, order: { string }, defaults: { [string]: any } = {}, {}, {}
	local labels: { [string]: string } = {}
	for _, set in
		{
			{ list = get("Sliders"), kind = SettingsRules.KIND.Slider },
			{ list = get("Toggles"), kind = SettingsRules.KIND.Toggle },
		}
	do
		for _, name in string.split(set.list, ",") do
			kinds[name] = set.kind
			table.insert(order, name)
			defaults[name] = get(SettingsNames.DefaultPrefix .. name)
			local label = get(SettingsNames.LabelPrefix .. name)
			if type(label) == "string" then
				labels[name] = label
			end
		end
	end
	local flags: { [string]: boolean } = {}
	local flagList = get(SettingsNames.Attr.Flags)
	if type(flagList) == "string" then
		for _, name in string.split(flagList, ",") do
			flags[name] = true
			defaults[name] = false
		end
	end
	return {
		kinds = kinds,
		order = order,
		defaults = defaults,
		flags = flags,
		min = get("Min"),
		max = get("Max"),
		step = get("Step"),
		labels = labels,
	}
end

-- v on the nearest step from min, inside min..max
function SettingsRules.snap(r: Rules, v: number): number
	local steps = math.round((v - r.min) / r.step)
	return math.clamp(r.min + steps * r.step, r.min, r.max)
end

-- Whether `value` may be setting `name` (a known name, the setting's type, a finite number; a flag only true), and the
-- value it becomes (a number clamped and on a step).
function SettingsRules.check(r: Rules, name: any, value: any): (boolean, any)
	if type(name) ~= "string" then
		return false, nil
	end
	if r.flags[name] == true then
		return value == true, if value == true then true else nil
	end
	local kind = r.kinds[name]
	if kind == nil or type(value) ~= kind then
		return false, nil
	end
	if kind == SettingsRules.KIND.Slider then
		if value ~= value or math.abs(value) == math.huge then
			return false, nil
		end
		return true, SettingsRules.snap(r, value)
	end
	return true, value
end

function SettingsRules.hookChange(r: Rules, ready: boolean, name: any, value: any): (boolean, any)
	if not ready or type(name) ~= "string" or r.kinds[name] == nil then
		return false, nil
	end
	return SettingsRules.check(r, name, value)
end

-- a setting's key in the stored table: its name with the first letter lower-cased (Music -> music)
function SettingsRules.storeKey(name: string): string
	return string.lower(string.sub(name, 1, 1)) .. string.sub(name, 2)
end

-- The settings in a stored table: each that passes check, the default for the rest; all defaults when the table
-- isn't one of `version`'s (nothing stored yet, or another format).
function SettingsRules.decode(r: Rules, stored: any, version: number): { [string]: any }
	local values = table.clone(r.defaults)
	if type(stored) == "table" and stored.v == version then
		for name in r.kinds do
			local ok, v = SettingsRules.check(r, name, stored[SettingsRules.storeKey(name)])
			if ok then
				values[name] = v
			end
		end
		for name in r.flags do
			if stored[SettingsRules.storeKey(name)] == true then
				values[name] = true
			end
		end
	end
	return values
end

-- the stored table of `values`: { v = version, <storeKey> = value, ... }
function SettingsRules.encode(r: Rules, values: { [string]: any }, version: number): { [string]: any }
	local stored: { [string]: any } = { v = version }
	for name in r.kinds do
		stored[SettingsRules.storeKey(name)] = values[name]
	end
	for name in r.flags do
		stored[SettingsRules.storeKey(name)] = values[name]
	end
	return stored
end

-- a setting's label: its name's words in capitals (ReduceMotion -> REDUCE MOTION)
function SettingsRules.label(name: string): string
	return string.upper((string.gsub(name, "(%l)(%u)", "%1 %2")))
end

-- a setting's label on the panel: its own (Label_<name>, as given: LEFT-HANDED) where it has one, else label(name)
function SettingsRules.labelOf(r: Rules, name: string): string
	local own = r.labels[name]
	if own ~= nil then
		return own
	end
	return SettingsRules.label(name)
end

-- a volume's share of its range (0 at min, 1 at max): a slider's fill
function SettingsRules.share(r: Rules, v: number): number
	return (v - r.min) / (r.max - r.min)
end

-- a volume as the whole percent of its range the slider shows
function SettingsRules.percent(r: Rules, v: number): number
	return math.round(SettingsRules.share(r, v) * 100)
end

-- a volume's readout: its whole percent written by `format` (Kit.Settings.Client.ReadoutFormat)
function SettingsRules.readout(r: Rules, v: number, format: string): string
	return string.format(format, SettingsRules.percent(r, v))
end

-- the volume at a slider's share v (0 at its left end, 1 at its right), on a step (HudInputs.slider's onChange)
function SettingsRules.fromShare(r: Rules, v: number): number
	return SettingsRules.snap(r, r.min + math.clamp(v, 0, 1) * (r.max - r.min))
end

-- every step's share of the range, in order (HudInputs.slider's snaps)
function SettingsRules.snaps(r: Rules): { number }
	local out = {}
	for k = 0, math.round((r.max - r.min) / r.step) do
		table.insert(out, SettingsRules.share(r, SettingsRules.snap(r, r.min + k * r.step)))
	end
	return out
end

-- The volume a slider takes with the pointer at x (px) over its rail, `left` and `width` px: the pointer's share of
-- the rail, clamped to it, on a step.
function SettingsRules.fromPointer(r: Rules, x: number, left: number, width: number): number
	local f = math.clamp((x - left) / math.max(width, 1), 0, 1)
	return SettingsRules.snap(r, r.min + f * (r.max - r.min))
end

-- seconds until a change may apply: none once `gap` has passed since the last applied at `last`
function SettingsRules.wait(last: number, now: number, gap: number): number
	return math.max(0, last + gap - now)
end

function SettingsRules.scheduler(): Scheduler
	return { writing = false, due = false, pending = {}, waiting = false, last = -math.huge, dirty = false, token = 0 }
end

-- queues v for name; the seconds to wait before flushing (0: now), or nil when a flush already waits
function SettingsRules.queue(s: Scheduler, name: string, v: any, now: number, gap: number): number?
	s.pending[name] = v
	if s.waiting then
		return nil
	end
	local delay = SettingsRules.wait(s.last, now, gap)
	if delay > 0 then
		s.waiting = true
	end
	return delay
end

function SettingsRules.gapEnded(s: Scheduler)
	s.waiting = false
end

-- applies each setting's latest queued value through apply, clears the queue and makes a save due: its token, or nil
-- when nothing was queued
function SettingsRules.flush(s: Scheduler, now: number, apply: (name: string, v: any) -> ()): number?
	if next(s.pending) == nil then
		return nil
	end
	for name, v in s.pending do
		apply(name, v)
	end
	table.clear(s.pending)
	s.last = now
	s.dirty = true
	s.token += 1
	return s.token
end

function SettingsRules.isLatest(s: Scheduler, token: number): boolean
	return s.token == token
end

-- An overlapping timer leaves a due request. Finalization closes admission and flushes pending changes
-- before joining the writer, so its retries cover a stable revision.
function SettingsRules.save(s: Scheduler, canSave: boolean, write: () -> boolean, final: Final?)
	if final ~= nil then
		s.final = final
	end
	s.due = canSave and s.dirty
	if s.writing then
		return
	end
	s.writing = true
	local attempts = 0
	while s.due do
		local token = s.token
		s.due = false
		if s.final ~= nil then
			attempts += 1
		end
		local ok = write()
		s.dirty = not ok or s.token ~= token
		local drain = s.final
		if not s.dirty then
			s.due = false
		elseif drain ~= nil then
			s.due = attempts < drain.attempts
			if s.due and not ok then
				drain.retry()
			end
		end
	end
	s.writing = false
	local drain = s.final
	s.final = nil
	if drain ~= nil then
		drain.done(not canSave or not s.dirty)
	end
end

-- the HUDs' scale for a viewport `viewH` px tall: its share of ReferenceHeight, within MinScale..MaxScale
function SettingsRules.scale(viewH: number, p: Sizes): number
	return math.clamp(viewH / p.ReferenceHeight, p.MinScale, p.MaxScale)
end

-- The panel beside the gear, in px from the screen's top left under the topbar's inset (the gear's right edge, its
-- centre's height and its diameter, from EdgeSlot.place, at the HUD scale `s`): its right edge ButtonGap left of the
-- gear, its height its content's (contentH) at most the screen's less ScreenMargin over and under it, and its top
-- centred on the gear, moved to stay inside those margins. The fourth value is whether the margins cut the panel short of
-- its content, the one case its list scrolls and shows a scroll bar (a canvas a rounded pixel taller than the window
-- would otherwise draw one, flush inside the panel's edge line).
-- `lines` (optional, px at ReferenceHeight, 0 when nil): the lines drawn outside the frames between them (a UIStroke
-- round a border draws outside it: the panel's edge line; an EdgeDisc's ring stands inside its ButtonSize), added to
-- the frames' gap so ButtonGap stands between them as drawn, the spec's gap between a disc and its panel (panel 03:
-- 16 px).
function SettingsRules.panel(
	gearRight: number,
	gearCentre: number,
	size: number,
	contentH: number,
	screenH: number,
	s: number,
	p: Sizes,
	lines: number?
): (number, number, number, boolean)
	local margin = p.ScreenMargin * s
	local h = math.min(contentH, screenH - 2 * margin)
	local top = math.max(margin, math.min(gearCentre - h / 2, screenH - margin - h))
	local gap = p.ButtonGap + (if lines ~= nil then lines else 0)
	return gearRight - size - gap * s, top, h, h < contentH
end

-- A drawn gear inside a circle `size` across (GUI units, from the gear's centre; the settings disc draws HudIcons' gear
-- through EdgeDisc, and only the offline tests call this): a ring `weight`
-- wide (its stroke's middle `ring` from the centre, its outer edge `share` of the radius inside the circle) and `teeth`
-- square-ended teeth `width` wide standing out from it evenly round to the circle, the first at the top. Each tooth is
-- a radial bar (its centre, its length, its width, its rotation in degrees clockwise from horizontal) whose inner
-- corners meet the ring's outer edge.
function SettingsRules.gear(size: number, weight: number, teeth: number, width: number, share: number): Gear
	local outer = size / 2
	local edge = outer * (1 - share) -- the ring's outer edge
	local inner = math.sqrt(edge * edge - (width / 2) ^ 2) -- a tooth's inner end, its corners on that edge
	local bars: { Bar } = {}
	for k = 0, teeth - 1 do
		local a = 2 * math.pi * k / teeth
		local r = (inner + outer) / 2
		table.insert(bars, {
			x = r * math.sin(a),
			y = -r * math.cos(a),
			length = outer - inner,
			width = width,
			rotation = math.deg(a) - 90,
		})
	end
	return { ring = edge - weight / 2, bars = bars }
end

return SettingsRules
