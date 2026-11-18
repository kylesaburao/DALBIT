--!strict
-- ColourMemo: what one grill piece's parts last showed, so the client repaints a side only when its tone moved. Pure
-- Luau on plain values, no Roblox API and no requires: FoodClient reads each side's stage and fraction (Grill.look)
-- every frame and asks the memo whether that side's parts are already painted that way.
--
-- A memo remembers, per side (1 or 2), the stage and fraction last painted, and the identities the paint went onto
-- (the piece's meat model, its coloured-parts list, its meat class: anything whose change makes a repaint needed, since
-- a new model or list comes unpainted). The comparison is exact, so what is drawn is what the per-frame repaint drew: a
-- side that is not cooking (the up side, a done side inside its window, a deeply burnt or frozen piece) writes nothing,
-- and a cooking side writes as before.
--
--   ColourMemo.new() -> Memo
--   ColourMemo.begin(memo, epoch, ...) -> ()   starts a frame's paint: the epoch (a number that changes when the tone
--       ramp reloads) and the identities the paint goes onto; a change in either forgets every side
--   ColourMemo.changed(memo, side, stage, fraction) -> boolean   true when the side's stage or fraction is not the last
--       one recorded (or none is), and records it; false when its parts already show it
--   ColourMemo.reset(memo) -> ()               forgets everything (a piece whose attributes changed)
-- Types: Memo.
-- ModuleScript at ReplicatedStorage.DalbitFood.ColourMemo. Mirror of
-- studio/services/ReplicatedStorage/DalbitFood/ColourMemo.luau in the project folder. Tests: tests/colourmemo.luau.
local ColourMemo = {}

export type Memo = {
	epoch: number?,
	ids: { unknown },
	idCount: number,
	stage: { [number]: string? },
	fraction: { [number]: number? },
}

function ColourMemo.new(): Memo
	return { epoch = nil, ids = {}, idCount = 0, stage = {}, fraction = {} }
end

function ColourMemo.reset(memo: Memo)
	memo.epoch = nil
	table.clear(memo.stage)
	table.clear(memo.fraction)
end

function ColourMemo.begin(memo: Memo, epoch: number, ...: unknown)
	local count = select("#", ...)
	local same = memo.epoch == epoch and memo.idCount == count
	for i = 1, count do
		local id = select(i, ...)
		if same and memo.ids[i] ~= id then
			same = false
		end
		memo.ids[i] = id
	end
	for i = count + 1, memo.idCount do
		memo.ids[i] = nil
	end
	memo.idCount = count
	memo.epoch = epoch
	if not same then
		table.clear(memo.stage)
		table.clear(memo.fraction)
	end
end

function ColourMemo.changed(memo: Memo, side: number, stage: string, fraction: number?): boolean
	if memo.stage[side] == stage and memo.fraction[side] == fraction then
		return false
	end
	memo.stage[side], memo.fraction[side] = stage, fraction
	return true
end

return table.freeze(ColourMemo)
