--!strict
-- Real Seats keep jump-to-exit and touch seating. SeatClient filters
-- vacant-seat offers independently of the occupant controls.
-- Only the occupant can change their posture. Both occupants have to ask
-- separately for a paired pose and either can end it by sitting up.
local Players = game:GetService("Players")
local Shared = require("./Residence93Shared")
local N, Kit, Rules = Shared.Names, Shared.Kit, Shared.Rules
local A, Tag, S, P = N.Attr, N.Tag, Kit.Seats, N.Pose
local WORDS = table.freeze({
	[P.Sit] = S.ActionText,
	[P.WC] = S.ActionText,
	[P.Sleep] = "SLEEP",
	[P.Soak] = "SOAK",
	[P.Recline] = "RECLINE",
	[P.Lie] = "LIE DOWN",
} :: { [string]: string })
local PROP = table.freeze({ Occupant = "Occupant", Disabled = "Disabled" })
local SPACING = Kit.Display.ScreenPrompt + Kit.Display.ScreenPromptGap

local function choice(scope: Shared.Lifetime, point: Attachment, owner: Player, second: boolean): ProximityPrompt
	local p = scope:add(Instance.new("ProximityPrompt"))
	p.Name = Tag.Choice
	p.KeyboardKeyCode = if second then Enum.KeyCode.G else Enum.KeyCode.F
	p.GamepadKeyCode = if second then Enum.KeyCode.ButtonL1 else Enum.KeyCode.ButtonY
	p.UIOffset = Vector2.new(0, if second then SPACING * 2 else SPACING)
	p.MaxActivationDistance = S.Distance
	p.HoldDuration = S.HoldDuration
	p.RequiresLineOfSight = false
	p:SetAttribute(A.Occupant, owner.UserId)
	p:AddTag(Tag.Choice)
	p.Parent = point
	return p
end

local function partner(seat: Seat): Seat?
	local ref = seat:FindFirstChild(N.Ref.Partner)
	local other = if ref ~= nil and ref:IsA("ObjectValue") then ref.Value else nil
	return if other ~= nil and other:IsA("Seat") then other else nil
end

local function couple(
	scope: Shared.Lifetime,
	seat: Seat,
	other: Seat,
	p: ProximityPrompt,
	toggle: (callback: () -> ()) -> ()
)
	local side = seat:GetAttribute(A.Side)
	assert(type(side) == "number", "Residence93Seats: pair has no side")
	local function show()
		local asked = seat:GetAttribute(A.Pair) == true
		local lean = Rules.lean(side, asked, other:GetAttribute(A.Pair) == true)
		seat:SetAttribute(A.Lean, lean)
		p.ActionText = if asked then "LEAN AWAY" else "LEAN CLOSER"
		p.ObjectText = if asked and lean == 0 then "WAITING" else ""
		p.Enabled = other.Occupant ~= nil
	end
	toggle(function()
		seat:SetAttribute(A.Pair, seat:GetAttribute(A.Pair) ~= true)
	end)
	scope:add(seat:GetAttributeChangedSignal(A.Pair):Connect(show))
	scope:add(other:GetAttributeChangedSignal(A.Pair):Connect(show))
	scope:add(other:GetPropertyChangedSignal(PROP.Occupant):Connect(function()
		seat:SetAttribute(A.Pair, nil)
		show()
	end))
	show()
end

local function sit(
	scope: Shared.Lifetime,
	seat: Seat,
	pose: Shared.Pose,
	point: Attachment,
	owner: Player,
	check: Shared.Measure
)
	local function toggle(p: ProximityPrompt, callback: () -> ())
		scope:add(p.Triggered:Connect(function(player: Player)
			if player == owner then
				local humanoid = check(player, p, point, seat)
				if humanoid ~= nil and seat.Occupant == humanoid then
					callback()
				end
			end
		end))
	end
	seat:SetAttribute(A.Pose, if pose == P.Sleep then P.Sit else pose)
	seat:SetAttribute(A.Occupant, owner.UserId)
	seat:AddTag(Tag.Rest)
	scope:add(function()
		seat:RemoveTag(Tag.Rest)
		seat:SetAttribute(A.Occupant, nil)
		seat:SetAttribute(A.Pair, nil)
		seat:SetAttribute(A.Lean, nil)
		seat:SetAttribute(A.Pose, nil)
	end)
	if Rules.canRest(pose) then
		local p = choice(scope, point, owner, false)
		local function describe()
			local upright = seat:GetAttribute(A.Pose) == P.Sit
			p.ActionText = if upright then WORDS[pose] else "SIT UP"
			if pose == P.Sleep then
				p.ObjectText = if upright then "SEATED" else "SLEEPING"
			end
		end
		describe()
		toggle(p, function()
			seat:SetAttribute(A.Pair, nil)
			seat:SetAttribute(A.Pose, if seat:GetAttribute(A.Pose) == P.Sit then pose else P.Sit)
			describe()
		end)
	end
	local other = partner(seat)
	if other ~= nil then
		local p = choice(scope, point, owner, true)
		couple(scope, seat, other, p, function(callback)
			toggle(p, callback)
		end)
	end
end

-- A deep bath rim, a water sheet or a raised footrest can cover the
-- usual chest-height point. Lift just these offers and their occupant
-- controls by one more prompt height, keeping the seat centre and reach.
local function height(seat: Seat, pose: Shared.Pose): number
	local half = seat.Size.Y / 2
	local raised = pose == P.Soak
	if pose == P.Recline then
		local incline = seat:GetAttribute(A.LongPad)
		raised = seat.Position.Y + half < Kit.Residence.GroundY or (type(incline) == "number" and incline > 0)
	end
	return half + (if raised then 2 else 1) * S.PromptHeight
end

local function bind(scope: Shared.Lifetime, seat: Seat, pose: Shared.Pose, check: Shared.Measure)
	local point = scope:add(Instance.new("Attachment"))
	point.Name = S.PointName
	point.Position = Vector3.yAxis * height(seat, pose)
	point.Parent = seat
	local p = Instance.new("ProximityPrompt")
	p.Name = S.Name
	p.MaxActivationDistance = S.Distance
	p.ActionText = if pose == P.Sleep then S.ActionText else WORDS[pose]
	p.HoldDuration = S.HoldDuration
	p.RequiresLineOfSight = S.LineOfSight
	Shared.Offers.publish(p, Shared.Seats.shown(seat))
	p:AddTag(Tag.Offer)
	p.Parent = point
	local sitting = Shared.Scope.new()
	local function refresh()
		Shared.Offers.publish(p, Shared.Seats.shown(seat))
	end
	local function occupant()
		sitting:clean()
		refresh()
		local humanoid = seat.Occupant
		local body = if humanoid ~= nil then humanoid.Parent else nil
		local owner = if body ~= nil and body:IsA("Model") then Players:GetPlayerFromCharacter(body) else nil
		if owner ~= nil then
			sit(sitting, seat, pose, point, owner, check)
		end
	end
	scope:add(p.Triggered:Connect(function(player)
		local humanoid = check(player, p, point, seat)
		if humanoid ~= nil and humanoid.SeatPart == nil and Shared.Seats.shown(seat) then
			seat:Sit(humanoid)
		end
	end))
	scope:add(function()
		sitting:clean()
	end)
	scope:add(seat:GetPropertyChangedSignal(PROP.Disabled):Connect(refresh))
	scope:add(seat:GetPropertyChangedSignal(PROP.Occupant):Connect(occupant))
	occupant()
end
-- Hall benches predate the fitted controls and remain in the saved
-- structure. Use their actual seats without stamping them in Edit.
local ART = table.freeze({ Root = "Art", Walk = "Promenade", Bench = "Bench" })
local function retained(root: Instance): { Seat }
	local seats: { Seat } = {}
	local art = root:FindFirstChild(ART.Root)
	local walk = if art ~= nil then art:FindFirstChild(ART.Walk) else nil
	if walk ~= nil then
		for _, part in walk:GetDescendants() do
			local parent = part.Parent
			if
				part:IsA("Seat")
				and parent ~= nil
				and parent.Name == ART.Bench
				and not part:HasTag(Tag.Seat)
				and part:FindFirstChild(S.PointName) == nil
			then
				table.insert(seats, part)
			end
		end
	end
	return seats
end

return table.freeze({ bind = bind, retained = retained })
