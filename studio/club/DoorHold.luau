--!strict
-- A counted hold on one door (a DJ swap's walkers, the club's dancers on their way in and out): the door is opened by the
-- first taker and let go by the last, so two walkers overlapping share one hold. Pure Luau: what opening and letting go do
-- is passed in, so the offline test (studio/club/tests/doorhold.luau) drives it with fakes. Each Hold's count is its own: no
-- module state.
--
--   DoorHold.new(open, shut) -> Hold
--   Hold.take()          -- one more walker holds it; the first calls open()
--   Hold.give()          -- one walker lets go; the last calls shut(); with none holding (after a drop) nothing happens
--   Hold.drop()          -- every walker lets go at once (a stop): shut() once when any held it
--   Hold.count() -> number -- the walkers holding it now
-- ModuleScript at ServerScriptService.DalbitClub.DoorHold. Mirror of studio/club/DoorHold.luau in the project folder.
local DoorHold = {}

export type Hold = {
	take: () -> (),
	give: () -> (),
	drop: () -> (),
	count: () -> number,
}

function DoorHold.new(open: () -> (), shut: () -> ()): Hold
	local holders = 0
	return table.freeze({
		take = function()
			holders += 1
			if holders == 1 then
				open()
			end
		end,
		give = function()
			if holders == 0 then
				return
			end
			holders -= 1
			if holders == 0 then
				shut()
			end
		end,
		drop = function()
			if holders > 0 then
				holders = 0
				shut()
			end
		end,
		count = function(): number
			return holders
		end,
	})
end

return table.freeze(DoorHold)
