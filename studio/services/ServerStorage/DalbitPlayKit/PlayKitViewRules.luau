--!strict
-- The PlayKit view tool's pure rules (brief 70 item 2, tool 5): which attribute a view or fixture sets and whether a
-- value is one that attribute takes. No Roblox API; PlayKitView (the glue) calls it and the offline test drives it.
--   PlayKitViewRules.NAMES.Mode.<m>      the viewport modes: Phone, Desktop
--   PlayKitViewRules.NAMES.Fixture.<f>   the fixture names: MoonBalance, Staff
--   PlayKitViewRules.isMode(mode) -> boolean
--   PlayKitViewRules.fixtureAttr(name, attrs) -> string?   the attribute a fixture sets; attrs is { [fixture name] =
--                                        attribute name }, read by the glue from Kit; nil for an unknown name
--   PlayKitViewRules.checkFixture(name, value) -> (boolean, string?)   whether `value` is one the fixture takes: MoonBalance a
--                                        whole number of 0 or more, or nil (clears); Staff a boolean, or nil (clears). The
--                                        string says why not
-- Test: studio/services/ServerStorage/DalbitPlayKit/tests/playkit_view_rules.luau. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitViewRules. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitViewRules.luau.

export type Mode = "phone" | "desktop"

local NAMES = table.freeze({
	Mode = table.freeze({
		Phone = "phone" :: Mode,
		Desktop = "desktop" :: Mode,
	}),
	Fixture = table.freeze({
		MoonBalance = "MoonBalance",
		Staff = "Staff",
	}),
})

local PlayKitViewRules = {}
PlayKitViewRules.NAMES = NAMES

function PlayKitViewRules.isMode(mode: any): boolean
	return mode == NAMES.Mode.Phone or mode == NAMES.Mode.Desktop
end

function PlayKitViewRules.fixtureAttr(name: string, attrs: { [string]: string }): string?
	return attrs[name]
end

function PlayKitViewRules.checkFixture(name: string, value: any): (boolean, string?)
	if value == nil then
		return true, nil
	end
	if name == NAMES.Fixture.MoonBalance then
		if type(value) == "number" and value >= 0 and value == math.floor(value) then
			return true, nil
		end
		return false, name .. " takes a whole number of 0 or more, or nil"
	elseif name == NAMES.Fixture.Staff then
		if type(value) == "boolean" then
			return true, nil
		end
		return false, name .. " takes true, false or nil"
	end
	return false, "unknown fixture " .. name
end

return table.freeze(PlayKitViewRules)
