--!strict
-- Queue timings belong to MoonRules. A notice earns time only in a solved
-- box on the enabled MOON GUI. Destroy invalidates queued and current work.
local Players = game:GetService("Players")
local Fusion = require("../Packages/Fusion")
local Kit = require("../DalbitShared/Kit")
local Host = require("./HudHost")
local Regions = require("./HudRegions")
local Viewport = require("./HudViewport")
local Names = require("./HudNames")
local Look = require("./HudLook")
local Metrics = require("./HudFontMetrics")
local MoonRules = require("./MoonRules")
local Rules = require("./MoonToastRules")
local Flash = require("./FlashNoticeRules")
local Status = require("./MoonStatus")
local View = require("./MoonStatusView")
local State = require("./MoonHudState")
local MoonLook = require("./MoonLook")
local MoonNames = require("./MoonNames")
local Types = require("./HudTypes")
local MoonToast = {}
export type Toast = {
	show: (unknown) -> (),
	fits: (Flash.Forms) -> boolean,
	notice: (Flash.Forms, number, (boolean) -> ()) -> (),
	place: () -> (),
	destroy: () -> (),
}
local function pick(forms: Flash.Forms, screen: Viewport.Snapshot, open: boolean): (string?, boolean)
	local style = Look.screen(screen.phone == true)
	local room = Regions.area(screen, Kit.Display).w - 2 * Kit.Display.SectionGap
	return Flash.pick(
		forms,
		Metrics.width(forms.full, style.Name),
		Metrics.width(forms.tight, style.Name),
		Metrics.width(forms.tight, style.Meta),
		room,
		open
	)
end
function MoonToast.new(gui: ScreenGui, _look: MoonLook.Look, state: State.State, V: any, sync: Instance): Toast
	local queue = MoonRules.queue()
	local formats: Rules.Formats = Kit.Profile
	local patterns = Rules.patterns(formats)
	local ended = false
	local current: (() -> ())? = nil
	local warned: { [string]: boolean } = {}
	local function play(t: MoonRules.Toast, forms: Flash.Forms?, notice: View.Notice?)
		task.wait(math.max(0, t.start - workspace:GetServerTimeNow()))
		if ended then
			return
		end
		if current ~= nil then
			current()
		end
		local scope = Fusion.scoped(Fusion)
		local compact = scope:Value(false)
		local placed = scope:Value(false)
		local fading = false
		local spec =
			scope:Value(if forms == nil then Status.toast(t.words, patterns, formats) else nil :: Types.SlotPillSpec?)
		local holder = scope:New("CanvasGroup")({
			Name = MoonNames.Gui.Toast,
			Parent = gui,
			BackgroundTransparency = 1,
			Visible = false,
		}) :: CanvasGroup
		local row = View.mount(
			scope,
			{ gui = gui, slot = Names.Slot.Toast, compact = compact, spec = spec, placed = placed, notice = notice }
		)
		row.Parent = holder
		local last: string? = nil
		local small = false
		table.insert(scope, row:GetPropertyChangedSignal("AbsoluteSize"):Connect(Host.invalidate))
		table.insert(scope, gui:GetPropertyChangedSignal("Enabled"):Connect(Host.invalidate))
		table.insert(
			scope,
			Host.claim(holder.Name, function(screen)
				compact:set(screen.phone == true)
				if forms ~= nil then
					local word, tiny = pick(forms, screen, state.open)
					if word ~= last or tiny ~= small then
						last, small = word, tiny
						spec:set(Status.flash(word, tiny))
					end
				end
				local size = row.AbsoluteSize
				if not gui.Enabled or size.X <= 0 or Fusion.peek(spec) == nil then
					return nil
				end
				return {
					region = Regions.Region.Band,
					priority = Host.Priority.Toast,
					visible = true,
					size = {
						w = size.X,
						h = size.Y,
					},
				}
			end, function(box)
				if box ~= nil then
					holder.Size = UDim2.fromOffset(box.w, box.h)
					holder.Position = UDim2.fromOffset(box.x, box.y)
				end
				holder.Visible = box ~= nil
				placed:set(box ~= nil and not fading)
			end)
		)
		local function close()
			current = nil
			Fusion.doCleanup(scope)
		end
		current = close
		task.wait(math.max(0, t.hide - workspace:GetServerTimeNow()))
		if current ~= close then
			return
		end
		if Players.LocalPlayer:GetAttribute(Kit.House.ReduceMotion) == true then
			close()
			return
		end
		fading = true
		placed:set(false)
		local tween = game:GetService("TweenService")
			:Create(holder, TweenInfo.new(V.ToastFade), { GroupTransparency = 1 })
		tween:Play()
		task.wait(math.max(0, t.gone - workspace:GetServerTimeNow()))
		if current == close then
			close()
		end
	end
	local function enqueue(words: string, seconds: number?, forms: Flash.Forms?, notice: View.Notice?)
		if ended then
			return
		end
		local busy = MoonRules.bannerUntil(sync:GetAttribute(V.BannerAttribute), V)
		task.spawn(play, MoonRules.push(queue, words, workspace:GetServerTimeNow(), busy, V, seconds), forms, notice)
	end
	return {
		place = Host.invalidate,
		fits = function(forms: Flash.Forms)
			return pick(forms, Viewport.snapshot(), state.open) ~= nil
		end,
		show = function(words: unknown)
			if type(words) == "string" then
				enqueue(words, nil, nil, nil)
			elseif not warned[type(words)] then
				warned[type(words)] = true
				warn("MoonToast: dropped invalid " .. type(words))
			end
		end,
		notice = function(forms: Flash.Forms, seconds: number, done: (boolean) -> ())
			enqueue(forms.full, seconds, forms, { minimum = V.ToastSeconds, done = done })
		end,
		destroy = function()
			ended = true
			if current ~= nil then
				current()
			end
		end,
	}
end
return table.freeze(MoonToast)
