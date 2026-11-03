# Seoul 2100 — The Convergence | Complete Image Prompt Archive

This ZIP contains **11 sequential, fully self-contained image-generation prompts**, a comprehensive architectural brief, and the **eight original user-supplied reference PNG images**. The eleven prompts cover the entire scheme discussed: the future-Seoul three-supertall megastructure and 150 m circular, all-standing, 360-degree stadium; ten-DJ parapet; eight permanent fenced production towers; 56 m overhead annular rig; structural and service systems; operational plans; exterior and interior architectural photography; and one final competition presentation board.

## How to run the sequence

1. Read [`MAIN.md`](MAIN.md) for the canonical design language and dimensions. It is already included **verbatim as the very first bytes of every numbered prompt**, so no separate copy/paste of it is needed.
2. Start with [`01_stadium_master_plan.md`](01_stadium_master_plan.md) and provide the eight original images from `references/` as the visual reference set. Generate its image. Save it as `outputs/01_stadium_master_plan.png`.
3. Next open prompt `02_...md` and attach the actual generated PNG from step 01, along with relevant original references. Generate and save output 02.
4. Repeat in ascending sequence through stage 11. **Each prompt requires ALL previously generated outputs**, not just the immediately prior image. These outputs **do not already exist in the archive**: they are created by running the prompts. If your image generator limits reference count, use an image-capable tool/workflow that can genuinely accept the required references rather than pretending the images were supplied.
5. Keep accepted images and their coordinates unchanged; later image tasks render the same building in additional technical, operational, and cinematic views. The final 11th prompt explicitly requires outputs 01–10 and assembles the result into a coherent architectural board.

**Important:** The file names and markdown links under `outputs/` describe future generated image assets; no images have been generated for these 11 steps as part of this archive. The only actual PNGs inside the ZIP are the eight *source/reference images*. Image generation is not a substitute for CAD, BIM, structural calculations, crowd life-safety analysis, laser compliance assessment or acoustic modeling.

## Numbered prompt index

| Step | Prompt file | Purpose | Required input images | Output image |
|---|---|---|---|---|
| 01 | [`01_stadium_master_plan.md`](01_stadium_master_plan.md) | Architectural master floor plan | 8 source PNGs | `outputs/01_stadium_master_plan.png` |
| 02 | [`02_circular_dj_platform.md`](02_circular_dj_platform.md) | Ten-DJ platform construction and architecture | All prior 1 output image(s) | `outputs/02_circular_dj_platform.png` |
| 03 | [`03_permanent_production_tower.md`](03_permanent_production_tower.md) | Permanent speaker, light, laser, and fog tower | All prior 2 output image(s) | `outputs/03_permanent_production_tower.png` |
| 04 | [`04_overhead_rigging_plan.md`](04_overhead_rigging_plan.md) | Overhead annular rigging plan | All prior 3 output image(s) | `outputs/04_overhead_rigging_plan.png` |
| 05 | [`05_stadium_structural_section.md`](05_stadium_structural_section.md) | Structural stadium section | All prior 4 output image(s) | `outputs/05_stadium_structural_section.png` |
| 06 | [`06_exploded_engineering_axonometric.md`](06_exploded_engineering_axonometric.md) | Exploded systems axonometric | All prior 5 output image(s) | `outputs/06_exploded_engineering_axonometric.png` |
| 07 | [`07_show_systems_coverage.md`](07_show_systems_coverage.md) | Audio/lighting/atmosphere/control engineering | All prior 6 output image(s) | `outputs/07_show_systems_coverage.png` |
| 08 | [`08_circulation_and_services.md`](08_circulation_and_services.md) | Crowd operations, egress and below-floor services | All prior 7 output image(s) | `outputs/08_circulation_and_services.png` |
| 09 | [`09_three_supertalls_exterior.md`](09_three_supertalls_exterior.md) | Three-supertall exterior architecture | All prior 8 output image(s) | `outputs/09_three_supertalls_exterior.png` |
| 10 | [`10_immersive_audience_interior.md`](10_immersive_audience_interior.md) | Audience-level concert architectural visualization | All prior 9 output image(s) | `outputs/10_immersive_audience_interior.png` |
| 11 | [`11_comprehensive_board.md`](11_comprehensive_board.md) | Final comprehensive architectural presentation board | All prior 10 output image(s) | `outputs/11_comprehensive_board.png` |

## Source prompt coverage

The eleven prompt categories from the original discussion have all been preserved and reordered **by dependency**, rather than retaining their original presentation order. The original comprehensive board is now **11**, so it can actually depend on every detailed image. The original standalone floor plan is now **01**, so the rest has a fixed master geometry. The DJ platform and permanent technical tower details come next, followed by overhead rigging, structural section, exploded axonometric, production systems, circulation, exterior, interior, and finally the board.

## Archive contents

- `MAIN.md`: the shared, detailed design thesis, dimensions, aesthetic references, permanent production infrastructure, operational constraints and chain rules.
- `01_*.md` through `11_*.md`: full prompts, each beginning with an **exact byte-for-byte copy** of `MAIN.md` and listing required preceding image outputs.
- `REFERENCES.md`: image descriptions and a source-reference index.
- `references/*.png`: the eight original user-provided visual references.

Technical dimensions and equipment organization are **conceptual design parameters**, not construction-certified engineering.
