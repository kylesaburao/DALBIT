-- 03 Spawn the Seoul build: Build5o.spawn("seoul", folder) runs Build5o.seoul (SeoulBuild.build) in its own thread
-- under pcall; the job lives in _G.Build5oJobs.seoul. SeoulBuild.buildWith builds the DalbitSeoul model unparented and
-- parents it into folder only when whole, so 04 reads "0 parts so far" until it reads done: normal.
-- Poll with 04. Needs 01 first (run it after the district's swap, 05, reads done).
assert(_G.TP5 and _G.B5, "run 01 first")
local KIND = _G.B5.Kinds.seoul
local job = (_G.Build5oJobs or {})[KIND]
assert(job == nil or job.state ~= "running", KIND .. " is already building") -- Build5o's JOB.running
local folder = Instance.new("Folder")
_G.TP5.folders[KIND] = folder
return _G.B5.spawn(KIND, folder)
