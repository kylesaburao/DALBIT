-- The loudness logger's relay (docs/ops/adding-music.md, "Log it"). Run in TestPlace during Play with execute_luau,
-- datamodel Server, after recv.py is listening and before log_tracks.client.luau; TestPlace's Rojo worktree must be
-- at the commit with the track's Kit entries. It makes ReplicatedStorage.CueRelay, a RemoteEvent that carries:
-- - for the client, from Kit (ServerStorage.DalbitBuild.Kit): the attributes Asset_<key> and Volume_<key> of every key
--   on every list of Kit.Sound.Playlists and Kit.Sound.Party, and Eclipse, the keys ECLIPSE plays (its playlist, then
--   its party list) joined by commas;
-- - from the client, (file name, text) batches, which it posts to recv.py with HttpService (the client can't).
-- PORT is recv.py's. Returns the status of a test post: "true 200" means the relay reaches recv.py; anything else,
-- stop (recv.py not running, or HTTP requests not allowed in TestPlace's Game Settings, which only the user changes).
-- Play's stop removes the RemoteEvent.
local PORT = 8791
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(game:GetService("ServerStorage"):WaitForChild("DalbitBuild"):WaitForChild("Kit"))

local function post(name: string, body: string)
	return pcall(function()
		return HttpService:RequestAsync({ Url = `http://127.0.0.1:{PORT}/{name}`, Method = "POST", Body = body })
	end)
end

local relay = Instance.new("RemoteEvent")
relay.Name = "CueRelay"
for _, lists in { Kit.Sound.Playlists, Kit.Sound.Party } do
	for _, keys in lists do
		for _, key in keys do
			relay:SetAttribute("Asset_" .. key, Kit.Sound.Assets[key].id)
			relay:SetAttribute("Volume_" .. key, Kit.Sound.Assets[key].volume)
		end
	end
end
local eclipse, party = table.clone(Kit.Sound.Playlists.Eclipse), Kit.Sound.Party.Eclipse or {}
table.move(party, 1, #party, #eclipse + 1, eclipse)
relay:SetAttribute("Eclipse", table.concat(eclipse, ","))
relay.OnServerEvent:Connect(function(_, name, body)
	local ok, err = post(name, body)
	if not ok then
		warn("CueRelay: post failed", err)
	end
end)
relay.Parent = ReplicatedStorage

local ok, res = post("relay-test.txt", "relay ok\n")
return tostring(ok) .. " " .. (ok and tostring(res.StatusCode) or tostring(res))
