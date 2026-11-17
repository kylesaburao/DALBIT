--!strict
-- Structural-lock gate (run with execute_luau, datamodel "Edit"; read-only). A part is structural
-- when Kit.structural has marked it with the attribute named Kit.STRUCTURAL. For every BasePart
-- under each root (default Workspace.Dalbit.Building and Workspace.DalbitContext) it counts:
--   structural parts, and how many of them are Locked and how many Anchored (pass: all of them)
--   parts that are not structural but Locked (pass: 0, so furniture, fittings, props, lights and
--   moving pieces stay editable)
-- Each root's report: its full name, the counts, up to MAX_LISTED failures by full name, and PASS
-- or FAIL. A root with no structural parts fails: it was built without the lock.
-- Roots parameter: to gate other builds (e.g. sibling rebuilds), set _G.gateRoots to a list of
-- their folders before running; it is cleared on use, so a later run gates the defaults again.
type KitApi = typeof(require(game.ServerStorage.DalbitBuild.Kit))
local MAX_LISTED = 20 -- failures named per root: enough to find the constructor at fault; the counts cover the rest
local roots: { Instance } = _G.gateRoots or { workspace.Dalbit.Building, workspace.DalbitContext }
_G.gateRoots = nil
-- Kit requires its sibling Plan, so copy the whole kit folder (a fresh require, as clearances.luau)
local STRUCTURAL = (require(game.ServerStorage.DalbitBuild:Clone().Kit) :: KitApi).STRUCTURAL
assert(STRUCTURAL, "DalbitBuild.Kit has no STRUCTURAL: push the Kit with Kit.structural first")

local out = {}
for _, root in roots do
	local structural, locked, anchored, stray, other = 0, 0, 0, 0, 0
	local failures, failed = {}, 0
	local function fail(what: string, p: Instance)
		failed += 1
		if failed <= MAX_LISTED then
			table.insert(failures, "  " .. what .. " " .. p:GetFullName())
		end
	end
	for _, p in root:GetDescendants() do
		if p:IsA("BasePart") then
			if p:GetAttribute(STRUCTURAL) == true then
				structural += 1
				if p.Locked then
					locked += 1
				else
					fail("unlocked", p)
				end
				if p.Anchored then
					anchored += 1
				else
					fail("unanchored", p)
				end
			else
				other += 1
				if p.Locked then
					stray += 1
					fail("locked, not structural", p)
				end
			end
		end
	end
	table.insert(out, "root " .. root:GetFullName())
	table.insert(out, string.format("structural %d  locked %d  anchored %d", structural, locked, anchored))
	table.insert(out, string.format("not structural %d  locked %d", other, stray))
	for _, line in failures do
		table.insert(out, line)
	end
	if failed > MAX_LISTED then
		table.insert(out, string.format("  ... and %d more", failed - MAX_LISTED))
	end
	if structural == 0 then
		table.insert(out, "  no structural parts")
	end
	table.insert(out, (failed == 0 and structural > 0) and "PASS" or "FAIL")
end
return table.concat(out, "\n")
