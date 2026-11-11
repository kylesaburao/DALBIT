--!strict
-- The staff's REMOVE DJ and REMOVE AND BAR on the server (brief 61, docs/detail-notes/61/dj-workflow.md section 4 item 5):
-- the ("Dj", value) staff request, from the STAFF panel's MUSIC (a handed zone's player DJ row, PanelMusic) or "/dj
-- remove" and "/dj remove bar" in chat, read by ReplicatedStorage.DalbitSky.HallDj, asks the DJ decks' seam
-- (ServerScriptService.DalbitWork.DeckHooks.remove(staffPlayer, bar)) to remove the player DJ, barring them for Bar; the
-- DJ line bound behind it decides the rest. Where DalbitWork or its DeckHooks is absent the press does nothing, with a
-- warning once.
--   SkyDj.target() -> Target   the request for Sky's targets: ok reads the value (HallDj.ok), chat the command's words
--                              (HallDj.chat), no control of its own (the request is one control), and set(value, player)
--                              forwards the staff player and whether it bars
-- Types: Target.
-- ModuleScript at ServerScriptService.DalbitSky.SkyDj. Mirror of studio/sky/SkyDj.luau in the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local N = require(ReplicatedStorage.DalbitSky.SkyNames)
local HallDj = require(ReplicatedStorage.DalbitSky.HallDj)

type DeckHooksApi = typeof(require(ServerScriptService.DalbitWork.DeckHooks))

export type Target = {
	ok: (string) -> string?,
	chat: (string) -> string?,
	set: (string, Player) -> (),
	control: ((string) -> string?)?,
}

local SkyDj = {}

function SkyDj.target(): Target
	local warned = false -- the absent seam, said once
	-- the DJ decks' seam, found on each use; nil (warned once) where it is absent
	local function hooks(): DeckHooksApi?
		local folder = ServerScriptService:FindFirstChild(N.Other.DalbitWork)
		local module = if folder ~= nil then folder:FindFirstChild(N.Other.DeckHooks) else nil
		if module ~= nil and module:IsA(N.Class.ModuleScript) then
			return require(module :: ModuleScript) :: DeckHooksApi
		end
		if not warned then
			warned = true
			warn("DalbitSky.SkyDj: no " .. N.Other.DalbitWork .. "." .. N.Other.DeckHooks .. "; REMOVE DJ does nothing")
		end
		return nil
	end
	return {
		ok = function(value: string): string?
			return HallDj.ok(value)
		end,
		chat = function(rest: string): string?
			return HallDj.chat(rest)
		end,
		set = function(value: string, player: Player)
			local seam = hooks()
			if seam ~= nil then
				seam.remove(player, HallDj.bars(value))
			end
		end,
		control = nil,
	}
end

return table.freeze(SkyDj)
