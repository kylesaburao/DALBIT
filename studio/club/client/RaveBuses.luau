--!strict
-- The rave's buses by show venue (brief 41 item 21, docs/detail-notes/show-control/venues.md section 4): one cones' bus
-- per venue, so each venue's RaveRig session writes and its ClubRig reads only its own. The bus's shape and its
-- fields' meaning are RaveBus's (studio/club/client/RaveBus.luau, whose header is the bus's contract).
--   RaveBuses.new() -> Bus        a bus at its defaults (inactive, no heads or pars, the shares at their full values)
--   RaveBuses.of(venueId) -> Bus  the venue's bus: made by new() on the venue's first ask, the same table after
-- State: the registry (venue id to bus) is this module's one state, and this module its one owner: nothing else
-- creates or replaces an entry. A bus's fields are written by its venue's RaveRig session alone. The default venue's
-- bus (VenueNames.Default) is the table RaveBus returns, so ClubRave.bus and every reader of RaveBus read ECLIPSE's.
-- Pure Luau, no Roblox API (the Bus type names BasePart and Vector3 for its keys and aims).
-- Test: studio/club/tests/show/venues.luau.
-- ModuleScript at ReplicatedStorage.DalbitClub.RaveBuses. Mirror of studio/club/client/RaveBuses.luau.
export type Bus = {
	active: boolean,
	heads: { [number]: number },
	aim: { [number]: Vector3 },
	headWhite: { [number]: boolean },
	pars: { [BasePart]: number },
	parWhite: { [BasePart]: boolean },
	shaft: number,
	speed: number?, -- nil: ClubRig uses its own
	open: number?, -- nil: ClubRig uses its own
	openRange: number?, -- nil: ClubRig uses its own
	accel: number?,
	blend: number?,
}

local RaveBuses = {}

-- venue id to its bus (the module's one state; see the header)
local registry: { [string]: Bus } = {}

function RaveBuses.new(): Bus
	return {
		active = false,
		heads = {},
		aim = {},
		headWhite = {},
		pars = {},
		parWhite = {},
		shaft = 0,
		speed = 1,
		open = 1,
		openRange = 1,
	}
end

function RaveBuses.of(venueId: string): Bus
	local bus = registry[venueId]
	if bus == nil then
		bus = RaveBuses.new()
		registry[venueId] = bus
	end
	return bus
end

return table.freeze(RaveBuses)
