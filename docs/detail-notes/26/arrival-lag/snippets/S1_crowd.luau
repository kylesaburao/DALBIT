-- datamodel Server, Play. Sets the house crowd level (Kit.Npc.Crowd, Kit.Npc.CrowdScale). Optional: the default level is what
-- players meet; the highest level is the stress pass.
local LEVEL = nil -- a CrowdScale key, or nil for the highest level
local Kit = require(game.ServerStorage.DalbitBuild.Kit)
local C = Kit.Npc.Crowd
local best, bestScale = nil, -math.huge
for level, scale in Kit.Npc.CrowdScale do
	if scale > bestScale then
		best, bestScale = level, scale
	end
end
local want = LEVEL or best
assert(Kit.Npc.CrowdScale[want], "not a crowd level: " .. tostring(want))
local node = game.ReplicatedStorage:FindFirstChild(C.folder)
local cfg = node and node:FindFirstChild(C.name)
if not cfg then
	return "no " .. C.folder .. "." .. C.name .. " yet (Life makes it); run again after Life has started"
end
local before = cfg:GetAttribute(C.attribute)
cfg:SetAttribute(C.attribute, want)
return ("crowd %s: %s -> %s (scale %s)"):format(C.attribute, tostring(before), want, tostring(Kit.Npc.CrowdScale[want]))
