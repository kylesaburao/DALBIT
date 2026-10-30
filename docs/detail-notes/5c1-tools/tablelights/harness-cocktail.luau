-- Stage 2 second test, option B on a cocktail table (assembled into test-B-cocktail.luau by assemble.sh). The
-- table: the middle cocktail table of the banquette run with the most tables (Banquette_1 on the east glass, plan
-- (231.3, 96)). No clone: a puck model stands on the real table's top, where the build would put it (beside the
-- real tea light, away from the banquette's guests), as Workspace.TableLight_B2. Nothing in the live building is
-- changed. Reads the live Kit read-only.
assert(not workspace:FindFirstChild("TableLight_B2"), "TableLight_B2 already exists")
local bi, most = nil, 0
for i, run in Plan.CLUB_BANQUETTE_TABLES do
	if #run > most then
		bi, most = i, #run
	end
end
local run, b = Plan.CLUB_BANQUETTE_TABLES[bi], Plan.CLUB_BANQUETTES[bi]
local t = run[math.ceil(#run / 2)]
local zTop = Plan.Z_LOWER + Plan.LOUNGE_TABLE_H
local x, y = TP.puckBeside(t[1], t[2], b[5])
local model = Instance.new("Model")
model.Name = "TableLight_B2"
TP.tablePuck(model, x, y, zTop, { "TablePuckLow", "TablePuckUp" })
model.Parent = workspace
return string.format("TableLight_B2 on Banquette_%d's table at plan (%g, %g), puck at (%g, %g) top z %.2f: %s", bi, t[1],
	t[2], x, y, zTop, lightsOf(model))
