-- The music each player hears (README section 14, Kit.Sound.Rooms, DECISIONS 5d-33 and 5d-35): one music zone at each
-- spot, decided on each client, every Interval seconds, by where the listener is. It sets every music zone's fader
-- (each ObjectValue Zone_<zone>) to the floor's weight times the room's:
--   the floor: the listener's height from FloorLow (the lower ceiling) to FloorHigh (the main floor's level) gives a
--     weight from 0 to 1, the main floor's zones (Floor "Main") taking it and the lower floor's (Floor "Lower") the
--     rest, so nothing of one floor's music is heard on the other and the stair's upper flight crosses between them;
--   the room: on each floor the listener is in the room of the first zone whose rooms (its Rect attributes Room<i>,
--     world X and Z) hold it, else in the floor's Rest zone's; a zone's room level moves toward 1 in its room and 0
--     outside it by Interval / Fade a check, so a crossing fades over Fade seconds.
-- ECLIPSE's zone (the one with a Filter, its low-pass AudioFilter) plays at InsideVolume in its room, its cut-off
-- InsideFrequency; outside it, at OpenVolume through an open door into the listener's room, falling evenly to nothing
-- OpenReach studs from the door's opening, its cut-off OpenFrequency, and with no door open, not at all. The doors
-- are the ObjectValues Door_<name>, each holding the door's leaf (DoorSwing publishes its Open attribute, and a leaf not
-- yet streamed in reads as shut), the zone of the room it opens onto (Room) and its opening's centre (At).
-- Each value is reached by a linear tween over Interval, so the levels change smoothly between checks.
-- The listener is the character's head, where SoundService.DefaultListenerLocation Character puts it (DECISIONS 5d-1;
-- a client script can't read that property), else the camera while there's no character.
-- Nothing it sets replicates. Values come from Kit.Sound as attributes. Template (RunContext Client, disabled):
-- Systems.Sound clones it into the building's Sound folder.
-- Mirror of studio/build/Build/MusicRooms.client.luau in the project folder.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local interval, fade = script:GetAttribute("Interval"), script:GetAttribute("Fade")
local low, high = script:GetAttribute("FloorLow"), script:GetAttribute("FloorHigh")
local reach = script:GetAttribute("OpenReach")
local step = TweenInfo.new(interval, Enum.EasingStyle.Linear)

-- the music zones: per Zone_<zone>, its name, reference, floor, whether it is its floor's rest, rooms and room level
local zones = {}
for _, ref in script:GetChildren() do
	local name = ref:IsA("ObjectValue") and ref.Name:match("^Zone_(.+)$")
	if name then
		local rooms = {}
		while ref:GetAttribute("Room" .. #rooms + 1) do
			table.insert(rooms, ref:GetAttribute("Room" .. #rooms + 1))
		end
		table.insert(zones, {
			name = name, ref = ref, floor = ref:GetAttribute("Floor"), rest = ref:GetAttribute("Rest"), rooms = rooms,
			club = ref:FindFirstChild("Filter"), level = nil,
		})
	end
end

local function within(p, r)
	return p.X >= r.Min.X and p.X <= r.Max.X and p.Z >= r.Min.Y and p.Z <= r.Max.Y
end

-- the zone whose room on `floor` holds p
local function roomOn(p, floor)
	local rest = nil
	for _, z in zones do
		if z.floor == floor then
			if z.rest then
				rest = z.name
			end
			for _, r in z.rooms do
				if within(p, r) then
					return z.name
				end
			end
		end
	end
	return rest
end

-- the club's spill at p in the room `room`: 1 at an open door's opening into that room, falling to 0 at reach
local function spill(p, room)
	local best = 0
	for _, ref in script:GetChildren() do
		local door = ref:IsA("ObjectValue") and ref.Name:match("^Door_") and ref.Value
		local at = ref:GetAttribute("At")
		if door and at and door:GetAttribute("Open") and ref:GetAttribute("Room") == room then
			best = math.max(best, 1 - (p - at).Magnitude / reach)
		end
	end
	return best
end

local function listener()
	local character = Players.LocalPlayer.Character
	local head = character and (character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart"))
	if head then
		return head.Position
	end
	local camera = workspace.CurrentCamera
	return camera and camera.CFrame.Position
end

local function ease(instance, goal)
	if instance then
		TweenService:Create(instance, step, goal):Play()
	end
end

while true do
	local p = listener()
	if p then
		local main = math.clamp((p.Y - low) / (high - low), 0, 1)
		local weights = { Main = main, Lower = 1 - main }
		local here = { Main = roomOn(p, "Main"), Lower = roomOn(p, "Lower") }
		for _, z in zones do
			local target = if here[z.floor] == z.name then 1 else 0
			z.level = if z.level then z.level + math.clamp(target - z.level, -interval / fade, interval / fade) else target
			local volume = z.level
			if z.club then
				volume = z.level * script:GetAttribute("InsideVolume")
					+ (1 - z.level) * script:GetAttribute("OpenVolume") * spill(p, here.Lower)
				local state = if target == 1 then "Inside" else "Open"
				ease(z.club.Value, { Frequency = script:GetAttribute(state .. "Frequency") })
			end
			ease(z.ref.Value, { Volume = weights[z.floor] * volume })
		end
	end
	task.wait(interval)
end
