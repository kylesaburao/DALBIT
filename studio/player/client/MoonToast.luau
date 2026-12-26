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
function MoonToast.new(gui: ScreenGui, _look: MoonLook.Look, _state: State.State, V: any, sync: Instance): Toast
	local queue = MoonRules.queue()
	local formats: Rules.Formats = Kit.Profile
	local patterns = Rules.patterns(formats)
	local ended = false
	local current: (() -> ())? = nil
	local warned: { [string]: boolean } = {}
	local enabled = gui:GetPropertyChangedSignal("Enabled"):Connect(Host.invalidate)
	-- The notice words are fixed for this HUD. Keep measured widths through retries, separately for each density.
	local regular: { [number]: Regions.Size } = {}
	local phone: { [number]: Regions.Size } = {}
	local function pick(forms: Flash.Forms, screen: Viewport.Snapshot): (number?, string?, boolean)
		if not gui.Enabled then
			return nil, nil, false
		end
		return Flash.pick(
			forms,
			Look.screen(screen.phone == true),
			Kit.Display,
			Host.Priority.Toast,
			if screen.phone then phone else regular,
			function(claim)
				return Host.preview(MoonNames.Gui.Toast, screen, claim)
			end
		)
	end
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
		local choice: number? = nil
		local ready = forms == nil
		local generation = 0
		local function hide()
			placed:set(false)
			holder.Visible = false
		end
		table.insert(
			scope,
			row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				if forms ~= nil then
					hide()
				end
				Host.invalidate()
			end)
		)
		table.insert(
			scope,
			Host.claim(holder.Name, function(screen)
				local small = screen.phone == true
				if forms ~= nil and small ~= Fusion.peek(compact) then
					choice = nil
					ready = false
					generation += 1
					hide()
				end
				compact:set(small)
				local size = row.AbsoluteSize
				if not ready or not gui.Enabled or size.X <= 0 or size.Y <= 0 or Fusion.peek(spec) == nil then
					return nil
				end
				local actual = { w = size.X, h = size.Y }
				if forms ~= nil and choice ~= nil then
					local measured = if small then phone else regular
					measured[choice] = actual
					return Flash.claim(actual, Host.Priority.Toast)
				end
				return { region = Regions.Region.Band, priority = Host.Priority.Toast, visible = true, size = actual }
			end, function(box, screen)
				if forms ~= nil and not fading then
					local nextChoice, word, tiny = pick(forms, screen)
					if nextChoice ~= choice then
						hide()
						choice = nextChoice
						generation += 1
						ready = false
						spec:set(Status.flash(word, tiny))
						if nextChoice ~= nil then
							-- AutomaticSize still describes the previous spec in this frame.
							local token = generation
							task.delay(0, function()
								if token == generation then
									ready = true
									Host.invalidate()
								end
							end)
						end
						return
					end
				end
				if
					box == nil
					or (forms ~= nil and (not ready or row.AbsoluteSize.X ~= box.w or row.AbsoluteSize.Y ~= box.h))
				then
					hide()
					return
				end
				holder.Size = UDim2.fromOffset(box.w, box.h)
				holder.Position = UDim2.fromOffset(box.x, box.y)
				holder.Visible = true
				placed:set(not fading)
			end)
		)
		local function close()
			generation += 1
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
			return pick(forms, Viewport.snapshot()) ~= nil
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
			enabled:Disconnect()
			if current ~= nil then
				current()
			end
		end,
	}
end
return table.freeze(MoonToast)
