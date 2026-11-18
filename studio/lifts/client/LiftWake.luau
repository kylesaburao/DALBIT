--!strict
-- When the lift client's per-frame work has something to change (a part of LiftClient, over LiftWorld). Pure Luau, no
-- Roblox API, so the offline tests (studio/lifts/tests/liftwake.luau) drive it.
-- Each key (a car state, or Player for the local player's own HUD, prompts, rumble and load) is awake for a frame when
-- one of these holds, else asleep, and the frame draws only the awake keys' parts:
--   - the key was marked (its source changed: an attribute, a part arriving) at or before the frame: it stays awake
--     from that frame for Settle seconds, the time the longest fade needs to finish;
--   - its hold has not run out: derive(key, t), read when the key is marked, says until when it keeps animating
--     (math.huge while the animation has no end of its own, as a ride, a held door or a pulsing hall call, which end by
--     another mark; -math.huge for none);
--   - unresolved(n) said n > 0 parts could not be drawn yet (a car leaf whose cab has not streamed in, a display with
--     no SurfaceGui): every key is awake until none is left;
--   - it was awake the frame before: one more frame follows the last animated one, drawn at a time past every end,
--     where each fade and slide has reached its final value.
--
--   LiftWake.new(settle, derive) -> Wake   derive(key, t) -> the time key's hold ends (see above)
--   wake.track(key)    key is known: awake from the next frame, derived afresh
--   wake.mark(key)     key's source changed (once per change or many times: it costs a set entry); an unknown key is
--                      tracked
--   wake.markAll()     every known key's source changed (the lit halls, the player's reduce motion)
--   wake.frame(t) -> boolean   a frame at time t begins: the marked keys are derived, the awake keys decided; whether
--                      any key is awake
--   wake.awake(key) -> boolean   whether key is awake this frame (after frame)
--   wake.changed() -> boolean    whether this frame was marked or has unresolved parts: the work that only follows a
--                      change (the call LEDs) runs on such a frame
--   wake.unresolved(n)  how many parts the frame's steps could not draw yet
--   LiftWake.carHold(riding, held, called, state, t0, duration, t, door) -> number   a car state's hold: math.huge while
--       it rides, its doors are held or one of its hall calls is lit; else, while its doors open or close, the time they
--       finish (t0 plus duration; t when t0 is nil); else -math.huge. door: the door state names
--   LiftWake.Player   the key of the local player's own parts
-- Types: Wake, Derive, Doors.
-- ModuleScript at ReplicatedStorage.DalbitLifts.LiftWake. Mirror of studio/lifts/client/LiftWake.luau in the project
-- folder.
local LiftWake = {}

export type Doors = { Opening: string, Closing: string }
export type Derive = (key: any, t: number) -> number
export type Wake = {
	track: (key: any) -> (),
	mark: (key: any) -> (),
	markAll: () -> (),
	frame: (t: number) -> boolean,
	awake: (key: any) -> boolean,
	changed: () -> boolean,
	unresolved: (n: number) -> (),
}

LiftWake.Player = table.freeze({})

function LiftWake.carHold(
	riding: boolean,
	held: boolean,
	called: boolean,
	state: string?,
	t0: number?,
	duration: number?,
	t: number,
	door: Doors
): number
	if riding or held or called then
		return math.huge
	end
	if state == door.Opening or state == door.Closing then
		return (if t0 ~= nil then t0 else t) + (if duration ~= nil then duration else 0)
	end
	return -math.huge
end

function LiftWake.new(settle: number, derive: Derive): Wake
	local known: { [any]: boolean } = {}
	local marked: { [any]: boolean } = {}
	local hold: { [any]: number } = {} -- each key's derived hold end
	local settled: { [any]: number } = {} -- each key's settle end
	local armed: { [any]: boolean } = {} -- awake the frame before
	local live: { [any]: boolean } = {} -- awake this frame
	local unresolved = 0
	local fresh = false

	local function mark(key: any)
		if not known[key] then
			known[key] = true
			hold[key] = -math.huge
			settled[key] = -math.huge
		end
		marked[key] = true
	end

	return {
		track = mark,
		mark = mark,
		markAll = function()
			for key in known do
				marked[key] = true
			end
		end,
		frame = function(t: number): boolean
			fresh = unresolved > 0
			for key in marked do
				marked[key] = nil
				hold[key] = derive(key, t)
				settled[key] = t + settle
				fresh = true
			end
			local any = false
			for key in known do
				local on = unresolved > 0 or t < hold[key] or t < settled[key]
				live[key] = on or armed[key] == true -- one frame after the last
				armed[key] = on
				any = any or live[key]
			end
			return any
		end,
		awake = function(key: any): boolean
			return live[key] == true
		end,
		changed = function(): boolean
			return fresh
		end,
		unresolved = function(n: number)
			unresolved = n
		end,
	}
end

return table.freeze(LiftWake)
