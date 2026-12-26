--!strict
-- Bars owns one book per server. A ticket holds its own pieces until cancellation
-- or a synchronous commit. Never recycle tokens, even when Building resets.
-- The adapter supplies live identity, occupied room and atomic placement.
local BarReservations = {}

export type Spot = { x: number, y: number, z: number, yaw: number, r: number, hx: number?, hy: number? }
export type Piece = {
	class: string,
	recipe: string,
	attrs: { [string]: any },
	r: number,
	spot: Spot?,
	hand: boolean?,
	tower: boolean?,
}
export type Ticket = {
	id: number,
	owner: any,
	destination: any,
	items: { [string]: number },
	payload: any,
	barToken: number?,
}
export type Order = {
	id: number,
	owner: any,
	destination: any,
	pieces: { Piece },
	committing: boolean,
}
export type World = {
	current: (any) -> boolean,
	pieces: (Ticket) -> { Piece }?,
	plan: (Order, { Spot }) -> boolean,
	lay: (Order, { Instance }) -> boolean,
	remove: (Instance) -> (),
	warn: (string) -> (),
}

function BarReservations.new(world: World)
	local serial = 0
	local pending: { [number]: Order } = {}
	local book = {}

	function book.cancel(token: number): boolean
		local order = pending[token]
		if order == nil or order.committing then
			return false
		end
		pending[token] = nil
		return true
	end

	function book.reset()
		table.clear(pending)
	end

	local function occupied(destination: any): { Spot }
		local spots = {}
		for _, order in pending do
			if order.destination.anchor == destination.anchor then
				for _, piece in order.pieces do
					local spot = assert(piece.spot, "unreserved piece")
					table.insert(spots, spot)
				end
			end
		end
		return spots
	end

	function book.reserve(ticket: Ticket): number?
		local destination = ticket.destination
		if destination == nil or not world.current(destination) then
			return nil
		end
		local pieces = world.pieces(ticket)
		if pieces == nil or #pieces == 0 then
			return nil
		end
		local order: Order = {
			id = ticket.id,
			owner = ticket.owner,
			destination = table.clone(destination),
			pieces = pieces,
			committing = false,
		}
		if not world.plan(order, occupied(destination)) then
			return nil
		end
		serial += 1
		pending[serial] = order
		return serial
	end

	-- Kitchen split retains entire classes. Keep the original spots and random cuts.
	function book.trim(ticket: Ticket)
		local token = ticket.barToken
		local order = if token ~= nil then pending[token] else nil
		if order == nil or order.committing or order.id ~= ticket.id then
			return
		end
		for i = #order.pieces, 1, -1 do
			if ticket.items[order.pieces[i].class] == nil then
				table.remove(order.pieces, i)
			end
		end
	end

	-- Second result distinguishes a fresh loss from a repeated terminal attempt.
	function book.commit(tray: { barToken: number?, ticket: number }): (boolean, boolean)
		local token = tray.barToken
		if token == nil then
			return false, false
		end
		local order = pending[token]
		if order == nil or order.id ~= tray.ticket or order.committing then
			return false, false
		end
		order.committing = true
		local added: { Instance } = {}
		local ok, result = pcall(function()
			return #order.pieces > 0 and world.current(order.destination) and world.lay(order, added)
		end)
		pending[token] = nil
		if not ok or not result then
			for _, entry in added do
				world.remove(entry)
			end
			if not ok then
				world.warn("Bars: lay failed: " .. tostring(result))
			end
			return false, true
		end
		return true, false
	end

	return book
end

return BarReservations
