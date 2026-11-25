--!strict
-- PhaseRule: one function family that places each member of an ordered group in a cycle by rule (brief 85 item 3),
-- generalising LaserSync.offset's place-to-lag idea (a laser's place in its layout gives its lag) from lasers to every
-- layer and every named order. "Phase" here is a place in a cycle, not the laser score's song phase (LaserNames.Phase).
-- Seeded and repeatable: a function of the rule, the rank and the count alone, never per-fixture random (no
-- KeyedRandom).
--   unison     every rank at 0
--   chase      rank r of n at span * r / n of the cycle (span 1: one full turn), with pointers spread evenly or mirrored
--   wave       the same as chase over a share of a turn (span 0.5: a half-cycle wave)
--   mirror     by distance from the mirror line: the pair nearest the line first
--   odd_even   even ranks at 0, odd ranks half a cycle on
--   blocks     each block a chase step (the stadium's eight)
-- reverseEachRun turns the direction on the slot's even runs in a section; bounce runs every second cycle back; halves
-- fires one side of the named order a cycle, in turn.
-- API:
--   PhaseRule.place(rule, rank, count, run) -> number
--     the 0-based rank's place in its cycle, in cycles [0, 1); run is the SongRun.run (its reversal)
--   PhaseRule.step(grid, place, beatsIn) -> (boolean, number)
--     whether a member at place fires at beatsIn on grid (its step, lap, offset, fire length, skipped cycle and latch),
--     and the steps since it last fired (the tail level reads 1); allocates nothing
--   PhaseRule.patch(rule, patch) -> PhaseRule
--     a variant's patch on a rule: each field the patch sets replaces the rule's
-- Pure: no Roblox API, no Kit. Test (its package): studio/club/tests/show/coord_phaserule.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.PhaseRule. Mirror of studio/club/client/Show/Coord/PhaseRule.luau.
local CoordStub = require("./CoordStub")
local CoordTypes = require("./CoordTypes")

type Rule = CoordTypes.PhaseRule
type Grid = CoordTypes.Grid

local PhaseRule = {}

function PhaseRule.place(rule: Rule, rank: number, count: number, run: number): number
	return CoordStub.notBuilt(rule, rank, count, run)
end

function PhaseRule.step(grid: Grid, place: number, beatsIn: number): (boolean, number)
	return CoordStub.notBuilt(grid, place, beatsIn)
end

function PhaseRule.patch(rule: Rule, patch: CoordTypes.RulePatch): Rule
	return CoordStub.notBuilt(rule, patch)
end

return table.freeze(PhaseRule)
