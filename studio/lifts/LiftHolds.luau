--!strict
-- LiftHolds: what holds a character, and the one step that places it (docs/ops/rules.md "States and screen space are
-- explicit"; docs/reviews/61-state-audit.md finding 4): a character is first freed from whatever holds it, then moved,
-- and moved only once a fresh look finds nothing holding it, since a move made while a hold still stands is undone by it
-- (a seated take left the DJ at the stool). A hold that will not let go by the end of the wait is given up on and the
-- character placed anyway, with a reason. Pure Luau, no Roblox API: LiftBodies.place looks at the character and passes
-- what it found; requires nothing.
--   LiftHolds.holderOf(body, keep?) -> Holder   the one holder that frees first, in this order: Gone (no living
--       character), Lift (aboard a car), Dance (in a paired dance), Seat (sitting, or a joint or constraint from one of
--       its parts to an anchored part outside it), else Free. keep names the holder doing the placing: its own hold is
--       no hold (a dance setting its joiner in front of the picker keeps the pair)
--   LiftHolds.look(body, keep?, waited, wait) -> Plan   waited: seconds since the first look; wait: how long a hold is
--       given (Kit.Lifts.FreeSeconds). Plan.step: Place (nothing holds it: move it now), Free (let go of holder's hold,
--       for a Seat by ending its sitting when unsit and letting go of every joint in release, then look again), GiveUp
--       (still held at the wait's end: place it anyway, say reason) or Skip (Gone: not moved, say reason)
-- Types: Joint<J> (the caller's joint and whether it holds the character), Body, Plan, HolderName, StepName. Names:
-- Holder, Step.
-- ModuleScript at ServerScriptService.DalbitLifts.LiftHolds. Tested by tests/lift_holds.luau.
export type HolderName = "Free" | "Seat" | "Lift" | "Dance" | "Gone"
export type StepName = "Place" | "Free" | "GiveUp" | "Skip"
export type Joint<J> = { joint: J, holds: boolean }
export type Body = { alive: boolean, riding: boolean, dancing: boolean, sitting: boolean, joints: { Joint<any> } }
export type Plan = { step: StepName, holder: HolderName, release: { any }, unsit: boolean, reason: string? }

local Holder = table.freeze({
	Free = "Free" :: HolderName,
	Seat = "Seat" :: HolderName,
	Lift = "Lift" :: HolderName,
	Dance = "Dance" :: HolderName,
	Gone = "Gone" :: HolderName,
})
local Step = table.freeze({
	Place = "Place" :: StepName,
	Free = "Free" :: StepName,
	GiveUp = "GiveUp" :: StepName,
	Skip = "Skip" :: StepName,
})
local GONE = "the character to place is missing or dead, so nothing is moved"
local GIVE_UP = "the character was still held at the end of the wait, so it is placed as it is"

-- the joints that pin the character in place
local function pinning(body: Body): { any }
	local release: { any } = {}
	for _, j in body.joints do
		if j.holds then
			table.insert(release, j.joint)
		end
	end
	return release
end

local function holderOf(body: Body, keep: HolderName?): HolderName
	if not body.alive then
		return Holder.Gone
	end
	local order: { { held: boolean, name: HolderName } } = {
		{ held = body.riding, name = Holder.Lift },
		{ held = body.dancing, name = Holder.Dance },
		{ held = body.sitting or #pinning(body) > 0, name = Holder.Seat },
	}
	for _, h in order do
		if h.held and h.name ~= keep then
			return h.name
		end
	end
	return Holder.Free
end

local function look(body: Body, keep: HolderName?, waited: number, wait: number): Plan
	local holder: HolderName = holderOf(body, keep)
	if holder == Holder.Gone then
		return { step = Step.Skip, holder = holder, release = {}, unsit = false, reason = GONE }
	end
	if holder == Holder.Free then
		return { step = Step.Place, holder = holder, release = {}, unsit = false, reason = nil }
	end
	local isSeat = holder == Holder.Seat
	local release = if isSeat then pinning(body) else {}
	local unsit = isSeat and body.sitting
	if waited >= wait then
		return { step = Step.GiveUp, holder = holder, release = release, unsit = unsit, reason = GIVE_UP }
	end
	return { step = Step.Free, holder = holder, release = release, unsit = unsit, reason = nil }
end

return table.freeze({ Holder = Holder, Step = Step, holderOf = holderOf, look = look })
