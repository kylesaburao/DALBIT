-- datamodel Server, Play. Fallback when the client's own teleport did not put the player aboard: stands the first player in
-- the named car's Cab (its LiftCar attribute then follows from the Lifts scan).
local CAR = "Lift1"
local Kit = require(game.ServerStorage.DalbitBuild.Kit)
local player = game.Players:GetPlayers()[1]
local model = player and player.Character
local cab = workspace[Kit.Lifts.Folder][CAR]:FindFirstChild("Cab", true)
if not (model and cab) then
	return "no character or no cab"
end
model:PivotTo(cab.CFrame)
local t0 = os.clock()
while player:GetAttribute(Kit.Lifts.PlayerAttribute) ~= CAR and os.clock() - t0 < 6 do
	task.wait(0.1)
end
return Kit.Lifts.PlayerAttribute .. " = " .. tostring(player:GetAttribute(Kit.Lifts.PlayerAttribute))
