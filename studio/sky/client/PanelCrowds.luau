--!strict
-- The STAFF panel's CROWD category (README section 15; brief 54 items 7 and 10): its pane holds the VENUE chips, HOUSE
-- (the house-wide crowd, PanelCrowd) then each show venue by its label (Kit.ShowCrowd.Venues, PanelVenueCrowd), and
-- under them the chosen one's chips. It opens on the venue the staff member stands in, else HOUSE. The rail shows the
-- chosen one's state.
--   PanelCrowds.new(ui, page, sync, show, changed, here) -> PanelUi.Section
--     ui: PanelUi's kit; page: the category's page in the pane; sync: ReplicatedStorage.SkySync; show: Kit.ShowCrowd;
--     changed: the panel's refresh (each part's connections in ui.scope); here: the show venue the staff member stands
--     in (a Kit.ShowCrowd.Venues id, nil outside every one), for the chip the pane opens on.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelCrowds. Mirror of studio/sky/client/PanelCrowds.luau in the project
-- folder.
local PanelUi = require("./PanelUi")
local PanelControls = require("./PanelControls")
local PanelCrowd = require("./PanelCrowd")
local PanelVenueCrowd = require("./PanelVenueCrowd")
local VenueCrowdRules = require("./VenueCrowdRules")

local PanelCrowds = {}

local HOUSE = 1 -- the house-wide crowd's chip, first; each show venue's after it in Kit.ShowCrowd.Venues' order

function PanelCrowds.new(
	ui: PanelUi.Ui,
	page: Frame,
	sync: Instance,
	show: VenueCrowdRules.Rules,
	changed: () -> (),
	here: () -> string?
): PanelUi.Section
	local labels: { string } = { PanelUi.WORDS.House }
	local ids: { string } = {}
	for _, venue in show.Venues do
		table.insert(labels, venue.label)
		table.insert(ids, venue.id)
	end
	local boxes: { Frame } = {}
	local choice = PanelControls.choice(ui, page, labels, function(index: number)
		for i, box in boxes do
			box.Visible = i == index
		end
		changed()
	end)
	local function box(): Frame
		local b = PanelControls.group(ui, page)
		b.Visible = false
		table.insert(boxes, b)
		return b
	end
	local parts: { PanelUi.Section } = { PanelCrowd.new(ui, box(), sync, changed) }
	for _, venue in show.Venues do
		table.insert(parts, PanelVenueCrowd.new(ui, box(), venue, show, changed))
	end
	return {
		refresh = function()
			for _, part in parts do
				part.refresh()
			end
		end,
		rail = function(): string
			return parts[choice.index()].rail()
		end,
		opened = function()
			local id = here()
			local at = if id ~= nil then table.find(ids, id) else nil
			choice.choose(if at ~= nil then HOUSE + at else HOUSE)
		end,
	}
end

return table.freeze(PanelCrowds)
