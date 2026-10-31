-- The player settings' rules (phase 5q; Kit.Settings, README section 27): pure Luau on plain values, shared by the
-- server (ServerScriptService.DalbitPlayer.Settings: what a change may be, what the store holds) and the panel
-- (ReplicatedStorage.DalbitPlayer.Settings: a slider's value under the pointer, where the gear and the panel stand),
-- and driven by the offline tests (studio/player/tests/settings.luau). A Rules table is read from Kit.Settings.Client's
-- names (fromConfig): an attribute reader of ReplicatedStorage.DalbitPlayer.Config.Settings on a client, the table
-- itself on the server.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.SettingsRules. Mirror of
-- studio/player/client/SettingsRules.luau in the project folder.
local SettingsRules = {}

export type Rules = {
	kinds: { [string]: string }, -- a setting's name -> "number" (a slider: a volume) or "boolean" (a toggle)
	order: { string }, -- the sliders, then the toggles: the panel's order
	defaults: { [string]: any },
	min: number, -- a volume's range and step
	max: number,
	step: number,
}

-- The rules from `get`, which reads Kit.Settings.Client's values by name (Sliders, Toggles, Default_<name>, Min, Max,
-- Step).
function SettingsRules.fromConfig(get: (string) -> any): Rules
	local kinds, order, defaults = {}, {}, {}
	for _, set in { { get("Sliders"), "number" }, { get("Toggles"), "boolean" } } do
		for _, name in string.split(set[1], ",") do
			kinds[name] = set[2]
			table.insert(order, name)
			defaults[name] = get("Default_" .. name)
		end
	end
	return { kinds = kinds, order = order, defaults = defaults, min = get("Min"), max = get("Max"), step = get("Step") }
end

-- v on the nearest step from min, inside min..max
function SettingsRules.snap(r: Rules, v: number): number
	local steps = math.round((v - r.min) / r.step)
	return math.clamp(r.min + steps * r.step, r.min, r.max)
end

-- Whether `value` may be setting `name` (a known name, the setting's type, a finite number), and the value it becomes
-- (a number clamped and on a step).
function SettingsRules.check(r: Rules, name: any, value: any): (boolean, any)
	if type(name) ~= "string" then
		return false, nil
	end
	local kind = r.kinds[name]
	if kind == nil or type(value) ~= kind then
		return false, nil
	end
	if kind == "number" then
		if value ~= value or math.abs(value) == math.huge then
			return false, nil
		end
		return true, SettingsRules.snap(r, value)
	end
	return true, value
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
	end
	return values
end

-- the stored table of `values`: { v = version, <storeKey> = value, ... }
function SettingsRules.encode(r: Rules, values: { [string]: any }, version: number): { [string]: any }
	local stored: { [string]: any } = { v = version }
	for name in r.kinds do
		stored[SettingsRules.storeKey(name)] = values[name]
	end
	return stored
end

-- a setting's label: its name's words in capitals (ReduceMotion -> REDUCE MOTION)
function SettingsRules.label(name: string): string
	return string.upper((string.gsub(name, "(%l)(%u)", "%1 %2")))
end

-- a volume's share of its range (0 at min, 1 at max): a slider's fill
function SettingsRules.share(r: Rules, v: number): number
	return (v - r.min) / (r.max - r.min)
end

-- a volume as the whole percent of its range the slider shows
function SettingsRules.percent(r: Rules, v: number): number
	return math.round(SettingsRules.share(r, v) * 100)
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

-- the HUDs' scale for a viewport `viewH` px tall: its share of ReferenceHeight, within MinScale..MaxScale
function SettingsRules.scale(viewH: number, p): number
	return math.clamp(viewH / p.ReferenceHeight, p.MinScale, p.MaxScale)
end

-- The gear's step on the right edge: its index among the discs this player has in `edge` (Kit.Display.EdgeButtons,
-- comma-separated, upward from the dance disc's spot), counting `self` and every disc `has` names as had.
function SettingsRules.edgeStep(edge: string, self: string, has: (string) -> boolean): number
	local step = 0
	for _, name in string.split(edge, ",") do
		if name == self then
			return step + 1
		elseif has(name) then
			step += 1
		end
	end
	error("SettingsRules.edgeStep: " .. self .. " is not in " .. edge)
end

-- The gear disc in px of a screen screenW wide and screenH tall under the topbar's inset, at the HUD scale `s`: its
-- right edge, its centre's height and its diameter. The dance HUD's form: ButtonSize across, ScreenMargin in from the
-- right edge, its centre `step` times ButtonSize + ButtonGap above the screen's middle (the dance disc's spot). Where
-- that is above the screen (a short screen), it stands one column (ButtonSize + ButtonGap) further in, ScreenMargin
-- under the top, beside the discs it would cover, so it stays in reach.
function SettingsRules.gear(screenW: number, screenH: number, step: number, s: number, p): (number, number, number)
	local size, pitch = p.ButtonSize * s, (p.ButtonSize + p.ButtonGap) * s
	local right, centre = screenW - p.ScreenMargin * s, screenH / 2 - step * pitch
	local highest = p.ScreenMargin * s + size / 2
	if centre < highest then
		return right - pitch, highest, size
	end
	return right, centre, size
end

-- The panel beside the gear (px, as gear's): its right edge ButtonGap left of the gear, its height its content's
-- (contentH) at most the screen's less ScreenMargin over and under it, and its top centred on the gear, moved to stay
-- inside those margins.
function SettingsRules.panel(gearRight: number, gearCentre: number, size: number, contentH: number, screenH: number,
	s: number, p): (number, number, number)
	local margin = p.ScreenMargin * s
	local h = math.min(contentH, screenH - 2 * margin)
	local top = math.max(margin, math.min(gearCentre - h / 2, screenH - margin - h))
	return gearRight - size - p.ButtonGap * s, top, h
end

-- The rows of a dot drawing in Kit.Display's format (rows top to bottom, comma-separated, "#" a lit dot): its rows,
-- its columns and each lit dot's { row, column } from the top left.
function SettingsRules.dots(drawing: string): (number, number, { { number } })
	local rows = string.split(drawing, ",")
	local lit, columns = {}, 0
	for r, line in rows do
		columns = math.max(columns, #line)
		for c = 1, #line do
			if string.sub(line, c, c) == "#" then
				table.insert(lit, { r, c })
			end
		end
	end
	return #rows, columns, lit
end

return SettingsRules
