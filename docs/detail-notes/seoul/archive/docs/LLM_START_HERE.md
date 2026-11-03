# LLM 3D reconstruction: reading order

1. `../geometry/scene_index.json` — the nine semantic groups, files, object counts, and all object roles.
2. `RECONSTRUCTION_FOR_LLM.md` — non-negotiable venue geometry, exact coordinate conventions, construction types, reconstruction checks.
3. `../geometry/scene.schema.json` — formal geometry-field contract by `kind`.
4. `../geometry/chunks/<group>.ndjson` — full metric object records for exactly one group at a time.
5. `../geometry/scene.json` — complete canonical scene including catalog, labels and object records (about 1.2 MB).
6. `../geometry/scene.glb` or `scene.obj`/`.mtl` — triangle meshes for visual cross-check and 3D import.

**For each object:** carry over `id`, `parent_group`, `role`, `kind`, `geometry`, `material`, `tags`, `physical`, and metadata; reconstruct by analytic/parametric geometry when possible. Keep curves/points as curves/points rather than substituting meshes. Preserve metres and Z=0 at street grade. Do not move parts to match exploded illustrations: those are diagrammatic.

**Validation:** All nine group chunks concatenate to exactly 1,806 distinct IDs; 11 full-resolution sheets exist; the center arena floor top is Z=0; ten DJ counters face out from inside the parapet; eight production compounds and six independent ring-support columns exist.

These are concept objects, not engineered-for-construction load or crowd certificates.
