--!strict
-- The seated poses on the local character (brief 34, b3-features-design section 1), for the emote wheel's pose page.
-- While the character sits on any seat (its Humanoid's SeatPart) the wheel shows page() instead of the emote pages; a
-- picked pose plays on the character's Animator (so it replicates as the player's own), looped, at the priority the
-- wheel passes in (Kit.Emotes.Priority), blending in and out over SeatPoses.FadeSeconds. It holds until the character
-- stands, another pose is picked, the same pose is picked again, the character picks something up (its held item or
-- kind attribute, Kit.Food.Eat's HeldItemAttribute and HeldKindAttribute, becomes non-empty), it dies, or unbind()
-- (respawn). A pose whose id is 0 (not uploaded yet) shows dimmed and a pick of it only warns, once. The decisions are
-- SeatPoseRules'.
--   SeatPosePlayer.new(priority) -> Poses
--   poses.bind(character, humanoid, animator)   follow this character (unbinds the last)
--   poses.unbind()                              stop, and drop the character's connections and tracks
--   poses.seated()                              whether the bound character sits
--   poses.playing()                             the pose playing (a SeatPoseNames.Pose key), or nil
--   poses.ready(pose)                           whether a pick of pose would play it now (else its chip is dimmed)
--   poses.page()                                the wheel's pose page (SeatPoseRules.page)
--   poses.pick(pose)                            play, swap or stop by SeatPoseRules.pick; whether it acted
--   poses.changed                               fires when seated(), playing() or ready() may have changed
--   poses.destroy()                             unbind and end `changed`
-- State: each Poses owns its character, tracks, connections and warnings; nothing lives at module level.
-- ModuleScript at ReplicatedStorage.DalbitPlayer.SeatPosePlayer. Mirror of studio/player/client/SeatPosePlayer.luau in
-- the project folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerNames = require("./PlayerNames")
local N = require("./SeatPoseNames")
local SeatPoses = require("./SeatPoses")
local SeatPoseRules = require("./SeatPoseRules")

-- the shared modules' types from their static paths; the runtime requires below wait for them by name
type KitT = typeof(require(ReplicatedStorage.DalbitShared.Kit))
type PlaceNamesT = typeof(require(ReplicatedStorage.DalbitShared.PlaceNames))
local SHARED = PlayerNames.Shared
local P = require(ReplicatedStorage:WaitForChild(SHARED.Folder):WaitForChild(SHARED.PlaceNames)) :: PlaceNamesT
local Kit = require(ReplicatedStorage:WaitForChild(P.Shared):WaitForChild(P.Kit)) :: KitT
local HELD_ITEM: string = Kit.Food.Eat.HeldItemAttribute
local HELD_KIND: string = Kit.Food.Eat.HeldKindAttribute

local D = N.Decision
-- why a pick did nothing, by decision
local REFUSED: { [string]: string } = table.freeze({
	[D.Unknown] = "a pick of a pose SeatPoses doesn't name does nothing: ",
	[D.Unready] = "a pose with no uploaded animation (id 0) doesn't play: ",
	[D.NotSeated] = "a pose picked while not seated doesn't play: ",
	[D.Holding] = "a pose picked while holding something doesn't play: ",
})

local SeatPosePlayer = {}

export type Poses = {
	bind: (character: Model, humanoid: Humanoid, animator: Animator) -> (),
	unbind: () -> (),
	seated: () -> boolean,
	playing: () -> string?,
	ready: (pose: string) -> boolean,
	page: () -> SeatPoseRules.Page,
	pick: (pose: string) -> boolean,
	changed: RBXScriptSignal,
	destroy: () -> (),
}

function SeatPosePlayer.new(priority: Enum.AnimationPriority): Poses
	local changedEvent = Instance.new("BindableEvent")
	local page = SeatPoseRules.page(SeatPoses, N.PageKey)
	local character: Model? = nil
	local animator: Animator? = nil
	local isSeated = false
	local current: string? = nil -- the pose playing
	local currentTrack: AnimationTrack? = nil
	local tracks: { [string]: AnimationTrack } = {} -- the bound character's, by pose
	local connections: { RBXScriptConnection } = {} -- the bound character's
	local warned: { [string]: boolean } = {}

	local function warnOnce(reason: string)
		if warned[reason] == nil then
			warned[reason] = true
			warn("SeatPosePlayer: " .. reason)
		end
	end

	local function state(): SeatPoseRules.State
		local who = character
		local holding = who ~= nil and SeatPoseRules.holding(who:GetAttribute(HELD_ITEM), who:GetAttribute(HELD_KIND))
		return { seated = isSeated, holding = holding }
	end

	local function stop()
		local track = currentTrack
		current, currentTrack = nil, nil
		if track ~= nil then
			track:Stop(SeatPoses.FadeSeconds)
		end
	end

	-- the character's seat or hands changed: a pose that no longer holds ends, and the wheel redraws
	local function check()
		if current ~= nil and not SeatPoseRules.holds(state()) then
			stop()
		end
		changedEvent:Fire()
	end

	-- the pose's track on the bound Animator, loaded once per character, looped
	local function trackOf(pose: string): AnimationTrack?
		local loaded: AnimationTrack? = tracks[pose]
		if loaded ~= nil then
			return loaded
		end
		local loader = animator
		if loader == nil then
			warnOnce("a pose picked with no character bound doesn't play")
			return nil
		end
		local animation = Instance.new("Animation")
		animation.Name = N.Upload[pose]
		animation.AnimationId = SeatPoses.AssetPrefix .. SeatPoses.Ids[pose]
		local ok, result = pcall(function()
			return loader:LoadAnimation(animation)
		end)
		if not ok then
			warnOnce("the pose " .. pose .. " failed to load, so it doesn't play: " .. tostring(result))
			return nil
		end
		local track: AnimationTrack = result
		track.Priority = priority
		track.Looped = true
		tracks[pose] = track
		-- a track stopped from outside (the Animator going) ends the pose
		table.insert(
			connections,
			track.Stopped:Connect(function()
				if currentTrack == track then
					current, currentTrack = nil, nil
					changedEvent:Fire()
				end
			end)
		)
		return track
	end

	local function play(pose: string): boolean
		local track = trackOf(pose)
		if track == nil then
			return false
		end
		stop()
		track:Play(SeatPoses.FadeSeconds)
		current, currentTrack = pose, track
		return true
	end

	local function unbind()
		stop()
		for _, c in connections do
			c:Disconnect()
		end
		table.clear(connections)
		table.clear(tracks)
		character, animator, isSeated = nil, nil, false
	end

	local function bind(model: Model, humanoid: Humanoid, loader: Animator)
		unbind()
		character, animator = model, loader
		isSeated = humanoid.SeatPart ~= nil
		table.insert(
			connections,
			humanoid.Seated:Connect(function(active: boolean)
				isSeated = active
				check()
			end)
		)
		table.insert(
			connections,
			humanoid.Died:Connect(function()
				isSeated = false
				check()
			end)
		)
		table.insert(connections, model:GetAttributeChangedSignal(HELD_ITEM):Connect(check))
		table.insert(connections, model:GetAttributeChangedSignal(HELD_KIND):Connect(check))
		changedEvent:Fire()
	end

	local function pick(pose: string): boolean
		local decision = SeatPoseRules.pick(state(), pose, SeatPoses.Ids, current)
		local acted = false
		if decision == D.Play then
			acted = play(pose)
		elseif decision == D.Stop then
			stop()
			acted = true
		else
			warnOnce(REFUSED[decision] .. pose)
		end
		changedEvent:Fire()
		return acted
	end

	return {
		bind = bind,
		unbind = unbind,
		seated = function(): boolean
			return isSeated
		end,
		playing = function(): string?
			return current
		end,
		ready = function(pose: string): boolean
			return SeatPoseRules.ready(state(), pose, SeatPoses.Ids)
		end,
		page = function(): SeatPoseRules.Page
			return page
		end,
		pick = pick,
		changed = changedEvent.Event,
		destroy = function()
			unbind()
			changedEvent:Destroy()
		end,
	}
end

return table.freeze(SeatPosePlayer)
