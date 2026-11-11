--!strict
-- The staff's chat commands on the server (README section 15), for ServerScriptService.DalbitSky.Sky: one
-- TextChatCommand in TextChatService per SkyNames.Command entry (named SkyNames.CommandPrefix .. its key), server side,
-- so Triggered carries the sender's TextSource. A command's words after its alias are read by its request's `chat`
-- and, when they read, requested as the sender through the one request path (its checks there).
--   SkyCommands.start(deps) -> () -> ()   the commands made; the function returned removes them and their connections
--     deps.aliases: Kit.Atmosphere.Staff.commands; a command Kit has no alias for takes the sky's own (DroneConfig's
--     Commands for the drone show, LightsRow's for the LIGHTS row, HallDj's for the player DJ's REMOVE), and one with
--     neither is an error.
--     deps.chat(attribute, rest): the request's value from the words, nil when they don't read.
--     deps.request(player, attribute, value): the one way a request is applied.
-- Types: Deps.
-- ModuleScript at ServerScriptService.DalbitSky.SkyCommands. Mirror of studio/sky/SkyCommands.luau in the project
-- folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local N = require(ReplicatedStorage.DalbitSky.SkyNames)
local DroneConfig = require(ReplicatedStorage.DalbitSky.DroneConfig)
local LightsRow = require(ReplicatedStorage.DalbitSky.LightsRow)
local HallDj = require(ReplicatedStorage.DalbitSky.HallDj)

export type Deps = {
	aliases: { [string]: string },
	chat: (attribute: string, rest: string) -> string?,
	request: (player: Player, attribute: string, value: string) -> (),
}

local SkyCommands = {}

function SkyCommands.start(deps: Deps): () -> ()
	local commands: { Instance } = {}
	local connections: { RBXScriptConnection } = {}
	local function command(name: string, attribute: string, alias: string)
		local c = Instance.new("TextChatCommand")
		c.Name = N.CommandPrefix .. name
		c.PrimaryAlias = alias
		table.insert(
			connections,
			c.Triggered:Connect(function(source: TextSource, text: string)
				local player = Players:GetPlayerByUserId(source.UserId)
				local rest = string.match(text, "^%S+%s*(.-)$")
				local value = deps.chat(attribute, if rest ~= nil then rest else "")
				if player ~= nil and value ~= nil then
					deps.request(player, attribute, value)
				end
			end)
		)
		c.Parent = TextChatService
		table.insert(commands, c)
	end
	-- each command's alias: Kit's, or the sky's own
	local ownCommands: { [string]: string } = table.clone(DroneConfig.Commands)
	for _, own in { LightsRow.Commands, HallDj.Commands } :: { { [string]: string } } do
		for name, alias in own do
			ownCommands[name] = alias
		end
	end
	for name, attribute in N.Command :: { [string]: string } do
		local alias = if deps.aliases[name] ~= nil then deps.aliases[name] else ownCommands[name]
		assert(
			alias ~= nil,
			"SkyNames.Command: no Kit.Atmosphere.Staff.commands." .. name .. " or a sky config's Commands"
		)
		command(name, attribute, alias)
	end
	return function()
		for _, c in connections do
			c:Disconnect()
		end
		for _, c in commands do
			c:Destroy()
		end
	end
end

return table.freeze(SkyCommands)
