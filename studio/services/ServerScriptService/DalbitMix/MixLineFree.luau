--!strict
-- MixLineFree: the one general step of placing a player in the booth (brief 61 items 153.4 and 167; docs/ops/rules.md "States
-- and screen space are explicit"): a character is first freed from whatever holds it, its sitting and every joint or constraint
-- from one of its parts to an anchored part outside it (a seat's weld, any weld, any constraint: what pins it in place; a carried
-- prop's weld to an unanchored part moves with it and is kept), and moved only once a fresh look finds nothing holding it,
-- since a move made while a hold still stands is undone by it (a take from a hall stool left the DJ at the stool). A hold
-- that will not let go by the end of the wait is given up on and the character placed anyway, with a reason. Pure
-- Luau, no Roblox API: MixLineStand looks at the character and passes what it found; requires nothing.
--   MixLineFree.look(body, waited, wait) -> Plan   body: its sitting and its joints, each with whether it holds the character
--       (reaches an anchored part outside it); waited: seconds since the first look; wait: how long a hold is given
--       (MixLineConfig.Place.FreeSeconds).
--       Plan.step: Place (nothing holds it: move it now), Free (end its sitting when unsit, let go of every joint in release,
--       then look again) or GiveUp (still held at the wait's end: place it anyway, say reason)
-- Types: Joint<J> (the caller's joint and whether it holds the character), Body, Plan. Names: Step.
-- ModuleScript at ServerScriptService.DalbitMix.MixLineFree. Tested by tests/mix_line_free.luau.
export type Joint<J> = { joint: J, holds: boolean }
export type Body = { sitting: boolean, joints: { Joint<any> } }
export type StepName = "Free" | "Place" | "GiveUp"
export type Plan = { step: StepName, release: { any }, unsit: boolean, reason: string? }

local Step = table.freeze({ Free = "Free" :: StepName, Place = "Place" :: StepName, GiveUp = "GiveUp" :: StepName })
local GIVE_UP = "the character was still held at the end of the wait, so it is placed as it is"

local function look(body: Body, waited: number, wait: number): Plan
	local release: { any } = {}
	for _, j in body.joints do
		if j.holds then
			table.insert(release, j.joint)
		end
	end
	if not body.sitting and #release == 0 then
		return { step = Step.Place, release = release, unsit = false, reason = nil }
	end
	if waited >= wait then
		return { step = Step.GiveUp, release = release, unsit = body.sitting, reason = GIVE_UP }
	end
	return { step = Step.Free, release = release, unsit = body.sitting, reason = nil }
end

return table.freeze({ Step = Step, look = look })
