--!strict
-- The order row's fit to the world (OrderRowView): the row is drawn at design px and a UIScale shrinks it to the
-- BillboardGui's AbsoluteSize, which the engine reports only once the billboard is on screen and which reads 0 while it
-- is out of view. Until a real height is reported the row must stay hidden; drawn at its design size it would show at
-- many times its world size for the frame it comes into view. Pure Luau: no Roblox services, no requires.
--
--   OrderRowFit.fit(absHeight, side) -> number?   the UIScale that makes `side` design px fill `absHeight` px, or nil
--                                                 when no usable height is reported (the row stays hidden)
local OrderRowFit = {}

function OrderRowFit.fit(absHeight: number, side: number): number?
	if absHeight ~= absHeight or absHeight <= 0 or absHeight == math.huge or side <= 0 then
		return nil
	end
	return absHeight / side
end

return OrderRowFit
