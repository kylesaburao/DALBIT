--!strict
-- The food side of a staff player's GRILL FOR GUESTS visit (brief 61 item 57, docs/detail-notes/61/phase3-design.md), part of
-- the food loop: Food.server builds it from the grill, REQUEST GRILL's state, the registry and the setting, and fills
-- FoodBus.grillSeam with what it returns, so DalbitTableside.Tableside needs no more of DalbitFood than that seam.
--
--   FoodTableside.new(d: Deps) -> Built   { seam, cleared }
--     seam      Seam: now, load, pieces, hasDiner, plated, requested, ensureJob, reach, turn, take, onCleared
--     cleared(key)   the sitting ended (FoodGrill.onClear): every onCleared listener is told
-- A take lands on the requester's plate when they still sit at the table with a plate, else on the plate of a seat chosen by
-- FoodGrill.takerSeat; with no plate anywhere it lands nowhere and the piece stays on the grill.
-- Types: Deps, Seam (FoodBus.GrillSeam's shape: Food.server assigns one to the other), Built.
type Inst = any

export type Deps = {
	grill: {
		load: (key: string) -> (number, number),
		turn: (key: string, id: any, actor: any) -> any?,
		takeCredited: (key: string, id: any, seat: Inst?) -> any?,
	},
	takerSeat: (seats: { Inst }, hasPlate: (Inst) -> boolean, pick: (n: number) -> number) -> Inst?,
	grillFor: { isOpen: (key: string) -> boolean, requester: (key: string) -> Inst? },
	tables: {
		grillOf: (key: string) -> { pieces: { any } }?,
		staffReach: (character: Inst, key: string) -> boolean,
	},
	setting: { plateOf: (key: string, seat: Inst) -> Inst? },
	world: {
		now: () -> number,
		occupiedSeats: (key: string) -> { Inst },
		seatOf: (player: Inst) -> (string?, Inst?),
	},
	post: (key: string) -> boolean, -- posts the table's GrillFor job at player priority; false when nobody covers it
	pick: (n: number) -> number, -- 1..n
}
export type Seam = {
	now: () -> number,
	load: (key: string) -> (number, number),
	pieces: (key: string) -> { any },
	hasDiner: (key: string) -> boolean,
	plated: (key: string) -> boolean,
	requested: (key: string) -> boolean,
	ensureJob: (key: string) -> boolean,
	reach: (character: Inst, key: string) -> boolean,
	turn: (key: string, id: number, actor: number) -> any?,
	take: (key: string, id: number) -> any?,
	onCleared: (fn: (key: string) -> ()) -> () -> (),
}
export type Built = { seam: Seam, cleared: (key: string) -> () }

local FoodTableside = {}

function FoodTableside.new(d: Deps): Built
	local listeners: { [number]: (key: string) -> () } = {}
	local nextListener = 0

	local function hasPlate(key: string): (Inst) -> boolean
		return function(seat: Inst): boolean
			return d.setting.plateOf(key, seat) ~= nil
		end
	end
	-- the seat a take lands at: the requester's while they sit at the table with a plate, else any plated seat
	local function takeSeat(key: string): Inst?
		local requester = d.grillFor.requester(key)
		if requester ~= nil then
			local at, seat = d.world.seatOf(requester)
			if at == key and seat ~= nil and hasPlate(key)(seat) then
				return seat
			end
		end
		return d.takerSeat(d.world.occupiedSeats(key), hasPlate(key), d.pick)
	end

	local seam: Seam = {
		now = d.world.now,
		load = d.grill.load,
		pieces = function(key: string): { any }
			local rec = d.tables.grillOf(key)
			return if rec ~= nil then rec.pieces else {}
		end,
		hasDiner = function(key: string): boolean
			return #d.world.occupiedSeats(key) > 0
		end,
		plated = function(key: string): boolean
			return d.takerSeat(d.world.occupiedSeats(key), hasPlate(key), function(): number
				return 1
			end) ~= nil
		end,
		requested = d.grillFor.isOpen,
		ensureJob = function(key: string): boolean
			return d.grillFor.isOpen(key) or d.post(key)
		end,
		reach = d.tables.staffReach,
		turn = function(key: string, id: number, actor: number): any?
			return d.grill.turn(key, id, actor)
		end,
		take = function(key: string, id: number): any?
			local seat = takeSeat(key)
			if seat == nil then
				return nil
			end
			return d.grill.takeCredited(key, id, seat)
		end,
		onCleared = function(fn: (key: string) -> ()): () -> ()
			nextListener += 1
			local id = nextListener
			listeners[id] = fn
			return function()
				listeners[id] = nil
			end
		end,
	}
	local function cleared(key: string)
		for _, fn in table.clone(listeners) do
			fn(key)
		end
	end
	return { seam = seam, cleared = cleared }
end

return table.freeze(FoodTableside)
