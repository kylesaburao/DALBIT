--!strict
-- The street's sound on each client (phase 5o, docs/detail-notes/5o-atmos/design.md; the crossings' chime, brief 34
-- item 3): a Script with RunContext Client, cloned into the district's Traffic model by DistrictSound.build beside
-- CarMotion and the copies of CarModel and DistrictPlan, with Kit's values as its attributes (DistrictSound sets them
-- at Edit time). The chime's values are ReplicatedStorage.DalbitSound.StreetSoundConfig's, its names
-- StreetSoundNames', its timing StreetSoundRules'.
-- Cars: one looping player per hum (HumAsset<i>, HumVolume<i>), made here, and an emitter on every car's body (its
-- PrimaryPart, which CarMotion moves) rolling off by HumMode between HumNear and HumFar, fed by the hums in turn by
-- the car's place in CARS; the roll-off is the pass-by. DistrictSound asserts HumFar is inside TRAFFIC.car_range, so
-- a car parked beyond CarMotion's reach is never heard.
-- Crossings: every carrier tagged CrossingTag (DistrictSound; per signalled node, its Node and its walk Phase) is
-- found as it streams in. Per node, a chime player is made here (StreetSoundConfig.Crossing.chime) and wired to the
-- node's carriers' emitters beside its beep. StreetSoundRules.crossingCue gives the node's beat: as its walk phase
-- turns green the chime plays, then the beep every CrossingSteady seconds through the green, and while it flashes
-- (amber) the beep once at each change of the walk lamp, as CarMotion flashes it (TRAFFIC.flash_hz). The beats come
-- from workspace:GetServerTimeNow() and the phase schedule (CarModel.signals, DistrictPlan.SIGNALS), so every client
-- sounds together. A carrier without its beep, a known Node or a known Phase is skipped, and one without an emitter
-- gets no chime, each warned once. Nothing here replicates; destroying the script disconnects it.
-- Mirror of studio/context/StreetSound.client.luau in the project folder.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage") -- the context modules' static types only; never read here

-- the one place this script spells them: the street sound's folder and its names table, which names the rest
local SOUND_FOLDER = "DalbitSound"
local NAMES_MODULE = "StreetSoundNames"

type StreetSoundNamesT = typeof(require(ReplicatedStorage.DalbitSound.StreetSoundNames))
type StreetSoundConfigT = typeof(require(ReplicatedStorage.DalbitSound.StreetSoundConfig))
type StreetSoundRulesT = typeof(require(ReplicatedStorage.DalbitSound.StreetSoundRules))
type DistrictPlanT = typeof(require(ServerStorage.DalbitContext.DistrictPlan))
type CarModelT = typeof(require(ServerStorage.DalbitContext.CarModel))

local sound = ReplicatedStorage:WaitForChild(SOUND_FOLDER)
local N = require(sound:WaitForChild(NAMES_MODULE)) :: StreetSoundNamesT
local Config = require(sound:WaitForChild(N.Module.Config)) :: StreetSoundConfigT
local Rules = require(sound:WaitForChild(N.Module.Rules)) :: StreetSoundRulesT

local model = script.Parent :: Instance
local DP = require(model:WaitForChild(N.Module.DistrictPlan)) :: DistrictPlanT
local CarModel = require(model:WaitForChild(N.Module.CarModel)) :: CarModelT
local TR = DP.TRAFFIC
local SIG = CarModel.signals(DP)
local STEADY: number = script:GetAttribute(N.Attr.CrossingSteady)

-- every connection this script makes, disconnected when it is destroyed
local connections: { RBXScriptConnection } = {}
local warned: { [string]: boolean } = {}

local function warnOnce(key: string, message: string)
	if warned[key] == nil then
		warned[key] = true
		warn("StreetSound: " .. message)
	end
end

-- ---------------------------------------------------------------- the cars' hum
local function makeHums(): { AudioPlayer }
	local hums: { AudioPlayer } = {}
	while script:GetAttribute(N.Prefix.HumAsset .. #hums + 1) ~= nil do
		local i = #hums + 1
		local player = Instance.new("AudioPlayer")
		player.Name = N.Prefix.Hum .. i
		player.Asset = script:GetAttribute(N.Prefix.HumAsset .. i)
		player.Volume = script:GetAttribute(N.Prefix.HumVolume .. i)
		player.Looping = true
		player.Parent = script
		table.insert(hums, player)
	end
	return hums
end

-- an emitter on every car's body, wired from the hums in turn
local function wireHums(hums: { AudioPlayer })
	local indices = CarModel.slots(DP.CARS)
	local mode = Enum.DistanceAttenuationMode:FromName(script:GetAttribute(N.Attr.HumMode))
	if mode == nil then
		warnOnce(N.Attr.HumMode, "no roll-off named by " .. N.Attr.HumMode .. ", so the cars are silent")
		return
	end
	local bounds = NumberRange.new(script:GetAttribute(N.Attr.HumNear), script:GetAttribute(N.Attr.HumFar))
	for _, d in model:GetDescendants() do
		if d:IsA(N.Class.Model) then
			local car = d :: Model
			local loop = car:GetAttribute(N.Attr.Loop)
			local slot = car:GetAttribute(N.Attr.Slot)
			local i = if type(loop) == "string" and type(slot) == "number"
				then CarModel.lookup(indices, loop, slot)
				else nil
			local body = car.PrimaryPart
			if i ~= nil and body ~= nil then
				local e = Instance.new("AudioEmitter")
				e.Name = N.Inst.HumEmitter
				e.DistanceAttenuationMode = mode
				e.DistanceAttenuationBounds = bounds
				e.Parent = body
				local wire: Wire? = nil
				local source = hums[(i - 1) % #hums + 1]
				local function sync()
					if car:GetAttribute(N.Attr.InRange) == true then
						if wire == nil then
							local w = Instance.new("Wire")
							w.SourceInstance = source
							w.TargetInstance = e
							w.Parent = e
							wire = w
						end
					elseif wire ~= nil then
						wire:Destroy()
						wire = nil
					end
				end
				table.insert(connections, car:GetAttributeChangedSignal(N.Attr.InRange):Connect(sync))
				sync()
			end
		end
	end
end

local hums = makeHums()
if #hums > 0 then
	wireHums(hums)
	for _, player in hums do
		player:Play()
	end
end

-- ---------------------------------------------------------------- the crossings
-- a walk phase's window (CarModel.signals): its start in the cycle, the ends of its green and its amber from it
type Window = { start: number, green: number, amber: number }
-- a node, by its beep player: its offset and walk window, its carriers, the chime's wire to each carrier's emitter
-- (none for a carrier without one), the beat it is on and its chime
type Node = {
	off: number,
	ph: Window,
	carriers: { [Instance]: boolean },
	wires: { [Instance]: Wire? },
	beat: number?,
	chime: AudioPlayer,
}
local nodes: { [AudioPlayer]: Node } = {}

local CHIME = Config.Crossing.chime
local CHIME_ASSET = N.AssetUri .. Config.Assets[CHIME.key].id

local function newChime(): AudioPlayer
	local p = Instance.new("AudioPlayer")
	p.Name = N.Inst.Chime
	p.Asset = CHIME_ASSET
	p.Volume = CHIME.volume
	p.Looping = false
	p.Parent = script
	return p
end

-- the chime's wire to carrier c's emitter, or nil (warned) when it has none
local function chimeWire(chime: AudioPlayer, c: Instance): Wire?
	local emitter = c:FindFirstChildOfClass(N.Class.AudioEmitter)
	if emitter == nil then
		warnOnce(c:GetFullName(), "crossing " .. c:GetFullName() .. " has no emitter, so it gets no chime")
		return nil
	end
	local w = Instance.new("Wire")
	w.SourceInstance = chime
	w.TargetInstance = emitter
	w.Parent = chime
	return w
end

local function addCarrier(c: Instance)
	local parent = c.Parent
	local player = if parent ~= nil then parent:FindFirstChildOfClass(N.Class.AudioPlayer) :: AudioPlayer? else nil
	local off = SIG.offsets[c:GetAttribute(N.Attr.Node)]
	local ph = SIG.phases[c:GetAttribute(N.Attr.Phase)]
	if player == nil or off == nil or ph == nil then
		warnOnce(c:GetFullName(), "crossing " .. c:GetFullName() .. " lacks its player, a known Node or a known Phase")
		return
	end
	local n = nodes[player]
	if n == nil then
		n = { off = off, ph = ph, carriers = {}, wires = {}, beat = nil, chime = newChime() }
		nodes[player] = n
	end
	if n.carriers[c] == nil then
		n.carriers[c] = true
		n.wires[c] = chimeWire(n.chime, c)
	end
end

local function removeCarrier(c: Instance)
	for player, n in nodes do
		local w = n.wires[c]
		if w ~= nil then
			w:Destroy()
			n.wires[c] = nil
		end
		n.carriers[c] = nil
		if next(n.carriers) == nil then
			n.chime:Destroy()
			nodes[player] = nil
		end
	end
end

local function restart(p: AudioPlayer)
	p.TimePosition = 0
	p:Play()
end

-- each node's beat now; on a new one, its cue: the chime as the walk starts, else the beep
local function step()
	local now = workspace:GetServerTimeNow()
	for player, n in nodes do
		local rel = Rules.walkRel(now, n.off, SIG.cycle, n.ph.start)
		local beat, cue = Rules.crossingCue(rel, n.ph.green, n.ph.amber, STEADY, TR.flash_hz)
		if beat ~= n.beat then
			n.beat = beat
			if cue == N.Cue.Chime then
				restart(n.chime)
			elseif cue ~= nil then
				restart(player)
			end
		end
	end
end

local tag = script:GetAttribute(N.Attr.CrossingTag)
for _, c in CollectionService:GetTagged(tag) do
	addCarrier(c)
end
table.insert(connections, CollectionService:GetInstanceAddedSignal(tag):Connect(addCarrier))
table.insert(connections, CollectionService:GetInstanceRemovedSignal(tag):Connect(removeCarrier))
table.insert(connections, RunService.Heartbeat:Connect(step))
table.insert(
	connections,
	script.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
	end)
)
