--!strict
-- Client lifetime owner of the live claims and their coalesced solve. Measure in screen
-- pixels, then apply one box (nil hides) per key. Releasing an old claim cannot evict
-- its replacement. Flush synchronously when opening a pane needs its box immediately.
local Input = game:GetService("UserInputService")
local Players = game:GetService("Players")
local Kit = require("../DalbitShared/Kit")
local Scope = require("../DalbitShared/Scope")
local EdgeSlot = require("./EdgeSlot")
local Layout = require("./HudRailLayout")
local EdgeBox = require("./EdgeBox")
local Reservations = require("./HudReservations")
local HudRegions = require("./HudRegions")
local HudViewport = require("./HudViewport")
type Snapshot = HudViewport.Snapshot
type Measure = (Snapshot) -> HudRegions.Claim?
type Apply = (HudRegions.Rect?, Snapshot) -> ()
type Client = { measure: Measure, apply: Apply }
local HudHost = {}
local Priority =
	table.freeze({ Legacy = 100, Panel = 90, Rail = 80, Sprint = 70, Banner = 60, Toast = 50, Status = 40 })
HudHost.Priority = Priority
local clients: { [string]: Client } = {}
local queued = false
local running = false
local life = Scope.new()
local player = Players.LocalPlayer
local D = Kit.Display

local latest: { [string]: HudRegions.Claim } = {}
local observers: { [() -> ()]: boolean } = {}
-- Test a replacement against the same reservations and rail packing without publishing intermediate boxes.
function HudHost.preview(key: string, screen: Snapshot, claim: HudRegions.Claim): boolean
	local trial = table.clone(latest)
	trial[key] = claim
	return Layout.solve(
		screen,
		trial,
		D,
		EdgeSlot.shown(player, D.EdgePresence),
		player:GetAttribute(D.EdgeCoverAttribute)
	)[key] ~= nil
end

function HudHost.watch(callback: () -> ()): () -> ()
	observers[callback] = true
	return function()
		observers[callback] = nil
	end
end

local legacy = Reservations.new()
local function solve()
	local screen = HudViewport.snapshot()
	local batch = table.clone(clients)
	local claims: { [string]: HudRegions.Claim } = {}
	legacy.measure(screen, claims, Priority.Legacy)
	for key, box in screen.movement do
		claims[key] = {
			reservation = true,
			region = HudRegions.Region.Touch,
			at = box,
			size = box,
			visible = true,
			priority = Priority.Legacy,
		}
	end
	local jump = screen.movement.Jump
	local at = if jump ~= nil then screen.origin + Vector2.new(jump.x, jump.y) else nil
	player:SetAttribute(D.EdgeJumpAttribute, if at ~= nil then Rect.new(at, at + Vector2.new(jump.w, jump.h)) else nil)
	local open = player:GetAttribute(D.EdgeOpenAttribute)
	local claimed = false
	for key, client in batch do
		local claim = client.measure(screen)
		if claim ~= nil then
			claims[key] = claim
			if claim.region == HudRegions.Region.Panel and claim.visible and claim.disc == open then
				claimed = true
			end
		end
	end
	if type(open) == "string" and not claimed then
		local box = EdgeBox.read(player, EdgeBox.name(D.EdgeBoxAttribute, open), screen.origin)
		if box ~= nil then
			claims.LegacyPanel = {
				reservation = true,
				region = HudRegions.Region.Panel,
				at = box,
				size = box,
				visible = true,
				priority = Priority.Legacy,
				disc = open,
			}
		end
	end
	latest = claims
	local boxes = Layout.solve(
		screen,
		claims,
		D,
		EdgeSlot.shown(player, D.EdgePresence),
		player:GetAttribute(D.EdgeCoverAttribute)
	)
	for key, client in batch do
		if clients[key] == client then
			client.apply(boxes[key], screen)
		end
	end
	for callback in observers do
		callback()
	end
end

function HudHost.flush()
	if running then
		return
	end
	queued = false
	running = true
	local ok, message = pcall(function()
		solve()
	end)
	running = false
	if not ok then
		error(message)
	end
end

function HudHost.invalidate()
	if queued then
		return
	end
	queued = true
	task.defer(function()
		if queued then
			HudHost.flush()
		end
	end)
end

function HudHost.claim(key: string, measure: Measure, apply: Apply): () -> ()
	local client = { measure = measure, apply = apply }
	clients[key] = client
	HudHost.invalidate()
	return function()
		if clients[key] == client then
			clients[key] = nil
			HudHost.invalidate()
		end
	end
end

local refresh = HudHost.invalidate
legacy.watch(life, refresh)
for _, connection in EdgeSlot.watch(player, D.EdgePresence, refresh, nil, D.EdgeCoverAttribute) do
	life:add(connection)
end
life:add(player.AttributeChanged:Connect(function(name)
	if name == D.EdgeOpenAttribute or EdgeBox.isName(D.EdgeBoxAttribute, name) then
		refresh()
	end
end))
for _, connections in { HudViewport.watchCamera(refresh), HudViewport.watch(refresh) } do
	for _, connection in connections do
		life:add(connection)
	end
end
life:add(HudViewport.watchTopbar(refresh))
for _, property in { "PreferredInput", "TouchEnabled" } do
	life:add(Input:GetPropertyChangedSignal(property):Connect(refresh))
end
return table.freeze(HudHost)
