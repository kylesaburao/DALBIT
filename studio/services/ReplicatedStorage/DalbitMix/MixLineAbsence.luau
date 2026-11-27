--!strict
-- MixLineAbsence: whether a player has no character to place, the input MixLinePresence.setAbsent takes (brief 86 item 7.5, the
-- director's Q4 call: a respawn keeps the grace; a present character outside the area ends the role at once). Pure Luau, no
-- Roblox API; requires nothing. A player is absent from their character's death or removal until a new character stands inside the
-- area of the venue whose line holds their role (any venue's area when they hold none); the line's own clock (MixConfig.Line.OutOfHallSeconds, MixLinePresence) ends the role if that takes longer than the
-- grace, so this module keeps no clock. A character is any value that tells one character from the next (the Character Instance at
-- run time). A player alive and placed with no death noted is never absent, so a teleport out ends the role at once.
--   MixLineAbsence.new() -> Absence
--     died(id, character)                  the character died or is being removed (Humanoid.Died, CharacterRemoving): from now
--                                          the player is absent until another character is inside an area
--     absent(id, character?, at?, role?) -> boolean   whether the player is absent this tick (the server asks every tick, before
--                                          the line's tick): character is the one that places them (nil: none, or no root part
--                                          yet), at the venue that holds them (nil: none), role the venue whose line holds
--                                          their role (nil: none, so any venue's area counts). No character: absent unless their
--                                          own area holds them anyway (a Room venue's everyone-is-in fallback). The character that died: absent
--                                          while it stands outside their own area. Another character: absent until it is inside
--                                          their own area (a respawned ECLIPSE DJ in the hall's music rooms stays absent), which ends the absence for good
--     forget(id)                           the player left the server
-- ModuleScript at ReplicatedStorage.DalbitMix.MixLineAbsence. Tested by tests/mix_line_absence.luau and, with the line, by
-- ServerScriptService/DalbitMix/tests/mix_presence.luau.
local MixLineAbsence = {}

export type Absence = {
	died: (id: number, character: unknown) -> (),
	absent: (id: number, character: unknown?, at: string?, role: string?) -> boolean,
	forget: (id: number) -> (),
}

-- a player's absence: the character that died or was removed last, nil before any
type Record = { gone: unknown? }

function MixLineAbsence.new(): Absence
	local records: { [number]: Record } = {}
	local self = {} :: Absence
	function self.died(id, character)
		records[id] = { gone = character }
	end
	function self.absent(id, character, at, role)
		local inArea = at ~= nil and (role == nil or at == role)
		local record = records[id]
		if character == nil then
			-- no character to place: absent from now, until a new one is in an area
			if record == nil then
				records[id] = { gone = nil }
			end
			return not inArea
		end
		if record == nil then
			return false
		end
		if character == record.gone then
			return not inArea
		end
		if inArea then
			records[id] = nil
			return false
		end
		return true
	end
	function self.forget(id)
		records[id] = nil
	end
	return self
end

return table.freeze(MixLineAbsence)
