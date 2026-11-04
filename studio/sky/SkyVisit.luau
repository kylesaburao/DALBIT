--!strict
-- The STAFF panel's VISIT row on the server (phase 6b2, decision 70; README section 15), for
-- ServerScriptService.DalbitSky.Sky: a press's key (RANDOM, a group's key or a star's id, already read against the
-- Panel's VisitKeys) handed to the celebrity visits' runtime (ServerScriptService.DalbitCeleb.Celeb's visit), and its
-- answer sent back to the asking player's panel.
--   SkyVisit.new(deps) -> (key, player) -> ()
--     deps.module(): the runtime's ModuleScript, nil where it is absent (the caller warns of that once); it is required
--     on first use, and one that fails to load is warned of once and never asked again. deps.reasons: Kit.Celeb.ReasonText.
--     deps.answer(player, text): sends ("VisitAnswer", text) to the player: "" for a press the runtime took, else the
--     refusal's text (StaffRules.visitAnswer); a refusal with no text is warned of once per reason and sends nothing.
-- Types: Deps.
-- ModuleScript at ServerScriptService.DalbitSky.SkyVisit. Mirror of studio/sky/SkyVisit.luau in the project folder.
local ServerScriptService = game:GetService("ServerScriptService")

local StaffRules = require("./StaffRules")

type CelebApi = typeof(require(ServerScriptService.DalbitCeleb.Celeb))

export type Deps = {
	module: () -> Instance?,
	reasons: { [string]: string },
	answer: (player: Player, text: string) -> (),
}

local SkyVisit = {}

function SkyVisit.new(deps: Deps): (key: string, player: Player) -> ()
	local celebModule: CelebApi? = nil -- the runtime once it loaded
	local celebFailed = false -- whether it failed to load (warned once, never asked again)
	local function celeb(): CelebApi?
		if celebModule == nil and not celebFailed then
			local module = deps.module()
			if module == nil then
				return nil
			end
			local ok, m = pcall(function(): CelebApi
				return require(module :: ModuleScript) :: CelebApi
			end)
			if ok then
				celebModule = m
			else
				celebFailed = true
				warn("Sky: the celebrity visits: " .. tostring(m))
			end
		end
		return celebModule
	end

	local answerWarned: { [string]: true } = {}
	return function(key: string, player: Player)
		local c = celeb()
		if c == nil then
			return -- absent or failed to load: warned of once
		end
		local ok, reason = c.visit(key)
		local text = StaffRules.visitAnswer(ok, reason, deps.reasons)
		if text == nil then
			if answerWarned[reason] == nil then
				answerWarned[reason] = true
				warn("DalbitSky: no Kit.Celeb.ReasonText." .. reason .. "; the VISIT press's refusal shows no reason")
			end
			return
		end
		deps.answer(player, text)
	end
end

return table.freeze(SkyVisit)
