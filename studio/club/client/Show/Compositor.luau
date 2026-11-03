--!strict
-- The show core's compositor (brief 41 item 6): the one place layers on a scalar channel combine, and the guard that
-- keeps one final writer per channel (I03, acceptance A07). A port of the reference's psc/compositor.py.
--
-- API:
--   composeScalar(base: number, layers: { Layer }, hardMax: number, accessibilityMax: number) -> number: applies the
--     layers to base in (priority, id) order, ids compared by byte (code point order for UTF-8), which is a total
--     order because ids are unique. Replace sets the value, Multiply and Add combine with it, Cap lowers the
--     ceiling and never raises it. The ceiling starts at min(hardMax, accessibilityMax), so no layer, a staff
--     override included, can lift a value past the hard or accessibility cap, and a cap survives a later Replace.
--     The value is clamped once, at the end, to [0, ceiling]. The caller's layers are not reordered.
--   newWriterGuard() -> WriterGuard: a fresh guard, owned by its caller:
--     guard.claim(channel: string, writerId: string) -> Outcome<string>: makes writerId the channel's final writer
--       and returns it; claiming again with the same id succeeds; a different id while the channel is held fails
--       with Reason WriterConflict, and the holder is unchanged;
--     guard.release(channel: string, writerId: string) -> Outcome<string>: frees the channel when writerId holds it;
--       releasing a channel another writer holds fails with WriterConflict; releasing a free channel succeeds;
--     guard.owner(channel: string) -> string?: the channel's writer, nil when free.
-- Invalid composeScalar input (a non-finite or negative base, cap or layer value, a duplicate layer id, an unknown
-- op) raises an error naming the function, as the reference raises ValueError: a layer set is configuration, checked
-- where it is built. A writer conflict is a runtime condition, so the guard returns it as an Outcome.
-- Pure: no Roblox API, no Kit; a guard's map lives in the guard. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Compositor. Mirror of studio/club/client/Show/Compositor.luau.
local ShowTypes = require("./ShowTypes")
local ShowNames = require("./ShowNames")

type Layer = ShowTypes.Layer
type Outcome<T> = ShowTypes.Outcome<T>

export type WriterGuard = {
	claim: (channel: string, writerId: string) -> Outcome<string>,
	release: (channel: string, writerId: string) -> Outcome<string>,
	owner: (channel: string) -> string?,
}

local LAYER_OP = ShowNames.LayerOp

local Compositor = {}

local function fail(name: string, what: string): never
	error("Compositor." .. name .. ": " .. what, 3)
end

local function finiteNonNegative(x: number): boolean
	return x >= 0 and x < math.huge -- false for NaN
end

local function before(a: Layer, b: Layer): boolean
	if a.priority ~= b.priority then
		return a.priority < b.priority
	end
	return a.id < b.id
end

-- a copy of the layers in application order; errors on a duplicate id or an invalid value
local function ordered(layers: { Layer }): { Layer }
	local seen: { [string]: boolean } = {}
	local out = table.create(#layers)
	for i, layer in layers do
		if seen[layer.id] ~= nil then
			fail("composeScalar", "duplicate layer id " .. layer.id)
		end
		if not finiteNonNegative(layer.value) then
			fail("composeScalar", "invalid value on layer " .. layer.id)
		end
		seen[layer.id] = true
		out[i] = layer
	end
	table.sort(out, before)
	return out
end

function Compositor.composeScalar(base: number, layers: { Layer }, hardMax: number, accessibilityMax: number): number
	if not (finiteNonNegative(base) and finiteNonNegative(hardMax) and finiteNonNegative(accessibilityMax)) then
		fail("composeScalar", "base and caps must be finite and non-negative")
	end
	local cap = math.min(hardMax, accessibilityMax)
	if #layers == 0 then
		-- no layers: the same clamp without the ordered copy, so a per-frame caller allocates nothing
		return math.min(base, cap)
	end
	local value = base
	for _, layer in ordered(layers) do
		local op = layer.op
		if op == LAYER_OP.Replace then
			value = layer.value
		elseif op == LAYER_OP.Multiply then
			value *= layer.value
		elseif op == LAYER_OP.Add then
			value += layer.value
		elseif op == LAYER_OP.Cap then
			cap = math.min(cap, layer.value)
		else
			fail("composeScalar", "unknown op on layer " .. layer.id)
		end
	end
	return math.min(math.max(value, 0), cap)
end

function Compositor.newWriterGuard(): WriterGuard
	local writers: { [string]: string } = {}

	local function claim(channel: string, writerId: string): Outcome<string>
		local holder = writers[channel]
		if holder ~= nil and holder ~= writerId then
			return { ok = false, reason = ShowNames.Reason.WriterConflict }
		end
		writers[channel] = writerId
		return { ok = true, value = writerId }
	end

	local function release(channel: string, writerId: string): Outcome<string>
		local holder = writers[channel]
		if holder ~= nil and holder ~= writerId then
			return { ok = false, reason = ShowNames.Reason.WriterConflict }
		end
		writers[channel] = nil
		return { ok = true, value = writerId }
	end

	local function owner(channel: string): string?
		return writers[channel]
	end

	return table.freeze({ claim = claim, release = release, owner = owner })
end

return table.freeze(Compositor)
