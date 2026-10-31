-- datamodel Client, Play. Starts the ride autopilot: picks an idle car and the floor sequence from the live floors, sets
-- the probe's Floors and Car, and the command. The sequence is G, 150, 151, 150, G (the first ride, to G from the car's
-- home floor, is a warm-up that is measured and reported like the rest); without G it is 150, 151, 150, 151.
local RS = game:GetService("ReplicatedStorage")
local ctl = RS:WaitForChild("__ArrivalLagCtl")
local lifts = RS.DalbitLifts
local live = {}
for _, key in string.split(lifts.Config:GetAttribute("Floors"), ",") do
	live[key] = true
end
local want = { "G", "150", "151", "150", "G" }
local note = ""
if not (live.G and live["150"] and live["151"]) then
	want = { "150", "151", "150", "151" }
	note = " (G is not live: the street legs are not measured)"
end
local heldName = lifts.Config:GetAttribute("HeldAttribute")
local names = {}
for _, car in lifts.Cars:GetChildren() do
	table.insert(names, car.Name)
end
table.sort(names)
local pick
-- a car not already at the first floor, so the first ride is a ride; any idle car otherwise
for _, avoidFirst in { true, false } do
	for _, name in names do
		local car = lifts.Cars[name]
		if not pick and not car:GetAttribute("Riding") and (car:GetAttribute("Calls") or "") == "" and not car:GetAttribute("Loading")
			and not car:GetAttribute(heldName) and string.match(name, "^Lift%d+$") -- the passenger cars, Kit.Lifts.CarName .. i
			and not (avoidFirst and car:GetAttribute("Floor") == want[1]) then
			pick = name
		end
	end
end
if not pick then
	return "no idle passenger car right now; run again in a few seconds"
end
ctl:SetAttribute("Floors", table.concat(want, ","))
ctl:SetAttribute("Car", pick)
ctl:SetAttribute("Done", nil)
ctl:SetAttribute("Cmd", "run")
return ("started: car %s, floors %s%s"):format(pick, table.concat(want, ","), note)
