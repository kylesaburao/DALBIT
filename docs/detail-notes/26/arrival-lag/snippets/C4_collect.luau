-- datamodel Client, Play. Returns the report the probe wrote (send Cmd "dump" first to rebuild it after a late event).
local ctl = game:GetService("ReplicatedStorage"):WaitForChild("__ArrivalLagCtl")
local parts = ctl:GetAttribute("ResultParts") or 0
local out = {}
for i = 1, parts do
	table.insert(out, ctl["Result_" .. i].Value)
end
return ("Status=%s parts=%d\n%s"):format(tostring(ctl:GetAttribute("Status")), parts, table.concat(out))
