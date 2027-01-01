--!strict
-- Listener-local output policy for Mixer. Its graph keeps owning the
-- unmodified group volumes. Streams and regrouped players use the same
-- final gain as existing chains, without stopping or seeking any source.
local Kit = require("../DalbitShared/Kit")
local TowerSound = require("../DalbitShared/TowerSound")
local Weather = require("../DalbitSound/WeatherSoundNames")
local SkyCar = require("../DalbitSkyCar/SkyCarNames")
local Updraft = require("./UpdraftNames")
type Output = AudioFader | Sound
type Record = { volume: number, connection: RBXScriptConnection }

-- These weather players ride on a character alongside ordinary footsteps.
local WEATHER = table.freeze({
	[Weather.Inst.WetStep] = true,
	[SkyCar.Sound.Wind] = true,
	[Updraft.Instance.UpdraftGust] = true,
} :: { [string]: boolean })
export type Mix = {
	move: (point: Vector3?) -> boolean,
	volume: (fader: AudioFader, gain: number) -> (),
	legacy: (sound: Sound) -> (),
	restore: () -> (),
}

local function new(ordinary: SoundGroup, inCharacter: (Instance) -> boolean): Mix
	local silent = Instance.new("SoundGroup")
	silent.Name = ordinary.Name .. Kit.Residence.Root
	silent.Volume = 0
	silent.Parent = ordinary.Parent
	local outputs: { [Output]: Record } = {}
	local inside = false

	local function external(source: Instance): boolean
		local world = workspace:FindFirstChild(Kit.WorldRoots.Dalbit)
		local home = if world ~= nil then world:FindFirstChild(Kit.Residence.Root) else nil
		if home ~= nil and source:IsDescendantOf(home) then
			return false
		end
		return WEATHER[source.Name] == true or not inCharacter(source)
	end

	local function apply(output: Output, gain: number)
		if output:IsA("AudioFader") then
			local source = output.Parent
			output.Volume = if inside and source ~= nil and external(source) then 0 else gain
		else
			local sound = output :: Sound
			if sound.SoundGroup == nil or sound.SoundGroup == ordinary or sound.SoundGroup == silent then
				local away = inside and sound:IsDescendantOf(workspace) and external(sound)
				sound.SoundGroup = if away then silent else ordinary
			end
		end
	end

	-- Re-evaluate a sound moved between world, character and residence.
	-- Forget streamed nodes immediately, restoring any temporary mute.
	local function track(output: Output, gain: number)
		local record = outputs[output]
		if record ~= nil then
			record.volume = gain
		else
			local connection = output.AncestryChanged:Connect(function()
				local current = outputs[output]
				if current == nil then
					return
				end
				if not output:IsDescendantOf(game) then
					outputs[output] = nil
					current.connection:Disconnect()
					if output:IsA("AudioFader") then
						output.Volume = current.volume
					elseif (output :: Sound).SoundGroup == silent then
						(output :: Sound).SoundGroup = ordinary
					end
				else
					apply(output, current.volume)
				end
			end)
			outputs[output] = { volume = gain, connection = connection }
		end
		apply(output, gain)
	end

	local function set(value: boolean): boolean
		if value == inside then
			return false
		end
		inside = value
		for output, record in outputs do
			apply(output, record.volume)
		end
		return true
	end
	return {
		volume = track,
		legacy = function(sound)
			track(sound, 0)
		end,
		move = function(point)
			-- Hold the last decision across a missing streamed root or respawn.
			return point ~= nil and set(TowerSound.at(point).residence)
		end,
		restore = function()
			set(false)
			for _, record in outputs do
				record.connection:Disconnect()
			end
			table.clear(outputs)
			silent:Destroy()
		end,
	}
end

return table.freeze({ new = new })
