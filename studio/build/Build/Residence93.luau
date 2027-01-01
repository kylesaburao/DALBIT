--!strict
-- Edit-time bindings. Apply to actual fittings before Build.onFrame.
-- One action per physical button. Room keys group lights and audio across
-- construction chunks. Only dimmable fixtures participate in scenes.
local Names = require("./Residence93Names")
local Tag, A, Ref = Names.Tag, Names.Attr, Names.Ref
export type Pose = Names.Pose
export type Slide = Names.Slide
export type Control = Names.Control
export type Device = Names.Device
export type Deck = Names.Deck

local R = {
	Bed = Names.Bed,
	CurtainStack = Names.CurtainStack,
	Pose = Names.Pose,
	Slide = Names.Slide,
	Control = Names.Control,
	Device = Names.Device,
	Room = Names.Room,
	Deck = Names.Deck,
}

function R.link(owner: Instance, name: string, target: Instance): ObjectValue
	local ref = Instance.new("ObjectValue")
	ref.Name = name
	ref.Value = target
	ref.Parent = owner
	return ref
end

local function stamp(part: Instance, tag: string, room: string)
	assert(room ~= "", "Residence93: empty room")
	part:SetAttribute(A.Room, room)
	part:AddTag(tag)
end

local function action(button: BasePart, kind: Names.Action)
	assert(button:GetAttribute(A.Kind) == nil, "Residence93: button already in use")
	button:SetAttribute(A.Kind, kind)
	button:AddTag(Tag.Button)
end

function R.seat(seat: BasePart, pose: Pose)
	assert(seat:IsA("Seat"), "Residence93: expected a Seat")
	seat:SetAttribute(A.Kind, pose)
	seat:AddTag(Tag.Seat)
end

-- Order from the occupants' perspective. Each spot works on its own.
function R.pair(left: BasePart, right: BasePart, pose: Pose)
	assert(left ~= right, "Residence93: paired places must be distinct")
	R.seat(left, pose)
	R.seat(right, pose)
	left:SetAttribute(A.Side, -1)
	right:SetAttribute(A.Side, 1)
	R.link(left, Ref.Partner, right)
	R.link(right, Ref.Partner, left)
end

-- A single rigid leaf. Travel is a vector in construction studs. Keep it in
-- button space so the final placement rotation also turns the stroke.
function R.slide(button: BasePart, target: Model | BasePart, kind: Slide, travel: Vector3)
	action(button, kind)
	button:SetAttribute(A.Travel, button.CFrame:VectorToObjectSpace(travel))
	R.link(button, Ref.Target, target)
end

function R.control(button: BasePart, kind: Control, room: string)
	action(button, kind)
	button:SetAttribute(A.Room, room)
end

function R.sheers(button: BasePart, room: string)
	action(button, Names.RoomSheers)
	button:SetAttribute(A.Room, room)
end

function R.movie(button: BasePart, panel: BasePart)
	action(button, Names.Movie)
	R.link(button, Ref.Target, panel)
	button:SetAttribute(A.Room, Names.Room.Primary)
end

-- The target is the output surface, emitter or appliance. A display looks
-- out along its front normal. A shower emits down and a jet emits up.
function R.device(button: BasePart, target: BasePart, kind: Device, room: string)
	action(button, kind)
	R.link(button, Ref.Target, target)
	button:SetAttribute(A.Room, room)
	target:SetAttribute(A.Kind, kind)
	stamp(target, Tag.Device, room)
end

function R.water(surface: BasePart, room: string, steam: boolean)
	surface.CanCollide = false
	surface:SetAttribute(A.Steam, steam)
	stamp(surface, Tag.Water, room)
end

function R.light(light: Light, room: string)
	local base = light:GetAttribute(A.Full)
	local full = if type(base) == "number" then base else light.Brightness
	light:SetAttribute(A.Full, full)
	light.Brightness = full * Names.Lighting.authored(room)
	stamp(light, Tag.Light, room)
end

function R.mirror(glass: BasePart, face: Enum.NormalId)
	glass:SetAttribute(A.Face, face.Name)
	glass:AddTag(Tag.Mirror)
end

-- Interior bounds are sensor-local studs, ordered low and high.
function R.door(sensor: BasePart, room: string, corner0: Vector3?, corner1: Vector3?)
	assert((corner0 == nil) == (corner1 == nil), "Residence93: door needs both room corners")
	sensor:SetAttribute(A.Corner0, corner0)
	sensor:SetAttribute(A.Corner1, corner1)
	stamp(sensor, Tag.Door, room)
end

function R.glow(part: BasePart, room: string)
	local base = part:GetAttribute(A.Full)
	local full = if typeof(base) == "Color3" then base else part.Color
	local level = Names.Lighting.authored(room)
	part:SetAttribute(A.Full, full)
	part.Color = Color3.new(full.R * level, full.G * level, full.B * level)
	stamp(part, Tag.Glow, room)
end

-- Auxiliary transport controls address the same output as the play button.
function R.deck(button: BasePart, target: BasePart, kind: Deck, room: string)
	action(button, kind)
	R.link(button, Ref.Target, target)
	button:SetAttribute(A.Room, room)
end

-- The main stereo pair shares a feed with the distributed fill speakers.
function R.speaker(part: BasePart, room: string, main: boolean?)
	part:SetAttribute(A.MainSpeaker, main == true)
	stamp(part, Tag.Speaker, room)
end

-- Deck identity is authored, so either player can stream in first.
function R.track(target: BasePart, index: number)
	assert(index == 1 or index == 2, "Residence93: expected deck A or B")
	target:SetAttribute(A.Track, index)
end

return table.freeze(R)
