--!strict
-- The STAFF panel's widths (README section 15): the content width every row of chips shares and a chip's width in a
-- row of a given number of columns, as pure Luau on plain values, so SkyPanel's parts size from it and the offline test
-- (studio/sky/tests/panelwidth.luau) drives it.
--   PanelWidth.content(sets, widthOf, padX, unit, gap) -> number
--     sets: each chip set's labels and its columns to a row; widthOf(text): a label's width at the chips' text size;
--     padX: the Panel's ChipPaddingX (each side of a label); unit: the Panel's Unit (a chip's width rounds up to it);
--     gap: the Panel's RowGap (between the chips of a row). The widest set: its columns of chips, each as wide as the
--     set's longest label plus padX each side rounded up to the unit, gap between.
--   PanelWidth.cell(contentW, columns, gap) -> number
--     one chip's width in a row of `columns` chips gap apart that fills contentW.
-- Types: ChipSet.
-- ModuleScript at ReplicatedStorage.DalbitSky.PanelWidth. Mirror of studio/sky/client/PanelWidth.luau in the project
-- folder.
local PanelWidth = {}

export type ChipSet = { labels: { string }, columns: number }

function PanelWidth.content(
	sets: { ChipSet },
	widthOf: (text: string) -> number,
	padX: number,
	unit: number,
	gap: number
): number
	local contentW = 0
	for _, set in sets do
		local chipW = 0
		for _, text in set.labels do
			chipW = math.max(chipW, widthOf(text))
		end
		chipW = math.ceil((chipW + padX * 2) / unit) * unit
		contentW = math.max(contentW, chipW * set.columns + gap * (set.columns - 1))
	end
	return contentW
end

function PanelWidth.cell(contentW: number, columns: number, gap: number): number
	return (contentW - gap * (columns - 1)) / columns
end

return table.freeze(PanelWidth)
