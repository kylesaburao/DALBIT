--!strict
-- VipBooths owns one registry per script lifetime. A prompt identifies its original seat even
-- after detachment. Removing the last seat retires the chunk's booth, including deferred work.
-- Registration records whether the hold itself suppressed touch. Only that change is undone.
-- Pure, exercised by tests/vipbooth.luau. Claims keys are the actual seats.
local Claims = require("./Claims")
local HostRules = require("./HostRules")

export type Registration<P> = { prompt: P, restoreTouch: boolean, disconnect: () -> () }
export type Booth<C, S, P> = {
	chunk: C,
	seats: { [S]: Registration<P> },
	owner: { [string]: any },
	queued: boolean,
}
export type Registry<C, S, P> = {
	booths: { [C]: Booth<C, S, P> },
	boothOf: { [S]: Booth<C, S, P> },
	seatOf: { [P]: S },
}
local VipSeats = {}

function VipSeats.isClaim(owner: any, kind: string): boolean
	return HostRules.isPlayerHold(owner) and owner.kind == kind
end

function VipSeats.new<C, S, P>(): Registry<C, S, P>
	return { booths = {}, boothOf = {}, seatOf = {} }
end

function VipSeats.register<C, S, P>(
	state: Registry<C, S, P>,
	chunk: C,
	seat: S,
	prompt: P,
	kind: string,
	disconnect: () -> ()
): Booth<C, S, P>
	local booth = state.booths[chunk]
	if booth == nil then
		booth = { chunk = chunk, seats = {}, owner = HostRules.hold(kind, nil), queued = false }
		state.booths[chunk] = booth
	end
	booth.seats[seat] = { prompt = prompt, restoreTouch = false, disconnect = disconnect }
	state.boothOf[seat] = booth
	state.seatOf[prompt] = seat
	return booth
end

function VipSeats.current<C, S, P>(state: Registry<C, S, P>, booth: Booth<C, S, P>): boolean
	return state.booths[booth.chunk] == booth
end

-- A contact plate may stand in only for native touch that THIS hold
-- suppressed. A stale event after a swap or a transfer has no authority.
function VipSeats.contact<C, S, P>(state: Registry<C, S, P>, booth: Booth<C, S, P>, seat: S): boolean
	return state.boothOf[seat] == booth and booth.seats[seat].restoreTouch and Claims.owner(seat) == booth.owner
end

function VipSeats.apply<C, S, P>(booth: Booth<C, S, P>, seat: S, held: boolean, canTouch: boolean): boolean
	local entry = booth.seats[seat]
	if held then
		if not Claims.claim(seat, booth.owner) then
			error("VipSeats: booth lost its seat claim")
		end
		if canTouch then
			entry.restoreTouch = true
		end
		return false
	end
	Claims.release(seat, booth.owner)
	local restore = entry.restoreTouch
	entry.restoreTouch = false
	return restore or canTouch
end

function VipSeats.forget<C, S, P>(state: Registry<C, S, P>, seat: S)
	local booth = state.boothOf[seat]
	local entry = booth.seats[seat]
	state.seatOf[entry.prompt] = nil
	state.boothOf[seat] = nil
	booth.seats[seat] = nil
	if next(booth.seats) == nil then
		state.booths[booth.chunk] = nil
	end
	entry.disconnect()
end

return table.freeze(VipSeats)
