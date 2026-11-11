--!strict
-- The house hold pose for a Tool in hand (brief 37 answers 94, 130, 82; brief 61's work tools), one server module so it
-- is never written twice: ToolWorld (world.holdPose) plays it for the food and drink tools, and WorkGear
-- (ServerScriptService.DalbitWork) for a role kit's work tools.
--   The pose is Kit.Food.Tools.Anims' Hold (HoldLeft for a LEFT-HANDED player) from Kit.Npc.Anim at
-- Kit.Food.Tools.HoldPriority, looped while a tool is out; an id not uploaded yet is skipped, warned once. Its track is
-- found by its id among the Animator's playing tracks (no Luau table keyed by the character, whose wrapper Roblox may
-- hand out new): a stow stops every hold pose playing, an equip with one playing loads no second. A track stopped and
-- still fading out (listed as playing, its WeightTarget 0) is not the pose playing: a stow and an equip in one frame (one
-- Tool replacing another, a pick with a tool out) plays a new track.
--   A tray set in hand takes precedence (CarryTray, the one-handed tray hold): while the character's ToolPose.ATTR.Tray
-- is true, an equip plays no hold pose, and setting it stops the one playing. Clearing it plays nothing: whoever has a
-- tool out then calls pose.hold(char, true, left) again (WorkGear, when the tray is set down with its TRAY out).
--
--   ToolPose.ATTR                        the character attribute it reads and writes: Tray (a tray set is in hand)
--   ToolPose.new(cfg, label) -> Pose     cfg: Config (Kit's values below); label names the caller in warnings
--   pose.hold(char, on, left)            on: the pose plays (the left hand's for `left`), unless a tray is in hand;
--                                        off: every hold pose playing stops
--   pose.tray(char, held)                a tray set in hand (held) or set down: sets ToolPose.ATTR.Tray, and on held
--                                        stops the hold pose
--   ToolPose.trayHeld(char) -> boolean   whether ToolPose.ATTR.Tray is set on the character
-- Types: Config, Pose.
-- Values: Kit.Npc.Anim (cfg.ids), Kit.Food.Tools.Anims' Hold and HoldLeft (cfg.hold, cfg.holdLeft), Kit.Food.Tools
-- .HoldPriority (cfg.priority).
-- ModuleScript at ServerScriptService.DalbitFood.ToolPose. Mirror of
-- studio/services/ServerScriptService/DalbitFood/ToolPose.luau.
local ToolPose = {}

ToolPose.ATTR = table.freeze({
	Tray = "ToolPoseTray",
})

-- Kit's values the pose reads
export type Config = {
	ids: { [string]: number }, -- Kit.Npc.Anim: animation ids by key, 0 for one not uploaded yet
	hold: string, -- Kit.Food.Tools.Anims.Hold: the key of the right hand's pose
	holdLeft: string, -- Kit.Food.Tools.Anims.HoldLeft: the left hand's
	priority: string, -- Kit.Food.Tools.HoldPriority: an Enum.AnimationPriority name
}

export type Pose = {
	hold: (char: Model, on: boolean, left: boolean) -> (),
	tray: (char: Model, held: boolean) -> (),
}

-- Roblox's own names: the classes found on a character
local ROBLOX = table.freeze({
	Humanoid = "Humanoid",
	Animator = "Animator",
})
local ASSET = "rbxassetid://" -- an animation id's content prefix
local LOAD = ":load" -- the warn-once key suffix of a pose that did not load

function ToolPose.trayHeld(char: Model): boolean
	return char:GetAttribute(ToolPose.ATTR.Tray) == true
end

local function animatorOf(char: Model): Animator?
	local h = char:FindFirstChildOfClass(ROBLOX.Humanoid)
	local found = if h ~= nil then h:FindFirstChildOfClass(ROBLOX.Animator) else nil
	return if found ~= nil and found:IsA(ROBLOX.Animator) then found :: Animator else nil
end

function ToolPose.new(cfg: Config, label: string): Pose
	local warned: { [string]: boolean } = {}
	local function warnOnce(key: string, message: string)
		if warned[key] ~= true then
			warned[key] = true
			warn(label .. " (ToolPose): " .. message)
		end
	end

	-- a pose key's content id, nil while it is not uploaded
	local function poseId(key: string): string?
		local id = cfg.ids[key]
		return if id ~= nil and id ~= 0 then ASSET .. id else nil
	end

	-- the hold pose tracks playing on the animator: stopped (all but `keep`'s id), and whether one of `keep` plays. A
	-- stopped track stays listed while it fades out, its WeightTarget 0: it is never kept, so an equip right after a
	-- stow plays a new track rather than finding the one fading
	local function stopPoses(animator: Animator, keep: string?): boolean
		local hold, holdLeft = poseId(cfg.hold), poseId(cfg.holdLeft)
		local kept = false
		for _, track in animator:GetPlayingAnimationTracks() do
			local animation: Animation? = track.Animation
			local id = if animation ~= nil then animation.AnimationId else nil
			local fading = track.WeightTarget <= 0
			if id ~= nil and id == keep and not fading then
				kept = true
			elseif id ~= nil and not fading and (id == hold or id == holdLeft) then
				track:Stop()
			end
		end
		return kept
	end

	local function stop(char: Model)
		local animator = animatorOf(char)
		if animator ~= nil then
			stopPoses(animator, nil)
		end
	end

	local function play(char: Model, left: boolean)
		local key = if left then cfg.holdLeft else cfg.hold
		local id = poseId(key)
		local animator = animatorOf(char)
		if id == nil then
			warnOnce(key, "no Kit.Npc.Anim." .. key .. " yet (an upload): the hold pose is skipped")
			return
		elseif animator == nil then
			warnOnce(ROBLOX.Animator, "a character has no Animator: the hold pose is skipped")
			return
		elseif stopPoses(animator, id) then
			return -- already playing: never a second track
		end
		local priority = Enum.AnimationPriority:FromName(cfg.priority)
		if priority == nil then
			warnOnce(cfg.priority, "no Enum.AnimationPriority." .. cfg.priority .. ": the hold pose is skipped")
			return
		end
		local animation = Instance.new("Animation") -- a literal class, so the checker types it
		animation.AnimationId = id
		local ok, loaded = pcall(animator.LoadAnimation, animator, animation)
		if not ok then
			warnOnce(key .. LOAD, "the hold pose did not load: " .. tostring(loaded))
			return
		end
		loaded.Priority = priority
		loaded.Looped = true
		loaded:Play()
	end

	local pose = {} :: Pose

	function pose.hold(char: Model, on: boolean, left: boolean)
		if on and not ToolPose.trayHeld(char) then
			play(char, left)
		else
			stop(char) -- off, or a tray in hand has the arm
		end
	end

	function pose.tray(char: Model, held: boolean)
		char:SetAttribute(ToolPose.ATTR.Tray, if held then true else nil)
		if held then
			stop(char)
		end
	end

	return pose
end

return table.freeze(ToolPose)
