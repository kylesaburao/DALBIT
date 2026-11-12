--!strict
-- Runs the away timer (brief 31, 6b3) for PlaceClient: the ring round the way-back disc in the world and its small copy
-- at the screen edge, from the server's away start. The sweep's numbers are AwayRing, the ring's drawing AwayRingGui.
-- One frame step (RenderStepped) turns both rings, connected only while a ring runs; every connection of a running
-- ring is dropped when it stops (its hold ends, stop, or a new start). The copy stands in the right-edge column where
-- EdgeSlot places the disc Kit.Food.Place.EdgeName (Kit.Display.EdgeButtons), present while the LocalPlayer attribute
-- Kit.Food.Place.EdgeShownAttribute is true, which the timer holds true exactly while the copy shows. Values:
-- Kit.Food.Place (Hold, FrameColor, AwayRingWidth, AwayScreenSize, DiscSize), Kit.Display.
--
--   AwayTimer.new(deps) -> Timer
--       deps.kit          Kit
--       deps.player       the LocalPlayer
--       deps.gui          the player's PlayerGui (the copy's ScreenGui goes there)
--       deps.worldLabel   PlaceClient's world label (at, w, h studs, design height, name) -> canvas, board, anchor
--       deps.brassGlass   PlaceClient's black glass in a brass hairline, on a Frame
--       deps.corner       PlaceClient's rounded corners, (inst, radius)
--   timer.start(at, n, dine)   a ring starting now round a disc at world point `at` showing seat number `n`, counted
--                              from the Dine folder's AwaySinceAttribute (the server time of the away start); no ring
--                              without one; replaces any running ring
--   timer.stop()               ends the ring and the copy (a no-op with none running)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AwayRing = require("./AwayRing")
local AwayRingGui = require("./AwayRingGui")

-- the player system's folder and the modules this one requires from it, by name (their one definition here)
local PLAYER = table.freeze({
	Folder = "DalbitPlayer",
	EdgeSlot = "EdgeSlot",
	EdgeBox = "EdgeBox",
	HudText = "HudText",
	SettingsRules = "SettingsRules",
	HudViewport = "HudViewport",
})
-- their types, from their fixed locations (types only, never run)
type EdgeSlotT = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeSlot))
type EdgeBoxT = typeof(require(ReplicatedStorage.DalbitPlayer.EdgeBox))
type HudTextT = typeof(require(ReplicatedStorage.DalbitPlayer.HudText))
type SettingsRulesT = typeof(require(ReplicatedStorage.DalbitPlayer.SettingsRules))
type HudViewportT = typeof(require(ReplicatedStorage.DalbitPlayer.HudViewport))
local playerFolder = ReplicatedStorage:WaitForChild(PLAYER.Folder)
local EdgeSlot = require(playerFolder:WaitForChild(PLAYER.EdgeSlot)) :: EdgeSlotT
local EdgeBox = require(playerFolder:WaitForChild(PLAYER.EdgeBox)) :: EdgeBoxT
local HudText = require(playerFolder:WaitForChild(PLAYER.HudText)) :: HudTextT
local SettingsRules = require(playerFolder:WaitForChild(PLAYER.SettingsRules)) :: SettingsRulesT
local HudViewport = require(playerFolder:WaitForChild(PLAYER.HudViewport)) :: HudViewportT

local AwayTimer = {}

export type Deps = {
	kit: any,
	player: any,
	gui: Instance,
	worldLabel: (Vector3, number, number, number, string) -> (any, any, any),
	brassGlass: (any) -> (),
	corner: (any, UDim) -> (),
}
export type Timer = { start: (Vector3, number, Instance) -> (), stop: () -> () }

local GUI_NAME, CELL_NAME, WORLD_NAME = "DalbitAwayRing", "Cell", "DalbitPlaceRing"
local CENTRE = 0.5

type Running = {
	world: AwayRingGui.Ring,
	screen: AwayRingGui.Ring,
	board: any,
	anchor: any,
	connections: { RBXScriptConnection },
}

function AwayTimer.new(deps: Deps): Timer
	local P, D, player = deps.kit.Food.Place, deps.kit.Display, deps.player
	local running: Running? = nil

	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = P.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- the copy's cell: the edge disc's size, where EdgeSlot stands the disc; the copy stands centred in it
	local cell = Instance.new("Frame")
	cell.Name = CELL_NAME
	cell.AnchorPoint = Vector2.new(1, CENTRE)
	cell.BackgroundTransparency = 1
	cell.Visible = false
	cell.Size = UDim2.fromOffset(D.ButtonSize, D.ButtonSize) -- under the UIScale: the slot's size
	cell.Parent = gui
	local cellScale = Instance.new("UIScale")
	cellScale.Parent = cell
	gui.Parent = deps.gui
	HudViewport.confine(gui)

	-- the cell where EdgeSlot stands it at the HUD scale (HudViewport's screen height over ReferenceHeight)
	local function place()
		local s = SettingsRules.scale(HudViewport.height(D.ReferenceHeight), D)
		cellScale.Scale = s
		local jump = EdgeBox.read(player, D.EdgeJumpAttribute, gui.AbsolutePosition)
		local jumpTop = if jump ~= nil then jump.y else nil
		local shown = EdgeSlot.shown(player, D.EdgePresence)
		local guiH, safeRight = HudViewport.area(gui).Y, HudViewport.safeRight(gui)
		local slot = EdgeSlot.place(D.EdgeButtons, P.EdgeName, shown, guiH, s, D, jumpTop, safeRight)
		if slot then
			cell.Position = UDim2.new(1, -slot.inset, CENTRE, -slot.rise)
		end
		gui.Enabled = EdgeSlot.shows(P.EdgeName, player:GetAttribute(D.EdgeCoverAttribute))
	end

	local timer = {} :: Timer

	function timer.stop()
		local ending = running
		if not ending then
			return
		end
		running = nil
		for _, c in ending.connections do
			c:Disconnect()
		end
		ending.world.destroy()
		ending.screen.destroy()
		ending.board:Destroy()
		ending.anchor:Destroy()
		cell.Visible = false
		for _, child in cell:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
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
		-- the copy: the disc (glass, brass rim, the seat number) inside the ring
		local rim = P.AwayScreenSize - 2 * P.AwayRingWidth
		local plate = Instance.new("Frame")
		plate.Name = "Disc"
		plate.AnchorPoint = Vector2.new(CENTRE, CENTRE)
		plate.Position = UDim2.fromScale(CENTRE, CENTRE)
		plate.Size = UDim2.fromOffset(rim, rim)
		deps.brassGlass(plate)
		deps.corner(plate, UDim.new(CENTRE, 0))
		plate.Parent = cell
		local words = HudText.new(
			"TextLabel",
			plate,
			{ text = tostring(n), size = HudText.Size.Chip, role = HudText.Role.Primary }
		)
		words.Size = UDim2.fromScale(1, 1)
		words.TextXAlignment = Enum.TextXAlignment.Center
		local screen = AwayRingGui.build(cell, P.AwayScreenSize, P.AwayRingWidth, P.FrameColor)
		local connections: { RBXScriptConnection } = {}
		running = { world = world, screen = screen, board = board, anchor = anchor, connections = connections }
		local function step()
			local sweep = AwayRing.sweep(since, workspace:GetServerTimeNow(), P.Hold)
			if sweep.done then
				timer.stop()
				return
			end
			local halves = AwayRing.halves(sweep.erased)
			world.apply(halves)
			screen.apply(halves)
		end
		table.insert(connections, RunService.RenderStepped:Connect(step))
		-- the copy follows the screen's size and the other edge discs coming and going
		local camera = workspace.CurrentCamera
		if camera then
			table.insert(connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(place))
		end
		table.insert(connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))
		for _, c in EdgeSlot.watch(player, D.EdgePresence, place, D.EdgeJumpAttribute, D.EdgeCoverAttribute) do
			table.insert(connections, c)
		end
		for _, c in HudViewport.watch(place) do
			table.insert(connections, c)
		end
		step()
		if running then
			cell.Visible = true
			player:SetAttribute(P.EdgeShownAttribute, true)
			place()
		end
	end

	return timer
end

return AwayTimer
