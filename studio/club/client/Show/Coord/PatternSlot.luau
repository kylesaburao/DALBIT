--!strict
-- PatternSlot: the slot a pattern plays in (brief 85 items 4 and 7). A pattern is data (CoordTypes.Pattern): when it
-- plays, which layer leads each stage, and each layer's look, order, phase rule and beat grid, per section and venue,
-- with its REDUCE MOTION form and per-track variants. The slot plays it, so a new pattern drops in without new code.
-- Roles (item 4): the stage's lead layers draw the picture, Support plans fire in the leader's order, Hold plans keep a
-- still base look, Dark plans are off. The flash gate (Kit.Detail.FLASH_CAP_RATE a second per emitter), the beam caps
-- (Kit.LaserEngine's), clearance and REDUCE MOTION (no flashes) stay where they are and apply to every layer.
-- Delivery, each path's own owner: lasers only through LaserEngine (a frame context field, as ctx.force), heads through
-- intent overrides (as StadiumMoments writes them: nil keeps today's show), strobes, pars and washes through the bus, the
-- LED through its frame. With no pattern active, or Kit.ShowCoord.Pattern.Enabled off, every path is unchanged.
-- API:
--   PatternSlot.check(pattern) -> Outcome<Pattern>
--     the pattern when every name it uses is CoordNames' and every At, grid and level is in range; InvalidInput else
--   PatternSlot.pick(patterns, run) -> Pattern?
--     the pattern whose entry plays run's section (and phrase parity); nil when none does (every path unchanged)
--   PatternSlot.variant(pattern, playlistIndex) -> Variant?
--     the track's variant: list[(playlistIndex + offset) % #list + 1], playlistIndex the track's 0-based place in its
--     venue's Kit playlist (never its place in a shuffle); nil with no variants
--   PatternSlot.stageAt(pattern, venue, pos, reduceMotion) -> Stage?
--     the stage playing at pos for venue (the REDUCE MOTION form when reduceMotion), the variant applied by the
--     caller's PhaseRule.patch; nil when the pattern has no plan for the venue or pos is off its run
-- Pure: no Roblox API, no Kit. Test (its package): studio/club/tests/show/coord_patternslot.luau. ModuleScript at
-- ReplicatedStorage.DalbitClub.Show.Coord.PatternSlot. Mirror of studio/club/client/Show/Coord/PatternSlot.luau.
local CoordStub = require("./CoordStub")
local CoordTypes = require("./CoordTypes")
local ShowTypes = require("../ShowTypes")

type Outcome<T> = ShowTypes.Outcome<T>
type Pattern = CoordTypes.Pattern
type Stage = CoordTypes.Stage
type Variant = CoordTypes.Variant

local PatternSlot = {}

function PatternSlot.check(pattern: Pattern): Outcome<Pattern>
	return CoordStub.notBuilt(pattern)
end

function PatternSlot.pick(patterns: { Pattern }, run: CoordTypes.SongRun): Pattern?
	return CoordStub.notBuilt(patterns, run)
end

function PatternSlot.variant(pattern: Pattern, playlistIndex: number): Variant?
	return CoordStub.notBuilt(pattern, playlistIndex)
end

function PatternSlot.stageAt(pattern: Pattern, venue: string, pos: CoordTypes.SongPos, reduceMotion: boolean): Stage?
	return CoordStub.notBuilt(pattern, venue, pos, reduceMotion)
end

return table.freeze(PatternSlot)
