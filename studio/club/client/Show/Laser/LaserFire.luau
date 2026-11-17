--!strict
-- LaserFire: whether a fired beam is on at a frame (brief 76 items 1, 2 and 9): outside intro and calm a shape's beams
-- fire in short bursts on the beat instead of staying lit while they move. The rule by phase: intro and calm steady
-- (always on); main a burst of OnBeats.Main every EveryBeats.Main beats; a build's bursts quicken bar by bar from
-- BuildEveryBeats.From to BuildEveryBeats.To; a drop's bursts at DropBurstRate a second. A fired beam snaps fully on
-- and cuts off with no fade (item 9).
--
-- isOn returns true for every frame for now: every beam stays lit throughout. The fire package fills in the rule above;
-- its callers read only isOn.
--
-- API:
--   LaserFire.isOn(tuning, fire, frame) -> boolean   whether a beam drawn in this frame is on: fire is the stretch's
--                                                   firing record (LaserDraw.Step.fire, nil: steady), frame its
--                                                   timing (LaserField.Frame)
-- Types: Tuning (Kit.LaserEngine.Fire), Fire (a stretch's firing record).
-- Pure: no Roblox API, no Kit, no random source. Allocation: none. State: none. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Laser.LaserFire. Mirror of studio/club/client/Show/Laser/LaserFire.luau. Test:
-- studio/club/tests/show/laser_shape_wiring.luau.
local LaserFieldTypes = require("./LaserFieldTypes")
local LaserNames = require("./LaserNames")

-- Kit.LaserEngine.Fire
export type Tuning = {
	OnBeats: { Main: number, Build: number, Drop: number },
	EveryBeats: { Main: number },
	BuildEveryBeats: { From: number, To: number },
	DropBurstRate: number,
}
-- a stretch's firing record: the phase whose rule it fires by, and the bars its rule counts over (a build's ramp runs
-- from firstBar across bars)
export type Fire = { phase: LaserNames.Phase, firstBar: number, bars: number }

local LaserFire = {}

function LaserFire.isOn(_tuning: Tuning, _fire: Fire?, _frame: LaserFieldTypes.Frame): boolean
	return true
end

return table.freeze(LaserFire)
