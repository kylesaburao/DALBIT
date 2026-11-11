--!strict
-- GoalsInvite: the GOALS tab's INVITE chip (a prompt to invite friends to the game; no reward). Roblox's SocialService is
-- passed in, so the offline test drives it with a stand-in. ModuleScript at ReplicatedStorage.DalbitPlayer.GoalsInvite.
--   GoalsInvite.prompt(social, player, say) -> boolean   calls social:CanSendGameInviteAsync(player) in a pcall and, when it
--                                  answers true, social:PromptGameInvite(player) in a pcall; true when the prompt was
--                                  shown. A failed or refused check or prompt returns false, and a failure is said through
--                                  say(reason, message) once per reason (a refusal is Roblox's answer, not a failure)
-- Types: Social.
export type Social = {
	CanSendGameInviteAsync: (self: Social, player: Player) -> boolean,
	PromptGameInvite: (self: Social, player: Player) -> (),
}

local GoalsInvite = {}

local CHECK_REASON, PROMPT_REASON = "GoalsInvite.check", "GoalsInvite.prompt"

function GoalsInvite.prompt(social: Social, player: Player, say: (reason: string, message: string) -> ()): boolean
	local ok, can = pcall(social.CanSendGameInviteAsync, social, player)
	if not ok then
		say(CHECK_REASON, "DalbitGoals.GoalsInvite: CanSendGameInviteAsync failed, INVITE does nothing")
		return false
	end
	if can ~= true then
		return false
	end
	local shown = pcall(social.PromptGameInvite, social, player)
	if not shown then
		say(PROMPT_REASON, "DalbitGoals.GoalsInvite: PromptGameInvite failed")
	end
	return shown
end

return table.freeze(GoalsInvite)
