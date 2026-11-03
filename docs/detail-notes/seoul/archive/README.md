# SEOUL 2100 — THE CONVERGENCE
## Complete project + conversation + Claude/Roblox implementation handoff

**This is the corrected whole-project archive.** It includes the accumulated discussion, the *complete Claude Code Roblox implementation prompt*, the authoritative Seoul 2100 architectural brief, eleven sequential image prompts, source images, rendered architectural plates, 3D scene geometry, runnable Python source, all associated documentation, and archived earlier versions.

**First read:** `START_HERE.md` → `handoff/CLAUDE_ROBLOX_IMPLEMENTATION.md` → `conversation/DISCUSSION_RECORD.md` → `conversation/DECISION_LOG.md` → `prompts/MAIN.md` → `docs/RECONSTRUCTION_FOR_LLM.md`.

**Claude prompt at archive root:** `CLAUDE_ROBLOX_IMPLEMENTATION.md` (same complete prompt as the copy under `handoff/`).

## What's included

| Directory / file | Contents |
|---|---|
| `START_HERE.md` | How to use this full project archive; mandatory stop-gates |
| `CLAUDE_ROBLOX_IMPLEMENTATION.md` | Complete 15-section Claude Code implementation prompt, including user interview about placement |
| `handoff/` | Same complete prompt plus practical agent entrypoint |
| `DISCUSSION.md`, `conversation/` | Chronological record of all user requests, assistant deliverables, superseded decisions, full decision log and outstanding integration choices |
| `MAIN.md`, `prompts/` | Final architectural master brief, eleven numbered image-generation prompts that embed MAIN verbatim, reference index and all eight original images |
| `seoul_2100_unified.py` | Single deterministic source scene/plate generator |
| `geometry/` | Canonical scene.json; JSON Schema; scene index; 9 LLM chunk groups; scene.ndjson; scene.glb; scene.obj and scene.mtl |
| `renders/` | Eleven final 3000×1920 technical plates and contact sheet |
| `docs/` | Machine-readable 3D reconstruction contract, renderer manual, original render manifest |
| `history/` | **All available previous ZIP deliverables**, earlier renderers, interim prompt bodies and eight raw AI collage outputs |
| `requirements*.txt` | Python dependencies; environment-specific packages are not vendored |
| `MANIFEST.json`, `SHA256SUMS` | Complete file inventory and integrity checks |

## Primary architectural constraints

- Fictional Seoul in 2100; three distinct supertalls and a circular multi-purpose standing concert/rave stadium.
- **Entire arena is ground-level** at Z=0 metric; foundations and subgrade service levels, not a suspended midair platform.
- Approx. 150 m arena, 10,000-person *conceptual standing* audience, no grandstands or front stage.
- Approx. 24 m diameter central platform at +2.5 m; ten DJ stations at 36-degree spacing, with counters on the **inside** of a continuous 1.2 m parapet and performers facing radially **outward**.
- Eight permanent roughly 25 m high fenced speaker/lighting/laser/haze towers in ~8×10 m technical compounds.
- Roughly 56 m overhead annular event rig at +32 m with **independently founded support columns** and credible truss load paths.
- Three skyscraper cores are independent; grade-level podium and circulation integration, not using the towers as stadium-supporting stilts.
- This is conceptual geometry and technical visualization, not certified structural, life-safety, acoustic or laser engineering.

## Existing Roblox place / placement is NOT included

This ZIP contains neither the user's existing Roblox repository nor their desired in-place world coordinates. The Claude prompt explicitly requires read-only project reconnaissance, then an **interview** about exact placement, scale, orientation, current-asset preservation and performance, followed by explicit approval of the placement plan **before making edits**. Never assume a location.

## Regeneration

From the extracted root (Python 3.10+):

```bash
python -m pip install -r requirements.txt
python seoul_2100_unified.py --all --output regenerated
```

For GLB export:

```bash
python -m pip install -r requirements-glb.txt
python seoul_2100_unified.py --all --glb --output regenerated
```

Rendering source scene outputs and images requires installed open-source Python dependencies, not network services or proprietary CAD. Refer to `docs/RENDERER_README.md` and `docs/RECONSTRUCTION_FOR_LLM.md` for the exact scene format and output behavior.

## Discussion transcript fidelity

`conversation/DISCUSSION_RECORD.md` reconstructs every visible user request in this project thread and summarizes assistant output with direct paths to the complete supplied prompts and artifacts. It is **not represented as a raw message-ID-perfect ChatGPT export**; such an export was not available here. To avoid losing substantively important text, the full Claude implementation prompt, final master prompt, all eleven full image prompts, technical docs and every available past artifact are included as their own files.

## Security & integrity

Inspect executable files before running them, especially historical scripts. `MANIFEST.json` and `SHA256SUMS` cover every package file except the checksum files themselves. `history/` is reference only; don't execute or import from it as the main project pipeline. Use normal ZIP extraction protections against traversal and overwrites when consuming unknown archives.
