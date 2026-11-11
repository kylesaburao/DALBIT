--!strict
-- Hides a boutique display anchor's riser or pad while the anchor shows nothing (Kit.Profile.Display.Spare).
--   An anchor on a RiserTop (Spare.Top): empty, it hides the plate and the Riser block its Spare.Link ObjectValue
--     points at; filled, it shows both.
--   An anchor on a FlairPad or FlairStep (Spare.Pad, Spare.Step): the part hides only when every anchor on it is empty
--     (another anchor counts as filled when it has the ItemAttribute set; the anchor being applied counts as `filled`).
--   Hidden is HiddenTransparency and CanQuery false. A part's own Transparency and CanQuery are kept in its
--     SavedTransparency and SavedCanQuery attributes on the first hide and restored exactly on show, so apply is
--     idempotent and keeps no state outside the instances.
-- API: DisplaySpare.new(D) with D = Kit.Profile.Display, then spare.apply(anchor, filled). Anchors on other parts are
-- left alone.
export type Names = {
	ItemAttribute: string,
	Spare: {
		Top: string,
		Link: string,
		Pad: string,
		Step: string,
		SavedTransparency: string,
		SavedCanQuery: string,
		HiddenTransparency: number,
	},
}
export type Spare = { apply: (anchor: Attachment, filled: boolean) -> () }

local DisplaySpare = {}

function DisplaySpare.new(D: Names): Spare
	local S = D.Spare

	local function hide(part: BasePart)
		if part:GetAttribute(S.SavedTransparency) == nil then
			part:SetAttribute(S.SavedTransparency, part.Transparency)
			part:SetAttribute(S.SavedCanQuery, part.CanQuery)
		end
		part.Transparency = S.HiddenTransparency
		part.CanQuery = false
	end

	local function show(part: BasePart)
		local transparency = part:GetAttribute(S.SavedTransparency)
		local canQuery = part:GetAttribute(S.SavedCanQuery)
		if type(transparency) == "number" and type(canQuery) == "boolean" then
			part.Transparency = transparency
			part.CanQuery = canQuery
			part:SetAttribute(S.SavedTransparency, nil)
			part:SetAttribute(S.SavedCanQuery, nil)
		end
	end

	local function setShown(part: BasePart, shown: boolean)
		if shown then
			show(part)
		else
			hide(part)
		end
	end

	-- whether any anchor on the part, the one being applied (`self`, filled as given) or another, holds an item
	local function anyFilled(part: BasePart, self: Instance, filled: boolean): boolean
		if filled then
			return true
		end
		for _, child in part:GetChildren() do
			if child ~= self and child:IsA("Attachment") and child:GetAttribute(D.ItemAttribute) ~= nil then
				return true
			end
		end
		return false
	end

	local function apply(anchor: Attachment, filled: boolean)
		local part = anchor.Parent
		if part == nil or not part:IsA("BasePart") then
			return
		end
		if part.Name == S.Top then
			setShown(part, filled)
			local link = part:FindFirstChild(S.Link)
			if link ~= nil and link:IsA("ObjectValue") then
				local block = link.Value
				if block ~= nil and block:IsA("BasePart") then
					setShown(block, filled)
				else
					warn("DisplaySpare: " .. part:GetFullName() .. " has no riser block to hide")
				end
			else
				warn("DisplaySpare: " .. part:GetFullName() .. " has no " .. S.Link)
			end
		elseif part.Name == S.Pad or part.Name == S.Step then
			setShown(part, anyFilled(part, anchor, filled))
		end
	end

	return table.freeze({ apply = apply })
end

return table.freeze(DisplaySpare)
