--!strict
-- MusicBinding: one lifetime per replicated audio configuration, shared by MusicSync and MixEngine.
-- slot(attach) returns a setter. Repeating an identity keeps its resources, replacing it or
-- passing nil invalidates its callbacks before releasing them. attach returns that cleanup.
-- venue(attach) follows one venue's configuration while bound or handed, including the lead.
-- watchSync(attach) follows SoundSync under ReplicatedStorage and returns the watch's cleanup.
-- Tested by studio/sound/tests/transport.luau and DalbitMix/tests/mix_bind.luau.
local N = require("./SoundNames")
local Transport = require("./Transport")
local MusicBinding = {}

type Cleanup = () -> ()
type Attach<T> = (T, () -> boolean) -> Cleanup

function MusicBinding.slot<T>(attach: Attach<T>): (T?) -> ()
	local current: T? = nil
	local release: Cleanup? = nil
	local generation = 0
	return function(nextConfig: T?)
		if nextConfig == current then
			return
		end
		generation += 1
		local mine = generation
		local old = release
		current, release = nextConfig, nil
		if old ~= nil then
			old()
		end
		if nextConfig ~= nil and generation == mine then
			local clean = attach(nextConfig, function()
				return generation == mine
			end)
			if generation == mine then
				release = clean
			else
				clean()
			end
		end
	end
end

function MusicBinding.venue<T>(attach: Attach<T>): (T?, boolean, unknown) -> ()
	local set = MusicBinding.slot(attach)
	return function(config: T?, control: boolean, handAt: unknown)
		set(if control or Transport.handAt(handAt) ~= nil then config else nil)
	end
end

function MusicBinding.watchSync(attach: Attach<Instance>): Cleanup
	local storage = game:GetService("ReplicatedStorage")
	local set = MusicBinding.slot(attach)
	local function update(child: Instance)
		if child.Name == N.Inst.SoundSync then
			set(storage:FindFirstChild(N.Inst.SoundSync))
		end
	end
	local added = storage.ChildAdded:Connect(update)
	local removed = storage.ChildRemoved:Connect(update)
	set(storage:FindFirstChild(N.Inst.SoundSync))
	return function()
		added:Disconnect()
		removed:Disconnect()
		set(nil)
	end
end

return table.freeze(MusicBinding)
