--!strict
-- A venue's primary DJ's drop hands-up (ClubShake plays it on each of that venue's peaks, and ECLIPSE's Drops), locally.
--   DjHandsUp.new(life: Instance, warnOnce: ClubWarn.Warner) -> () -> ()
--       -- a function that plays Anim_DjgHandsUp (authored for the deck spot; while its id is 0, Anim_DjHandsUp; skipped,
--       -- warned once, while that is 0 too) once on the DJ in Workspace.<CrowdFolder> whose DjRole attribute is DjPrimary:
--       -- in ECLIPSE Hina outside the club event, whoever holds the deck in its B2B; in the stadium the headliner while it
--       -- stands at a counter (VenueStage). When DjGear plays that DJ's drop action, the
--       -- hands-up waits for the action's end (the DjGearUntil attribute DjGear sets on the model, a server time), so
--       -- the contact shows first. A DJ with no Animator is skipped, warned once. life is the venue's Configuration, whose
--       -- attributes (Kit.ClubLife.Client, Anim_<Name>) name all of it; every name is ClubClientNames'.
-- State: the tracks each returned function has loaded. The hype DJs' drop move is the server's (ClubLife or VenueStage, on the
-- venue's drop signal).
-- ModuleScript at ReplicatedStorage.DalbitClub.DjHandsUp. Mirror of studio/club/client/DjHandsUp.luau in the project
-- folder.
local N = require("./ClubClientNames")
local ClubWarn = require("./ClubWarn")
local ListenerClock = require("../DalbitMix/ListenerClock")
local C = N.Config

local DjHandsUp = {}

function DjHandsUp.new(life: Instance, warnOnce: ClubWarn.Warner): () -> ()
	-- an attribute of life: any, as attributes are (numbers and strings by name)
	local function a(name: string): any
		return life:GetAttribute(name)
	end

	-- the track loaded once per Animator, over the server's loops on it; weak keys, as nothing stops or restores a track
	-- through it: a dropped entry only loads the track again on the next drop
	local loaded: { [Animator]: { [number]: AnimationTrack } } = {}
	setmetatable(loaded, { __mode = "k" })
	local function trackOf(animator: Animator, id: number): AnimationTrack
		local set = loaded[animator]
		if set == nil then
			set = {}
			loaded[animator] = set
		end
		local known: AnimationTrack? = set[id]
		if known ~= nil then
			return known
		end
		local anim = Instance.new(N.Class.Animation) :: Animation
		anim.AnimationId = N.AssetPrefix .. id
		local track = animator:LoadAnimation(anim)
		track.Looped = false
		track.Priority = Enum.AnimationPriority.Action4
		set[id] = track
		return track
	end

	local function playOn(model: Model, id: number)
		local animator = model:FindFirstChildWhichIsA(N.Class.Animator, true) :: Animator?
		if animator == nil then
			warnOnce("no Animator on the primary DJ: hands-up skipped", model.Name)
			return
		end
		trackOf(animator, id):Play()
	end

	-- the hands-up's id: DjgHandsUp's, else DjHandsUp's while that is 0; nil when neither is uploaded
	local function handsUpId(): number?
		for _, name in { N.Anim.DjgHandsUp, N.Anim.DjHandsUp } do
			local id = a(N.AnimPrefix .. name)
			if type(id) == "number" and id ~= 0 then
				return id
			end
		end
		return nil
	end

	return function()
		local crowd = workspace:FindFirstChild(a(C.CrowdFolder))
		local roleName, primary = a(C.DjRole), a(C.DjPrimary)
		if crowd == nil or roleName == nil then
			return
		end
		for _, m in crowd:GetChildren() do
			if m:IsA(N.Class.Model) and m:GetAttribute(roleName) == primary then
				local id = handsUpId()
				if id == nil then
					warnOnce("no hands-up animation uploaded: skipped")
					return
				end
				local after = m:GetAttribute(a(C.DjGearUntil))
				local delay = if type(after) == "number" then after - ListenerClock.now() else 0
				if delay > 0 then
					task.delay(delay, playOn, m, id)
				else
					playOn(m, id)
				end
			end
		end
	end
end

return table.freeze(DjHandsUp)
