--!strict
-- The steam standing on a client (brief 74 item 1): one SteamFx per subject (a Tool, a table entry), kept while the
-- subject is hot and gone at its heat's end. The watchers (EatToolSteam, EatPlateSteam) say where and until when; this
-- keeps the emitters, ends each at its time with a task.delay (no polling) and clears them with the session.
--
--   EatSteam.new(cfg, session) -> Steams   cfg is Kit.Food.Eat.Hot.Steam; session a Scope that ends every steam
--   steams:show(subject, anchor?)   steam on `subject` as `anchor` says (nil: none). The same parent and heat end as
--                                   already steaming keeps its emitter and moves it to the anchor's point
--   Anchor: parent (the Instance the emitter's Attachment sits under: a part, or Terrain for a point in the world), at
--   (the world point the steam rises from) and untilAt (server time, workspace:GetServerTimeNow, its heat ends).
-- Types: Anchor, Steams.
-- ModuleScript at ReplicatedStorage.DalbitFood.EatSteam. Mirror of studio/services/ReplicatedStorage/DalbitFood/EatSteam.luau.
local Scope = require("./Scope")
local SteamFx = require("./SteamFx")

export type Anchor = { parent: Instance, at: Vector3, untilAt: number }
type Record = { steam: SteamFx.Steam, anchor: Anchor }

local EatSteam = {}
EatSteam.__index = EatSteam

type Fields = { cfg: SteamFx.Cfg, records: { [Instance]: Record } }
export type Steams = typeof(setmetatable({} :: Fields, EatSteam))

function EatSteam.new(cfg: SteamFx.Cfg, session: Scope.Scope): Steams
	local self: Fields = { cfg = cfg, records = {} }
	local steams = setmetatable(self, EatSteam)
	session:add(function()
		for subject in steams.records do
			steams:show(subject, nil)
		end
	end)
	return steams
end

function EatSteam.show(self: Steams, subject: Instance, anchor: Anchor?)
	local record = self.records[subject]
	if record ~= nil then
		if anchor ~= nil and record.anchor.parent == anchor.parent and record.anchor.untilAt == anchor.untilAt then
			record.steam:moveTo(anchor.at)
			record.anchor = anchor
			return
		end
		record.steam:destroy()
		self.records[subject] = nil
	end
	if anchor == nil then
		return
	end
	local steam = SteamFx.attach(anchor.parent, self.cfg)
	steam:moveTo(anchor.at)
	local mine: Record = { steam = steam, anchor = anchor }
	self.records[subject] = mine
	task.delay(math.max(0, anchor.untilAt - workspace:GetServerTimeNow()), function()
		if self.records[subject] == mine then
			self.records[subject] = nil
			steam:stop()
		end
	end)
end

return table.freeze(EatSteam)
