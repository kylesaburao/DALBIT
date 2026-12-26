--!strict
-- The hall DJ's deck on the server (6c-design.md decisions 12-13): a DJ seated by the DJ line on the line chip (WorkConfig.Chips'
-- deck: the zone; DeckSeats books the seat) holds the chip's deck zone for HYPE while on shift. The DJ line's mixer
-- (ServerScriptService.DalbitMix) plays the music and pays the JOBs; this module keeps who holds a deck, fires HYPE and tells
-- the mixer when a deck's holder stops. The rules are DeckRules'; the values WorkConfig.Decks. ModuleScript at
-- ServerScriptService.DalbitWork.Decks.
--
--   HYPE: at most one each HypeGap: SoundSync's HypeAttribute .. zone is set to the server time; every client in earshot
--     hears the crowd's cheer (DecksCheer). A seat booked apart (another venue's: DeckRules.apart) writes nothing to the
--     chip's zone, so its HYPE is refused.
--
--   Decks.new(ctx) -> Decks   ctx: Ctx below
--   decks.start(player, chip, booking?)   the chip's deck zone is the player's; booking (DeckRules.Booking): the seat the
--                                 DJ line booked (DeckSeats)
--   decks.stop(player, notified?)            the player's deck ends; ctx.stopped(player) runs unless Work already notified the booking owner
--   decks.hype(player) -> boolean   HYPE for the player's deck, HypeGap included; false when the player holds no deck or it
--                                 is refused (DeckHooks.hype is the way in for other systems)
--   decks.destroy()               every deck dropped
-- Hooks (Ctx.stopped, optional; Work.server forwards it to DeckHooks, where ServerScriptService.DalbitMix binds):
-- stopped(player) once when a player who held a deck stops (clock-out, idle clock-out, leaving).
-- Types: Ctx, Decks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local DeckRules = require(ReplicatedStorage.DalbitWork.DeckRules)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local SoundNames = require(ReplicatedStorage.DalbitSound.SoundNames)

type KitT = typeof(require(ServerStorage.DalbitBuild.Kit))

export type Ctx = {
	W: WorkConfig.Config,
	Kit: KitT,
	say: SayOnce.Say,
	stopped: ((player: Player) -> ())?,
}
export type Decks = {
	start: (player: Player, chip: WorkConfig.Chip, booking: DeckRules.Booking?) -> (),
	stop: (player: Player, notified: boolean?) -> (),
	hype: (player: Player) -> boolean,
	destroy: () -> (),
}

type On = {
	zone: string,
	deck: DeckRules.Deck,
	booking: DeckRules.Booking?, -- the DJ line booked the seat
}

local Decks = {}

function Decks.new(ctx: Ctx): Decks
	local D = ctx.W.Decks
	local on: { [Player]: On } = {}

	local function start(player: Player, chip: WorkConfig.Chip, booking: DeckRules.Booking?)
		local zone = chip.deck
		if zone == nil or ctx.Kit.Sound.Playlists[zone] == nil then
			ctx.say("zone:" .. tostring(zone), "DalbitWork.Decks: chip " .. chip.id .. " has no playlist zone")
			return
		end
		on[player] = { zone = zone, deck = DeckRules.new(), booking = booking }
	end

	local function stop(player: Player, notified: boolean?)
		if on[player] ~= nil then
			on[player] = nil
			if not notified and ctx.stopped ~= nil then
				ctx.stopped(player)
			end
		end
	end

	local function hype(player: Player): boolean
		local d = on[player]
		if d == nil or DeckRules.apart(d.booking) then
			return false
		end
		local now = workspace:GetServerTimeNow()
		if not DeckRules.hype(d.deck, now, D) then
			return false
		end
		local sync = ReplicatedStorage:FindFirstChild(SoundNames.Inst.SoundSync)
		if sync ~= nil then
			sync:SetAttribute(D.HypeAttribute .. d.zone, now)
		else
			ctx.say("sync", "DalbitWork.Decks: no SoundSync to publish a HYPE on")
		end
		return true
	end

	local function destroy()
		table.clear(on)
	end

	return { start = start, stop = stop, hype = hype, destroy = destroy }
end

return Decks
