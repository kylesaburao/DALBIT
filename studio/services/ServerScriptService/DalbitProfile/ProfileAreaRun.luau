--!strict
-- ProfileAreaRun: the profile's area test on the server: every Kit.Profile.AreaTick each ready player's root is tested
-- against the area boxes (ProfileAreas), and entering one earns its grants: VISIT (each area once), UMBRA found (and its
-- badge, once per session's first entry while Kit.Profile.UmbraBadgeId is set: awarding a held badge changes nothing,
-- and a player whose award failed once gets it on the next visit) and a Sky Garden night (CLOUD WATCHER, once per dark
-- night). The server owns the states and the grant function; this only decides who is where.
--
--   ProfileAreaRun.start(d)   d: { K (Kit.Profile), states, boxes, frame (the building frame the boxes were made on,
--                             Kit.Building), Areas (ProfileAreas), Rules (ProfileRules), R, grant,
--                             night () -> (count, dark), now () -> seconds, serverId (game.JobId), badge (userId, badgeId) ->
--                             (), enter (player, state, area) -> () }
--                             enter is called each time a player's root comes into an area from outside any area or
--                             from another (ProfileApi's Enter grant), whether or not it earns anything
--                             starts the loop; it runs for the server's life
-- Types: Deps. Owner: the profile server. Values: Kit.Profile (AreaTick, UmbraBadgeId). Offline test: none (a loop over
-- Instances; ProfileAreas' own test covers the boxes).
-- ModuleScript at ServerScriptService.DalbitProfile.ProfileAreaRun. Mirror of
-- studio/services/ServerScriptService/DalbitProfile/ProfileAreaRun.luau.
local ProfileState = require("./ProfileState")

local ProfileAreaRun = {}

export type Deps = {
	K: any,
	states: { [Player]: ProfileState.State },
	boxes: any,
	frame: any,
	Areas: any,
	Rules: any,
	R: any,
	grant: (player: Player, s: ProfileState.State, ok: boolean, e: any) -> boolean,
	night: () -> (number, boolean),
	now: () -> number,
	serverId: string,
	badge: (player: Player, badgeId: number) -> (),
	enter: (player: Player, s: ProfileState.State, area: string) -> (),
}

-- the areas' names this module acts on (Kit.Profile.VisitAreas' words) and the root part's name
local AREA = table.freeze({ Umbra = "Umbra", SkyGarden = "SkyGarden" })
local ROOT = "HumanoidRootPart"

local function enterArea(d: Deps, player: Player, s: ProfileState.State, area: string)
	if s.areas[area] == nil then
		s.areas[area] = true
		d.grant(player, s, d.Rules.visit(s.session, area, d.now(), d.R))
	end
	if area == AREA.Umbra and not s.umbraEntered then
		s.umbraEntered = true
		d.grant(player, s, d.Rules.umbra(s.session, d.now(), d.R))
		if d.K.UmbraBadgeId ~= 0 then
			task.spawn(d.badge, player, d.K.UmbraBadgeId)
		end
	end
	if area == AREA.SkyGarden then
		local count, dark = d.night()
		-- a night in the garden (CLOUD WATCHER): only while the night is dark, once per night
		if dark and s.skyNight ~= count then
			s.skyNight = count
			d.grant(player, s, d.Rules.skyGarden(s.session, d.serverId, count, d.now(), d.R))
		end
	end
end

function ProfileAreaRun.start(d: Deps)
	task.spawn(function()
		while true do
			task.wait(d.K.AreaTick)
			for player, s in d.states do
				local character = if s.ready and not s.leaving then player.Character else nil
				local root = if character ~= nil then character:FindFirstChild(ROOT) else nil
				local area = if root ~= nil and root:IsA("BasePart")
					then d.Areas.areaOf(root.Position, d.boxes, d.frame)
					else nil
				if area ~= s.area then
					s.area = area
					if area ~= nil then
						d.enter(player, s, area)
					end
				end
				if area ~= nil then
					enterArea(d, player, s, area)
				end
			end
		end
	end)
end

return table.freeze(ProfileAreaRun)
