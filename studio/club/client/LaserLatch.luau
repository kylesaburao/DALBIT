--!strict
-- LaserLatch: the renderer's hit-test latch for the laser engine's lasers (brief 51 item 92, brief 55 item 8). The
-- renderer's one cast per beam (BeamCast.cast) draws the beam to its first hit, the rig's steel and the pylons included,
-- and the beam stays lit there. Only a drawn beam that dips under item 69's clearance over the crowd darkens that laser
-- and its mirror partner until the engine's shape changes (Out.epoch), so nothing blinks. A layer (BeamOut.layer) whose
-- every laser that lit it this epoch is dark stays dark until the next shape, with no fallback, and is reported once per
-- epoch. Lasers are the engine's emitter indices.
--   LaserLatch.new() -> Latch            a renderer's record: every laser lit, no epoch yet
--   LaserLatch.begin(latch, source, epoch)
--     the frame's shape: a source (the engine's Out, so a new track's engine starts clear) or an epoch other than the
--     last lights every laser again and clears every layer's lasers and its reported flag
--   LaserLatch.lights(latch, i, layer)   laser i lit layer this epoch (the renderer passes every lit engine beam's layer,
--                                        dark laser or not)
--   LaserLatch.dip(latch, i, partner?)
--     laser i's drawn beam dips under the crowd clearance: darkens i and its mirror partner (nil: none) for the epoch
--   LaserLatch.isDark(latch, i) -> boolean
--   LaserLatch.layerDark(latch, layer) -> boolean
--     true exactly once per epoch, when some laser lit layer this epoch and every one that did is dark: the renderer
--     warns then, naming the layer's shape and the venue
-- Pure: no Roblox API, no Kit. Allocation: new builds the record and the first epoch a layer lights adds its set; every
-- call after allocates nothing. State: each record's own; the module holds none. ModuleScript at
-- ReplicatedStorage.DalbitClub.LaserLatch. Mirror of studio/club/client/LaserLatch.luau.
-- Test: studio/club/tests/stadium_render_latch.luau (through StadiumRig, with a stubbed raycast).

export type Latch = {
	source: unknown,
	epoch: number?,
	-- the dark lasers by emitter index
	dark: { [number]: boolean },
	-- each layer's lasers that lit it this epoch, by emitter index
	litBy: { [number]: { [number]: boolean } },
	-- each layer reported this epoch
	reported: { [number]: boolean },
}

local LaserLatch = {}

function LaserLatch.new(): Latch
	return { source = nil, epoch = nil, dark = {}, litBy = {}, reported = {} }
end

function LaserLatch.begin(latch: Latch, source: unknown, epoch: number)
	if source == latch.source and epoch == latch.epoch then
		return
	end
	latch.source, latch.epoch = source, epoch
	table.clear(latch.dark)
	table.clear(latch.reported)
	for _, set in latch.litBy do
		table.clear(set)
	end
end

function LaserLatch.lights(latch: Latch, i: number, layer: number)
	local set = latch.litBy[layer]
	if set == nil then
		set = {}
		latch.litBy[layer] = set
	end
	set[i] = true
end

function LaserLatch.dip(latch: Latch, i: number, partner: number?)
	latch.dark[i] = true
	if partner ~= nil then
		latch.dark[partner] = true
	end
end

function LaserLatch.isDark(latch: Latch, i: number): boolean
	return latch.dark[i] == true
end

function LaserLatch.layerDark(latch: Latch, layer: number): boolean
	local set = latch.litBy[layer]
	if set == nil or latch.reported[layer] == true or next(set) == nil then
		return false
	end
	for i in set do
		if latch.dark[i] ~= true then
			return false
		end
	end
	latch.reported[layer] = true
	return true
end

return table.freeze(LaserLatch)
