# Start here — Claude Code / Roblox handoff

**Use `CLAUDE_ROBLOX_IMPLEMENTATION.md` as the complete, primary task prompt.** It is the full prompt provided in the chat, not a summary. The path named in that prompt remains `/Users/kyle/Downloads/Seoul_2100_Complete_Self_Contained.zip`.

Before touching the existing Roblox place: (1) inspect the project and this archive in read-only mode, (2) read `../conversation/DISCUSSION_RECORD.md` and `../conversation/DECISION_LOG.md`, (3) read `../prompts/MAIN.md`, `../docs/RECONSTRUCTION_FOR_LLM.md`, and `../geometry/scene_index.json`, (4) conduct the mandatory placement/scale/orientation/preservation interview, then (5) request approval of a concrete placement plan before writing or importing assets.

This ZIP contains everything generated during this project discussion: technical specifications, source code, semantic 3D scene and meshes, all eleven contemporary design sheets, original image references, sequential full image prompts, earlier artifact versions, raw AI image-generation concept attempts, discussion history and the **complete Roblox implementation task**. It does **not** contain the existing Roblox game repository or a valid placement decision, because neither was supplied in the current discussion.

## Archive paths after extraction

- `handoff/CLAUDE_ROBLOX_IMPLEMENTATION.md` — full executable task brief.
- `conversation/DISCUSSION_RECORD.md` — chronology of every user request and assistant deliverable; transparently reconstructed from user-visible conversation.
- `conversation/DECISION_LOG.md` — definitive constraints and priority rules.
- `prompts/MAIN.md` — detailed canonical architectural specification.
- `prompts/01_*.md` ... `11_*.md` — fully inherited, sequential image-generation prompts.
- `geometry/scene.json` — authoritative metric semantic scene.
- `geometry/scene_index.json` and `geometry/chunks/*.ndjson` — LLM-friendly incremental scene ingestion.
- `geometry/scene.glb` — mesh preview/import alternative.
- `seoul_2100_unified.py` — unified Python geometry/export/plate renderer.
- `renders/contact_sheet.png` — overview of all eleven contemporary technical sheets.
- `history/` — previous versions and raw earlier generations (historical, not authoritative).

**Critical precedence:** the stadium is at *ground level*, not midair. The skyscrapers are independent buildings with grade-connected podiums. This overrides earlier elevated-stadium artistic references included solely for provenance.

## Agent-friendly initial user instruction

> Read `handoff/CLAUDE_ROBLOX_IMPLEMENTATION.md` in full and follow the read-only reconnaissance and placement interview gates. Do not edit the Roblox project until the user answers the placement questions and approves the resulting integration plan. All architectural and 3D source content is included in this archive.
