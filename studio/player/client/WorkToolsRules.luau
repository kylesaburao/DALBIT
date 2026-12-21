--!strict
-- WorkToolsRules: the work tools' use press as rules (brief 61 item 88; mech-design.md section 2 "The use press",
-- "Targets", "A wrong tool", "Holds are held uses", and section 5): what a pick box's key means for this player now,
-- what a press on it does with the tool out, PASS's two-step MATCH, the bell's ticket, and the gamepad's right-stick
-- step along a row. Pure Luau, no Roblox API and no requires: the work rules and names are passed in (the place's
-- DalbitWork can't be required offline from here), so the offline test drives it (studio/player/tests/work_tools.luau).
-- WorkTools is its runtime glue.
--
--   WorkToolsRules.new(deps) -> Rules
--     deps.gear     WorkGearRules (parseTarget, offerFor, toolOk, toolFor)
--     deps.target   WorkGearNames.Target
--     deps.request  WorkNames.Request
--     deps.match    JobRules.match(plateId, ticketId) -> boolean
--     deps.held     (step) -> boolean: the step is a held one (LineRules.holdOf(step) ~= nil, as WorkPrompts reads it)
--     deps.big      the target kinds whose candidate centre is the offer's point, not the pick box's (Table, LiftRack)
--   rules.resolve(key, offers, pass) -> Resolved?
--       what a pick box's key takes now: { kind = Kind.Offer, key, offer, held } for a current offer
--       (WorkGearRules.offerFor), { kind = Kind.Plate | Kind.Ticket, key, id } for a plate or ticket on this player's
--       PASS (pass nil: not a PASS worker, nothing), { kind = Kind.Bell, key } for every worker; nil for anything else
--   rules.toolOf(r) -> string?        the tool the press takes: the offer's tool, else WorkGearRules.toolFor of its verb
--                                     (Match for a plate or ticket, Call for the bell)
--   rules.press(r, heldTool, two) -> Action
--       the act of a use press on r with heldTool out. A wrong tool is { act = Act.Wrong } and changes nothing. An offer
--       is Act.Do { verb, id }, or Act.Hold { verb, id } when it is held (the glue sends Hold, then the one Do at the
--       release or the cap). A plate picks it (Act.Pick, id) or, picked already, unpicks it (Act.Unpick). A ticket with
--       a plate picked is Act.Match { plate, ticket, right } and unpicks; with none, Act.None. The bell is Act.Call
--       { ticket } at any time: it rings for everyone near, and ticket (the last right MATCH sent, else nil) is the
--       tray it calls
--   rules.twoStep() -> TwoStep         the PASS's two-step state { picked: number?, matched: number? }, which press updates
--   rules.prune(two, pass)             drops a picked plate or a matched ticket no longer on the PASS
--   rules.centre(r, boxCentre) -> Vec  a candidate's centre: the offer's point for deps.big kinds, else the box's
--   rules.flick(rest, x, y, dead) -> (number, boolean)
--       the right stick's step: -1 or 1 when the stick was at rest and x now passes dead (and leads y), else 0; and
--       whether the stick is at rest now (both axes within dead)
--   rules.step(ordered, current, dir) -> string?
--       the key dir steps to along ordered (left to right on screen): the neighbour of current, held at either end; from
--       a key not in ordered, the first (dir 1) or last (dir -1); nil for an empty row
--   WorkToolsRules.holdBy(object, kind, code, touch, none) -> the input a held use ends on: a touch's own InputObject
--       (kind == touch; each finger is its own, so lifting another ends nothing), else its KeyCode when it has one
--       (code ~= none: a key or a gamepad button), else its UserInputType (a mouse button). The glue passes an input's
--       InputObject, UserInputType and KeyCode, with Enum.UserInputType.Touch and Enum.KeyCode.None, at its begin and
--       its end; the hold ends when the two agree
--   WorkToolsRules.updateAim(state, key, resolved) -> repaint, keyChanged   a refreshed resolution can change the word
--       without changing the key. WorkToolsAim keeps each resolution until the box or State changes.
--   WorkToolsRules.rootOf(humanoidRoot, namedRoot) -> the character's root for aim and reach: the Humanoid's RootPart,
--       else the character's own HumanoidRootPart child (the glue reads both again as each child arrives, so a root part
--       that arrives after the Humanoid is found); nil while neither is there
-- Names: WorkToolsRules.Kind, Act, Why. Types: Vec, OfferBase, Offer, PassLite, Resolved, Action, TwoStep, Deps, Rules.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.WorkToolsRules. Mirror of studio/player/client/WorkToolsRules.luau.
local WorkToolsRules = {}

WorkToolsRules.Kind = table.freeze({ Offer = "Offer", Plate = "Plate", Ticket = "Ticket", Bell = "Bell" })
WorkToolsRules.Act = table.freeze({
	None = "None",
	Wrong = "Wrong",
	Do = "Do",
	Hold = "Hold",
	Pick = "Pick",
	Unpick = "Unpick",
	Match = "Match",
	Call = "Call",
})
WorkToolsRules.Why = table.freeze({ NoPick = "NoPick" })

local Kind, Act, Why = WorkToolsRules.Kind, WorkToolsRules.Act, WorkToolsRules.Why

export type Vec = { number }
-- an offer as the State gives it, with the tool it takes and its target's key (WorkGearRules' Targeted)
export type OfferBase = {
	id: string,
	verb: string,
	step: string?,
	at: Vec,
	hold: number?,
	tool: string?,
}
export type Offer = OfferBase & { target: string? }
export type PassLite = { plates: { { id: number } }, tickets: { { id: number } } }
export type Resolved = { kind: string, key: string, offer: Offer?, held: boolean, id: number? }
export type Action = {
	act: string,
	verb: string?,
	id: string?,
	plate: number?,
	ticket: number?,
	right: boolean?,
	why: string?,
}
export type TwoStep = { picked: number?, matched: number? }
export type Gear = {
	parseTarget: (key: string) -> (string?, string?),
	offerFor: (offers: { Offer }, key: string) -> Offer?,
	toolOk: (offerTool: string?, heldTool: string?) -> boolean,
	toolFor: (verb: string, step: string?, method: string?) -> string?,
}
export type Deps = {
	gear: Gear,
	target: { [string]: string },
	request: { [string]: string },
	match: (plateId: number, ticketId: number) -> boolean,
	held: (step: string) -> boolean,
	big: { string },
}
export type Rules = {
	resolve: (key: string, offers: { Offer }, pass: PassLite?) -> Resolved?,
	toolOf: (r: Resolved) -> string?,
	press: (r: Resolved, heldTool: string?, two: TwoStep) -> Action,
	twoStep: () -> TwoStep,
	prune: (two: TwoStep, pass: PassLite?) -> (),
	centre: (r: Resolved, boxCentre: Vec) -> Vec,
	flick: (rest: boolean, x: number, y: number, dead: number) -> (number, boolean),
	step: (ordered: { string }, current: string?, dir: number) -> string?,
}

export type AimState = { aimedKey: string?, resolved: Resolved? }

function WorkToolsRules.updateAim(state: AimState, key: string?, resolved: Resolved?): (boolean, boolean)
	local changed = key ~= state.aimedKey
	local repaint = changed or resolved ~= state.resolved
	state.aimedKey, state.resolved = key, resolved
	return repaint, changed
end

function WorkToolsRules.rootOf<P>(humanoidRoot: P?, namedRoot: P?): P?
	return if humanoidRoot ~= nil then humanoidRoot else namedRoot
end

function WorkToolsRules.holdBy<O, K, C>(object: O, kind: K, code: C, touch: K, none: C): O | K | C
	if kind == touch then
		return object
	end
	return if code ~= none then code else kind
end

local NONE: Action = table.freeze({ act = Act.None })
local WRONG: Action = table.freeze({ act = Act.Wrong })

local function has(list: { { id: number } }, id: number): boolean
	for _, row in list do
		if row.id == id then
			return true
		end
	end
	return false
end

-- a pick box's id as a whole number (WorkArgs takes Match's and Call's ids as whole numbers), else nil
local function wholeId(id: string?): number?
	if id == nil then
		return nil
	end
	local n = tonumber(id)
	if n == nil or n ~= math.floor(n) then
		return nil
	end
	return n
end

function WorkToolsRules.new(deps: Deps): Rules
	local T, R, gear = deps.target, deps.request, deps.gear
	local big: { [string]: boolean } = {}
	for _, k in deps.big do
		big[k] = true
	end
	local rules = {} :: Rules

	function rules.resolve(key: string, offers: { Offer }, pass: PassLite?): Resolved?
		local kind, rawId = gear.parseTarget(key)
		if kind == nil then
			return nil
		end
		if pass ~= nil and (kind == T.Plate or kind == T.Ticket) then
			local id = wholeId(rawId)
			local list = if kind == T.Plate then pass.plates else pass.tickets
			if id == nil or not has(list, id) then
				return nil
			end
			return { kind = if kind == T.Plate then Kind.Plate else Kind.Ticket, key = key, held = false, id = id }
		elseif kind == T.Bell then
			return { kind = Kind.Bell, key = key, held = false }
		end
		local offer = gear.offerFor(offers, key)
		if offer == nil then
			return nil
		end
		local held = offer.step ~= nil and deps.held(offer.step)
		return { kind = Kind.Offer, key = key, offer = offer, held = held }
	end

	function rules.toolOf(r: Resolved): string?
		local offer = r.offer
		if offer ~= nil then
			if offer.tool ~= nil then
				return offer.tool
			end
			return gear.toolFor(offer.verb, offer.step)
		end
		if r.kind == Kind.Bell then
			return gear.toolFor(R.Call)
		end
		return gear.toolFor(R.Match)
	end

	function rules.press(r: Resolved, heldTool: string?, two: TwoStep): Action
		if not gear.toolOk(rules.toolOf(r), heldTool) then
			return WRONG
		end
		local offer = r.offer
		if offer ~= nil then
			return { act = if r.held then Act.Hold else Act.Do, verb = offer.verb, id = offer.id }
		end
		local id = r.id
		if r.kind == Kind.Plate and id ~= nil then
			if two.picked == id then
				two.picked = nil
				return { act = Act.Unpick, plate = id }
			end
			two.picked = id
			return { act = Act.Pick, plate = id }
		elseif r.kind == Kind.Ticket and id ~= nil then
			local plate = two.picked
			if plate == nil then
				return { act = Act.None, why = Why.NoPick }
			end
			two.picked = nil
			local right = deps.match(plate, id)
			if right then
				two.matched = id
			end
			return { act = Act.Match, plate = plate, ticket = id, right = right }
		elseif r.kind == Kind.Bell then
			return { act = Act.Call, ticket = two.matched }
		end
		return NONE
	end

	function rules.twoStep(): TwoStep
		return { picked = nil, matched = nil }
	end

	function rules.prune(two: TwoStep, pass: PassLite?)
		local picked = two.picked
		if picked ~= nil and (pass == nil or not has(pass.plates, picked)) then
			two.picked = nil
		end
		-- a matched ticket leaves the PASS's Ready list at once (it is the tray's now), so only a lost PASS drops it
		if pass == nil then
			two.matched = nil
		end
	end

	function rules.centre(r: Resolved, boxCentre: Vec): Vec
		local offer = r.offer
		local kind = gear.parseTarget(r.key)
		if offer ~= nil and kind ~= nil and big[kind] == true then
			return offer.at
		end
		return boxCentre
	end

	function rules.flick(rest: boolean, x: number, y: number, dead: number): (number, boolean)
		local ax, ay = math.abs(x), math.abs(y)
		local nowRest = ax <= dead and ay <= dead
		if rest and ax > dead and ax >= ay then
			return if x > 0 then 1 else -1, nowRest
		end
		return 0, nowRest
	end

	function rules.step(ordered: { string }, current: string?, dir: number): string?
		local n = #ordered
		if n == 0 then
			return nil
		end
		local at = if current ~= nil then table.find(ordered, current) else nil
		if at == nil then
			return if dir < 0 then ordered[n] else ordered[1]
		end
		return ordered[math.clamp(at + dir, 1, n)]
	end

	return rules
end

return table.freeze(WorkToolsRules)
