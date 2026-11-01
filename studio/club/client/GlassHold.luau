--!strict
-- A drink in hand while dancing in ECLIPSE (phase 6b2, decision 22; brief 23 item 5; Kit.Bars.GlassHold): over a dance
-- move, while the dancer holds a glass (HeldKind Kit.Bars.HeldKind), the uploaded GlassHold arm override plays looped at
-- a priority above the dance's (the dance plays at Action), so the arm holds the glass up while the rest dances on. The
-- players' dances (DanceHud) and the club's NPC dancers (ClubLife) each keep a holder per body. A sip's interrupt is not
-- here. Pure Luau on what it is given, so the offline tests drive it (studio/club/tests/glasshold.luau).
--
--   GlassHold.wants(dancing, inClub, heldKind, glassKind) -> boolean   the arm holds a glass now
--   GlassHold.new(load) -> holder        load() -> AnimationTrack? (the override, looped at its priority), called the
--                                        first time it is wanted and again after a reset
--   holder.sync(want, fade?)             plays the track (once loaded) or stops it, each only when it changes
--   holder.reset()                       stops and drops the track (a new body or Animator loads it again)
-- ModuleScript at ReplicatedStorage.DalbitClub.GlassHold. Mirror of studio/club/client/GlassHold.luau in the project
-- folder.
local GlassHold = {}

export type Holder = {
	track: AnimationTrack?, -- the override once loaded
	on: boolean,
	sync: (want: boolean, fade: number?) -> (),
	reset: () -> (),
}

-- heldKind is the body's held-kind attribute as read, of any kind: only compared with glassKind
function GlassHold.wants(dancing: boolean, inClub: boolean, heldKind: unknown, glassKind: string): boolean
	return dancing and inClub and heldKind == glassKind
end

function GlassHold.new(load: () -> AnimationTrack?): Holder
	local holder = {} :: Holder
	holder.track, holder.on = nil, false

	function holder.sync(want: boolean, fade: number?)
		if want and not holder.on then
			if holder.track == nil then
				holder.track = load()
			end
			if holder.track ~= nil then
				holder.track:Play(fade)
				holder.on = true
			end
		elseif not want and holder.on then
			holder.on = false
			if holder.track ~= nil then
				holder.track:Stop(fade)
			end
		end
	end

	function holder.reset()
		if holder.track ~= nil then
			holder.track:Stop()
			holder.track:Destroy()
		end
		holder.track, holder.on = nil, false
	end

	return holder
end

return GlassHold
