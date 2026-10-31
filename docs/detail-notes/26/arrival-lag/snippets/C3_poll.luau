-- datamodel Client, Play. Waits up to 25 s for the autopilot to finish and returns its status; run again until Done.
local ctl = game:GetService("ReplicatedStorage"):WaitForChild("__ArrivalLagCtl")
local t0 = os.clock()
while not ctl:GetAttribute("Done") and os.clock() - t0 < 25 do
	task.wait(0.5)
end
return ("Done=%s Status=%s"):format(tostring(ctl:GetAttribute("Done")), tostring(ctl:GetAttribute("Status")))
