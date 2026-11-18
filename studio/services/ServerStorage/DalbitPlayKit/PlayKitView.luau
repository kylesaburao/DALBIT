--!strict
-- The PlayKit view tool (brief 70 item 2, tool 5; docs/ops/ui-loop.md stage 4): the phone viewport and the UI fixtures,
-- set on the Player from the server so the client reads them (a server attribute on a Player replicates), each recorded
-- for undo (PlayKitUndo) so PlayKit.close() restores it. Play only. Open the run first (PlayKit.open).
-- In the Server data model:
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitView).viewport("phone")
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitView).viewport("desktop")
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitView).fixture("MoonBalance", 5000)
--   return require(game:GetService("ServerStorage").DalbitPlayKit.PlayKitView).fixture("Staff", false)
--   PlayKitView.viewport(mode, player?) -> string   mode "phone" sets the player's Kit.Display.ViewportOverrideAttribute
--                                   to Vector3(Kit.Display.PhoneViewportWidth, PhoneViewportHeight, PhoneViewportTouch);
--                                   "desktop" clears it. player defaults to the first player. JSON { mode, attr, value }
--                                   (value null when cleared). Keep the Studio viewport larger than the phone screen
--                                   (ui-loop.md stage 4)
--   PlayKitView.fixture(name, value, player?) -> string   sets a UI fixture attribute, nil clearing it. name
--                                   "MoonBalance" (Kit.MoonPanel.BalanceFixtureAttribute, a whole MOON count: the MOON panel
--                                   shows that balance; no DataStore is written and the server still refuses a buy its
--                                   real balance can't pay) or "Staff" (Kit.Atmosphere.Staff.attribute, the server's
--                                   staff mark: false shows the non-staff view; ui-loop.md, a client attribute changes
--                                   nothing). JSON { name, attr, value }
-- Both error with no run open, no player, an unknown mode or fixture or a value the fixture does not take.
-- Test: the rules are tests/playkit_view_rules.luau's; this glue is proved by a Play run. ModuleScript at
-- ServerStorage.DalbitPlayKit.PlayKitView. Mirror of studio/services/ServerStorage/DalbitPlayKit/PlayKitView.luau.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(ReplicatedStorage.DalbitShared.Kit)
local PlayKitGuard = require("./PlayKitGuard")
local PlayKitJson = require("./PlayKitJson")
local PlayKitNames = require("./PlayKitNames")
local PlayKitUndo = require("./PlayKitUndo")
local PlayKitViewRules = require("./PlayKitViewRules")

local NAMES = PlayKitViewRules.NAMES

local PlayKitView = {}
PlayKitView.NAMES = NAMES

local function target(player: Player?): Player
	local who = if player ~= nil then player else Players:GetPlayers()[1]
	if who == nil then
		error("PlayKitView: no player", 3)
	end
	return who
end

-- records the attribute's old value, then sets it
local function setAttr(who: Player, attr: string, value: any)
	PlayKitUndo.record(PlayKitNames.UndoKind.Attribute, { target = who, field = attr })
	who:SetAttribute(attr, value)
end

function PlayKitView.viewport(mode: string, player: Player?): string
	PlayKitGuard.assertPlay()
	if not PlayKitViewRules.isMode(mode) then
		error("PlayKitView.viewport: mode is phone or desktop, got " .. tostring(mode), 2)
	end
	local display = Kit.Display
	local attr: string = display.ViewportOverrideAttribute
	local value: Vector3? = nil
	if mode == NAMES.Mode.Phone then
		value = Vector3.new(display.PhoneViewportWidth, display.PhoneViewportHeight, display.PhoneViewportTouch)
	end
	setAttr(target(player), attr, value)
	return PlayKitJson.encode({ mode = mode, attr = attr, value = value })
end

function PlayKitView.fixture(name: string, value: any, player: Player?): string
	PlayKitGuard.assertPlay()
	local attrs: { [string]: string } = {
		[NAMES.Fixture.MoonBalance] = Kit.MoonPanel.BalanceFixtureAttribute,
		[NAMES.Fixture.Staff] = Kit.Atmosphere.Staff.attribute,
	}
	local attr = PlayKitViewRules.fixtureAttr(name, attrs)
	if attr == nil then
		error("PlayKitView.fixture: unknown fixture " .. tostring(name), 2)
	end
	local ok, why = PlayKitViewRules.checkFixture(name, value)
	if not ok then
		error("PlayKitView.fixture: " .. tostring(why), 2)
	end
	setAttr(target(player), attr, value)
	return PlayKitJson.encode({ name = name, attr = attr, value = value })
end

return table.freeze(PlayKitView)
