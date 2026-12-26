--!strict
-- The wrap book's keeper (brief 74 items 6 to 8; part of the food loop). A player's book is the classic wraps they have
-- made, saved in the profile (the section EatDepthNames.SECTION.Wraps, { found = { [classic id] = true } }). It reads a
-- bite's ActInfo, finds the classic a wrap makes (WrapRules.match over its contents and sauce) and, for a classic new to
-- the player, saves it, pays NEW WRAP MOON, counts it toward SSAM MASTER and sends the book to its player. Pure Luau with
-- no Roblox API: the runtime (EatMomentsWorld) passes its deps in, so tests drive it offline.
--
--   FoodWraps.new(deps) -> FoodWraps   deps: { classics (Kit.Food.Wraps.Classics), points (Kit.Profile.Earn.Wrap), word
--       (Kit.Profile.ToastWords.Wrap), read(player) -> FoodProfile.Read? (profile authority and mode), section(player) ->
--       { [string]: any }? (ProfileApi.section for the book's name), setSection(player, data) -> boolean, grant(player, id,
--       points, word) -> boolean (a play grant), bump(player, stat, delta) -> boolean, badge(player) (the SSAM MASTER
--       badge, called once with the last classic), send(player, found) (WrapBook: the found ids in book order), say(why)
--       (warned once per reason by the caller) }
--   discover(player, info) -> boolean   the first bite (info.first) of a wrap (info.kind Wrap) that makes a classic the
--       player had not found: saved, paid (id EatDepthNames.GRANT.Wrap .. the classic's id: once ever), counted, sent; true.
--       False for any other bite, a free wrap, a classic already found, a player without an authoritative or session-only profile (said once: the wrap
--       still shows its name) or a save that did not land (then nothing is paid)
--   found(player) -> { string }?   the ids the player has found, in book order; nil without an authoritative or session-only profile
--   send(player)                  sends the player their book (WrapBook), nothing without an authoritative or session-only profile
-- Values: Kit.Food.Wraps.Classics, Kit.Profile.Earn.Wrap, Kit.Profile.ToastWords.Wrap.
-- Types: Deps, FoodWraps. ModuleScript at ServerScriptService.DalbitFood.FoodWraps. Mirror of
-- studio/services/ServerScriptService/DalbitFood/FoodWraps.luau.
local EatDepthNames = require("../../ReplicatedStorage/DalbitFood/EatDepthNames")
local EatHold = require("./EatHold")
local FoodProfile = require("./FoodProfile")
local Hand = require("../../ReplicatedStorage/DalbitFood/Hand")
local WrapRules = require("../../ReplicatedStorage/DalbitFood/WrapRules")

type Inst = any

export type Deps = {
	classics: { WrapRules.Classic },
	points: number,
	word: string,
	read: (player: Inst) -> FoodProfile.Read?,
	section: (player: Inst) -> { [string]: any }?,
	setSection: (player: Inst, data: { [string]: any }) -> boolean,
	grant: (player: Inst, id: string, points: number, word: string) -> boolean,
	bump: (player: Inst, stat: string, delta: number) -> boolean,
	badge: (player: Inst) -> (),
	send: (player: Inst, found: { string }) -> (),
	say: (why: string) -> (),
}
export type FoodWraps = {
	discover: (player: Inst, info: EatHold.ActInfo) -> boolean,
	found: (player: Inst) -> { string }?,
	send: (player: Inst) -> (),
}

local SECTION, STAT, GRANT = EatDepthNames.SECTION, EatDepthNames.STAT, EatDepthNames.GRANT

local FoodWrapsModule = {}

function FoodWrapsModule.new(deps: Deps): FoodWraps
	-- the saved ids as a set (a copy), then the ids in book order
	-- A failed load still allows play, but its empty view cannot replace a saved book.
	local function savedSet(player: Inst): { [string]: boolean }?
		if not FoodProfile.canReadSections(deps.read(player)) then
			return nil
		end
		local out: { [string]: boolean } = {}
		local data = deps.section(player)
		local ids = if data ~= nil then data[SECTION.Found] else nil
		if type(ids) == "table" then
			for id, on in ids do
				if on == true then
					out[tostring(id)] = true
				end
			end
		end
		return out
	end
	local function inBookOrder(set: { [string]: boolean }): { string }
		local out: { string } = {}
		for _, row in WrapRules.book(set, deps.classics) do
			if row.found then
				table.insert(out, row.id)
			end
		end
		return out
	end

	local function found(player: Inst): { string }?
		local set = savedSet(player)
		return if set ~= nil then inBookOrder(set) else nil
	end

	local function send(player: Inst)
		local ids = found(player)
		if ids ~= nil then
			deps.send(player, ids)
		end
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
		local set = savedSet(player)
		if set == nil then
			deps.say("a classic wrap was made by a player whose profile is not loaded: not saved or paid")
			return false
		end
		if set[id] == true then
			return false
		end
		set[id] = true
		if not deps.setSection(player, { [SECTION.Found] = set }) then
			deps.say("the wrap book did not save " .. id .. ": not paid")
			return false
		end
		deps.grant(player, GRANT.Wrap .. id, deps.points, deps.word)
		deps.bump(player, STAT.WrapsFound, 1)
		local ids = inBookOrder(set)
		if #ids == #deps.classics then
			deps.badge(player)
		end
		deps.send(player, ids)
		return true
	end

	return { discover = discover, found = found, send = send }
end

return table.freeze(FoodWrapsModule)
