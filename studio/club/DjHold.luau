--!strict
-- The house hold on a venue's NPC DJ rotation while a player holds its decks (brief 61 item 181, HANMADANG first), as one
-- state machine (docs/ops/rules.md "Code quality", "States and screen space are explicit"). Pure Luau, no Roblox API and
-- no module state: VenueDjs keeps the phase and applies the effects each step returns.
-- Phases:
--   Free      the rotation runs: each track change is the next play;
--   Holding   a player holds the decks and the group is on its way to the main set, its stands made room at;
--   Held      the group stands there (no walk under way);
--   Resuming  the player let go: the DJs are back on their stands, and the next track change is the next play from the
--             held counter.
-- Events: Hold (a player takes the decks, or the hold's spot changes), Arrived (no walk under way), Release (the player
-- lets go), Track (the music's track changed).
-- The general rules:
--   - Hold from any phase gathers the group at the main set (Holding); Release while holding or held puts them back on
--     their stands (Resuming); Arrived ends Holding;
--   - a Track rotates only from Free or Resuming (Resuming then ends): while holding or held it names the track alone;
--   - the DJs speak while Free or Resuming, and the rotation, its swaps and the stage it publishes are frozen while Holding
--     or Held.
--   DjHold.Phase, DjHold.Event                -- the names (below)
--   DjHold.step(phase, event) -> (phase, Effects)
--       -- the next phase and what the runner does: gather (walk the group to the main set, the hold's room made),
--       -- restore (step the DJs back onto their stands), rotate (the track is the next play)
--   DjHold.speaks(phase) -> boolean           -- whether the DJs say their lines
--   DjHold.frozen(phase) -> boolean           -- whether the rotation, its swaps and the published stage hold
-- Tested by studio/club/tests/djhold.luau. ModuleScript at ServerScriptService.DalbitClub.DjHold. Mirror of
-- studio/club/DjHold.luau.
local DjHold = {}

local Phase = table.freeze({ Free = "Free", Holding = "Holding", Held = "Held", Resuming = "Resuming" })
local Event = table.freeze({ Hold = "Hold", Arrived = "Arrived", Release = "Release", Track = "Track" })
DjHold.Phase = Phase
DjHold.Event = Event

export type Effects = { gather: boolean, restore: boolean, rotate: boolean }

local NONE: Effects = table.freeze({ gather = false, restore = false, rotate = false })
local GATHER: Effects = table.freeze({ gather = true, restore = false, rotate = false })
local RESTORE: Effects = table.freeze({ gather = false, restore = true, rotate = false })
local ROTATE: Effects = table.freeze({ gather = false, restore = false, rotate = true })

type Step = { to: string, effects: Effects }

-- the transition table: phase, then event; a pair it lacks leaves the phase as it is, with no effect
local FLOW: { [string]: { [string]: Step } } = {
	[Phase.Free] = {
		[Event.Hold] = { to = Phase.Holding, effects = GATHER },
		[Event.Track] = { to = Phase.Free, effects = ROTATE },
	},
	[Phase.Holding] = {
		[Event.Hold] = { to = Phase.Holding, effects = GATHER },
		[Event.Arrived] = { to = Phase.Held, effects = NONE },
		[Event.Release] = { to = Phase.Resuming, effects = RESTORE },
	},
	[Phase.Held] = {
		[Event.Hold] = { to = Phase.Holding, effects = GATHER },
		[Event.Release] = { to = Phase.Resuming, effects = RESTORE },
	},
	[Phase.Resuming] = {
		[Event.Hold] = { to = Phase.Holding, effects = GATHER },
		[Event.Track] = { to = Phase.Free, effects = ROTATE },
	},
}

function DjHold.step(phase: string, event: string): (string, Effects)
	local row = FLOW[phase]
	local step = if row ~= nil then row[event] else nil
	if step == nil then
		return phase, NONE
	end
	return step.to, step.effects
end

function DjHold.speaks(phase: string): boolean
	return phase == Phase.Free or phase == Phase.Resuming
end

function DjHold.frozen(phase: string): boolean
	return phase == Phase.Holding or phase == Phase.Held
end

return table.freeze(DjHold)
