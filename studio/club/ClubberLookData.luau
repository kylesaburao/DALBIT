-- STUB, to be replaced at merge by the clubbers branch's ClubberLookData (brief 18 item 25's looks). It only stands in
-- for that module's interface so the behaviour branch (clubbers-life) runs: two placeholder looks copied from
-- ClubLookData's pit dancers, renamed, with the clubber booleans the real looks carry (chain, cap, longHair).
--
--   ClubberLookData.LOOKS -- { Look }: the experienced clubbers' looks, each a ClubLookData look plus chain, cap and
--                         -- longHair; built with ClubLooks.build
-- Mirror of studio/club/ClubberLookData.luau in the project folder.
-- found, not waited for: the Life script requires this inside its controller pass, which must never hang
local ClubLookData = require(if script
	then assert(script.Parent:FindFirstChild("ClubLookData"), "ClubberLookData: no ClubLookData") :: ModuleScript
	else "./ClubLookData")

local ClubberLookData = {}

local function placeholder(from, name: string)
	local look = table.clone(from)
	look.name = name
	look.chain, look.cap, look.longHair = false, false, false
	return table.freeze(look)
end

local woman, man = nil, nil
for _, look in ClubLookData.LOOKS do
	if look.role == ClubLookData.DANCER then
		if woman == nil and look.head == ClubLookData.LOOKS[1].head then
			woman = look
		elseif man == nil and look.head ~= ClubLookData.LOOKS[1].head then
			man = look
		end
	end
end

ClubberLookData.LOOKS = table.freeze({
	placeholder(woman, "ClubberStubA"),
	placeholder(man, "ClubberStubB"),
})

return table.freeze(ClubberLookData)
