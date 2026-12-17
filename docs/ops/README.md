# Operating docs: the index

Each topic doc is opened on demand, when the task needs it. Start from your
role's entry doc: [`BUILDER.md`](../BUILDER.md) or
[`DIRECTOR.md`](../DIRECTOR.md); anyone else starts at
[`HANDOFF.md`](../HANDOFF.md). The process rules at the top of the entry docs
override anything in the topic docs.

| Doc | Open when |
|---|---|
| [setup.md](setup.md) | when you set up a fresh machine: the required tools and their pins, the optional ones (Docker, WSL, Blender), the checks |
| [onboarding.md](onboarding.md) | when you are new to the project: the ordered path from setup to a first change (roles and their skills, the places, Rojo, how work flows) |
| [rules.md](rules.md) | before your first build or code change in a phase, or when writing a brief: the binding build rules |
| [architecture.md](architecture.md) | before adding a module, a remote or shared state to a system, or splitting or retiring a file: the nine patterns |
| [studio-mcp.md](studio-mcp.md) | before your first Studio call in a session (picking the instance by placeId, the three windows), or when a Studio tool behaves oddly |
| [place.md](place.md) | before your first place write, swap, Play run or Studio restart; the director's access to the place |
| [rojo.md](rojo.md) | when a module or the README must reach the place, when the director starts or resumes, or when the plugin drops |
| [container.md](container.md) | when you start the Linux container, connect Studio to it, run a builder inside it, or set the repo up on a Windows host |
| [two-machines.md](two-machines.md) | when work runs on more than one machine (any session can start on any machine): splitting heavy work, the one MOONLIGHT holder, one machine per test place |
| [build.md](build.md) | when you write Build or Context code, or build, rebuild or swap in the place |
| [plan.md](plan.md) | before any layout or context change, and to reproduce the plan checks |
| [gates.md](gates.md) | when you run or read a gate: snapshots and `.sums`, locks, joints and coplanar faces, walkability, seat response, clearances, audio, streaming |
| [release-check.md](release-check.md) | before a publish: the clean two-session Play run in MOONLIGHT and the user's publish checklist |
| [adding-music.md](adding-music.md) | when a music track is added to or removed from a playlist: the asset, the audition, ECLIPSE's cue map and its gate before a save or publish |
| [audio-audition.md](audio-audition.md) | when the user wants to audition the music and sound assets: every id by zone with a store link and length |
| [captures.md](captures.md) | before you take, save or send a capture |
| [ui-loop.md](ui-loop.md) | when a screen UI (panel, HUD, prompts) is new or reworked: research, design with a judge, build, verify against captures |
| [massing.md](massing.md) | when a design question is about shape, mass, proportion or skyline: block massing models in a scratch place, captured for the user |
| [questions.md](questions.md) | when you have a question or proposal for the user, when an answer arrives, or when the director updates the user; how the user works |
| [merge-and-record.md](merge-and-record.md) | when you merge into main, commit, record the phase or report; who owns which file |
| [subagents.md](subagents.md) | before you delegate work, or when your own context grows |
| [codex.md](codex.md) | when directing or delegating in Codex, or maintaining shared roles and skills |
| [briefs.md](briefs.md) | (director) when you write or amend a brief, start, release, move or hold a builder |
| [review.md](review.md) | (director) when a builder reports a phase or a fix as done |
| [`COMPACTION.md`](../COMPACTION.md) | when the user asks to compact a session, or after an auto-compaction |
| [`PAUSE.md`](../PAUSE.md) | when the user says pause, stop or resume |

Reference, not procedure:

- [`STATE.md`](../STATE.md): what each phase built, the live snapshot numbers,
  the open items.
- [`DIRECTOR-HANDOFF-history.md`](../DIRECTOR-HANDOFF-history.md): the
  director's earlier live states and dated log.
- [`docs/detail-notes/rojo-setup.md`](../detail-notes/rojo-setup.md): how the
  Rojo project was designed and proved.
- [`docs/dashboard/README.md`](../dashboard/README.md): the dashboard update
  recipe.

## Where old section names went

Briefs, notes and DECISIONS cite sections by their old names. They are now
here:

| Old reference | Now |
|---|---|
| BUILDER.md "Process rules" | unchanged, at the top of [`BUILDER.md`](../BUILDER.md) |
| BUILDER.md "Start", "You are an orchestrator for your phase" | [`BUILDER.md`](../BUILDER.md); details in [subagents.md](subagents.md) |
| BUILDER.md "Using Roblox Studio" | [place.md](place.md) |
| BUILDER.md "Starting Rojo" | [rojo.md](rojo.md), "Connected, and reconnecting" |
| BUILDER.md "Restarting Studio" | [place.md](place.md), "Restarting Studio" |
| BUILDER.md "Play mode and captures" | [place.md](place.md), "Play mode", and [captures.md](captures.md) |
| BUILDER.md "What you own", "Commit, push, report" | [merge-and-record.md](merge-and-record.md) |
| BUILDER.md "Talking to the director and the user" | [`BUILDER.md`](../BUILDER.md), "The loop", and [questions.md](questions.md) |
| BUILDER.md "Values and code" | [rules.md](rules.md) |
| BUILDER.md "Context", "Pause" | [`BUILDER.md`](../BUILDER.md), "Open when needed" |
| DIRECTOR.md "Taking the role", "Who does what" | unchanged, in [`DIRECTOR.md`](../DIRECTOR.md) |
| DIRECTOR.md "Responsibilities" | [`DIRECTOR.md`](../DIRECTOR.md), "The loop", with details in [briefs.md](briefs.md), [questions.md](questions.md), [review.md](review.md), [merge-and-record.md](merge-and-record.md) |
| DIRECTOR.md "Studio: the director's access" | [place.md](place.md), "The director's access" |
| DIRECTOR.md "Handoff rules" 1, 3, 5 | [briefs.md](briefs.md) |
| DIRECTOR.md "Handoff rules" 2, "What each handoff file holds" | [merge-and-record.md](merge-and-record.md) |
| DIRECTOR.md "Handoff rules" 4 | [`COMPACTION.md`](../COMPACTION.md) |
| DIRECTOR.md "Binding rules every brief repeats" | [rules.md](rules.md), [subagents.md](subagents.md), [briefs.md](briefs.md) |
| DIRECTOR.md, HANDOFF.md "How the user works" | [questions.md](questions.md) |
| HANDOFF.md "Rules that bind future work" | [rules.md](rules.md) |
| HANDOFF.md "Current state" | [`STATE.md`](../STATE.md) |
| TOOLING.md sections | the table in [`TOOLING.md`](../TOOLING.md) |
| DIRECTOR-HANDOFF.md sections before the 2026-10-30 live state | [`DIRECTOR-HANDOFF-history.md`](../DIRECTOR-HANDOFF-history.md) |
