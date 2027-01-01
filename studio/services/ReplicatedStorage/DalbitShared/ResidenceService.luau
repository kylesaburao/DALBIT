--!strict
-- Apartment housekeeping uses server seconds. Every worker returns home
-- before the shared interval at the end of a round. Tests in tests/residence_service.luau.
local Service = {
	Root = "ResidenceService",
	Cycle = 540,
	Quiet = 60,
}

function Service.clock(now: number): (number, boolean)
	local phase = now % Service.Cycle
	return phase, phase >= Service.Cycle - Service.Quiet
end

return table.freeze(Service)
