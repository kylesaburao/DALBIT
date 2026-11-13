--!strict
-- The ECLIPSE VIP booths' hold, as pure rules (brief 61 item 32; the values are Kit.VipBooths'). A booth with nobody
-- seated in it is held while at least one VIP holder is in ECLIPSE; while held, a player who is neither a VIP holder
-- nor staff may not sit there, and their seat prompt reads Reserved. Whoever is already seated stays and is never
-- moved: a booth with anyone seated in it, or any seat held by someone else (an NPC party, a booking), is not held,
-- so the hold never takes a seat from anyone. With no VIP holder in the club nothing is held.
-- Plain values in, no Roblox API: the server's VipBooths script and SeatPrompts, and the client's VipBoothClient,
-- call these; studio/npc/tests/vipbooth.luau drives them offline.
--
--   VipBooth.Names.<n>             -- the names the booth hold publishes on the DalbitNpcs folder for VipBoothClient:
--                                  -- VipHeldName (the booth Seat attribute true while held), VipPassName and
--                                  -- StaffPassName (the Player attributes of a VIP holder and of staff), ReservedText
--                                  -- (a held seat's prompt text). VipBooths.server sets them, VipBoothClient reads them
--   VipBooth.vipInClub(people)     -- whether some person { vip, inClub } is a VIP holder in ECLIPSE
--   VipBooth.held(seats, vipInClub) -- whether a booth is held: seats are { occupied, disabled, owner, ours } (owner:
--                                  -- the seat's Claims owner or nil; ours: that owner is the booth's own hold). Held
--                                  -- only with a VIP holder in the club, at least one seat, every seat unoccupied
--                                  -- (a disabled seat counts as empty: nobody can sit it) and free or held by the
--                                  -- booth's own hold
--   VipBooth.maySit(held, vip, staff) -- whether a player may sit on a seat of a booth: not held, or a VIP holder or staff
--   VipBooth.reserved(held, vip, staff) -- whether a seat's prompt reads Reserved for the player (the same test, inverted)
--   VipBooth.inBox(point, min, max) -- whether a point { X, Y, Z } is within the box (inclusive), both in one space:
--                                  -- the server's club box is a plate box (Kit.clubPlate), the point in plate terms
-- ModuleScript at ReplicatedStorage.DalbitNpcs.VipBooth. Mirror of studio/npc/client/VipBooth.luau in the project folder.

export type Seat = { occupied: boolean, disabled: boolean, owner: any?, ours: boolean }
export type Person = { vip: boolean, inClub: boolean }
export type Point = { X: number, Y: number, Z: number }

export type Names = {
	VipHeldName: string,
	VipPassName: string,
	StaffPassName: string,
	ReservedText: string,
}

local VipBooth = {
	Names = table.freeze({
		VipHeldName = "VipHeldName",
		VipPassName = "VipPassName",
		StaffPassName = "StaffPassName",
		ReservedText = "ReservedText",
	}) :: Names,
}

function VipBooth.vipInClub(people: { Person }): boolean
	for _, person in people do
		if person.vip and person.inClub then
			return true
		end
	end
	return false
end

function VipBooth.held(seats: { Seat }, vipInClub: boolean): boolean
	if not vipInClub or #seats == 0 then
		return false
	end
	for _, seat in seats do
		if seat.occupied or (seat.owner ~= nil and not seat.ours) then
			return false
		end
	end
	return true
end

function VipBooth.maySit(held: boolean, vip: boolean, staff: boolean): boolean
	return not held or vip or staff
end

function VipBooth.reserved(held: boolean, vip: boolean, staff: boolean): boolean
	return not VipBooth.maySit(held, vip, staff)
end

function VipBooth.inBox(point: Point, min: Point, max: Point): boolean
	return point.X >= min.X
		and point.X <= max.X
		and point.Y >= min.Y
		and point.Y <= max.Y
		and point.Z >= min.Z
		and point.Z <= max.Z
end

return VipBooth
