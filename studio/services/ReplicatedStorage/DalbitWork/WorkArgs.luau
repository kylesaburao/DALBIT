--!strict
-- WorkArgs: the server's check of a Request remote's arguments (docs/ops/rules.md "Remotes trust nothing"): each verb's argument
-- types, names and bounds, and the act a request counts as for the per-player rate limit. Pure Luau on plain values, no game
-- access and no requires, so the offline tests drive it (studio/services/ReplicatedStorage/DalbitWork/tests/args.luau).
-- ModuleScript at ReplicatedStorage.DalbitWork.WorkArgs.
--
--   WorkArgs.new(spec) -> Args   spec: { request (WorkNames.Request), panel (WorkNames.Panel), offer (WorkNames.Offer),
--       deckVerb (WorkNames.DeckVerb), pads (WorkConfig.Decks.Pads), maxTaps, maxText, separator } (each name table a
--       name -> name map)
--   args.check(verb, a, b) -> act?   the act (a string key) the request counts as when its arguments are well formed:
--       ClockIn (a: a chip id, text); ClockOut and Ready (none); Close (a: nil or a panel name); Do (a: an offer verb,
--       b: the offer's id, text) counted per a; Hold (a: the Step offer verb, b: the offer's id, text: the hold-begin press of a held step); Match (a, b: whole numbers: a plate's and a ticket's id); Call (a: nil, a ring
--       only, or a ticket's id); Mix (a: a list of at most maxTaps tap names, text; b: a method name, text); Assign (a: a whole number, b: a
--       grill key, text); Deck (a: a deck verb; b: Pad a pad name, Next a track key as text, Fade a finite number, else nil) counted per a, and a
--       Pad per its pad. Else nil. Text is a string of at most maxText characters. What a name or id means (is it a chip, a
--       tap, a method) is the handlers' to check against the config
--   args.acts() -> { string }        every act check can return, for the limiter's gaps
-- Types: Spec, Args.
local WorkArgs = {}

export type Spec = {
	request: { [string]: string },
	panel: { [string]: string },
	offer: { [string]: string },
	deckVerb: { [string]: string },
	pads: { string },
	maxTaps: number,
	maxText: number,
	separator: string,
}
export type Args = {
	check: (verb: unknown, a: unknown, b: unknown) -> string?,
	acts: () -> { string },
}

local function isName(set: { [string]: string }, value: unknown): boolean
	for _, name in set do
		if value == name then
			return true
		end
	end
	return false
end

local function isWhole(value: unknown): boolean
	return type(value) == "number" and value == value and value % 1 == 0 and math.abs(value) < math.huge
end

function WorkArgs.new(spec: Spec): Args
	local R, D = spec.request, spec.deckVerb
	local sep = spec.separator

	local function isText(value: unknown): boolean
		return type(value) == "string" and #value > 0 and #value <= spec.maxText
	end

	local function taps(value: unknown): boolean
		if type(value) ~= "table" then
			return false
		end
		local list = value :: { unknown }
		if #list > spec.maxTaps then
			return false
		end
		local n = 0
		for k, tap in list do
			n += 1
			if k ~= n or not isText(tap) then
				return false -- not an array of text
			end
		end
		return true
	end

	local function deck(a: unknown, b: unknown): string?
		if not isName(D, a) then
			return nil
		end
		local act = R.Deck .. sep .. (a :: string)
		if a == D.Pad then
			return if isText(b) and table.find(spec.pads, b :: string) ~= nil then act .. sep .. (b :: string) else nil
		elseif a == D.Next then
			return if isText(b) then act else nil
		elseif a == D.Fade then
			return if type(b) == "number" and b == b and math.abs(b) < math.huge then act else nil
		end
		return if b == nil then act else nil
	end

	local function check(verb: unknown, a: unknown, b: unknown): string?
		if not isName(R, verb) then
			return nil
		end
		local v = verb :: string
		if v == R.ClockIn then
			return if isText(a) then v else nil
		elseif v == R.ClockOut or v == R.Ready then
			return v
		elseif v == R.Close then
			return if a == nil or isName(spec.panel, a) then v else nil
		elseif v == R.Do then
			return if isName(spec.offer, a) and isText(b) then v .. sep .. (a :: string) else nil
		elseif v == R.Hold then
			return if a == spec.offer.Step and isText(b) then v else nil
		elseif v == R.Match then
			return if isWhole(a) and isWhole(b) then v else nil
		elseif v == R.Call then
			return if a == nil or isWhole(a) then v else nil
		elseif v == R.Mix then
			return if taps(a) and isText(b) then v else nil
		elseif v == R.Assign then
			return if isWhole(a) and isText(b) then v else nil
		end
		return deck(a, b)
	end

	local function acts(): { string }
		local out: { string } = {}
		for _, name in spec.request do
			if name ~= R.Do and name ~= R.Deck then
				table.insert(out, name)
			end
		end
		for _, name in spec.offer do
			table.insert(out, R.Do .. sep .. name)
		end
		for _, name in D do
			table.insert(out, R.Deck .. sep .. name)
		end
		for _, pad in spec.pads do
			table.insert(out, R.Deck .. sep .. D.Pad .. sep .. pad)
		end
		return out
	end

	return { check = check, acts = acts }
end

return WorkArgs
