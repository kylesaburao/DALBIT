-- 06 Checks, read only, in their own thread (Checks_* on the marker; poll with 04, Checks_Result holds the report).
-- Every walk yields once per _G.TP5.chunk descendants. It reports:
--   * Build5o.counts for Workspace.<district root> and Workspace.DalbitSeoul (parts, lights, structural, locked,
--     unanchored, seats, models, scripts, audio players)
--   * per root and per DalbitSeoul child (Site, Stadium, Production, Towers, Below): parts, unanchored, and the lock
--     tallies of studio/gates/locks.luau's rule (a structural part carries the Kit.STRUCTURAL attribute and must be
--     Locked and Anchored; a non-structural part must not be Locked; a root with no structural parts fails), as
--     "locks <structural not locked or not anchored>/<locked not structural>" with PASS or FAIL for the two roots
--   * Workspace's total BaseParts and unanchored BaseParts (Terrain counts as one BasePart)
--   * the six LiftLobby paths from SeoulPlan.Towers.Lifts[tower][floor].path, each resolved from game: found (its
--     class) or MISSING
-- Safe to run before 02 too, for a baseline (a missing root reads "absent").
assert(_G.TP5 and _G.B5, "run 01 first")
local TP5 = _G.TP5
local CHUNK = TP5.chunk
local Kit = require(_G.B5tree.DalbitBuild.Kit)
local SeoulNames = require(_G.B5tree.DalbitContext.SeoulNames)
local SeoulPlan = require(_G.B5tree.DalbitContext.SeoulPlan)
local STRUCTURAL = Kit.STRUCTURAL

local function tally(root)
	local n = { parts = 0, unanchored = 0, structural = 0, badStructural = 0, stray = 0 }
	for i, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n.parts += 1
			if not d.Anchored then
				n.unanchored += 1
			end
			if d:GetAttribute(STRUCTURAL) == true then
				n.structural += 1
				if not d.Locked or not d.Anchored then
					n.badStructural += 1
				end
			elseif d.Locked then
				n.stray += 1
			end
		end
		if i % CHUNK == 0 then
			task.wait()
		end
	end
	return n
end

local function fmt(name, n)
	return string.format("%s: parts %d, unanchored %d, structural %d, locks %d/%d", name, n.parts, n.unanchored,
		n.structural, n.badStructural, n.stray)
end

local function verdict(n)
	return (n.structural > 0 and n.badStructural == 0 and n.stray == 0) and "PASS" or "FAIL"
end

return TP5.run(TP5.Step.Checks, function(progress)
	local out = {}
	local function line(s)
		table.insert(out, s)
	end
	local district = workspace:FindFirstChild(TP5.districtName)
	local seoul = workspace:FindFirstChild(SeoulNames.Root)

	local roots = {}
	if district then
		table.insert(roots, district)
	end
	if seoul then
		table.insert(roots, seoul)
	end
	for _, root in roots do
		progress("counts " .. root.Name)
		line(_G.B5.counts(root))
	end

	progress("district locks")
	if district then
		local n = tally(district)
		line(fmt(district:GetFullName(), n) .. " " .. verdict(n))
	else
		line("Workspace." .. TP5.districtName .. " absent")
	end

	if seoul then
		local n = tally(seoul)
		line(fmt(seoul:GetFullName(), n) .. " " .. verdict(n))
		for _, child in seoul:GetChildren() do
			progress("seoul " .. child.Name)
			line("  " .. fmt(child.Name, tally(child)))
		end
	else
		line("Workspace." .. SeoulNames.Root .. " absent")
	end

	progress("workspace")
	local total, loose = 0, 0
	for i, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			total += 1
			if not d.Anchored then
				loose += 1
			end
		end
		if i % CHUNK == 0 then
			task.wait()
		end
	end
	line(string.format("Workspace: BaseParts %d, unanchored %d", total, loose))

	progress("lift lobbies")
	local paths = {}
	for _, floors in SeoulPlan.Towers.Lifts or {} do
		for _, row in floors do
			if type(row) == "table" and type(row.path) == "string" then
				table.insert(paths, row.path)
			end
		end
	end
	table.sort(paths)
	line("LiftLobby paths (SeoulPlan.Towers.Lifts): " .. #paths)
	for _, path in paths do
		local inst = game
		for _, seg in string.split(path, ".") do
			inst = inst and inst:FindFirstChild(seg)
		end
		line("  " .. path .. ": " .. (inst and ("found " .. inst.ClassName) or "MISSING"))
	end

	local left = {}
	for kind, old in TP5.backups do
		table.insert(left, kind .. " " .. (old.Parent and old:GetFullName() or "(destroyed)"))
	end
	line("backups held: " .. (#left == 0 and "none" or table.concat(left, ", ")))
	return table.concat(out, "\n")
end)
