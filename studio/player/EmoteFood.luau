--!strict
-- How a player's emote or dance meets the food hand (brief 37 answers 22, 87 and 88): pure Luau on plain tables, with
-- the one effect and the food system's answers passed in, so Emotes.server runs it and the offline tests
-- (studio/player/tests/emote_food.luau) drive it with stand-in players.
--   EmoteFood.stowing(emoting, dancing) -> boolean   whether food is put away: while an emote or a dance plays
--   EmoteFood.tracker(set) -> Tracker   each player's emote and dance, and the effect set(player, on) called once
--       each time EmoteFood.stowing changes for them (Emotes.server writes Kit.Food.Tools.StowFoodAttribute on the
--       character, true or cleared; DalbitFood puts a food tool away while it is set, drinks stay in hand). Its calls:
--       tracker:emote(player, on)    an emote began (true) or ended (false)
--       tracker:dance(player, on)    a dance began or ended (DanceSession's dancing effect)
--       tracker:gone(player)         the character died or went, or the player left: both end, so a new character
--                                    starts clean
--       tracker:stows(player) -> boolean
--   EmoteFood.cheers(heldKind, isDrink, toast) -> boolean   CHEERS TO ALL: true when a drink is out (heldKind, the
--       character's Kit.Food.Eat.HeldKindAttribute, is a kind isDrink says is a drink: DalbitFood's Hand.isDrink) and
--       toast() (DalbitFood's toast) stands, so the real glass is raised; false (toast never asked when no drink is
--       out) for the empty-hand version, the emote played as it is
-- Types: Set, Tracker.
-- ModuleScript at ServerScriptService.DalbitPlayer.EmoteFood. Mirror of studio/player/EmoteFood.luau in the project
-- folder.
local EmoteFood = {}
EmoteFood.__index = EmoteFood

-- the effect: the player's stow state changed to on
export type Set = (player: any, on: boolean) -> ()
export type Tracker = typeof(setmetatable(
	{} :: { set: Set, emoting: { [any]: boolean? }, dancing: { [any]: boolean? } },
	EmoteFood
))

function EmoteFood.stowing(emoting: boolean, dancing: boolean): boolean
	return emoting or dancing
end

function EmoteFood.tracker(set: Set): Tracker
	return setmetatable({ set = set, emoting = {}, dancing = {} }, EmoteFood)
end

function EmoteFood.stows(self: Tracker, player: any): boolean
	return EmoteFood.stowing(self.emoting[player] == true, self.dancing[player] == true)
end

-- writes one of the player's flags (nil for off, so a gone player leaves nothing behind) and tells set on a change
local function write(self: Tracker, flags: { [any]: boolean? }, player: any, on: boolean)
	local before = self:stows(player)
	flags[player] = if on then true else nil
	local after = self:stows(player)
	if after ~= before then
		self.set(player, after)
	end
end

function EmoteFood.emote(self: Tracker, player: any, on: boolean)
	write(self, self.emoting, player, on)
end

function EmoteFood.dance(self: Tracker, player: any, on: boolean)
	write(self, self.dancing, player, on)
end

function EmoteFood.gone(self: Tracker, player: any)
	local before = self:stows(player)
	self.emoting[player], self.dancing[player] = nil, nil
	if before then
		self.set(player, false)
	end
end

function EmoteFood.cheers(heldKind: unknown, isDrink: (kind: string) -> boolean, toast: () -> boolean): boolean
	if type(heldKind) ~= "string" or not isDrink(heldKind) then
		return false
	end
	return toast()
end

return EmoteFood
