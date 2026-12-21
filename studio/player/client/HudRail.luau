--!strict
-- One request per mounted disc. HudHost packs all requests before applying
-- their solved hit boxes. An occluded disc keeps its request for restoration.
local HudViewport = require("./HudViewport")
local EdgeSlot = require("./EdgeSlot")
local HudHost = require("./HudHost")
local Layout = require("./HudRailLayout")
local Scope = require("../DalbitShared/Scope")

local HudRail = {}
local PROPS = table.freeze({ "AbsoluteSize", "AbsolutePosition" })
local ENABLED = "Enabled"

-- State: this module owns the live readers keyed like the host claims. Sample
-- geometry at entry, not on each content update, relative to the screen origin.
type Reader = () -> boolean
-- Dock once the host has applied all columns, including the passive away copy.
type Dock = (number) -> ()
type Entry = { read: Reader, root: GuiObject, dock: Dock? }
local mounted: { [string]: Entry } = {}
local queued = false
local function dockLabels()
	queued = false
	local left = math.huge
	for _, entry in mounted do
		if entry.read() then
			left = math.min(left, entry.root.AbsolutePosition.X)
		end
	end
	for _, entry in mounted do
		local dock = entry.dock
		if dock ~= nil and entry.read() then
			dock(entry.root.AbsolutePosition.X - left)
		end
	end
end
function HudRail.midpoint(origin: Vector2): number?
	local spans: { EdgeSlot.Span } = {}
	for _, entry in mounted do
		if entry.read() then
			table.insert(spans, { y = entry.root.AbsolutePosition.Y, h = entry.root.AbsoluteSize.Y })
		end
	end
	local center = EdgeSlot.midpoint(spans)
	return if center ~= nil then center - origin.Y else nil
end

function HudRail.mount(
	name: string,
	root: GuiObject,
	apply: (boolean, boolean) -> (),
	dock: Dock?,
	eligible: (() -> boolean)?
): () -> ()
	root.Visible = false
	root.AnchorPoint = Vector2.new(1, 0.5)
	local life = Scope.new()
	local parent = Scope.new()
	local gui: ScreenGui? = nil
	local function read(): boolean
		return gui ~= nil and gui.Enabled and root.Visible
	end
	local entry: Entry = { read = read, root = root, dock = dock }
	mounted[name] = entry
	life:add(function()
		if mounted[name] == entry then
			mounted[name] = nil
			root.Visible = false
		end
	end)
	local function reparent()
		parent:clean()
		gui = root:FindFirstAncestorWhichIsA("ScreenGui")
		local container = root.Parent
		if container and container:IsA("GuiBase2d") then
			for _, property in PROPS do
				parent:add(container:GetPropertyChangedSignal(property):Connect(HudHost.invalidate))
			end
		end
		if gui ~= nil then
			parent:add(gui:GetPropertyChangedSignal(ENABLED):Connect(HudHost.invalidate))
		end
		HudHost.invalidate()
	end
	life:add(function()
		parent:clean()
	end)
	life:add(root.AncestryChanged:Connect(reparent))
	reparent()
	life:add(HudHost.claim(name, function()
		return Layout.request(gui ~= nil and gui.Enabled, eligible, HudHost.Priority.Rail)
	end, function(box, screen)
		local container = root.Parent
		local shown = false
		if box ~= nil and container ~= nil and container:IsA("GuiBase2d") then
			shown = true
			local at = HudViewport.localPoint(screen, container, box)
			local height = math.max(1, container.AbsoluteSize.Y)
			root.Size = UDim2.fromOffset(box.w, box.h)
			root.Position = UDim2.new(0, at.X + box.w, (at.Y + box.h / 2) / height, 0)
		end
		root.Visible = shown
		apply(shown, screen.phone == true)
		if not queued then
			queued = true
			task.defer(dockLabels)
		end
	end))
	return function()
		life:clean()
	end
end

return table.freeze(HudRail)
