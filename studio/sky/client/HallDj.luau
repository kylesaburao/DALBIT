--!strict
-- The staff's player DJ controls, their pure half (brief 61, docs/detail-notes/61/dj-workflow.md section 4 item 5): a
-- zone handed to a player DJ's decks (SoundSync's Handed_<zone>, DalbitSound.Playlists.hand) refuses the staff's skip,
-- pause and pick, and offers REMOVE DJ and REMOVE AND BAR instead, from the STAFF panel's MUSIC or "/dj remove" and
-- "/dj remove bar" in chat. Pure Luau, no Roblox API, so PanelMusic, ServerScriptService.DalbitSky's SkyDj and the
-- offline tests (studio/sky/tests/halldj.luau) read one rule.
--   HallDj.Commands         -- the staff chat command whose alias the sky keeps here, by SkyNames.Command key
--   HallDj.Value.<v>        -- the ("Dj", value) request's values: Remove (REMOVE DJ) and Bar (REMOVE AND BAR)
--   HallDj.ok(value) -> string?   a request's value as read: one of HallDj.Value exactly, else nil
--   HallDj.bars(value) -> boolean whether a read value also bars the DJ (Bar)
--   HallDj.chat(rest) -> string?  the chat command's words after its alias, any case: "remove" reads Remove, "remove bar"
--                                 Bar; anything else nil
--   HallDj.refuses(handed) -> boolean   the panel's rule: whether a skip, pause or pick press on a zone is refused (not
--                                 sent, the refusal shown), with handed its Handed_<zone> as read: only true refuses
-- ModuleScript at ReplicatedStorage.DalbitSky.HallDj. Mirror of studio/sky/client/HallDj.luau in the project folder.
local HallDj = {}

HallDj.Commands = table.freeze({ dj = "/dj" }) -- "/dj remove", "/dj remove bar"

HallDj.Value = table.freeze({
	Remove = "Remove",
	Bar = "Bar",
})

-- the chat command's words, matched in lower case
local WORD = table.freeze({ remove = "remove", bar = "bar" })

function HallDj.ok(value: unknown): string?
	if value == HallDj.Value.Remove or value == HallDj.Value.Bar then
		return value :: string
	end
	return nil
end

function HallDj.bars(value: string): boolean
	return value == HallDj.Value.Bar
end

function HallDj.chat(rest: string): string?
	local words = string.split(string.lower(rest), " ")
	local said: { string } = {}
	for _, word in words do
		if word ~= "" then
			table.insert(said, word)
		end
	end
	if said[1] ~= WORD.remove or #said > 2 then
		return nil
	end
	if said[2] == nil then
		return HallDj.Value.Remove
	end
	return if said[2] == WORD.bar then HallDj.Value.Bar else nil
end

function HallDj.refuses(handed: unknown): boolean
	return handed == true
end

return table.freeze(HallDj)
