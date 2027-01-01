--!strict
-- The lifts on each client (phase 5o; docs/detail-notes/5o/lifts.md): the doors' slide, the landing displays and call
-- LEDs, the held strips, the car HUD, the call panels' prompts, the passenger view and the arrival's load, all drawn from
-- the server's attributes (ServerScriptService.DalbitLifts.Lifts' header has the contract) on the shared clock,
-- workspace:GetServerTimeNow(). Values come from ReplicatedStorage.DalbitLifts.Config (Kit.Lifts) and the look from
-- ReplicatedStorage.DalbitDisplay (Kit.Display).
--
-- Thin wiring over its parts, each a ModuleScript beside it whose header is its contract:
--   LiftWorld      the shared context: Config, the car states, Halls, LiftRequest, Kit.Display and the tagged parts
--   LiftRead       the pure reckoning (door fractions, a ride's counter, list attributes, the held pulse)
--   LiftWake       which car states, and the player, have per-frame work (the pure decision; LiftWorld marks it)
--   LiftDoors      the leaves' slide and the held strips
--   LiftDisplays   the 3D displays over the landing doors and in the cars, and the call LEDs (their words and colour
--                  set through this script's surface setters)
--   LiftTravel     the car HUD while the player is aboard (its floor, door open and door close buttons)
--   LiftPrompts    the call panels' prompts, off while the player is aboard
--   LiftRide       cabin-relative passenger view on residence rides, rumble on other stationary rides
--   LiftGlide      a moving car's glide along its shaft while it rides (Glide: its soft start, cruise and soft stop)
--   LiftLoad       the arrival's Loaded report once the destination has streamed in
-- Each frame (RenderStepped), in order: the moving cars' glide (LiftGlide: each car's Cab, its assembly's root, so the
-- leaves the doors then set from the Cab follow it in the same frame, and both stand placed before the physics step
-- their riders stand on them in), the doors, the displays, the LEDs, the held strips, the HUD, the prompts, the
-- passenger view and the load. A frame does only the work something changed for (world.wake, LiftWake's header): the doors,
-- displays and held strips of the cars that are riding, held, calling or settling after a change; the LEDs on a frame
-- the wake says changed; the HUD, prompts, passenger view and load while the player is aboard (or settling after boarding or
-- leaving, or a ride is watched). With every car idle and the player not aboard, a frame reads the clock and does
-- nothing else. The session's connections (the tag watches, the HUD's buttons, the character watches, the
-- arrivals' count and the frame) are held in one DalbitShared Scope for the script's life (the HUD has ResetOnSpawn
-- off); the character's death watch is the character's, and each call panel's prompt watches are LiftPrompts', dropped
-- as the panel leaves.
-- Every attribute, child, tag-name entry and remote action it reads is ReplicatedStorage.DalbitLifts.LiftNames'.
-- Script (RunContext Client) at ReplicatedStorage.DalbitLifts.LiftClient. Mirror of studio/lifts/client/LiftClient.client.luau
-- in the project folder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Scope's type from its static path; the runtime require waits for it by name
type ScopeApi = typeof(require(ReplicatedStorage.DalbitShared.Scope))

local folder = script.Parent
-- the names module's own name, before its table can be read (LiftNames.Module.Names)
local LIFT_NAMES = "LiftNames"
folder:WaitForChild(LIFT_NAMES) -- each sibling module is waited for (it may replicate after this script), then required
local N = require("./LiftNames")
local M = N.Module
for _, name in
	{
		M.Gui,
		M.Rumble,
		M.Read,
		M.Wake,
		M.World,
		M.Doors,
		M.Displays,
		M.Travel,
		M.HudLayout,
		M.Ride,
		M.Prompts,
		M.Load,
		M.Glide,
		M.LiftGlide,
	}
do
	folder:WaitForChild(name)
end
local LiftWake = require("./LiftWake")
local LiftWorld = require("./LiftWorld")
local LiftDoors = require("./LiftDoors")
local LiftDisplays = require("./LiftDisplays")
local LiftTravel = require("./LiftTravel")
local Fusion = require("../Packages/Fusion")
local LiftPrompts = require("./LiftPrompts")
ReplicatedStorage:WaitForChild(M.Sky):WaitForChild(M.Interior) -- Ride's oriented box test
local LiftRide = require("./LiftRide")
local LiftLoad = require("./LiftLoad")
local LiftGlide = require("./LiftGlide")
local Scope = require(ReplicatedStorage:WaitForChild(M.Shared):WaitForChild(M.Scope)) :: ScopeApi

-- a 3D display's words and colour, each set only when it changes (the displays' SurfaceGuis, not screen UI: HudText is
-- the HUD's); LiftDisplays draws through these, as the screen-text check allows a 3D display's text only here
local surface: LiftDisplays.Surface = {
	text = function(label: Instance?, text: string)
		local l = label :: TextLabel?
		if l ~= nil and l.Text ~= text then
			l.Text = text -- 3D display
		end
	end,
	color = function(label: TextLabel?, value: Color3)
		if label ~= nil and label.TextColor3 ~= value then
			label.TextColor3 = value -- 3D display
		end
	end,
}

local session = Scope.new()
local world = LiftWorld.new(folder, Players.LocalPlayer, function(c: RBXScriptConnection)
	session:add(c)
end)
local doors = LiftDoors.new(world)
local displays = LiftDisplays.new(world, surface)
local scope = Fusion.scoped(Fusion)
session:add(function()
	Fusion.doCleanup(scope)
end)
local hud = LiftTravel.new(scope, world)
local prompts = LiftPrompts.new(world)
local ride = LiftRide.new(world)
session:add(ride.destroy)
local load = LiftLoad.new(world)
local glide = LiftGlide.new(world)

local wake = world.wake
local PLAYER = LiftWake.Player
local playerAsleep = true -- the player's parts were not drawn the frame before
session:add(RunService.RenderStepped:Connect(function()
	local t = workspace:GetServerTimeNow()
	glide.step(t)
	if wake.frame(t) then
		local still = world.calm()
		local unresolved = doors.step(t) + displays.boards(t, still)
		if wake.changed() then
			unresolved += displays.lamps()
		end
		unresolved += doors.held(t)
		wake.unresolved(unresolved)
	end
	if wake.awake(PLAYER) or load.watching() then
		if playerAsleep then
			playerAsleep = false
			load.rest()
		end
		local still = world.calm()
		local current = world.aboardName()
		hud.step(current, world.aboard(), t, still)
		prompts.set(current == nil)
		ride.step(still)
		load.step(t)
	else
		playerAsleep = true
	end
end))

session:add(script.Destroying:Connect(function()
	session:clean()
end))
