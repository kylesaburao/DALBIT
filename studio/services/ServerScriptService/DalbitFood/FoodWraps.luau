--!strict
-- Food validates classic first bites. Profile owns discovery, deduplication, pay and counting.
--   FoodWraps.new(deps) uses Kit.Food.Wraps.Classics and EatMomentsWorld's profile and presentation adapters.
--   discover(player, info) reports novelty for the immediate bite reaction only. An uncertain bite can
--       still enter the profile ledger without announcing novelty or changing the visible book.
--   found(player) returns committed or session-only ids in catalogue order, nil without authority.
--   refresh(player) publishes initial or changed membership and reconciles SSAM MASTER once per player.
--   send(player) also resends unchanged membership for a new character. forget(player) ends that lifetime.
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")
local EatHold = require("./EatHold")
local FoodProfile = require("./FoodProfile")
local Hand = require("../../ReplicatedStorage/DalbitFood/Hand")
local WrapRules = require("../../ReplicatedStorage/DalbitFood/WrapRules")

type Inst = any

export type Deps = {
	classics: { WrapRules.Classic },
	read: (player: Inst) -> FoodProfile.Read?,
	section: (player: Inst) -> { [string]: any }?,
	discoverWrap: (player: Inst, id: string) -> boolean,
	badge: (player: Inst) -> (),
	send: (player: Inst, found: { string }) -> (),
	say: (why: string) -> (),
}
export type FoodWraps = {
	discover: (player: Inst, info: EatHold.ActInfo) -> boolean,
	found: (player: Inst) -> { string }?,
	send: (player: Inst) -> (),
	refresh: (player: Inst) -> (),
	forget: (player: Inst) -> (),
}

local FoodWrapsModule = {}

local function sameBook(previous: { string }?, ids: { string }): boolean
	if previous == nil or #previous ~= #ids then
		return false
	end
	for i, id in ids do
		if previous[i] ~= id then
			return false
		end
	end
	return true
end

function FoodWrapsModule.new(deps: Deps): FoodWraps
	local published: { [Inst]: { string } } = {}

	local function found(player: Inst): { string }?
		if not FoodProfile.canReadSections(deps.read(player)) then
			return nil
		end
		local data = deps.section(player)
		local ids = if data ~= nil then data[EatDepthNames.SECTION.Found] else nil
		local out: { string } = {}
		if type(ids) == "table" then
			for _, row in WrapRules.book(ids, deps.classics) do
				if row.found then
					table.insert(out, row.id)
				end
			end
		end
		return out
	end

	local function publish(player: Inst, resend: boolean)
		local ids = found(player)
		local previous = published[player]
		if ids == nil or (not resend and sameBook(previous, ids)) then
			return
		end
		published[player] = ids
		if #ids == #deps.classics and (previous == nil or #previous < #ids) then
			deps.badge(player)
		end
		deps.send(player, ids)
	end

	local function refresh(player: Inst)
		publish(player, false)
	end

	local function discover(player: Inst, info: EatHold.ActInfo): boolean
		if info.first ~= true or info.kind ~= Hand.ITEM.Wrap or info.contents == nil or info.contents == "" then
			return false
		end
		local sauce: EatDepthNames.Sauce? = nil
		if info.sauce == EatDepthNames.SAUCE.Gireum or info.sauce == EatDepthNames.SAUCE.Ssamjang then
			sauce = info.sauce :: EatDepthNames.Sauce
		end
		local id = WrapRules.match(WrapRules.decode(info.contents), sauce, deps.classics)
		if id == nil then
			return false
		end
		local view = deps.read(player)
		if view == nil then
			deps.say("a classic wrap was made by a player without a ready profile: not saved or paid")
			return false
		end
		local isNew = deps.discoverWrap(player, id)
		if isNew and view.sessionOnly then
			refresh(player)
		end
		return isNew and FoodProfile.canReadSections(view)
	end

	return {
		discover = discover,
		found = found,
		refresh = refresh,
		send = function(player: Inst)
			publish(player, true)
		end,
		forget = function(player: Inst)
			published[player] = nil
		end,
	}
end

return table.freeze(FoodWrapsModule)
