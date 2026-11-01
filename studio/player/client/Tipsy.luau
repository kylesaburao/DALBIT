--!strict
-- The tipsy level machine (6b3-D; brief 22 item 43, brief 31 6b3-D; contract C5,
-- docs/detail-notes/6b/6b3-c5-tipsy.md): pure Luau on plain values, no Roblox API, every time passed in (server
-- seconds). Its rules are Kit.Food.Tipsy (`rules` below), passed to each call. The server tracker keeps one State per
-- character Model (a player's or an NPC's) and writes the level to the model's Kit.Food.Tipsy.LevelAttribute, the
-- shots to its ShotsAttribute and the next drop's time to its DropAtAttribute; every client reads them and asks
-- `effects` what to show, and the drinker's indicator ring asks `amount`. Driven by the
-- offline tests (studio/player/tests/tipsy.luau).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.Tipsy. Mirror of studio/player/client/Tipsy.luau in the project folder.
--
-- The rules (the user's):
--   - shots add up; level n is reached at threshold(n), the sum of the first n Steps (3, 5, 7, 8): 0 sober to
--     #Steps, never beyond. Shots stop at the top level's threshold;
--   - an event's shots are trusted as sent: the sender has already weighed the drink by its item (Shots: a soju shot
--     1, a beer or somaek 2; shotsFor) and split it over its sips. Only alcoholic drinks send events; an event with no
--     positive shots is ignored and touches neither clock;
--   - the quick window: a drink whose first event comes at most QuickWindow seconds after the previous drink's last
--     event counts QuickFactor times, all its sips alike. Events sharing a `drink` id are sips of one drink (the factor
--     is decided at its first and kept); an event with no id is a whole drink of its own (a swig from the bottle);
--   - at level 1 or above, DecayPeriod seconds without a counted event lower one level, and each drop starts the next
--     period. A drop to level L >= 1 leaves the shots DropMargin under level L + 1's threshold ("near the top of that
--     level", the user), so one more drink is straight back up; the drop to 0 clears the shots, so level n is sober
--     exactly n periods after the last counted drink (SPINNING in #Steps periods);
--   - at level 0, shots that never reached TIPSY clear after SettlePeriod seconds (longer than DecayPeriod) without a
--     counted event, so paced drinks more than a DecayPeriod apart still build to TIPSY;
--   - decay is applied lazily: settle(state, rules, now) brings the state to `now` however long it sat, and drink
--     settles to the event's time first. nextDrop says when the level next falls (or level 0's shots clear), for the
--     tracker's timer.
--
-- API:
--   new() -> State                                       sober
--   threshold(rules, level) -> number                    shots that reach `level` (0 at 0)
--   levelOf(rules, shots) -> number
--   maxLevel(rules) -> number                            #rules.Steps
--   shotsFor(rules, item, servings?) -> number           an item's weighed shots (Shots[item] x servings, servings 1
--                                                        by default); 0 when it isn't alcoholic. For the senders
--   event(rules, kind, item, at, servings?, drink?) -> Drink   { kind, shots = shotsFor(rules, item, servings), at,
--                                                        drink }: the NPC side's way to build one as Eat does
--   drink(state, rules, event) -> (level, counted)       settles to event.at, then adds; counted 0 = ignored
--   settle(state, rules, now) -> level                   applies the decay due by `now`
--   nextDrop(state, rules, now) -> number?               the time of the next drop (a DecayPeriod after the clock),
--                                                        or of level 0's shots clearing (a SettlePeriod after it);
--                                                        nil once no shots are left
--   decayProgress(rules, level, dropAt, now) -> number   the share of the current level's DecayPeriod still left
--                                                        before dropAt (nextDrop's time): 1 just after a drink or a
--                                                        drop, 0 at the drop; 0 when sober or with no drop to come
--   amount(rules, shots, level, dropAt?, now) -> number  the tipsy meter, 0 (no shots) to 1 (SPINNING's threshold):
--                                                        shots over threshold(maxLevel), moving linearly from now
--                                                        to dropAt toward the shots that drop leaves (settle's), so it
--                                                        rises at once on a drink, drains smoothly and is continuous
--                                                        across each drop. With no dropAt, or a non-finite dropAt or
--                                                        now, the undrained shots' share. The indicator's ring
--                                                        (TipsyClient on the client)
--   feed(state, rules, event) -> (level, changed, counted)   drink, and whether the level differs from the one last
--                                                        reported (state.level, which it updates): the tracker writes
--                                                        the level when changed
--   tick(state, rules, now) -> (level, changed)          settle, reported the same way: the tracker's drop timer
--   name(rules, level) -> string?                        TIPSY, MERRY, WOBBLY, SPINNING; nil at 0
--   effects(rules, level, reduceMotion) -> Effects       each effect from its gate; MotionEffects off under REDUCE MOTION
--   heightScale(rules, hipHeight) -> number              a rig's height scale, its HipHeight over Walk.Hip (1 when the
--                                                        HipHeight isn't a positive number)
--   walkSpeed(rules, scale?) -> number                   the wobbly walk's speed at rate 1, Walk.Stride / Walk.Cycle
--                                                        times the height scale (1 by default): the WalkSpeed that
--                                                        keeps its feet planted
--   walkRate(rules, speed, scale?) -> number             the rate that keeps the feet planted at `speed`
--   hiccupGap(rules, u) -> number                        seconds to the next hiccup for a uniform u in [0, 1]:
--                                                        Hiccup.MinGap to Hiccup.MaxGap
local Tipsy = {}

-- the lowest level each effect shows at (Kit.Food.Tipsy.Effects)
export type Gates = {
	Cheeks: number,
	Hiccups: number,
	Sway: number,
	Blur: number,
	Walk: number,
	Swirl: number,
}

-- what shows at a level: cheeks, hiccups and the walk for everyone to see, the sway, blur and swirl on the drinker's
-- own screen
export type Effects = {
	Cheeks: boolean,
	Hiccups: boolean,
	Sway: boolean,
	Blur: boolean,
	Walk: boolean,
	Swirl: boolean,
}

export type Rules = {
	Steps: { number },
	Names: { string },
	Shots: { [string]: number },
	QuickWindow: number,
	QuickFactor: number,
	DecayPeriod: number,
	SettlePeriod: number,
	DropMargin: number,
	LevelAttribute: string,
	ShotsAttribute: string,
	DropAtAttribute: string,
	Effects: Gates,
	MotionEffects: { [string]: boolean },
	ReduceMotion: string,
	Walk: Walk,
	Hiccup: Hiccup,
}

-- the wobbly walk's stride (Kit.Food.Tipsy.Walk): Stride studs each Cycle seconds at rate 1 on a rig of HipHeight Hip
export type Walk = { Stride: number, Cycle: number, Hip: number }

-- the hiccups' timing (Kit.Food.Tipsy.Hiccup): seconds between two
export type Hiccup = { MinGap: number, MaxGap: number }

-- one alcoholic sip or swig (C5): the held kind (a Hand drink kind; not read here), its shots already weighed and
-- before the quick factor, the server time, and the drink it belongs to (sips of one glass share it; nil: a whole drink)
export type Drink = { kind: string, shots: number, at: number, drink: string? }

-- one drinker's machine: the shots so far, the last counted event's time (the quick window's start), the drink it
-- belonged to and that drink's factor, the decay clock (the last counted event or drop; nil once no shots are left) and the level
-- last reported by feed or tick
export type State = { shots: number, lastAt: number?, drink: string?, factor: number, clock: number?, level: number }

local function finite(x: number): boolean
	return x == x and math.abs(x) ~= math.huge
end

function Tipsy.new(): State
	return { shots = 0, lastAt = nil, drink = nil, factor = 1, clock = nil, level = 0 }
end

function Tipsy.maxLevel(rules: Rules): number
	return #rules.Steps
end

function Tipsy.threshold(rules: Rules, level: number): number
	local sum = 0
	for i = 1, math.min(level, #rules.Steps) do
		sum += rules.Steps[i]
	end
	return sum
end

function Tipsy.levelOf(rules: Rules, shots: number): number
	local level, sum = 0, 0
	for i, step in rules.Steps do
		sum += step
		if shots < sum then
			break
		end
		level = i
	end
	return level
end

function Tipsy.shotsFor(rules: Rules, item: string, servings: number?): number
	local per = rules.Shots[item]
	local n = if servings ~= nil then servings else 1
	if per == nil or not finite(n) or n <= 0 then
		return 0
	end
	return per * n
end

function Tipsy.event(rules: Rules, kind: string, item: string, at: number, servings: number?, drink: string?): Drink
	return { kind = kind, shots = Tipsy.shotsFor(rules, item, servings), at = at, drink = drink }
end

-- seconds the shots hold at `level` before its next drop: a DecayPeriod at a reached level, the longer SettlePeriod
-- for shots that never reached TIPSY
local function periodAt(rules: Rules, level: number): number
	return if level > 0 then rules.DecayPeriod else rules.SettlePeriod
end

-- the shots left once `level`'s period runs out: DropMargin under its threshold from level 2 up, none from TIPSY or
-- below it
local function afterDrop(rules: Rules, level: number): number
	return if level > 1 then Tipsy.threshold(rules, level) - rules.DropMargin else 0
end

function Tipsy.settle(state: State, rules: Rules, now: number): number
	local clock = state.clock
	while clock ~= nil and state.shots > 0 do
		local level = Tipsy.levelOf(rules, state.shots)
		local period = periodAt(rules, level)
		if now - clock < period then
			break
		end
		state.shots = afterDrop(rules, level)
		clock += period
	end
	state.clock = if state.shots > 0 then clock else nil
	return Tipsy.levelOf(rules, state.shots)
end

function Tipsy.drink(state: State, rules: Rules, event: Drink): (number, number)
	local level = Tipsy.settle(state, rules, event.at)
	if not finite(event.shots) or event.shots <= 0 or not finite(event.at) then
		return level, 0
	end
	local lastAt = state.lastAt
	local at = if lastAt ~= nil then math.max(event.at, lastAt) else event.at -- server time: never before the last
	local sameDrink = event.drink ~= nil and event.drink == state.drink
	if not sameDrink then
		state.factor = if lastAt ~= nil and at - lastAt <= rules.QuickWindow then rules.QuickFactor else 1
	end
	local counted = event.shots * state.factor
	state.shots = math.min(state.shots + counted, Tipsy.threshold(rules, Tipsy.maxLevel(rules)))
	state.lastAt = at
	state.drink = event.drink
	state.clock = at
	return Tipsy.levelOf(rules, state.shots), counted
end

function Tipsy.nextDrop(state: State, rules: Rules, now: number): number?
	Tipsy.settle(state, rules, now)
	local clock = state.clock
	if clock == nil then
		return nil
	end
	return clock + periodAt(rules, Tipsy.levelOf(rules, state.shots))
end

function Tipsy.decayProgress(rules: Rules, level: number, dropAt: number?, now: number): number
	if level <= 0 or dropAt == nil or not finite(dropAt) or not finite(now) or rules.DecayPeriod <= 0 then
		return 0
	end
	return math.clamp((dropAt - now) / rules.DecayPeriod, 0, 1)
end

function Tipsy.amount(rules: Rules, shots: number, level: number, dropAt: number?, now: number): number
	local total = Tipsy.threshold(rules, Tipsy.maxLevel(rules))
	if not finite(shots) or shots <= 0 or total <= 0 then
		return 0
	end
	local period = periodAt(rules, level)
	if dropAt == nil or not finite(dropAt) or not finite(now) or not finite(level) or period <= 0 then
		return math.clamp(shots / total, 0, 1)
	end
	local after = math.min(afterDrop(rules, level), shots)
	local left = math.clamp((dropAt - now) / period, 0, 1)
	return math.clamp((after + (shots - after) * left) / total, 0, 1)
end

function Tipsy.feed(state: State, rules: Rules, event: Drink): (number, boolean, number)
	local level, counted = Tipsy.drink(state, rules, event)
	local changed = level ~= state.level
	state.level = level
	return level, changed, counted
end

function Tipsy.tick(state: State, rules: Rules, now: number): (number, boolean)
	local level = Tipsy.settle(state, rules, now)
	local changed = level ~= state.level
	state.level = level
	return level, changed
end

function Tipsy.name(rules: Rules, level: number): string?
	return rules.Names[level]
end

function Tipsy.effects(rules: Rules, level: number, reduceMotion: boolean): Effects
	local gates, motion = rules.Effects, rules.MotionEffects
	local function shows(gate: number, isMotion: boolean?): boolean
		return level >= gate and not (reduceMotion and isMotion == true)
	end
	return {
		Cheeks = shows(gates.Cheeks, motion.Cheeks),
		Hiccups = shows(gates.Hiccups, motion.Hiccups),
		Sway = shows(gates.Sway, motion.Sway),
		Blur = shows(gates.Blur, motion.Blur),
		Walk = shows(gates.Walk, motion.Walk),
		Swirl = shows(gates.Swirl, motion.Swirl),
	}
end

function Tipsy.heightScale(rules: Rules, hipHeight: number): number
	if not finite(hipHeight) or hipHeight <= 0 then
		return 1
	end
	return hipHeight / rules.Walk.Hip
end

function Tipsy.walkSpeed(rules: Rules, scale: number?): number
	local s = if scale ~= nil and finite(scale) and scale > 0 then scale else 1
	return rules.Walk.Stride / rules.Walk.Cycle * s
end

function Tipsy.walkRate(rules: Rules, speed: number, scale: number?): number
	if not finite(speed) or speed <= 0 then
		return 0
	end
	return speed / Tipsy.walkSpeed(rules, scale)
end

function Tipsy.hiccupGap(rules: Rules, u: number): number
	local h = rules.Hiccup
	local t = if finite(u) then math.clamp(u, 0, 1) else 0
	return h.MinGap + (h.MaxGap - h.MinGap) * t
end

return Tipsy
