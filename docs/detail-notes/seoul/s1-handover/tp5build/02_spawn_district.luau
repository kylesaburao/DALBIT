-- 02 Spawn the district build: Build5o.spawn("district", folder) runs Build5o.district (District.build) in its own
-- thread under pcall; the job lives in _G.Build5oJobs.district. Returns at once with Build5o.status's line.
-- Poll with 04. Needs 01 first.
assert(_G.TP5 and _G.B5, "run 01 first")
local KIND = _G.B5.Kinds.district
local job = (_G.Build5oJobs or {})[KIND]
assert(job == nil or job.state ~= "running", KIND .. " is already building") -- Build5o's JOB.running
local folder = Instance.new("Folder")
_G.TP5.folders[KIND] = folder
return _G.B5.spawn(KIND, folder)
