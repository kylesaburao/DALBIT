-- datamodel Server, Play. Returns the server's ride summary (landing durations, door transitions, streaming verdict) and
-- the last lines of the raw state log.
local out = game.ServerStorage:FindFirstChild("__ArrivalLagServer")
if not out then
	return "no __ArrivalLagServer: the server probe did not start (check the console)"
end
local log = string.split(out.Log.Value, "\n")
local tail = {}
for i = math.max(1, #log - 60), #log do
	table.insert(tail, log[i])
end
return out.Summary.Value .. "\n--- last log lines (server time, car, attribute=value)\n" .. table.concat(tail, "\n")
