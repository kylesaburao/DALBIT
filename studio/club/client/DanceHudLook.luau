--!strict
-- Active dance disc illumination follows the venue rig for this GUI lifetime.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local N = require("./DanceHudNames")
local DanceHudConfig = require("./DanceHudConfig")
local DanceHudRules = require("./DanceHudRules")
local VenueNames = require("./VenueNames")
local playerFolder = ReplicatedStorage.DalbitPlayer
local EdgeDisc = require(playerFolder.EdgeDisc)

local DanceHudLook = {}
export type Env = { config: DanceHudConfig.Config, view: { gui: ScreenGui, disc: EdgeDisc.Disc }, venue: () -> string? }
type Breath = { update: () -> (), watchRig: () -> { RBXScriptConnection } }

local WARN = "DanceHudLook: "

-- a rig's venue id: its attribute
local function venueOf(rig: Instance): unknown
	return rig:GetAttribute(VenueNames.Attr.Venue)
end

-- the disc's breath with the Swell of the player's venue's rig while active() and that rig is streamed in; nil otherwise
local function newBreath(env: Env, active: () -> boolean): Breath
	local c, view = env.config, env.view
	local model: Instance? = nil -- ECLIPSE's Rig model streamed in
	local glowMin: number? = nil -- its ClubRig script's GlowMin
	local rigConnections: { RBXScriptConnection } = {} -- the Rig's stream-out watch
	local breathing: Instance? = nil -- the rig whose Swell the disc follows
	local breathMin: number? = nil -- that rig's GlowMin
	local swell: RBXScriptConnection? = nil -- that rig's Swell signal, while the disc breathes
	local glowWarned = false

	local function level()
		local lift = if breathing ~= nil then breathing:GetAttribute(N.Attr.Swell) else nil
		EdgeDisc.level(view.disc, DanceHudRules.breathLevel(breathMin, if type(lift) == "number" then lift else nil))
	end

	local function stopSwell()
		if swell ~= nil then
			swell:Disconnect()
			swell = nil
		end
		breathing, breathMin = nil, nil
	end

	-- the rig of the venue the player is in, and its GlowMin
	local function rigHere(): (Instance?, number?)
		local here = env.venue()
		if here == nil then
			return nil, nil
		end
		if here == VenueNames.Default then
			return model, glowMin
		end
		return DanceHudRules.venueRig(CollectionService:GetTagged(VenueNames.Tag.Rig), here, venueOf), c.venueGlowMin
	end

	local function update()
		local rig, min = rigHere()
		if rig == nil or not active() then
			stopSwell()
			EdgeDisc.level(view.disc, nil)
			return
		end
		if rig ~= breathing then
			stopSwell()
			swell = rig:GetAttributeChangedSignal(N.Attr.Swell):Connect(level)
		end
		breathing, breathMin = rig, min
		level()
	end

	local function drop()
		stopSwell()
		for _, connection in rigConnections do
			connection:Disconnect()
		end
		table.clear(rigConnections)
		model, glowMin = nil, nil
	end

	-- ECLIPSE's Rig as it streams in: its ClubRig script's GlowMin, and a stream-out watch that drops it
	local function take(d: Instance)
		local m = d.Parent
		if d.Name ~= N.Inst.ClubRig or m == nil or not m:IsA(N.Class.Model) or m.Name ~= N.Inst.Rig then
			return
		end
		drop()
		local g = d:GetAttribute(N.Attr.GlowMin)
		if type(g) ~= "number" and not glowWarned then
			glowWarned = true
			warn(WARN .. "the club's ClubRig script has no GlowMin; the DANCE disc does not breathe with the Swell")
		end
		model, glowMin = m, if type(g) == "number" then g else nil
		table.insert(
			rigConnections,
			m.AncestryChanged:Connect(function()
				if model == m and not m:IsDescendantOf(workspace) then
					drop()
					update()
				end
			end)
		)
		update()
	end

	-- the Rig now and as it streams in, and the tagged rigs' comings and goings; the rigs' own connections drop with the
	-- GUI (a connection on the GUI itself, so it ends with it, whatever order the GUI's Destroying handlers run in)
	local function watchRig(): { RBXScriptConnection }
		for _, d in c.building:GetDescendants() do
			take(d)
		end
		view.gui.Destroying:Once(drop)
		return {
			c.building.DescendantAdded:Connect(take),
			CollectionService:GetInstanceAddedSignal(VenueNames.Tag.Rig):Connect(update),
			CollectionService:GetInstanceRemovedSignal(VenueNames.Tag.Rig):Connect(update),
		}
	end

	return { update = update, watchRig = watchRig }
end

DanceHudLook.new = newBreath
return table.freeze(DanceHudLook)
