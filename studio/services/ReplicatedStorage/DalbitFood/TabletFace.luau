--!strict
-- Fusion content for TabletDraw's landscape SurfaceGui. The interaction remains
-- the tablet prompt. Draw once per server content or summary page change.
local HudLook = require("../DalbitPlayer/HudLook")
local HudProps = require("../DalbitPlayer/HudProps")
local HudText = require("../DalbitPlayer/HudText")
local World = require("./FoodWorldText")
local Layout = require("./TabletLayout")
local Screen = require("./TabletScreen")
local Summary = require("./SummaryRows")
local Kit = require("../DalbitShared/Kit")
local Face = {}
local D, T = Kit.Display, Kit.Food.Tablet
local P, S, R = Layout.PART, HudText.Size, HudText.Role
type Scope = HudProps.Scope
local function frame(scope: Scope, parent: Frame, box: Layout.Rect): Frame
	return scope:New("Frame")({
		Position = UDim2.fromOffset(box.x, box.y),
		Size = UDim2.fromOffset(box.w, box.h),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = parent,
	}) :: Frame
end
local function words(
	scope: Scope,
	parent: Frame,
	text: string,
	size: string,
	role: string,
	align: Enum.TextXAlignment?
): TextLabel
	local label = World.Label(scope, { text = text, size = size, role = role, align = align })
	label.Size = UDim2.fromScale(1, 1)
	label.Parent = parent
	return label
end
function Face.content(
	scope: Scope,
	root: Frame,
	c: Screen.Content,
	layout: Layout.Placed,
	icon: ((GuiObject, string, number) -> GuiObject)?
)
	local border = frame(scope, root, layout.frame)
	border.BackgroundColor3 = D.Glass
	border.BackgroundTransparency = D.GlassTransparency
	HudLook.corner(border, T.FrameRadius)
	HudLook.stroke(border, T.FrameColor, 0, D.RingWidth)
	for _, box in layout.boxes do
		local part = box.part
		local host = frame(scope, root, box)
		host.Name = part
		if part == P.Wordmark then
			words(scope, host, c.wordmark, S.Label, R.Primary, Enum.TextXAlignment.Left)
		elseif part == P.TableName and c.tableName ~= nil then
			words(scope, host, c.tableName, S.Label, R.Secondary, Enum.TextXAlignment.Right)
		elseif part == P.Glyph and icon ~= nil and c.glyph ~= nil then
			icon(host, c.glyph, box.w)
		elseif part == P.Button and c.button ~= nil then
			host.BackgroundColor3 = D.Led
			host.BackgroundTransparency = 0
			HudLook.corner(host, T.FrameRadius)
			words(scope, host, c.button, S.Chip, R.Inverted)
		elseif part == P.Hint and c.hint ~= nil then
			words(scope, host, c.hint, S.Label, R.Secondary)
		elseif part == P.Message and c.message ~= nil then
			words(scope, host, c.message, S.Message, R.Primary)
		elseif part == P.Sub and c.sub ~= nil then
			words(scope, host, c.sub, S.Label, R.Secondary)
		elseif part == P.Figure and c.figure ~= nil then
			HudText.scale(words(scope, host, c.figure, S.Title, R.Primary), T.FigureSize / D.TitleTextSize)
		elseif part == P.Rows and c.rows ~= nil then
			local rows = Summary.Rows(scope, { rows = c.rows, rowHeight = D.LabelHeight, gap = D.RowGap })
			rows.Parent = host
		end
	end
end
return table.freeze(Face)
