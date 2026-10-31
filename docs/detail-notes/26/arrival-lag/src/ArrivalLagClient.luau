-- ReplicatedStorage.__ArrivalLagClient (Script, RunContext Client; temporary, TestPlace3 only): starts the arrival-lag
-- library on this client and waits for commands on the client-local folder ReplicatedStorage.__ArrivalLagCtl, whose
-- attributes execute_luau (datamodel Client) sets:
--   Floors (comma-separated floor keys) and Car (a car name), then Cmd = "run": the autopilot rides the floors in order.
--   Cmd = "dump": writes the report again as the StringValues Result_1..ResultParts.
-- Status and Done report progress.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AL = require(ReplicatedStorage:WaitForChild("__ArrivalLag"))
local ctl = AL.start()

while true do
	local cmd = ctl:GetAttribute("Cmd")
	if cmd then
		ctl:SetAttribute("Cmd", nil)
		if cmd == "run" then
			local ok, err = pcall(AL.run, ctl:GetAttribute("Floors"), ctl:GetAttribute("Car"))
			if not ok then
				AL.status("error: " .. tostring(err))
				ctl:SetAttribute("Done", true)
			end
		elseif cmd == "dump" then
			AL.publishResult()
		end
	end
	task.wait(0.25)
end
