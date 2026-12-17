--!strict
-- The music each player hears (README section 14, Kit.Sound.Rooms, DECISIONS 5d-33 and 5d-35): one music zone at each
-- spot, decided on each client, every Interval seconds, by where the listener is. It sets every music zone's fader
-- (each ObjectValue Zone_<zone>) to the floor's weight times the room's:
--   the floor: the listener's height from FloorLow (the lower ceiling) to FloorHigh (the main floor's level) gives a
--     weight from 0 to 1, the main floor's zones (Floor "Main") taking it and the lower floor's (Floor "Lower") the
--     rest, so nothing of one floor's music is heard on the other and the stair's upper flight crosses between them;
--   the room: on each floor the listener is in the room of the first zone whose rooms (its boxes Room<i> and
--     RoomSize<i>, by DalbitSound's RoomAt, the one room test) hold it, else in the floor's Rest zone's; a zone's room
--     level moves toward 1 in its room and 0 outside it by Interval / Fade a check, so a crossing fades over Fade
--     seconds.
-- ECLIPSE's zone (the one with a Filter, its low-pass AudioFilter) plays at InsideVolume in its room, its cut-off
-- InsideFrequency; outside it, at OpenVolume through an open door into the listener's room, falling evenly to nothing
-- OpenReach studs from the door's opening, its cut-off OpenFrequency, and with no door open, not at all. The doors
-- are the ObjectValues Door_<name>, each holding the door's leaf (DoorSwing publishes its Open attribute, and a leaf not
-- yet streamed in reads as shut), the zone of the room it opens onto (Room) and its opening's centre (At).
-- Each value is reached by a linear tween over Interval, so the levels change smoothly between checks.
-- The listener is the character's head, where SoundService.DefaultListenerLocation Character puts it (DECISIONS 5d-1;
-- a client script can't read that property), else the camera while there's no character.
-- Every name it reads comes from BuildNames.MusicRooms and BuildNames.Doors (ReplicatedStorage.DalbitShared.BuildNames).
-- FloorLow, FloorHigh and the rooms are on the Building's frame (the Build's last step carries them), so they compare
-- with the listener's world position as they are.
-- Nothing it sets replicates. Values come from Kit.Sound as attributes. Template (RunContext Client, disabled):
-- Systems.Sound clones it into the building's Sound folder.
-- Mirror of studio/build/Build/MusicRooms.client.luau in the project folder.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- the names this script needs before it has the names: the clients' shared folder (PlaceNames.Shared) and the build's
-- names module in it, and the sound system's client folder (SoundNames.Module.Folder) and its room test in it
local SHARED = "DalbitShared"
local BUILD_NAMES = "BuildNames"
local SOUND = "DalbitSound"
local ROOM_TWEEN = "RoomTween"
local ROOM_AT = "RoomAt"
-- Roblox's names for a character's head and root part
local HEAD = "Head"
local ROOT_PART = "HumanoidRootPart"
type BuildNames = typeof(require(ReplicatedStorage.DalbitShared.BuildNames))
local BuildNames = require(ReplicatedStorage:WaitForChild(SHARED):WaitForChild(BUILD_NAMES)) :: BuildNames
type RoomAt = typeof(require(ReplicatedStorage.DalbitSound.RoomAt))
local RoomAt = require(ReplicatedStorage:WaitForChild(SOUND):WaitForChild(ROOM_AT)) :: RoomAt
type RoomTween = typeof(require(ReplicatedStorage.DalbitSound.RoomTween))
local RoomTween = require(ReplicatedStorage:WaitForChild(SOUND):WaitForChild(ROOM_TWEEN)) :: RoomTween
local N = BuildNames.MusicRooms
local FLOORS = N.Floors

local interval, fade = script:GetAttribute(N.Interval) :: number, script:GetAttribute(N.Fade) :: number
local low, high = script:GetAttribute(N.FloorLow) :: number, script:GetAttribute(N.FloorHigh) :: number
local reach = script:GetAttribute(N.OpenReach) :: number
local step = TweenInfo.new(interval, Enum.EasingStyle.Linear)

local function startsWith(name: string, prefix: string): boolean
	return string.sub(name, 1, #prefix) == prefix
end

-- the rest of `name` after `prefix`, or nil when it doesn't start with it or nothing follows it
local function after(name: string, prefix: string): string?
	if #name > #prefix and startsWith(name, prefix) then
		return string.sub(name, #prefix + 1)
	end
	return nil
end

local function playing(tween: Tween): boolean
	return tween.PlaybackState == Enum.PlaybackState.Playing
end

local function cancel(tween: Tween)
	tween:Cancel()
end

local function volume(fader: AudioFader): number
	return fader.Volume
end

local function frequency(filter: AudioFilter): number
	return filter.Frequency
end

local function fadeVolume(fader: AudioFader, goal: number): Tween
	local tween = TweenService:Create(fader, step, { Volume = goal })
	tween:Play()
	return tween
end

local function fadeFrequency(filter: AudioFilter, goal: number): Tween
	local tween = TweenService:Create(filter, step, { Frequency = goal })
	tween:Play()
	return tween
end

-- a room as RoomAt.rooms reads it (RoomAt's Box: the type does not cross a require by WaitForChild)
type Room = { cframe: CFrame, size: Vector3 }
-- the music zones: per Zone_<zone>, its name, reference, floor, whether it is its floor's rest, rooms and room level
type Zone = {
	name: string,
	ref: ObjectValue,
	floor: string,
	rest: boolean,
	rooms: { Room },
	club: ObjectValue?,
	level: number?,
	setVolume: (AudioFader?, number) -> (),
	setFrequency: (AudioFilter?, number) -> (),
}
local zones: { Zone } = {}
for _, ref in script:GetChildren() do
	local name = if ref:IsA("ObjectValue") then after(ref.Name, N.ZonePrefix) else nil
	if name ~= nil and ref:IsA("ObjectValue") then
		local rooms = RoomAt.rooms(function(attr: string): unknown
			return ref:GetAttribute(attr)
		end, N.RoomPrefix, N.RoomSizePrefix)
		local filter = ref:FindFirstChild(N.Filter)
		table.insert(zones, {
			name = name,
			ref = ref,
			floor = ref:GetAttribute(N.Floor) :: string,
			rest = ref:GetAttribute(N.Rest) == true,
			rooms = rooms,
			club = if filter ~= nil and filter:IsA("ObjectValue") then filter else nil,
			level = nil,
			setVolume = RoomTween.new(volume, fadeVolume, playing, cancel),
			setFrequency = RoomTween.new(frequency, fadeFrequency, playing, cancel),
		})
	end
end

-- the zone whose room on `floor` holds p
local function roomOn(p: Vector3, floor: string): string?
	local rest = nil
	for _, z in zones do
		if z.floor == floor then
			if z.rest then
				rest = z.name
			end
			if RoomAt.inside(z.rooms, p) then
				return z.name
			end
		end
	end
	return rest
end

-- the club's spill at p in the room `room`: 1 at an open door's opening into that room, falling to 0 at reach
local function spill(p: Vector3, room: string?): number
	local best = 0
	for _, ref in script:GetChildren() do
		local door = if ref:IsA("ObjectValue") and startsWith(ref.Name, N.DoorPrefix) then ref.Value else nil
		local at = ref:GetAttribute(N.At)
		if
			door ~= nil
			and typeof(at) == "Vector3"
			and door:GetAttribute(BuildNames.Doors.Attr.Open)
			and ref:GetAttribute(N.DoorRoom) == room
		then
			best = math.max(best, 1 - (p - at).Magnitude / reach)
		end
	end
	return best
end

local function listener(): Vector3?
	local character = Players.LocalPlayer.Character
	local head = if character ~= nil
		then (character:FindFirstChild(HEAD) or character:FindFirstChild(ROOT_PART))
		else nil
	if head ~= nil and head:IsA("BasePart") then
		return head.Position
	end
	local camera = workspace.CurrentCamera
	return if camera ~= nil then camera.CFrame.Position else nil
end

while true do
	local p = listener()
	if p ~= nil then
		local main = math.clamp((p.Y - low) / (high - low), 0, 1)
		local weights: { [string]: number } = { [FLOORS.Main] = main, [FLOORS.Lower] = 1 - main }
		local here = { [FLOORS.Main] = roomOn(p, FLOORS.Main), [FLOORS.Lower] = roomOn(p, FLOORS.Lower) }
		for _, z in zones do
			local target = if here[z.floor] == z.name then 1 else 0
			local was = z.level
			local level: number = if was ~= nil
				then was + math.clamp(target - was, -interval / fade, interval / fade)
				else target
			z.level = level
			local gain: number = level
			local club = z.club
			if club ~= nil then
				gain = level * (script:GetAttribute(N.InsideVolume) :: number)
					+ (1 - level) * (script:GetAttribute(N.OpenVolume) :: number) * spill(p, here[FLOORS.Lower])
				local key = if target == 1 then N.InsideFrequency else N.OpenFrequency
				z.setFrequency(club.Value :: AudioFilter?, script:GetAttribute(key) :: number)
			end
			local weight: number = weights[z.floor]
			z.setVolume(z.ref.Value :: AudioFader?, weight * gain)
		end
	end
	task.wait(interval)
end
