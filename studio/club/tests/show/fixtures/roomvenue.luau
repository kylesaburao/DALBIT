--!strict
-- A synthetic venue's room values (VenueTrack.RoomVenue) for the venue session's tests: the catalogue's room rows
-- (fixtures/roomspecs.luau) and the tests' own small family params, so the expectations don't move when a venue is
-- tuned. wide gives a second rig (more projectors, other domains, one atmosphere zone). Not a suite: required by
-- studio/club/tests/show/venue_show.luau.
local RoomNames = require("../../../client/Show/RoomNames")
local RoomShow = require("../../../client/Show/RoomShow")
local RoomTypes = require("../../../client/Show/RoomTypes")
local VenueTrack = require("../../../client/VenueTrack")
local rows = require("./roomspecs")

type LaserLook = RoomTypes.LaserLook
type EventSequence = RoomNames.EventSequence

local Family = RoomNames.RoomFamily
local EventFamily = RoomNames.EventFamily
local DOMAIN = RoomNames.DomainTopology

local ALL_LOOKS: { LaserLook } = {}
for _, look in (RoomNames.LaserLook :: unknown) :: { [string]: LaserLook } do
	table.insert(ALL_LOOKS, look)
end

local function laserParams(): RoomTypes.LaserParams
	local widths: { [LaserLook]: number } = {}
	for _, look: LaserLook in ALL_LOOKS do
		widths[look] = 1
	end
	return {
		fadeBeats = 2,
		floor = 0.2,
		peak = 0.9,
		spreadShare = 0.5,
		curtainSpread = 0.1,
		scanAmplitude = 0.3,
		driftAmplitude = 0.1,
		baseTilt = 0.2,
		tiltAmplitude = 0.3,
		fanClosing = 0.5,
		latticeCrossing = 0.3,
		tunnelRadius = 0.3,
		tunnelCenterY = 0.5,
		gateStepBeats = 1,
		gateWidthBeats = 0.5,
		stabAttackBeats = 0.25,
		stabDecayBeats = 1,
		heartbeatSpacingBeats = 0.5,
		chaseGroupSize = 2,
		stackEdge = 0.25,
		bloomStartShare = 0.1,
		bloomEndShare = 0.6,
		calmShare = 0.5,
		onsetPriority = 3,
		widths = widths,
	}
end

local function archParams(): RoomTypes.ArchParams
	return {
		floor = 0.05,
		accentShare = 0.7,
		fadeBeats = 2,
		calmShare = 0.5,
		strobe = true,
		strobeBeats = 0.25,
		lobeWidth = 0.08,
		cometTrail = 0.1,
		driftWidth = 0.2,
		driftContrast = 0.4,
		auroraLobes = 3,
		auroraWidth = 0.15,
		auroraSpread = 0.5,
		clockworkSteps = 8,
		clockworkGlide = 0.25,
		clockworkStrobe = true,
		alternateEvery = 1,
		alternateWidth = 0.5,
		alternateFlashes = true,
		gapShare = 0.3,
		gapEvery = 8,
		barfillEdge = 0.1,
		eclipseWidth = 0.05,
		eclipseDrift = 0.1,
		rippleSpeed = 1,
		rippleWidth = 0.1,
		impactPeriods = 1,
		impactDelay = 0.5,
		impactDecay = 0.5,
		sparkleDensity = 0.3,
		emberEvery = 4,
		emberStagger = 0.5,
		emberAttack = 0.1,
		emberDecay = 1,
		lockPhase = nil,
		holdAnchor = 8,
		holdBeats = 4,
		washAccentEnergy = 0.7,
	}
end

local function shape(target: number, drift: number): RoomTypes.PresetShape
	return { target = target, drift = drift, lift = 0.5, mistShare = 0.25 }
end

local function atmosphereParams(seedKey: string): RoomTypes.AtmosphereParams
	local Preset = RoomNames.AtmospherePreset
	return {
		presets = {
			[Preset.Clear] = shape(0.2, 0.01),
			[Preset.Veil] = shape(1, 0.02),
			[Preset.Velvet] = shape(0.8, 0.005),
			[Preset.Pressure] = shape(1.2, 0.03),
			[Preset.PulseClouds] = shape(0.9, 0.04),
			[Preset.Residual] = shape(0.5, 0.01),
			[Preset.ImpactPlume] = shape(1.1, 0.05),
			[Preset.FadeOut] = shape(0.3, 0.01),
		},
		sourceCap = 10,
		initialDensity = 0.4,
		baselineResponseSeconds = 20,
		fadeSteps = 8,
		transitionSeconds = 2,
		noiseInterval = 4,
		noiseDepth = 0.2,
		puffs = {
			enabled = true,
			share = 0.6,
			maxPerSong = 6,
			cooldown = 3,
			maxLate = 0.25,
			duration = 1.5,
			pulseIntensity = 0.5,
			impactIntensity = 1,
			emitterIds = { "n1", "n2" },
			seedKey = seedKey,
		},
	}
end

local function familyParams(flash: boolean, priority: number): RoomTypes.EventFamilyParams
	local sequences: { EventSequence } = { RoomNames.EventSequence.LeftRight, RoomNames.EventSequence.AllAtOnce }
	return {
		cooldown = 4,
		cap = 8,
		sequences = sequences,
		stagger = 0.1,
		duration = 1.5,
		minIntensity = 0.5,
		maxLate = 0.25,
		flash = flash,
		priority = priority,
	}
end

local RANK: RoomTypes.FlashRank = {
	[Family.Heads] = 4,
	[Family.Architecture] = 3,
	[Family.Lasers] = 2,
	[Family.Events] = 1,
	[Family.Atmosphere] = 0,
}

local MAX_RATE = 3
local WINDOW = 1
local CLUSTER = 1 / 16

return function(wide: boolean): VenueTrack.RoomVenue
	local projectors: { RoomTypes.Projector } = {
		{ id = "left", rayCount = 6, coordinate = 0.2, side = -1 },
		{ id = "right", rayCount = 6, coordinate = 0.8, side = 1 },
	}
	local domains: { RoomTypes.ArchDomain } = {
		{ id = "halo", topology = DOMAIN.Ring, sampleCount = 24, origin = 0, direction = 1, radius = 0.5 },
		{ id = "wall", topology = DOMAIN.Path, sampleCount = 10, origin = 0, direction = 1, radius = 1 },
	}
	local zones: { RoomTypes.AtmosphereZone } =
		{ { id = "floor", weight = 1, bias = 0 }, { id = "bar", weight = 0.5, bias = 0.1 } }
	if wide then
		table.insert(projectors, { id = "centre", rayCount = 9, coordinate = 0.5, side = 1 })
		domains =
			{ { id = "corona", topology = DOMAIN.Ring, sampleCount = 40, origin = 0.25, direction = -1, radius = 0.9 } }
		zones = { { id = "floor", weight = 1, bias = 0 } }
	end
	return {
		rows = rows,
		semantic = {
			energyStep = 0.25,
			maxLate = 0.5,
			accent = {
				base = RoomNames.Accent.AccentA,
				drop = RoomNames.Accent.AccentB,
				dropMinBeats = 16,
				peakAllBeats = 4,
			},
		},
		lasers = { projectors = projectors, params = laserParams() },
		arch = { domains = domains, params = archParams() },
		events = {
			emitters = {
				[EventFamily.Jets] = { "jet1", "jet2", "jet3", "jet4" },
				[EventFamily.Confetti] = { "box" },
				[EventFamily.Sparks] = { "sparkL", "sparkR" },
			},
			params = {
				[EventFamily.Jets] = familyParams(true, 1),
				[EventFamily.Confetti] = familyParams(false, 0),
				[EventFamily.Sparks] = familyParams(false, 0),
			},
		},
		flash = { maxRate = MAX_RATE, window = WINDOW, clusterWindow = CLUSTER, rank = RANK },
		flashTolerance = CLUSTER / 2,
		beatsPerBar = 4,
		atmosphere = function(trackKey: string, clock: RoomTypes.BeatClock): RoomShow.AtmosphereConfig
			return { zones = zones, params = atmosphereParams(trackKey), puffBeats = clock.phrases }
		end,
	}
end
