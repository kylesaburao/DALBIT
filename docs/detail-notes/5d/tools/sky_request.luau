-- sky_request.luau (b3, phase 5d test tool; not shipped)
-- Datamodel: Client (Play). Fires ReplicatedStorage.SkySync.Request (the sky panel's RemoteEvent) with each
-- (attribute, cue) of REQUESTS in turn, and returns SkySync's Cue, RainCue and HoldAt before and AFTER s after each.
-- The server takes a request only from staff (the local Player's SkyStaff attribute, shown in the first line), with
-- both values strings, a known cue, and GAP s or more after the same player's last (Kit.Atmosphere.Staff.gap 0.5);
-- a refused request changes nothing and gets no answer, so "no change" with SkyStaff true means it was refused.
-- Cues: "Cue" Sunrise, Noon, Golden, Sunset, Blue, Night (go and hold), Hold, Resume, Cycle; "RainCue" On, Off,
-- Auto. Forged requests for the refusal test go here too, e.g. { "Cue", "Midnight" }, { "Lighting", "Night" }.
-- Parameters (edit here):
local REQUESTS = {
	{ "Cue", "Night" },
}
local AFTER = 1 -- seconds after a request before reading
local GAP = 0.6 -- seconds between requests (over the server's 0.5)
-- --------------------------------------------------------------------------------------------------------------

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sync = ReplicatedStorage:WaitForChild("SkySync", 5)
local remote = sync and sync:FindFirstChild("Request")
if not remote then
	return "no ReplicatedStorage.SkySync.Request on this client"
end
local function state()
	return ("Cue=%s RainCue=%s HoldAt=%s"):format(tostring(sync:GetAttribute("Cue")),
		tostring(sync:GetAttribute("RainCue")), tostring(sync:GetAttribute("HoldAt")))
end
local out = { ("SkyStaff=%s; before: %s"):format(tostring(Players.LocalPlayer:GetAttribute("SkyStaff")), state()) }
for i, r in REQUESTS do
	if i > 1 then
		task.wait(math.max(0, GAP - AFTER))
	end
	remote:FireServer(r[1], r[2])
	task.wait(AFTER)
	table.insert(out, ("(%s, %s) -> %s"):format(tostring(r[1]), tostring(r[2]), state()))
end
return table.concat(out, "\n")
