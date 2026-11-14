--!strict
-- The local rider's holds (brief 68 answer 11; the boards docs/ui-spec/sky-car-hud/ rule R2; docs/detail-notes/68/
-- runtime.md "The rider"): two tiers, each held while its rule holds and ended once by one general path, however it
-- ends. The seat tier is held while the rider sits in a sky car seat (SkyCarClient's hooks hold the house prompt gate's
-- SkyCar reason: no world prompt while seated, R2); the lock tier while SkyCarRide has the rider Locked and seated
-- (the hooks turn off the Humanoid's Jumping state and swallow the jump action). Ending a tier undoes its hold. Pure
-- Luau, no Roblox API, so the offline test proves each exit ends each hold exactly once.
--   SkyCarRiderLock.new(hooks) -> Lock          hooks: { seat: Hook, lock: Hook }, each { hold: () -> (), release: () -> () }
--   SkyCarRiderLock.settle(lock, seated, locked, exit)
--       the one rule: the seat tier held exactly while seated, the lock tier exactly while seated and locked; each tier
--       held once (a second hold does not stack) and released once, exit naming why a release came
--   SkyCarRiderLock.release(lock, exit) -> boolean
--       every hold ended (settle with neither): true when one was held. exit names why (SkyCarRiderLock.Exit):
--       Unlocked (SkyCarRide's UnlockJump: the car unlocked or the rider skipped), LeftSeat (the character out of the
--       car's seat), Died (Humanoid.Died), CharacterRemoving, Cleanup (the client script's end)
--   SkyCarRiderLock.held(lock) -> boolean        the lock tier is held
--   SkyCarRiderLock.seated(lock) -> boolean      the seat tier is held
-- Types: Exit, Hook, Hooks, Lock.
-- Test: tests/skycar_rider_lock.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarRiderLock. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarRiderLock.luau.

export type Exit = "Unlocked" | "LeftSeat" | "Died" | "CharacterRemoving" | "Cleanup"
export type Hook = { hold: () -> (), release: () -> () }
export type Hooks = { seat: Hook, lock: Hook }
type Tier = { hook: Hook, isHeld: boolean }
export type Lock = { seat: Tier, lock: Tier, exit: Exit? }

local Exit = table.freeze({
	Unlocked = "Unlocked" :: Exit,
	LeftSeat = "LeftSeat" :: Exit,
	Died = "Died" :: Exit,
	CharacterRemoving = "CharacterRemoving" :: Exit,
	Cleanup = "Cleanup" :: Exit,
})

local function new(hooks: Hooks): Lock
	return { seat = { hook = hooks.seat, isHeld = false }, lock = { hook = hooks.lock, isHeld = false }, exit = nil }
end

-- one tier to `on`: its hook runs only when the tier changes; true when it ended a hold
local function set(tier: Tier, on: boolean): boolean
	if tier.isHeld == on then
		return false
	end
	tier.isHeld = on
	if on then
		tier.hook.hold()
	else
		tier.hook.release()
	end
	return not on
end

local function settle(lock: Lock, seated: boolean, locked: boolean, exit: Exit)
	-- the lock tier ends before the seat tier, and holds after it
	local ended = set(lock.lock, seated and locked)
	ended = set(lock.seat, seated) or ended
	if ended then
		lock.exit = exit
	elseif seated then
		lock.exit = nil
	end
end

local function release(lock: Lock, exit: Exit): boolean
	local was = lock.seat.isHeld or lock.lock.isHeld
	settle(lock, false, false, exit)
	return was
end

local function held(lock: Lock): boolean
	return lock.lock.isHeld
end

local function seated(lock: Lock): boolean
	return lock.seat.isHeld
end

return table.freeze({
	Exit = Exit,
	new = new,
	settle = settle,
	release = release,
	held = held,
	seated = seated,
})
