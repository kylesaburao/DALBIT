--!strict
-- LineRules: THE LINE's pure grading (brief 61 item 52; docs/detail-notes/61/phase2-design.md). Every time is measured
-- on the server and passed in, so a client cannot fake a mark. No Roblox API; requires LineNames, LineConfig and
-- the grill's GrillPiece (for FLIP's stage). ReplicatedStorage.DalbitLine.LineRules.
--
--   LineRules.isTimed(step)                          the step is judged (plain taps carry no mark)
--   LineRules.holdMark(step, held)                   Mark? for SIMMER, STEAM, BREW; nil when released too early (cancel)
--   LineRules.holdOf(step)                           the step's LineConfig.HoldBand; nil when the step is not held
--   LineRules.holdCap(step)                          the band's capTo (seconds the prompt completes on its own); nil when not held
--   LineRules.flipConfig(cookSeconds)                the grill Config of FLIP's one-sided class
--   LineRules.flipMark(fryAt, flipAt, cookSeconds)   Mark from the FRY to FLIP gap against that class's stages
--   LineRules.pieceMark(piece, now, cfg)             Mark of a grill piece taken off at now (TABLESIDE GRILL's take): PERFECT
--                                                    when it is done inside its window, GOOD when a done side has begun to
--                                                    char, PLAIN otherwise (raw, cooking or burnt)
--   LineRules.ringPhase(now, startAt, period)        the ring's phase 0..1 (a pure function of time)
--   LineRules.ringMark(step, phase)                  Mark for PLATE, ASSEMBLE, SCOOP
--   LineRules.dishMark(marks)                        Mark? of a dish: PERFECT if every mark is, GOOD if none is PLAIN,
--                                                    else PLAIN; nil when it has no timed step
--   LineRules.points(mark)                           the mark's points (LineConfig.Points)
--   LineRules.payloadKey()                           where the mark rides on a ticket's payload
-- Types: Mark, Config.
local GrillPiece = require("../DalbitFood/GrillPiece")
local LineConfig = require("./LineConfig")
local LineNames = require("./LineNames")

local Mark = LineNames.Mark
local STAGE = GrillPiece.STAGE

export type Mark = string
export type Config = GrillPiece.Config

local LineRules = {}

function LineRules.isTimed(step: string): boolean
	return LineConfig.Kinds[step] ~= nil
end

function LineRules.payloadKey(): string
	return LineNames.PayloadKey
end

function LineRules.points(mark: Mark): number
	local p = LineConfig.Points[mark]
	if p == nil then
		error("LineRules.points: unknown mark " .. tostring(mark), 2)
	end
	return p
end

function LineRules.holdOf(step: string): LineConfig.HoldBand?
	return LineConfig.Holds[step]
end

function LineRules.holdCap(step: string): number?
	local band = LineConfig.Holds[step]
	if band == nil then
		return nil
	end
	return band.capTo
end

function LineRules.holdMark(step: string, held: number): Mark?
	local band = LineConfig.Holds[step]
	if band == nil then
		error("LineRules.holdMark: " .. tostring(step) .. " is not a held step", 2)
	end
	if held < band.greenFrom then
		return nil
	elseif held <= band.greenTo then
		return Mark.Perfect
	elseif held <= band.amberTo then
		return Mark.Good
	end
	return Mark.Plain
end

function LineRules.flipConfig(cookSeconds: number): Config
	local s = LineConfig.FlipShares
	return {
		Classes = {
			[LineConfig.FlipClass] = {
				Kind = GrillPiece.KIND.Side,
				Fatty = false,
				Flip = false,
				BrowningAt = s.BrowningAt * cookSeconds,
				DoneAt = s.DoneAt * cookSeconds,
				DoneWindow = s.DoneWindow * cookSeconds,
			},
		},
		CharDelay = s.CharDelay * cookSeconds,
		BurntDeepen = s.BurntDeepen * cookSeconds,
		Capacity = {},
		SmokeDone = 0,
		SizzleRaw = 0,
		SizzleDone = 0,
		SizzleBurnt = 0,
		NpcReact = {},
		NpcDistractChance = 0,
		NpcLateReact = {},
		HelpAfter = 0,
		Strip = { Pieces = 1, BiteMax = 1, MinPiece = 0, NpcCutAt = 0 },
		Flare = { Every = {}, Lasts = 0, Radius = 0, Rate = 0 },
		Dirt = { PerBurnt = 0, SwapAt = 0, RetryAfter = 0 },
	}
end

-- the synthetic one-side piece FRY lays down at fryAt
local function friedPiece(fryAt: number): GrillPiece.Piece
	return {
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
end

function LineRules.flipMark(fryAt: number, flipAt: number, cookSeconds: number): Mark
	local cfg = LineRules.flipConfig(cookSeconds)
	local stage, fraction = GrillPiece.stage(friedPiece(fryAt), 1, math.max(flipAt, fryAt), cfg)
	if stage == STAGE.Done then
		if fraction > 0 then
			return Mark.Good -- the side has begun to char
		end
		return Mark.Perfect
	elseif stage == STAGE.Browning and fraction >= LineConfig.FlipShares.BrowningGoodFrom then
		return Mark.Good
	end
	return Mark.Plain
end

-- the piece's marks, read from its state on the server clock: only a piece in its DONE state is graded up
function LineRules.pieceMark(piece: GrillPiece.Piece, now: number, cfg: Config): Mark
	if GrillPiece.state(piece, now, cfg) ~= GrillPiece.STATE.Done then
		return Mark.Plain
	end
	local charring = false
	for side = 1, 2 do
		local stage, fraction = GrillPiece.stage(piece, side, now, cfg)
		if stage == STAGE.Done and fraction > 0 then
			charring = true
		end
	end
	return if charring then Mark.Good else Mark.Perfect
end

function LineRules.ringPhase(now: number, startAt: number, period: number): number
	return ((now - startAt) % period) / period
end

function LineRules.ringMark(step: string, phase: number): Mark
	local band = LineConfig.Rings[step]
	if band == nil then
		error("LineRules.ringMark: " .. tostring(step) .. " is not a ring step", 2)
	end
	if phase >= band.greenFrom and phase <= band.greenTo then
		return Mark.Perfect
	elseif phase >= band.amberFrom and phase < band.greenFrom then
		return Mark.Good
	end
	return Mark.Plain
end

function LineRules.dishMark(marks: { Mark }): Mark?
	if #marks == 0 then
		return nil
	end
	local allPerfect, anyPlain = true, false
	for _, m in marks do
		if m ~= Mark.Perfect then
			allPerfect = false
		end
		if m == Mark.Plain then
			anyPlain = true
		end
	end
	if allPerfect then
		return Mark.Perfect
	elseif anyPlain then
		return Mark.Plain
	end
	return Mark.Good
end

return LineRules
