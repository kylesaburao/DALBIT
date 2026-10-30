-- Stage 2 test harness, option B (assembled into test-B.luau by assemble.sh; execute_luau, Edit mode). It clones
-- the live high-top with the most stools (HighTop_4, plan (158, 141), four counter stools), lifts the clone
-- 2 * INLAY_STEP so it sits over the real table without coplanar faces (nothing in the live building is hidden or
-- changed), adds a puck and parents it all as Workspace.TableLight_B. Reads the live Kit read-only.
local Building = workspace.Dalbit.Building
assert(not workspace:FindFirstChild("TableLight_B"), "TableLight_B already exists")
local bi, most = nil, 0
for i, s in Plan.CLUB_HIGHTOP_STOOLS do
	if #s > most then
		bi, most = i, #s
	end
end
local src = Building.Lower.Eclipse:FindFirstChild("HighTop_" .. bi)
assert(src, "no HighTop_" .. bi)
local t, r = Plan.CLUB_HIGHTOPS[bi], Plan.CLUB_HIGHTOP_R
local lift = 2 * D.INLAY_STEP
local zTop = Plan.Z_LOWER + Plan.COUNTER_Z + lift

local model = Instance.new("Model")
model.Name = "TableLight_B"
local clone = src:Clone()
clone:PivotTo(clone:GetPivot() + Vector3.yAxis * lift)
clone.Parent = model
local fit = Instance.new("Model")
fit.Name = "Fitting"
fit.Parent = model
-- the build puts the puck at the centre, in the cordless lamp's place; the real lamp still stands there in the
-- test, so with LAMP_CLEAR the puck sits half the radius east of it
local x = LAMP_CLEAR and t[1] + r / 2 or t[1]
TP.tablePuck(fit, x, t[2], zTop, { "TablePuck" })
model.Parent = workspace

return string.format("TableLight_B on HighTop_%d at plan (%g, %g), puck at (%g, %g) top z %.2f: %s", bi, t[1], t[2], x,
	t[2], zTop, lightsOf(fit))
