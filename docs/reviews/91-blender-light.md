# Brief 91 lighting and material review

**Verdict — two findings** at 9bc283351fed0c68e40da88115e947c5ef4ab2c0, brief through item 8.

1. **High — ceiling strips glow while circulation and work surfaces stay dark.** The design asks to “Conceal task lighting at desks, under walk edges and at service faces” (docs/detail-notes/narae-data-centre-design.md:684–685). Under studio/build/Build, DataCentreFrame.luau:382–401 uses “Kit.SeoulTowers.Finish.TowerWhite” on Diffuser. DataCentreRooms.luau:114,160,237,337 and DataCentreAppliances.luau:43 use “P.Glow”. Both finishes are Neon (studio/build/Kit.luau:12795 and studio/services/ReplicatedStorage/DalbitShared/KitPalette.luau:29). Searching DataCentre*.luau for light classes, light calls and finishes found zero local light creation. The director’s TestPlace2 walk91.jpg and lounge91.jpg show bright ceiling lines above nearly black stairs, desk faces and seats. In racks91.jpg some floor receives warm light but adjacent equipment faces remain dark. Compare hall/09 Core.png, 16 Rack crossing.png and 12 South counter.png.

   **Direction** — Use Kit.light (Kit.luau:6642), distributed cool fill below trusses and separate lower aisle, walk-edge and warm task washes using existing Soffit, LobbyCeiling, Trough and CaseGlow presets and Kit.LightColorLed where appropriate (Kit:254–258,915–924). Deckhead at 16.9 m is about 56 studs above the floor, beyond Soffit’s 52 stud range (DataCentreLayout:259, Kit:59). GUST places Daylight at 13.35 m and Machine pool at 4.04 m. Preserve global Lighting, finishes and the no-per-cabinet-light rule (design:550).

2. **Medium — fixture forms are missing too.** DataCentreRooms.luau:145–163 ends the canopy with “Baffle” and “Diffuser”, and :334–340 ends the operations ceiling with “Raft” and “Slot”. The rooms lack the 22 Rice silk Hanji globes shared by GUST and Cafe and six Opal glass pendants in GUST and Operations. See hall/14 North lounge.png and room/01 South gallery.png. The rack study’s bright twin lines over the service path (rack/Service-aisle.png) have no corresponding aisle fixture in DataCentreRacks or DataCentreKitRacks. Standing under a canopy or between rows loses those close light sources and recognizable silhouettes even if ambient illumination increases.

   **Direction** — Restore those visible fixtures in native materials at the corresponding use locations. Study counts describe the references and do not specify a required emitter count.

## Independent checks

In /private/tmp/g91-delivery, git diff --name-only 9bc283351 -- studio/build docs/narae-captures returned empty despite HEAD advancing to ff08657a. Opened all files with Blender 5.3.0 -b --factory-startup --disable-autoexec and bpy.ops.wm.open_mainfile(use_scripts=False). Counted scene AREA objects with hide_render false and inspected energy, positions, material nodes and mesh names. All use Cycles, AgX and exposure 0. Viewed all 27 pinned PNGs in a reduced contact sheet and three supplied TestPlace2 night JPGs.

| Study | Area lights | Examples from the file |
|---|---:|---|
| GUST | 113 | 30 Daylight 1670 W, 4 Machine pool 253 W, 10 Canopy wash 109 W, 22 Lantern pool 24 W, 5 Dock lamp 9 W |
| NARAE | 64 | 27 Inspection 64 W, Underdeck 430 W, sky strips |
| NARAE-service-aisle | 18 | 10 Louver wash 79 W plus Linear diffuser emission strength 7 on 24 Task light and 18 Maintenance strip meshes |
| Cafe | 100 | 22 Lantern pool, 10 Canopy wash, 10 Dock lamp, product key, fill and rim |
| Engineering | 6 | Bench wash 37 W, Undercounter 16 W plus studio fill |
| Operations | 64 | 6 Reading light 48 W, 3 Warm cove 41 W, 2 Display spill 56 W plus hall lighting |

Scenes overlap. Sky, product softboxes, key and fill are artistic aids. Blender wattage cannot set Roblox brightness directly. The broad palette matches the requested pale floor, dark cases, glazed room and oak accents (DataCentreFrame:466, DataCentreKitRacks:134, DataCentreRooms:87,331,336 and KitPalette:16–31). This does not establish shader parity or approval of every detail. No Studio access, new renders or calibrated measurement. The trial’s window obstruction and night conditions limit daylight comparison. Geometry, full phase gates and live state were outside this review.
