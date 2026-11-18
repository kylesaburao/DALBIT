--!strict
-- Offline test of the cosmetics' mesh template plan (studio/build/Build/CosmeticMeshPlan.luau) on small fixtures, not on
-- today's ids. Each check names the failure it catches: a complete item with no folder not built; an unchanged folder
-- rebuilt (every rerun asking for every asset again); a folder whose entry changed (an id, a map, a size, the mesh
-- order) kept stale; a folder with no fingerprint, or two folders of one name, kept; a folder of an item that is gone
-- or no longer complete left in place (the runtime would use a template whose ids are not all set); an incomplete item
-- built; the lists out of order. Run from the repo root:
--   luau studio/build/tests/cosmetic_meshes.luau
-- Prints PASS or FAIL per check, then "ALL PASS"; errors on a failure.
local Plan = require("../Build/CosmeticMeshPlan")

type Mesh = { name: string, mesh: string?, maps: { [string]: string }, size: { x: number } }
type Entry = { Mesh }

local failures = 0
local function check(ok: boolean, what: string)
	print((if ok then "PASS " else "FAIL ") .. what)
	if not ok then
		failures += 1
	end
end

local function mesh(name: string, id: string?, colour: string?): Mesh
	return { name = name, mesh = id, maps = if colour ~= nil then { color = colour } else {}, size = { x = 1 } }
end

local ITEMS: { [string]: Entry } = {
	pin = { mesh("Pin", "rbxassetid://1", "rbxassetid://2") },
	scarf = { mesh("Band", "rbxassetid://3"), mesh("Silk", "rbxassetid://4") },
	tongs = { mesh("Hinge", nil) },
}

local function complete(items: { [string]: Entry }): (id: string) -> Entry?
	return function(id: string): Entry?
		local e = items[id]
		if e == nil then
			return nil
		end
		for _, m in e do
			if m.mesh == nil then
				return nil
			end
		end
		return e
	end
end

local function same(a: { string }, b: { string }): boolean
	if #a ~= #b then
		return false
	end
	for i, v in a do
		if b[i] ~= v then
			return false
		end
	end
	return true
end

local function ids(builds: { Plan.Build<Entry> }): { string }
	local out: { string } = {}
	for _, b in builds do
		table.insert(out, b.id)
	end
	return out
end

local fp = Plan.fingerprint

-- build new: nothing there, so every complete item is built, carrying its entry and fingerprint
do
	local p = Plan.plan(ITEMS, complete(ITEMS), {})
	check(same(ids(p.builds), { "pin", "scarf" }), "build new: every complete item with no folder is built, by id")
	check(p.builds[1].meshes == ITEMS.pin and p.builds[1].fingerprint == fp(ITEMS.pin), "build new: entry and print")
	check(#p.kept == 0 and #p.removals == 0, "build new: nothing kept or removed")
end

-- skip unchanged: folders with their entries' fingerprints are kept
do
	local p = Plan.plan(ITEMS, complete(ITEMS), {
		{ id = "scarf", fingerprint = fp(ITEMS.scarf) },
		{ id = "pin", fingerprint = fp(ITEMS.pin) },
	})
	check(#p.builds == 0 and same(p.kept, { "pin", "scarf" }), "skip unchanged: both kept, nothing built")
end

-- rebuild changed: any field of any mesh changes the print
do
	local changed: { [string]: Entry } = {
		map = { mesh("Pin", "rbxassetid://1", "rbxassetid://9") },
		id = { mesh("Pin", "rbxassetid://8", "rbxassetid://2") },
		order = { mesh("Silk", "rbxassetid://4"), mesh("Band", "rbxassetid://3") },
	}
	check(fp(changed.map) ~= fp(ITEMS.pin), "rebuild changed: a map id changes the print")
	check(fp(changed.id) ~= fp(ITEMS.pin), "rebuild changed: a mesh id changes the print")
	check(fp(changed.order) ~= fp(ITEMS.scarf), "rebuild changed: the mesh order changes the print")
	check(
		fp({ mesh("Pin", "rbxassetid://1", "rbxassetid://2") }) == fp(ITEMS.pin),
		"rebuild changed: equal entries agree"
	)
	local items: { [string]: Entry } = { pin = changed.map, scarf = ITEMS.scarf }
	local p = Plan.plan(items, complete(items), {
		{ id = "pin", fingerprint = fp(ITEMS.pin) },
		{ id = "scarf", fingerprint = fp(ITEMS.scarf) },
	})
	check(same(ids(p.builds), { "pin" }) and same(p.kept, { "scarf" }), "rebuild changed: only the changed item")
	check(p.builds[1].fingerprint == fp(changed.map), "rebuild changed: the build carries the new print")
end

-- rebuild a folder with no fingerprint, or a name two folders share
do
	local p = Plan.plan(ITEMS, complete(ITEMS), {
		{ id = "pin" },
		{ id = "scarf", fingerprint = fp(ITEMS.scarf) },
		{ id = "scarf", fingerprint = fp(ITEMS.scarf) },
	})
	check(same(ids(p.builds), { "pin", "scarf" }) and #p.kept == 0, "rebuild: no print, or a doubled name")
end

-- remove gone: a folder whose item no longer exists is removed, its fellows kept
do
	local p = Plan.plan(ITEMS, complete(ITEMS), {
		{ id = "pin", fingerprint = fp(ITEMS.pin) },
		{ id = "scarf", fingerprint = fp(ITEMS.scarf) },
		{ id = "retired", fingerprint = 1 },
	})
	check(same(p.removals, { "retired" }) and same(p.kept, { "pin", "scarf" }), "remove gone: the old item's folder")
end

-- skip incomplete: an item with an id unset is never built, and its old folder is removed
do
	local p = Plan.plan(ITEMS, complete(ITEMS), { { id = "tongs", fingerprint = fp(ITEMS.tongs) } })
	check(same(p.skipped, { "tongs" }), "skip incomplete: listed as skipped")
	check(not table.find(ids(p.builds), "tongs"), "skip incomplete: not built")
	check(same(p.removals, { "tongs" }), "skip incomplete: its folder removed")
end

if failures > 0 then
	error(failures .. " check(s) failed")
end
print("ALL PASS")
