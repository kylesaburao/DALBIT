--!strict
-- The dance protocol for the clients (Kit.Emotes), typed: the one way a client reads what
-- ServerScriptService.DalbitPlayer.Emotes publishes on ReplicatedStorage.DalbitPlayer.Emotes (a Configuration), reaches
-- its RemoteEvents and reads or writes the Player attributes the protocol names. Every attribute name is
-- EmoteNames.Attr's; the remotes' and the Player attributes' own names are the published values (Kit.Emotes').
--   DanceClient.read(get, decode) -> Published   pure: the published values through get(name) (an attribute's value)
--                                                 and decode (JSON text to a value). The List, Groups and DanceTabs
--                                                 decoded, and the Protocol: the Player attributes' names (speed,
--                                                 sticks), the pair's prompt name, the tempo prefixes, LoadWait,
--                                                 the CHEERS TO ALL emote's key (cheersEmote) and the remotes'
--                                                 names. A missing or mistyped value is an error naming
--                                                 it, as the clients cannot run without it.
--   DanceClient.number(get, name) / text(get, name)   pure: one published number or string, the same error otherwise
--   DanceClient.open(folder) -> Client             runtime: waits for the Configuration under folder
--                                                 (ReplicatedStorage.DalbitPlayer) and reads it once. A Client has
--     config                                      the Configuration
--     list, groups, danceTabs, protocol           read()'s
--     number(name), text(name)                    one published value, read live
--     remotes()                                   the RemoteEvents (Remotes), waited for on the first call and kept
--     speed(player), setSpeed(player, value?)     the DANCE speed slider's Player attribute (a number; nil untouched)
--     speedChanged(player)                        its changed signal
--     sticksOn(player), sticksChanged(player)     whether the server says the player holds the glowsticks; its signal
-- The club's knowledge (the ECLIPSE set's music, the event's state) is not here: DancePlay.musicOf and eventOf stay in
-- DancePlay until the club's ClubMusic takes them, and then DancePlay retires them.
-- Pure parts tested offline (studio/player/tests/dance_client.luau).
-- ModuleScript at ReplicatedStorage.DalbitPlayer.DanceClient. Mirror of studio/player/client/DanceClient.luau in the
-- project folder.
local EmoteNames = require("./EmoteNames")
local PlayerNames = require("./PlayerNames")
local EmotePages = require("./EmotePages")

local ATTR = EmoteNames.Attr

local DanceClient = {}

export type Group = EmotePages.Group
export type Slice = EmotePages.Slice
-- a published value by its attribute name (nil when it is not there)
export type Get = (name: string) -> unknown
-- JSON text to its value
export type Decode = (text: string) -> unknown

-- the remotes' names (the RemoteEvents under the Configuration)
export type RemoteNames = {
	playing: string,
	start: string,
	solo: string,
	stop: string,
	sticks: string,
	emote: string,
	cheers: string,
}
export type Protocol = {
	speedAttribute: string,
	sticksAttribute: string,
	pairPromptName: string,
	tempoPrefix: string,
	cuePrefix: string,
	loadWait: number,
	cheersEmote: string,
	remote: RemoteNames,
}
export type Published = {
	list: { Slice },
	groups: { Group },
	danceTabs: { Group },
	protocol: Protocol,
}
export type Remotes = {
	playing: RemoteEvent,
	start: RemoteEvent,
	solo: RemoteEvent,
	stop: RemoteEvent,
	sticks: RemoteEvent,
	emote: RemoteEvent,
	cheers: RemoteEvent,
}
export type Client = {
	config: Configuration,
	list: { Slice },
	groups: { Group },
	danceTabs: { Group },
	protocol: Protocol,
	number: (name: string) -> number,
	text: (name: string) -> string,
	remotes: () -> Remotes,
	speed: (player: Player) -> number?,
	setSpeed: (player: Player, value: number?) -> (),
	speedChanged: (player: Player) -> RBXScriptSignal,
	sticksOn: (player: Player) -> boolean,
	sticksChanged: (player: Player) -> RBXScriptSignal,
}

local function missing(name: string, kind: string): string
	return "DanceClient: the published " .. PlayerNames.Config.Emotes .. " has no " .. kind .. " " .. name
end

function DanceClient.number(get: Get, name: string): number
	local value = get(name)
	if type(value) ~= "number" then
		error(missing(name, "number"), 2)
	end
	return value
end

function DanceClient.text(get: Get, name: string): string
	local value = get(name)
	if type(value) ~= "string" then
		error(missing(name, "string"), 2)
	end
	return value
end

-- a JSON attribute decoded to a list of tables
local function decoded(get: Get, decode: Decode, name: string): { any }
	local value = decode(DanceClient.text(get, name))
	if type(value) ~= "table" then
		error(missing(name, "JSON list"), 2)
	end
	return value :: { any }
end

-- the published list, pages, tabs and protocol (the header)
function DanceClient.read(get: Get, decode: Decode): Published
	local text = function(name: string): string
		return DanceClient.text(get, name)
	end
	return {
		list = decoded(get, decode, ATTR.List) :: { Slice },
		groups = decoded(get, decode, ATTR.Groups) :: { Group },
		danceTabs = decoded(get, decode, ATTR.DanceTabs) :: { Group },
		protocol = {
			speedAttribute = text(ATTR.SpeedAttribute),
			sticksAttribute = text(ATTR.SticksAttribute),
			pairPromptName = text(ATTR.PairPromptName),
			tempoPrefix = text(ATTR.TempoPrefix),
			cuePrefix = text(ATTR.CueMapPrefix),
			loadWait = DanceClient.number(get, ATTR.LoadWait),
			cheersEmote = text(ATTR.CheersEmote),
			remote = {
				playing = text(ATTR.RemotePlaying),
				start = text(ATTR.RemoteStart),
				solo = text(ATTR.RemoteSolo),
				stop = text(ATTR.RemoteStop),
				sticks = text(ATTR.RemoteSticks),
				emote = text(ATTR.RemoteEmote),
				cheers = text(ATTR.RemoteCheers),
			},
		},
	}
end

-- the RemoteEvent named `name` under config, waited for
local function remoteOf(config: Configuration, name: string): RemoteEvent
	local found = config:WaitForChild(name)
	if not found:IsA("RemoteEvent") then
		error("DanceClient: " .. PlayerNames.Config.Emotes .. "." .. name .. " is not a RemoteEvent")
	end
	return found
end

-- the client over the Configuration under folder (the header)
function DanceClient.open(folder: Instance): Client
	local found = folder:WaitForChild(PlayerNames.Config.Emotes)
	if not found:IsA("Configuration") then
		error("DanceClient: " .. folder:GetFullName() .. "." .. PlayerNames.Config.Emotes .. " is not a Configuration")
	end
	local config: Configuration = found
	local get: Get = function(name: string): unknown
		return config:GetAttribute(name)
	end
	local HttpService = game:GetService("HttpService")
	local published = DanceClient.read(get, function(json: string): unknown
		return HttpService:JSONDecode(json)
	end)
	local protocol = published.protocol
	local names = protocol.remote
	local kept: Remotes? = nil
	return {
		config = config,
		list = published.list,
		groups = published.groups,
		danceTabs = published.danceTabs,
		protocol = protocol,
		number = function(name: string): number
			return DanceClient.number(get, name)
		end,
		text = function(name: string): string
			return DanceClient.text(get, name)
		end,
		remotes = function(): Remotes
			if kept == nil then
				kept = {
					playing = remoteOf(config, names.playing),
					start = remoteOf(config, names.start),
					solo = remoteOf(config, names.solo),
					stop = remoteOf(config, names.stop),
					sticks = remoteOf(config, names.sticks),
					emote = remoteOf(config, names.emote),
					cheers = remoteOf(config, names.cheers),
				}
			end
			return kept :: Remotes
		end,
		speed = function(player: Player): number?
			local value = player:GetAttribute(protocol.speedAttribute)
			return if type(value) == "number" then value else nil
		end,
		setSpeed = function(player: Player, value: number?)
			player:SetAttribute(protocol.speedAttribute, value)
		end,
		speedChanged = function(player: Player): RBXScriptSignal
			return player:GetAttributeChangedSignal(protocol.speedAttribute)
		end,
		sticksOn = function(player: Player): boolean
			return player:GetAttribute(protocol.sticksAttribute) == true
		end,
		sticksChanged = function(player: Player): RBXScriptSignal
			return player:GetAttributeChangedSignal(protocol.sticksAttribute)
		end,
	}
end

return table.freeze(DanceClient)
