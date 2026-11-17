-- Run by tests/generate.rs beside a generated FoodMeshes.luau: prints what complete() hands out, one `name value` per line.
local FoodMeshes = require("./FoodMeshes")
print("glass " .. tostring(FoodMeshes.complete("glass") ~= nil))
print("missing " .. tostring(FoodMeshes.complete("missing") ~= nil))
local item = FoodMeshes.Items["glass"]
print(
	"stages " .. table.concat(item.order, ",") .. " " .. item.stages.fill1.value .. " " .. #item.stages.fill1.meshes
		.. " " .. #item.stages.fill0.meshes
)
print("frozen " .. tostring(table.isfrozen(FoodMeshes.Items)))
