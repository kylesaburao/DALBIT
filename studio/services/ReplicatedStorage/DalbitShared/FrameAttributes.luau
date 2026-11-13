--!strict
-- FrameAttributes: a BuildingFrame Frame (gust-sky's BuildingFrame module) carried as an instance's attributes, one
-- number attribute per field, so a server publishes the frame a reader on the client must test in (an area box's, an
-- updraft owner's) and the client reads back the very numbers the server holds (a Vector3 attribute would round them
-- to float32).
--
--   FrameAttributes.Attr.<field>           the attribute name of each Frame field (plateX, plateY, siteX, siteY, yaw, y0)
--   FrameAttributes.write(inst, f)         sets f's six attributes on inst
--   FrameAttributes.read(inst) -> (whole, Frame?)
--                                          inst's frame: (true, frame) when all six are numbers, (true, nil) when none
--                                          is set (no frame), (false, nil) when only some are set or one is not a number
-- Types: Frame (BuildingFrame.Frame's shape: plain numbers, so this module requires nothing).
-- Shared: DalbitSound's WeatherSound and WeatherPlace (the framed area boxes) and DalbitPlayer's Updraft (the edge
-- owners' frames). Owner: skygate-sky (brief 67). Offline test: tests/frameattributes.luau.
-- ModuleScript at ReplicatedStorage.DalbitShared.FrameAttributes. Mirror of
-- studio/services/ReplicatedStorage/DalbitShared/FrameAttributes.luau.
local FrameAttributes = {}

export type Frame = { plateX: number, plateY: number, siteX: number, siteY: number, yaw: number, y0: number }

FrameAttributes.Attr = table.freeze({
	plateX = "FramePlateX",
	plateY = "FramePlateY",
	siteX = "FrameSiteX",
	siteY = "FrameSiteY",
	yaw = "FrameYaw",
	y0 = "FrameY0",
})
local A = FrameAttributes.Attr

function FrameAttributes.write(inst: Instance, f: Frame)
	inst:SetAttribute(A.plateX, f.plateX)
	inst:SetAttribute(A.plateY, f.plateY)
	inst:SetAttribute(A.siteX, f.siteX)
	inst:SetAttribute(A.siteY, f.siteY)
	inst:SetAttribute(A.yaw, f.yaw)
	inst:SetAttribute(A.y0, f.y0)
end

function FrameAttributes.read(inst: Instance): (boolean, Frame?)
	local plateX, plateY = inst:GetAttribute(A.plateX), inst:GetAttribute(A.plateY)
	local siteX, siteY = inst:GetAttribute(A.siteX), inst:GetAttribute(A.siteY)
	local yaw, y0 = inst:GetAttribute(A.yaw), inst:GetAttribute(A.y0)
	if plateX == nil and plateY == nil and siteX == nil and siteY == nil and yaw == nil and y0 == nil then
		return true, nil
	end
	if
		type(plateX) ~= "number"
		or type(plateY) ~= "number"
		or type(siteX) ~= "number"
		or type(siteY) ~= "number"
		or type(yaw) ~= "number"
		or type(y0) ~= "number"
	then
		return false, nil
	end
	return true, { plateX = plateX, plateY = plateY, siteX = siteX, siteY = siteY, yaw = yaw, y0 = y0 }
end

return table.freeze(FrameAttributes)
