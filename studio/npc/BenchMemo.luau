--!strict
-- One sitting's bench lookup (SeatGroups.bench: where a seat is taken from and its stand points), found once and
-- read again by the sitting's later steps, so a guest does not redo every seat's approaches with fresh box queries at
-- each step. Life's guests keep one memo each (LifeWalk.benchOf): their seat want finds it afresh, taking the seat
-- reads it, standing up takes it (the next seat's, found at its want before the stand-up, stays), and a failed take
-- forgets it. Pure: the lookup is passed in.
--
--   BenchMemo.new()                     -- an empty memo (BenchMemo.Memo)
--   BenchMemo.fresh(memo, seat, find)   -- find(seat) now, kept as seat's lookup, and returned (nil: no bench)
--   BenchMemo.get(memo, seat, find)     -- seat's kept lookup (nil kept as nil), else fresh's
--   BenchMemo.take(memo, seat, find)    -- seat's kept lookup, forgotten; else find(seat) now, kept nowhere (a stand-up
--                                       -- from one seat leaves the next seat's lookup, found at its want, as it was)
--   BenchMemo.forget(memo)              -- nothing kept
local BenchMemo = {}

-- the seat whose lookup is kept (nil: none), and that lookup (nil when the seat is sat on from the floor)
export type Memo<S, B> = { seat: S?, bench: B? }

function BenchMemo.new<S, B>(): Memo<S, B>
	return { seat = nil, bench = nil }
end

function BenchMemo.fresh<S, B>(memo: Memo<S, B>, seat: S, find: (S) -> B?): B?
	local bench = find(seat)
	memo.seat, memo.bench = seat, bench
	return bench
end

function BenchMemo.get<S, B>(memo: Memo<S, B>, seat: S, find: (S) -> B?): B?
	if memo.seat ~= nil and memo.seat == seat then
		return memo.bench
	end
	return BenchMemo.fresh(memo, seat, find)
end

function BenchMemo.take<S, B>(memo: Memo<S, B>, seat: S, find: (S) -> B?): B?
	if memo.seat ~= nil and memo.seat == seat then
		local bench = memo.bench
		memo.seat, memo.bench = nil, nil
		return bench
	end
	return find(seat)
end

function BenchMemo.forget<S, B>(memo: Memo<S, B>)
	memo.seat, memo.bench = nil, nil
end

return table.freeze(BenchMemo)
