--!strict
-- SlotPill inputs for the social notices. The toast queue retains ownership
-- of expiration. The flash clock advances only while the actual GUI is visible.
local Names = require("./HudNames")
local Types = require("./HudTypes")
local Toast = require("./MoonToastRules")
local Flash = require("./FlashNoticeRules")
local Goals = require("./GoalsPillRules")
local Icons = require("./HudIconShapes").Name
local Status = {}
function Status.goal(text: string, hide: string, press: () -> ()): Types.SlotPillSpec?
	if not Goals.shown(text) then
		return nil
	end
	return {
		words = { { kind = "Heading", text = text } },
		actions = {
			{ text = hide, role = Names.Role.Secondary, onActivated = press },
		},
	}
end
function Status.toast(words: string, patterns: Toast.Patterns, formats: Toast.Formats): Types.SlotPillSpec
	local kind = Toast.kind(words, patterns)
	if kind == Toast.Kind.Points or kind == Toast.Kind.Debit then
		local debit = kind == Toast.Kind.Debit
		local figure, _, tail = Toast.split(words, if debit then formats.DebitToast else formats.PointsToast)
		if figure ~= nil and tail ~= nil then
			return {
				words = {
					{
						kind = "Amount",
						amount = {
							currency = Names.Currency.Moon,
							tier = Names.Tier.Value,
							value = (tonumber(figure) :: number) * (if debit then -1 else 1),
							sign = true,
						},
					},
					{ kind = "Heading", text = (string.gsub(tail, "^%s+", "")) },
				},
			}
		end
	end
	return {
		words = { { kind = "Heading", text = words } },
		icon = if Toast.icon(kind) == Toast.Icon.Gift then Icons.gift else nil,
	}
end
function Status.flash(words: string?, small: boolean): Types.SlotPillSpec?
	if words == nil then
		return nil
	end
	return { words = { if small then { kind = "Meta", text = words } else { kind = "Heading", text = words } } }
end
export type Exposure = { note: (boolean, boolean, boolean, number) -> number?, finish: () -> () }
function Status.exposure(minimum: number, settle: (boolean) -> ()): Exposure
	local clock = Flash.sighting(minimum)
	local ended = false
	local function note(placed: boolean, enabled: boolean, visible: boolean, now: number): number?
		if ended then
			return nil
		end
		local remaining = clock.note(placed and enabled and visible, now)
		if remaining ~= nil and remaining <= 0 then
			ended = true
			settle(true)
			return nil
		end
		return remaining
	end
	local function finish()
		if not ended then
			ended = true
			settle(false)
		end
	end
	return { note = note, finish = finish }
end
return table.freeze(Status)
