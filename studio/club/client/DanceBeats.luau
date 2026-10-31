-- PLACEHOLDER: studio/anim/build_anims.py generates this file from its ANIMATIONS and BEATS and overwrites it; edit
-- the generator, not this copy. Until it lands, this holds the animations build_anims.py already builds, at their
-- authored loop lengths, so DanceTempo works offline and in the place.
-- Each animation's loop as authored: period (seconds of one loop), beats (the beats in one loop) and phase (the
-- seconds into the loop where beat 0, the hit, falls). Its base tempo is 60 * beats / period BPM.
-- ModuleScript at ReplicatedStorage.DalbitClub.DanceBeats. Mirror of studio/club/client/DanceBeats.luau in the project
-- folder.
return {
	Bounce = { period = 1.0, beats = 2, phase = 0.25 },
	TwoStep = { period = 2.0, beats = 4, phase = 0 },
	ArmSway = { period = 2.0, beats = 4, phase = 0 },
	FistPump = { period = 1.0, beats = 2, phase = 0.25 },
	Shuffle = { period = 1.0, beats = 2, phase = 0.25 },
	Jump = { period = 1.0, beats = 2, phase = 0.2 },
	Spin = { period = 2.0, beats = 4, phase = 0 },
	HandsUpWave = { period = 2.0, beats = 4, phase = 0 },
	DjDecks = { period = 1.0, beats = 2, phase = 0.25 },
	DjHeadphone = { period = 2.0, beats = 4, phase = 0.25 },
	DjHandsUp = { period = 2.0, beats = 4, phase = 0 },
	DjPoint = { period = 1.5, beats = 3, phase = 0 },
	DjWave = { period = 2.0, beats = 4, phase = 0 },
}
