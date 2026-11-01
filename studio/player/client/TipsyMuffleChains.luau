--!strict
-- Where Tipsy's muffle goes in the audio graph (brief 37 answers 105 to 115): pure Luau over an injected instance API,
-- so ReplicatedStorage.DalbitPlayer.TipsyMuffle runs it on the client's instances and the offline tests
-- (studio/player/tests/tipsy_muffle_chains.luau) on a mock tree.
-- Everything the player hears through the new audio API reaches their ears at an AudioDeviceOutput: the listener's
-- Wire (and through it every emitter, voice chat's on the audio API), and any chain wired straight to an output (the
-- thunder). Each output gets one muffle chain in front of it, made the first time a Wire into it is seen; every Wire
-- into the output is re-pointed (its TargetInstance) to the chain's input, so its source, and the Mixer's group fader
-- there, stay as they are, and each sound passes the muffle once. The chain's own instances are the module's: its
-- Wire into the output is passed over, and role tells the Mixer which of its instances is the chain's input (the Mixer
-- treats it as an output) and which are inside it (the Mixer leaves them alone).
-- api (TipsyMuffleChains.Api):
--   isOutput(inst)            inst is an AudioDeviceOutput
--   target(wire)              a Wire's target, or nil (not a Wire, or no target yet)
--   setTarget(wire, inst)
--   build(output)             a new muffle chain for `output`, its instances not yet parented: returns its input and
--                             every instance it made (the input among them)
--   attach(output, made)      parents a chain's instances; called after they are known as the module's, so a Wire
--                             signal that fires while they are parented finds them owned
-- API:
--   new(api) -> Chains
--   chains.wrap(wire) -> RESULT     Wrapped (re-pointed to its output's chain) or Skip (not into an output, already
--                                   in a chain, or the chain's own)
--   chains.role(inst) -> ROLE?      Input (a chain's input), Inner (any other instance of a chain), or nil
-- ModuleScript at ReplicatedStorage.DalbitPlayer.TipsyMuffleChains. Mirror of studio/player/client/TipsyMuffleChains.luau
-- in the project folder.
local TipsyMuffleChains = {}

-- an instance's part in a muffle chain
TipsyMuffleChains.ROLE = table.freeze({
	Input = "input",
	Inner = "inner",
})

-- what wrap did with a Wire
TipsyMuffleChains.RESULT = table.freeze({
	Wrapped = "wrapped",
	Skip = "skip",
})

export type Api<I> = {
	isOutput: (inst: I) -> boolean,
	target: (wire: I) -> I?,
	setTarget: (wire: I, inst: I) -> (),
	build: (output: I) -> (I, { I }),
	attach: (output: I, made: { I }) -> (),
}

export type Chains<I> = {
	wrap: (wire: I) -> string,
	role: (inst: I) -> string?,
}

-- keys that don't keep their instances alive
local WEAK = table.freeze({ __mode = "k" })

function TipsyMuffleChains.new<I>(api: Api<I>): Chains<I>
	local roles = setmetatable({} :: { [I]: string }, WEAK) -- a chain's instance -> its ROLE
	local inputs = setmetatable({} :: { [I]: I }, WEAK) -- an output -> its chain's input

	local function inputOf(output: I): I
		local input = inputs[output]
		if input ~= nil then
			return input
		end
		local made: { I }
		input, made = api.build(output)
		for _, inst in made do
			roles[inst] = TipsyMuffleChains.ROLE.Inner
		end
		roles[input] = TipsyMuffleChains.ROLE.Input
		inputs[output] = input
		api.attach(output, made)
		return input
	end

	local function wrap(wire: I): string
		if roles[wire] ~= nil then
			return TipsyMuffleChains.RESULT.Skip
		end
		local to = api.target(wire)
		if to == nil or roles[to] ~= nil or not api.isOutput(to) then
			return TipsyMuffleChains.RESULT.Skip
		end
		api.setTarget(wire, inputOf(to))
		return TipsyMuffleChains.RESULT.Wrapped
	end

	local function role(inst: I): string?
		return roles[inst]
	end

	return table.freeze({ wrap = wrap, role = role })
end

return table.freeze(TipsyMuffleChains)
