--!strict
-- DeckClub: the shift server's reach into the club's player deck (DalbitClub.ClubDeck), found by name when it appears, never
-- waited for, so a place without the club runs ECLIPSE's deck chip as closed (the chip reads FULL). The three pieces are
-- WorkConfig.Hooks' ClubDeck (the seam's module), ClubDeckNames (its names) and ClubConfig (the club's Configuration, whose
-- attributes are the deck's state). ModuleScript at ServerScriptService.DalbitWork.DeckClub.
--
--   DeckClub.new(ctx) -> DeckClub   ctx: { W, scope, say }
--   club.open() -> boolean          the club says the deck may be taken (false with no club)
--   club.hold(player) -> (boolean, string?)  take the deck: false with WorkNames.DeckRefusal.Closed (no club, a held
--                                   deck or a closed one)
--   club.release(player)            let go of it
--   club.holds(player) -> boolean   whether this player holds it now
--   club.hype(now)                  the player DJ's HYPE, for the clients' camera shake (ClubShake)
-- Types: Ctx, DeckClub.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SayOnce = require(ReplicatedStorage.DalbitShared.SayOnce)
local Scope = require(ReplicatedStorage.DalbitShared.Scope)
local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)
local WorkWatch = require("./WorkWatch")

type Deck = {
	open: () -> boolean,
	hold: (userId: number) -> (boolean, string?),
	release: (userId: number) -> boolean,
	holder: () -> number?,
	hype: (now: number) -> (),
}
type Access = { get: (name: string) -> unknown, set: (name: string, value: unknown) -> () }
type ClubDeckModule = { new: (names: any, carrier: Access) -> Deck }

export type Ctx = { W: WorkConfig.Config, scope: Scope.Scope, say: SayOnce.Say }
export type DeckClub = {
	open: () -> boolean,
	hold: (player: Player) -> (boolean, string?),
	release: (player: Player) -> (),
	holds: (player: Player) -> boolean,
	hype: (now: number) -> (),
}

local DeckClub = {}

function DeckClub.new(ctx: Ctx): DeckClub
	local club: ClubDeckModule? = nil
	local names: any = nil
	local carrier: Instance? = nil
	local deck: Deck? = nil

	local function rebuild()
		local config = carrier
		if club == nil or names == nil or config == nil then
			deck = nil
			return
		end
		deck = club.new(names, {
			get = function(name: string): unknown
				return config:GetAttribute(name)
			end,
			set = function(name: string, value: unknown)
				config:SetAttribute(name, value)
			end,
		})
	end
	local hooks = ctx.W.Hooks
	WorkWatch.at(ctx.scope, hooks.ClubDeck, function(m)
		club = WorkWatch.module(m, { "new" }, ctx.say)
		rebuild()
	end)
	WorkWatch.at(ctx.scope, hooks.ClubDeckNames, function(m)
		names = WorkWatch.module(m, {}, ctx.say)
		rebuild()
	end)
	WorkWatch.at(ctx.scope, hooks.ClubConfig, function(i)
		carrier = i
		rebuild()
	end)

	local function open(): boolean
		local d = deck
		return d ~= nil and d.open()
	end
	local function hold(player: Player): (boolean, string?)
		local d = deck
		if d == nil then
			ctx.say(
				"noclub",
				"DalbitWork.DeckClub: no club deck (ClubDeck, its names or the club's Configuration), so ECLIPSE's deck stays closed"
			)
			return false, WorkNames.DeckRefusal.Closed
		end
		local ok = d.hold(player.UserId)
		return ok, if ok then nil else WorkNames.DeckRefusal.Closed
	end
	local function release(player: Player)
		local d = deck
		if d ~= nil then
			d.release(player.UserId)
		end
	end
	local function holds(player: Player): boolean
		local d = deck
		return d ~= nil and d.holder() == player.UserId
	end
	local function hype(now: number)
		local d = deck
		if d ~= nil then
			d.hype(now)
		end
	end
	return { open = open, hold = hold, release = release, holds = holds, hype = hype }
end

return DeckClub
