--!strict
-- Runs the away timer (brief 31, 6b3) for PlaceClient: the ring round the way-back disc in the world and its small copy
-- at the screen edge, from the server's away start. The sweep's numbers are AwayRing, the ring's drawing AwayRingGui.
-- One frame step (RenderStepped) turns both rings, connected only while a ring runs; every connection of a running
-- ring is dropped when it stops (its hold ends, stop, or a new start). The copy stands in the right-edge column where
-- HudRail places the disc Kit.Food.Place.EdgeName (Kit.Display.EdgeButtons), present while the LocalPlayer attribute
-- Kit.Food.Place.EdgeShownAttribute is true, which the timer holds true exactly while the copy shows. Values:
-- Kit.Food.Place (Hold, FrameColor, AwayRingWidth, AwayScreenSize, DiscSize), Kit.Display.
--
--   AwayTimer.new(deps) -> Timer
--       deps.kit          Kit
--       deps.player       the LocalPlayer
--       deps.gui          the player's PlayerGui (the copy's ScreenGui goes there)
--       deps.worldLabel   PlaceClient's world label (at, w, h studs, design height, name) -> canvas, board, anchor
--   timer.start(at, n, dine)   a ring starting now round a disc at world point `at` showing seat number `n`, counted
--                              from the Dine folder's AwaySinceAttribute (the server time of the away start); no ring
--                              without one; replaces any running ring
--   timer.stop()               ends the ring and the copy (a no-op with none running)
local Fusion = require("../Packages/Fusion")
local Rings = require("./ServiceRings")
local RunService = game:GetService("RunService")

local AwayRing = require("./AwayRing")
local AwayRingGui = require("./AwayRingGui")

local AwayTimer = {}

export type Deps = {
	kit: any,
	player: any,
	gui: Instance,
	worldLabel: (Vector3, number, number, number, string) -> (any, any, any),
}
export type Timer = { start: (Vector3, number, Instance) -> (), stop: () -> (), destroy: () -> () }

local GUI_NAME, CELL_NAME, WORLD_NAME = "DalbitAwayRing", "Cell", "DalbitPlaceRing"

type Running = {
	world: AwayRingGui.Ring,
	board: any,
	anchor: any,
	connections: { RBXScriptConnection },
	release: () -> (),
}

function AwayTimer.new(deps: Deps): Timer
	local P, D, player = deps.kit.Food.Place, deps.kit.Display, deps.player
	local running: Running? = nil

	local life = Fusion.scoped(Fusion)
	local gui = life:New("ScreenGui")({
		Name = GUI_NAME,
		ResetOnSpawn = false,
		ScreenInsets = Enum.ScreenInsets.None,
		DisplayOrder = P.DisplayOrder,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = deps.gui,
	}) :: ScreenGui
	local cell = life:New("Frame")({
		Name = CELL_NAME,
		BackgroundTransparency = 1,
		Visible = false,
		Size = UDim2.fromOffset(D.ButtonSize, D.ButtonSize),
		Parent = gui,
	}) :: Frame

	local timer = {} :: Timer

	function timer.stop()
		local ending = running
		if ending == nil then
			return
		end
		running = nil
		ending.release()
		for _, c in ending.connections do
			c:Disconnect()
		end
		ending.world.destroy()

		ending.board:Destroy()
		ending.anchor:Destroy()
		player:SetAttribute(P.EdgeShownAttribute, nil)
	end

	function timer.start(at: Vector3, n: number, dine: Instance)
		timer.stop()
		local since = dine:GetAttribute(P.AwaySinceAttribute)
		if type(since) ~= "number" then
			return
		end
		local outer = D.ButtonSize + 2 * P.AwayRingWidth
		local studs = P.DiscSize * outer / D.ButtonSize
		local canvas, board, anchor = deps.worldLabel(at, studs, studs, outer, WORLD_NAME)
		local world = AwayRingGui.build(canvas, outer, P.AwayRingWidth, P.FrameColor)
		local scope = Fusion.scoped(Fusion)
		local update = Rings.away(scope, cell, n)
		local connections: { RBXScriptConnection } = {}
		running = {
			release = function()
				Fusion.doCleanup(scope)
			end,
			world = world,

			board = board,
			anchor = anchor,
			connections = connections,
		}
		local function step()
			local sweep = AwayRing.sweep(since, workspace:GetServerTimeNow(), P.Hold)
			if sweep.done then
				timer.stop()
				return
			end
			local halves = AwayRing.halves(sweep.erased)
			world.apply(halves)
			update(sweep)
		end
		table.insert(connections, RunService.RenderStepped:Connect(step))
		step()
		if running ~= nil then
			player:SetAttribute(P.EdgeShownAttribute, true)
		end
	end

	function timer.destroy()
		timer.stop()
		Fusion.doCleanup(life)
	end
	return timer
end

return AwayTimer
