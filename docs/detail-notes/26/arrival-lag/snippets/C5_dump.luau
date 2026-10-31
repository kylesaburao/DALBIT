-- datamodel Client, Play. Asks the probe to rebuild its report (after an event the first report predates), then run C4.
game:GetService("ReplicatedStorage"):WaitForChild("__ArrivalLagCtl"):SetAttribute("Cmd", "dump")
return "dump requested"
