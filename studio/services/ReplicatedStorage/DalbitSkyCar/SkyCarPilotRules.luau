--!strict
-- The player-flown sky car's checks (brief 69 items 1, 13, 18, 24-27, 35, 47 and 48): who may fly, the plate, the
-- prompts, who may take a seat, stepping out, the send-away kind and the MOON menu's VIP section. Stateless and pure
-- Luau with no Roblox API: the glue passes each value in. The player cars' own state (who owns which car, the reserve
-- timer, the summon cooldown) is SkyCarPilots', which uses these checks.
--   Access                         { vip, staff }: the player holds brief 61's VIP pass (the Player attribute
--                                  Kit.Store.PassAttributePrefix .. Kit.Store.VipPass) or is staff (the Player attribute
--                                  Kit.Atmosphere.Staff.attribute, set by the server)
--   SkyCarPilotRules.accessNames(store, staff) -> AccessNames   the two attribute names, from Kit.Store and
--                                                               Kit.Atmosphere.Staff
--   SkyCarPilotRules.access(names, get) -> Access   get(name) is the Player's attribute; only true counts
--   SkyCarPilotRules.mayFly(access) -> boolean      VIP or staff (item 1)
--   SkyCarPilotRules.plate(access) -> Plate?        Staff for staff (a staff member with VIP too), else Vip for VIP,
--                                                   else nil (items 16 and 24)
--   SkyCarPilotRules.plateWord(plate, cfg) -> string   the plate's word, cfg.Pilot.Plates
--   SkyCarPilotRules.prompts(access) -> Prompts     { fly, ride }: FLY for VIP and staff, RIDE for everyone (item 35)
--   SkyCarPilotRules.flyDrop(rideH, flyH, d, scale) -> number
--                                                  the FLY prompt's UIOffset Y (item 68: FLY and RIDE share a boarding
--                                                  point's Attachment): negative, so the house prompt renderer
--                                                  (HousePrompts, which moves a pill by its UIOffset) draws FLY's pill
--                                                  under RIDE's, RIDE on top. The pills' centres stand half of each
--                                                  pill's px height apart (rideH and flyH, HousePromptRules.size's at
--                                                  scale), plus each pill's ring outside it (d.RingWidth) and d.RowGap
--                                                  between them, at scale. d: Kit.Display's values it reads
--   SkyCarPilotRules.canRide(seat, cfg) -> string?  nil when the player may take a free passenger seat (item 13), else
--                                                   the Refusal: Moving (the car is not stopped), Full (every seat but
--                                                   the pilot's taken, cfg.Seats - 1 passengers: the pilot's seat stays
--                                                   theirs while they are away, item 11), Locked (the pilot's LOCK is on
--                                                   and the player is neither the car's owner nor in its owner's friends)
--   SkyCarPilotRules.canExit(low) -> string?        nil when the car is low (landed or within the flight module's safe
--                                                   drop, item 18), else Refusal.TooHigh (the EXIT press's TOO HIGH)
--   SkyCarPilotRules.sendAway(by, owner, byStaff) -> (SendAwayKind?, string?)
--                                                   Instant for the car's owner (item 47), Confirm for staff sending
--                                                   another player's car (items 27 and 47), else nil and
--                                                   Refusal.NotYours
--   SkyCarPilotRules.cooldownLeft(last, now, cfg) -> number   seconds until the next summon (item 26): 0 when last is
--                                                   nil or cfg.Pilot.SummonCooldown has passed since it
--   SkyCarPilotRules.section(access, waitLeft, hasCar) -> Section
--                                                   the VIP tab (item 25): summon Ready, Wait (the button counts wait
--                                                   down: waitLeft rounded up to whole seconds) or Locked (no VIP or
--                                                   staff); getVip for anyone who may not fly; sendAway while the
--                                                   player has a car out
-- Config: Kit.SkyCar's Seats and Pilot (ReserveTime, SummonCooldown, Plates).
-- Test: tests/skycar_pilot_rules.luau. ModuleScript at ReplicatedStorage.DalbitSkyCar.SkyCarPilotRules. Mirror of
-- studio/services/ReplicatedStorage/DalbitSkyCar/SkyCarPilotRules.luau.

export type Access = { vip: boolean, staff: boolean }
export type AccessNames = { vip: string, staff: string }
export type Plate = "Vip" | "Staff"
export type Prompts = { fly: boolean, ride: boolean }
-- a seat asked for: the passengers aboard (the players besides the pilot), whether the car is stopped (the flight
-- module's), its LOCK, the asking player, the car's owner, and the owner's friends (UserIds, the glue's friend list)
export type Seat = {
	passengers: number,
	stopped: boolean,
	locked: boolean,
	player: number,
	owner: number,
	friends: { [number]: boolean },
}
export type SendAwayKind = "Instant" | "Confirm"
export type SummonState = "Ready" | "Wait" | "Locked"
export type Section = { summon: SummonState, wait: number, getVip: boolean, sendAway: boolean }
export type PilotConfig = {
	ReserveTime: number,
	SummonCooldown: number,
	Plates: { Vip: string, Staff: string },
}
export type Config = { Seats: number, Pilot: PilotConfig }
-- Kit.Display's values flyDrop reads
export type PillGaps = { RowGap: number, RingWidth: number }

local Plate = table.freeze({
	Vip = "Vip" :: "Vip",
	Staff = "Staff" :: "Staff",
})

local SendAway = table.freeze({
	Instant = "Instant" :: "Instant",
	Confirm = "Confirm" :: "Confirm",
})

local Summon = table.freeze({
	Ready = "Ready" :: "Ready",
	Wait = "Wait" :: "Wait",
	Locked = "Locked" :: "Locked",
})

-- why a check turned the player down
local Refusal = table.freeze({
	Moving = "the car is moving",
	Full = "every seat is taken",
	Locked = "the pilot locked the seats to friends",
	TooHigh = "the car is too high to step out",
	NotYours = "the car is another player's and the sender is not staff",
})

local SkyCarPilotRules = {}
SkyCarPilotRules.Plate = Plate
SkyCarPilotRules.SendAway = SendAway
SkyCarPilotRules.Summon = Summon
SkyCarPilotRules.Refusal = Refusal

function SkyCarPilotRules.accessNames(
	store: { PassAttributePrefix: string, VipPass: string },
	staff: { attribute: string }
): AccessNames
	return { vip = store.PassAttributePrefix .. store.VipPass, staff = staff.attribute }
end

function SkyCarPilotRules.access(names: AccessNames, get: (string) -> unknown): Access
	return { vip = get(names.vip) == true, staff = get(names.staff) == true }
end

function SkyCarPilotRules.mayFly(access: Access): boolean
	return access.vip or access.staff
end

function SkyCarPilotRules.plate(access: Access): Plate?
	if access.staff then
		return Plate.Staff
	elseif access.vip then
		return Plate.Vip
	end
	return nil
end

function SkyCarPilotRules.plateWord(plate: Plate, cfg: Config): string
	return cfg.Pilot.Plates[plate]
end

function SkyCarPilotRules.prompts(access: Access): Prompts
	return { fly = SkyCarPilotRules.mayFly(access), ride = true }
end

function SkyCarPilotRules.flyDrop(rideH: number, flyH: number, d: PillGaps, scale: number): number
	return -((rideH + flyH) / 2 + (2 * d.RingWidth + d.RowGap) * scale)
end

function SkyCarPilotRules.canRide(seat: Seat, cfg: Config): string?
	if not seat.stopped then
		return Refusal.Moving
	end
	if seat.passengers >= cfg.Seats - 1 then
		return Refusal.Full
	end
	if seat.locked and seat.player ~= seat.owner and seat.friends[seat.player] ~= true then
		return Refusal.Locked
	end
	return nil
end

function SkyCarPilotRules.canExit(low: boolean): string?
	return if low then nil else Refusal.TooHigh
end

function SkyCarPilotRules.sendAway(by: number, owner: number, byStaff: boolean): (SendAwayKind?, string?)
	if by == owner then
		return SendAway.Instant, nil
	end
	if byStaff then
		return SendAway.Confirm, nil
	end
	return nil, Refusal.NotYours
end

function SkyCarPilotRules.cooldownLeft(last: number?, now: number, cfg: Config): number
	if last == nil then
		return 0
	end
	return math.max(0, last + cfg.Pilot.SummonCooldown - now)
end

function SkyCarPilotRules.section(access: Access, waitLeft: number, hasCar: boolean): Section
	local summon: SummonState = if not SkyCarPilotRules.mayFly(access)
		then Summon.Locked
		elseif waitLeft > 0 then Summon.Wait
		else Summon.Ready
	return {
		summon = summon,
		wait = if summon == Summon.Wait then math.ceil(waitLeft) else 0,
		getVip = not SkyCarPilotRules.mayFly(access),
		sendAway = hasCar,
	}
end

return table.freeze(SkyCarPilotRules)
