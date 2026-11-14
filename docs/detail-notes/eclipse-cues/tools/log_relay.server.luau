-- The loudness and band logger's relay (docs/ops/adding-music.md, "Log it"). Run in TestPlace2 during Play with
-- execute_luau, datamodel Server, after recv.py is listening on this machine (the Rust registersongs tool starts it) and before
-- log_tracks.client.luau; TestPlace2's Rojo worktree must be at the commit with the tracks' Kit entries
-- (and ReplicatedStorage.DalbitClub.VenueLists). HTTP requests
-- must be allowed in TestPlace2: the playtest that runs the band logger in TestPlace2 may set HttpService.HttpEnabled
-- true for its run and must set it false before its report; nobody changes it anywhere else, and nothing loads code
-- over HTTP (the relay only posts text to recv.py). It makes ReplicatedStorage.CueRelay, a RemoteEvent that carries:
-- - for the client, from Kit (ServerStorage.DalbitBuild.Kit): the attributes Asset_<key> and Volume_<key> of every key
--   on every list of Kit.Sound.Playlists and Kit.Sound.Party, and Listed, every show venue's tracks joined by commas
--   (ReplicatedStorage.DalbitClub.VenueLists.keys over Kit.ShowVenues: ECLIPSE's playlist and party list first, then
--   each other venue's club and hard sets, each key once);
-- - from the client, (file name, text, batch number) batches, which it posts to recv.py with HttpService (the client
--   can't) one at a time through a queue, never two requests in flight, the batch number in the SEQ_HEADER header. It
--   passes the text through as it is, so it serves any row format the logger writes;
-- - to the client, after each batch's post: (file name, batch number, ok), ok false when every try failed.
-- PORT is recv.py's. Returns the status of a test post: "true 200" means the relay reaches recv.py; anything else,
-- stop (recv.py not running, or HTTP requests not allowed in TestPlace2's Game Settings).
-- Play's stop removes the RemoteEvent and its connection.
local PORT = 8791
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(game:GetService("ServerStorage"):WaitForChild("DalbitBuild"):WaitForChild("Kit"))
local DalbitClub = ReplicatedStorage:WaitForChild("DalbitClub")
local VenueLists = require(DalbitClub:WaitForChild("VenueLists"))
local VenueNames = require(DalbitClub:WaitForChild("VenueNames"))

-- A failed post (a busy Studio or listener: ConnectFail) is retried up to TRIES times, RETRY_GAP seconds times the
-- attempt apart, so a batch is lost only when every try fails. The queue posts in arrival order, so a file's batches
-- land in the order the logger sent them.
local TRIES = 6
local RETRY_GAP = 0.5
local SEQ_HEADER = "X-Cue-Seq" -- the batch's number: recv.py starts the file afresh at batch 0
local RELAY_NAME = "CueRelay"
local LISTED_ATTRIBUTE = "Listed"
local ASSET_PREFIX = "Asset_"
local VOLUME_PREFIX = "Volume_"

local function postOnce(name: string, body: string, seq: number)
	return pcall(function()
		return HttpService:RequestAsync({
			Url = `http://127.0.0.1:{PORT}/{name}`,
			Method = "POST",
			Headers = { [SEQ_HEADER] = tostring(seq) },
			Body = body,
		})
	end)
end

local function post(name: string, body: string, seq: number)
	local ok, res = postOnce(name, body, seq)
	local attempt = 1
	while not ok and attempt < TRIES do
		task.wait(RETRY_GAP * attempt)
		attempt += 1
		ok, res = postOnce(name, body, seq)
	end
	return ok, res
end

local relay = Instance.new("RemoteEvent")
relay.Name = RELAY_NAME
for _, lists in { Kit.Sound.Playlists, Kit.Sound.Party } do
	for _, keys in lists do
		for _, key in keys do
			relay:SetAttribute(ASSET_PREFIX .. key, Kit.Sound.Assets[key].id)
			relay:SetAttribute(VOLUME_PREFIX .. key, Kit.Sound.Assets[key].volume)
		end
	end
end
local listed = VenueLists.keys(Kit.ShowVenues, Kit.Sound.Playlists, Kit.Sound.Party, VenueNames.Default)
relay:SetAttribute(LISTED_ATTRIBUTE, table.concat(listed, ","))

-- the batches waiting to post, oldest first, and whether the worker thread is draining them
type Job = { player: Player, name: string, body: string, seq: number }
local queue: { Job } = {}
local draining = false

local function drain()
	while #queue > 0 do
		local job = table.remove(queue, 1) :: Job
		local ok, err = post(job.name, job.body, job.seq)
		if not ok then
			warn("CueRelay: post failed after", TRIES, "tries", job.name, job.seq, err)
		end
		if job.player.Parent ~= nil then
			relay:FireClient(job.player, job.name, job.seq, ok)
		end
	end
	draining = false
end

relay.OnServerEvent:Connect(function(player, name, body, seq)
	if type(name) ~= "string" or type(body) ~= "string" or type(seq) ~= "number" then
		warn("CueRelay: batch dropped, bad arguments", typeof(name), typeof(body), typeof(seq))
		return
	end
	table.insert(queue, { player = player, name = name, body = body, seq = seq })
	if not draining then
		draining = true
		task.spawn(drain)
	end
end)
relay.Parent = ReplicatedStorage

local ok, res = post("relay-test.txt", "relay ok\n", 0)
return tostring(ok) .. " " .. (ok and tostring(res.StatusCode) or tostring(res))
