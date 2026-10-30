-- Stage 2: destroy one test model (OPTION), or with OPTION = nil only report. Then report any TableLight_* left
-- and the live building's snapshot count line (compare with the line taken at Stage 2's start).
local OPTION = nil
if OPTION then
	local m = workspace:FindFirstChild("TableLight_" .. OPTION)
	if m then
		m:Destroy()
	end
end
local left = {}
for _, c in workspace:GetChildren() do
	if c.Name:match("^TableLight_") then
		table.insert(left, c.Name)
	end
end
local snap = require(game:GetService("ServerStorage").DalbitBuild.Snapshot).take(workspace.Dalbit.Building)
return "left: " .. (#left > 0 and table.concat(left, ", ") or "none") .. " | " .. snap:match("count[^\n]*")
