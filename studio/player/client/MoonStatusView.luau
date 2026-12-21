--!strict
-- Mount one social pill in its owner's solved slot. The GUI and slot are
-- independent: PHOTO may disable the GUI while the host still grants space.
local Fusion = require("../Packages/Fusion")
local Props = require("./HudProps")
local Types = require("./HudTypes")
local Names = require("./HudNames")
local Status = require("./MoonStatus")
local Pill = require("./HudSlotPill")
local View = {}
export type Notice = { minimum: number, done: (boolean) -> () }
export type Input = {
	gui: ScreenGui,
	slot: Names.Slot,
	compact: Props.UsedAs<boolean>,
	spec: Props.UsedAs<Types.SlotPillSpec?>,
	placed: Props.UsedAs<boolean>,
	notice: Notice?,
}
local PROP = table.freeze({ Enabled = "Enabled", Visible = "Visible" })
local function observe(scope: Props.Scope, root: Frame, input: Input, notice: Notice)
	local exposure = Status.exposure(notice.minimum, notice.done)
	local timer: thread? = nil
	local function stop()
		if timer ~= nil then
			task.cancel(timer)
			timer = nil
		end
	end
	local function update()
		stop()
		local left = exposure.note(
			Fusion.peek(input.placed),
			input.gui.Enabled,
			root.Visible and root:IsDescendantOf(input.gui),
			workspace:GetServerTimeNow()
		)
		if left ~= nil then
			timer = task.delay(left, function()
				timer = nil
				update()
			end)
		end
	end
	table.insert(scope, function()
		stop()
		exposure.finish()
	end)
	table.insert(scope, root:GetPropertyChangedSignal(PROP.Visible):Connect(update))
	table.insert(scope, input.gui:GetPropertyChangedSignal(PROP.Enabled):Connect(update))
	table.insert(scope, root.AncestryChanged:Connect(update))
	scope:Observer(input.placed):onBind(update)
end
function View.mount(scope: Props.Scope, input: Input): Frame
	local root = Pill.SlotPill(scope, { slot = input.slot, compact = input.compact, spec = input.spec })
	local notice = input.notice
	if notice ~= nil then
		observe(scope, root, input, notice)
	end
	return root
end
return table.freeze(View)
