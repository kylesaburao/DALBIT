--!strict
-- WorkState: the WORK server's one shared state (who is on which shift, each player's panel and send bookkeeping), made once by
-- Work and passed to the modules that share it; no module keeps state of its own. ModuleScript at
-- ServerScriptService.DalbitWork.WorkState.
--
--   WorkState.new(W, chips) -> State    W the WorkConfig, chips WorkRules.chips' (the chips the roster has)
--   WorkState.seatOf(state, player) -> Seat   the player's panel state, made when missing
--   WorkState.say(state, player, line)  a passing line for the player's State (until Client.LineSeconds pass)
--   WorkState.sayDeck(state, player, line)  the DECKS panel's passing line (a refused press), shown as a line is
--   WorkState.rootAt(player) -> { number }  the root's position as plan x, y, z of the world, { 0, 0, 0 } with no character
-- Seat: open (the WORK panel), hostOpen (the HOST panel), last (WorkRules.gap's request times), sent (the State JSON last
-- sent, nil to send again whole), line and lineAt (a passing line and when it was said), deckLine and deckLineAt (the DECKS panel's).
-- Types: Seat, State.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorkConfig = require(ReplicatedStorage.DalbitWork.WorkConfig)
local WorkRules = require(ReplicatedStorage.DalbitWork.WorkRules)
local WorkPaths = require("./WorkPaths")

export type Seat = {
	open: boolean,
	hostOpen: boolean,
	last: { [string]: number },
	sent: string?,
	line: string?,
	lineAt: number,
	deckLine: string?,
	deckLineAt: number,
}
export type State = {
	W: WorkConfig.Config,
	book: WorkRules.Book,
	chips: { WorkConfig.Chip },
	chipById: { [string]: WorkConfig.Chip },
	seats: { [Player]: Seat },
	hostPlayer: Player?,
	alive: boolean,
}

local WorkState = {}

function WorkState.new(W: WorkConfig.Config, chips: { WorkConfig.Chip }): State
	local chipById: { [string]: WorkConfig.Chip } = {}
	for _, chip in chips do
		chipById[chip.id] = chip
	end
	return {
		W = W,
		book = WorkRules.new(),
		chips = chips,
		chipById = chipById,
		seats = {},
		hostPlayer = nil,
		alive = true,
	}
end

function WorkState.seatOf(state: State, player: Player): Seat
	local s = state.seats[player]
	if s == nil then
		s = {
			open = false,
			hostOpen = false,
			last = {},
			sent = nil,
			line = nil,
			lineAt = 0,
			deckLine = nil,
			deckLineAt = 0,
		}
		state.seats[player] = s
	end
	return s
end

function WorkState.say(state: State, player: Player, line: string?)
	local s = WorkState.seatOf(state, player)
	s.line, s.lineAt = line, os.clock()
end

function WorkState.sayDeck(state: State, player: Player, line: string?)
	local s = WorkState.seatOf(state, player)
	s.deckLine, s.deckLineAt = line, os.clock()
end

function WorkState.rootAt(player: Player): { number }
	local humanoid = if player.Character ~= nil
		then player.Character:FindFirstChildOfClass(WorkPaths.Class.Humanoid)
		else nil
	local root = if humanoid ~= nil and humanoid:IsA("Humanoid") then humanoid.RootPart else nil
	return if root ~= nil then { root.Position.X, root.Position.Y, root.Position.Z } else { 0, 0, 0 }
end

return WorkState
