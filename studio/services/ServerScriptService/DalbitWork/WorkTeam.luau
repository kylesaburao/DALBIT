--!strict
-- WorkTeam: the TEAM bonus on the shift server (brief 61 item 43). A player's hand on an order (the cook's finish, the
-- bartender's mix, the pass's match, the runner's lift, the carry's delivery) is noted against the order's ticket
-- (TeamRules); when the order's tray is delivered, FoodBus.Delivered, the chain settles and each player in it is paid
-- Kit.Profile.Team.Moon through ProfileApi.grantPlay (a play grant, so the passes multiply it; the toast reads
-- "+N MOON TEAM"). A player cook's or bartender's finish of a dish for a player diner also names them on the ticket's
-- payload (Kit.Food.Models.GiftCard.KitchenKey), which Food lays as the card "FROM THE KITCHEN" over their name.
-- ModuleScript at ServerScriptService.DalbitWork.WorkTeam.
--
--   WorkTeam.new(ctx) -> Team   ctx: Ctx below
--   team.hand(player, ticket, verb)   the player's finish of `verb` (a WorkNames.Verb) on the kitchen ticket (nil: no
--                                     hand is noted); a Cook or Mix finish for a player diner stamps the payload once
--   team.delivered(tray)              FoodBus.Delivered's tray: settles its ticket's chain, the diner (the tray's owner, when a
--                                     Player) last; each player paid has the grant id team:<server>:<ticket>
--   team.left(userId)                 the player left: their TEAM Gap entry is dropped (Work.server calls it on PlayerRemoving)
-- The Gap starts only when grantPlay returned true (TeamRules.paid). Types: Ctx, Team. Offline tests: the chain book's (tests/team.luau).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TeamRules = require(ReplicatedStorage.DalbitWork.TeamRules)
local WorkNames = require(ReplicatedStorage.DalbitWork.WorkNames)

export type Ctx = {
	api: { grantPlay: (player: Player, id: string, points: number, word: string) -> boolean },
	cfg: { Moon: number, Word: string, MinPlayers: number, Gap: number, KeepSeconds: number },
	kitchenKey: string, -- the payload field the cook's name goes in (Kit.Food.Models.GiftCard.KitchenKey)
	server: string, -- this server's id: a ticket's id restarts with each server, so the grant id carries it
	now: () -> number,
	say: (reason: string, message: string) -> (),
}
export type Ticket = { id: number, owner: unknown?, isPlayer: boolean?, payload: unknown? }
export type Team = {
	hand: (player: Player, ticket: Ticket?, verb: string) -> (),
	delivered: (tray: unknown) -> (),
	left: (userId: number) -> (),
}

local WorkTeam = {}

local Verb = WorkNames.Verb
local GRANT = "team:%s:%d" -- the grant id: the server, the ticket

local function playerOf(owner: unknown): Player?
	if typeof(owner) == "Instance" and owner:IsA("Player") then
		return owner
	end
	return nil
end

function WorkTeam.new(ctx: Ctx): Team
	local book = TeamRules.new(ctx.cfg)
	local team = {} :: Team

	function team.hand(player: Player, ticket: Ticket?, verb: string)
		if ticket == nil then
			return
		end
		book.touch(ticket.id, player.UserId, ctx.now())
		local payload = ticket.payload
		if (verb == Verb.Cook or verb == Verb.Mix) and playerOf(ticket.owner) ~= nil and type(payload) == "table" then
			local stamped = payload :: { [string]: unknown }
			if stamped[ctx.kitchenKey] == nil then
				stamped[ctx.kitchenKey] = player.DisplayName
			end
		end
	end

	function team.delivered(tray: unknown)
		if type(tray) ~= "table" then
			return
		end
		local t = tray :: { [string]: unknown }
		local ticket = t.ticket
		if type(ticket) ~= "number" then
			ctx.say("delivered", "DalbitWork.WorkTeam: a delivered tray with no ticket id is not counted for TEAM")
			return
		end
		local diner = playerOf(t.owner)
		for _, userId in book.settle(ticket, if diner ~= nil then diner.UserId else nil, ctx.now()) do
			local player = Players:GetPlayerByUserId(userId)
			if player == nil then
				continue -- left before the pay: their Gap is not started
			end
			if ctx.api.grantPlay(player, string.format(GRANT, ctx.server, ticket), ctx.cfg.Moon, ctx.cfg.Word) then
				book.paid(userId, ctx.now())
			end
		end
	end

	function team.left(userId: number)
		book.leave(userId)
	end

	return table.freeze(team)
end

return table.freeze(WorkTeam)
