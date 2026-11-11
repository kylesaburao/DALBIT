--!strict
-- The MOON panel's GOALS tab (brief 61 item 45): the player's goals as sections in the panel's own look (MoonLook, as the
-- STATS tab): FIRST NIGHT while unfinished, TONIGHT, THIS WEEK and NIGHTS OUT, each a heading (its all-done bonus on the
-- right) and rows of one line: the goal's words at the left, then its count and its MOON ("4 / 8  +20 MOON", GoalsRowText) and,
-- in the actions' column at the right, DONE (lit) for a finished goal or a SWAP chip while a TONIGHT goal's swap is left.
-- Last, a BRING A FRIEND row with an INVITE chip (GoalsInvite; no reward). The tab is drawn from the latest payload
-- (GoalsStore) and again whenever one arrives while it is the tab shown.
--   MoonGoalsTab.render(store, request, say) -> (body, draw) -> ()   the render function for MoonTabs.register: store the
--                                  goals' payload; request(action, slot?) sends a request to the goals server; say a
--                                  SayOnce.Say
--   MoonGoalsTab.install(store, request, say)   registers it under GoalsNames.Tab with MoonTabs
-- ModuleScript at ReplicatedStorage.DalbitPlayer.MoonGoalsTab. Mirror of studio/player/client/MoonGoalsTab.luau in the
-- project folder.
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local GoalsConfig = require("../DalbitGoals/GoalsConfig")
local GoalsInvite = require("./GoalsInvite")
local GoalsNames = require("../DalbitGoals/GoalsNames")
local GoalsRowText = require("./GoalsRowText")
local GoalsStore = require("./GoalsStore")
local HudLayout = require("./HudLayout")
local HudLook = require("./HudLook")
local HudNames = require("./HudNames")
local HudText = require("./HudText")
local MoonLook = require("./MoonLook")
local MoonRules = require("./MoonRules")
local MoonStatsRows = require("./MoonStatsRows")
local MoonTabs = require("./MoonTabs")

type Draw = MoonLook.Draw
type Look = MoonLook.Look
type Say = (reason: string, message: string) -> ()

local MoonGoalsTab = {}

local W, ROLE, LEFT, RIGHT = GoalsConfig.Words, HudText.Role, Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local ACT, LOOK = MoonRules.Act, MoonRules.Look

-- one goal's row: its words (cut short before the value), the count and MOON, and the actions' column
local function drawRow(look: Look, draw: Draw, sec: Frame, row: GoalsStore.Row, onSwap: (slot: string) -> ())
	local f = look.row(sec, draw.V.FactHeight)
	local role = if row.done then ROLE.Primary else ROLE.Secondary
	local value = GoalsRowText.value(W, row)
	local column = look.actionW + look.rowGap
	local valueLabel = look.label(f, RIGHT, role, value, column)
	local valueW = HudLayout.estimateWidth(value, valueLabel.TextSize, HudLook.number(HudLook.Name.TextAdvanceEstimate))
	local words = look.label(f, LEFT, role, row.words, column + valueW + look.rowGap)
	words.TextTruncate = Enum.TextTruncate.AtEnd
	if row.done then
		local done = look.action(f, { act = ACT.None, text = W.Done, look = LOOK.Status })
		HudText.role(done :: TextLabel, ROLE.Primary)
	elseif row.swap == true and row.slot ~= nil then
		local slot = row.slot
		look.action(f, { act = ACT.None, text = W.Swap, look = LOOK.Rest }, function()
			onSwap(slot)
		end)
	end
end

local function drawInvite(look: Look, draw: Draw, b: Frame, sec: Frame, say: Say)
	local f = look.row(sec, draw.V.FactHeight)
	look.label(f, LEFT, ROLE.Secondary, W.InviteRow, look.actionW + look.rowGap)
	local chip = look.rightChip(f, W.Invite, look.actionW, HudNames.State.Lit)
	look.connect(
		b,
		chip.Activated:Connect(function()
			GoalsInvite.prompt(SocialService, Players.LocalPlayer, say)
		end)
	)
end

function MoonGoalsTab.render(store: GoalsStore.Store, request: (action: string, slot: string?) -> (), say: Say)
	return function(b: Frame, draw: Draw)
		local look = draw.look
		look.connect(
			b,
			store.changed:Connect(function()
				if draw.state.shown == GoalsNames.Tab then
					draw.render()
				end
			end)
		)
		local payload = store.get()
		if payload == nil then
			look.note(b, ROLE.Disabled, draw.V.Unavailable)
			return
		end
		local nextSection = look.sections(b)
		for _, section in payload.view.sections do
			local sec = nextSection()
			MoonStatsRows.heading(look, sec, section.words, GoalsRowText.bonus(W, section))
			for _, row in section.rows do
				drawRow(look, draw, sec, row, function(slot: string)
					request(GoalsNames.Action.Swap, slot)
				end)
			end
		end
		drawInvite(look, draw, b, nextSection(), say)
	end
end

function MoonGoalsTab.install(store: GoalsStore.Store, request: (action: string, slot: string?) -> (), say: Say)
	MoonTabs.register(GoalsNames.Tab, MoonGoalsTab.render(store, request, say))
end

return table.freeze(MoonGoalsTab)
