--!strict
-- python3 studio/gates/luau_bundle.py studio/build/tests/residence_gallery_edition.luau kit studio/npc/tests/kit.luau
-- Check the paper drawings with the actual Kit stock before mounting.
local kitSrc, globals = ...
local Kit = require("../../npc/tests/kitload").load(kitSrc, globals, require("../Plan"))
local Gallery = require("../Build/ResidenceGalleryPlan")
local Edition = require("../Build/ResidenceGalleryEdition")
local d, scale = Kit.Detail, Kit.DataCentre.MetresPerStud
local rebate = d.ART_GAP * scale
local leaf, line = d.SEAM_W * scale / 2, d.BRASS_LINE_D * scale
local archived = 0
local count, frames, deepest = 0, 0, 0
for i, bay in Gallery.bays do
	for _, n in Edition.inventory(bay, rebate) do
		archived += n
	end
	local papers = Edition.papers(bay, i, rebate)
	assert(#papers == (if bay.medium == "diptych" then 2 else 1), bay.name)
	local right = -bay.width / 2
	for _, p in papers do
		frames += 1
		assert(p.w < p.width - 2 * rebate and p.h < bay.height - 2 * rebate, bay.name .. " mat")
		local turn = if #papers == 2 then math.sign(p.x) else 1
		assert(p.hand == turn * (if i % 2 == 0 then -1 else 1), bay.name .. " orientation")
		assert(p.x - p.width / 2 >= right - d.JOINT_TOL * scale, bay.name)
		right = p.x + p.width / 2
		assert(right <= bay.width / 2 + d.JOINT_TOL * scale, bay.name)
		local marks = Edition.marks(bay, p, leaf)
		assert(#marks > 0, bay.name)
		for _, m in marks do
			local label = bay.name .. "." .. m.name
			assert(Kit.Palette[m.colour] ~= nil, label)
			assert(m.w > 0 and m.h > 0 and m.layer >= 0, label)
			local c, s = math.abs(math.cos(m.angle)), math.abs(math.sin(m.angle))
			assert(2 * math.abs(m.x) + c * m.w + s * m.h <= p.w, label .. " width")
			assert(2 * math.abs(m.y) + s * m.w + c * m.h <= p.h, label .. " height")
			local face = line + 2 * leaf + (m.layer + 1) * Edition.stock(bay, leaf)
			assert(face < d.PICTURE_ARM * scale, label .. " light")
			deepest = math.max(deepest, face)
			count += 1
		end
	end
end
print(
	`PASS {#Gallery.bays} gallery bays, {frames} frames, {count} inlays, {archived} archived, deepest {deepest} m from lining`
)
