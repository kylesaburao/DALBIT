--!strict
-- RunContext Client. The controller owns discovery and local visibility.
local Scope = require("./Scope")
local Controller = require("./DataCentreRackController")
local owner = Scope.new()
owner:add(Controller.start())
owner:add(script.Destroying:Connect(function()
	owner:clean()
end))
