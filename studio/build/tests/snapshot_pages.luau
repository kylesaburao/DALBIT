--!strict
-- Run from the repo root: luau studio/build/tests/snapshot_pages.luau
local Snapshot = require("../Snapshot")
local function root(count: number): Instance
	local items = {}
	local parent: any = {
		GetDescendants = function()
			return items
		end,
	}
	for i = 1, count do
		table.insert(items, {
			Parent = parent,
			Volume = i,
			IsA = function(_, kind: string)
				return kind == "AudioFader"
			end,
		})
	end
	return parent
end
local a, b = root(0), root(Snapshot.DIFF_CAP + 1)
local pages = Snapshot.diffPages(a, b, false)
assert(#pages == 2 and table.isfrozen(pages), "complete frozen comparison")
local tail = string.match(pages[2], "page 2 of 2\n(.+)")
assert(tail ~= nil and string.find(tail, "+ ", 1, true) == 1, "last change beyond default cap")
local full = Snapshot.diff(a, b, false, math.huge)
assert(Snapshot.diff(a, b, false) .. tail == full, "wrong final line cannot hide behind matching totals")
assert(#Snapshot.diffPages(b, b, false) == 1, "equal roots retain their summary")
assert(not pcall(Snapshot.diffPages, a, b, false, 0), "refuse a zero page size")
print("ALL PASS")
