--!strict
-- HandCompany: whether anyone else sits at the eater's table (brief 74 item 4, ToolReact.Company.others), pure Luau
-- with no Roblox API: the seated occupants' names are passed in, so the offline tests (tests/hand_company.luau) drive it.
-- HandTools reads the names from the Seats the table's spots name (Spots.ATTR.Seat) and their Occupant.
--
--   HandCompany.others(occupants, self) -> boolean   occupants: the name of whoever sits in each of the table's
--       occupied seats; true when any is someone other than self. Names are unique per character, an NPC's included
-- ModuleScript at ReplicatedStorage.DalbitFood.HandCompany. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/HandCompany.luau.

local HandCompany = {}

function HandCompany.others(occupants: { string }, self: string): boolean
	for _, name in occupants do
		if name ~= self then
			return true
		end
	end
	return false
end

return table.freeze(HandCompany)
