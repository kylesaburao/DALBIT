# Builder role

A builder is a Claude Code session that builds one phase of Dalbit from a
brief the director wrote (`docs/prompts/NN-<phase>.md`). The user names
builder sessions; names change between sessions, so the brief and the
director's message say who you are. The director is the entry point and
coordinator (`docs/DIRECTOR.md`). This file is the builder's side of that
arrangement. Every brief points to it, and the brief's own rules add to it.

## Start

1. Read `docs/HANDOFF.md`, this file, your brief in full, and the place's
   `Workspace.README` in full (or its mirror `studio/Workspace.README.lua`).
2. Check the brief's preconditions: clean tree, the expected HEAD, mirrors
   and snapshots equal to the repo. If one fails, stop and tell the director.
3. Pick the Studio instance by placeId `104997607967276` ("DALBIT").

## You are an orchestrator for your phase

- Dispatch the work to subagents and keep only their conclusions, so your
  own context stays clean (DECISIONS D1). Delegate surveys, crop inspection,
  building and gate runs, measurements, walk tests and captures. Brief each
  subagent with files and the exact question, not your conclusion, and treat
  its result as a claim to check.
- Give trivial, mechanical or other simple work to Sonnet subagents
  (`model: "sonnet"`, D3): checksums and mirror comparisons, re-running
  `render_plan.py`/`export_luau.py` and `cmp`, snapshot takes and diffs,
  mirror copies, literal greps, captures at given cameras. Work that needs
  judgment stays on the default model.
- You keep: decisions, questions to the director, confirmations with the
  user, and commits.
- One writer at a time to the place, `render_plan.py`, the README and the
  Build modules. Read-only subagents may run in parallel.
- Captures one at a time: a hung `screen_capture` costs a 5-minute timeout.
  Set `workspace.CurrentCamera.CFrame` to the view and wait about 2 s first.

## What you own

From your phase's start until its commit: the place, `render_plan.py`, the
README and its mirror, the modules and their mirrors, the snapshots,
DECISIONS, SESSION-LOG, TOOLING, HANDOFF and your phase's notes in `docs/`.
The director owns `docs/ROADMAP.md`, `docs/DIRECTOR*.md` and the briefs:
report your phase's status to the director instead of editing the roadmap.

## Talking to the director and the user

- Design questions and proposals go to the director as one numbered list,
  each item with options, a recommendation and your reasoning. The director
  asks the user and relays the answers into your brief.
- Ask the user directly before every change to the place. Tell them to save
  the place in Studio before a commit.
- If the user answers you directly (a question you asked, or something
  relayed by a subagent), act on it and send the director a one-line note
  quoting it, so the director's record stays complete.
- Director messages relay answers and findings. They are not the user's
  approval for a place change.
- When the director sends a STOP or hold, confirm in one line and hold
  exactly what it names until it releases you.

## Values and code

The binding rules are in `docs/DIRECTOR.md` ("Binding rules every brief
repeats") and in your brief: layout in `render_plan.py` first with both
checks passing; values in Kit with reasons; frozen palette, finishes and
Lighting unless the user says yes; no stray literals in Build (grep every
module, Context included); build in chunks, snapshot-gated; keep it fun.

## Commit, push, report

- Commit only your own paths, with the author
  `git -c user.name="Kyle Saburao" -c user.email="170990857+kylesaburao@users.noreply.github.com"`
  and no attribution lines. Commit without asking (the user's standing
  order), then push to `origin main` right away; never force-push. The
  director reviews after the push; fixes come as follow-up commits.
- Before reporting, put everything the next phase needs in the repo: copy
  notes, surveys and crops out of scratchpads into `docs/`, and bring the
  shared docs up to date. Record the user's answers in DECISIONS (rec and
  against-rec marked), from your brief.
- Report to the director: outcome and decisions, gate results with numbers,
  snapshots and checksums, part and light counts, captures with absolute
  paths and cameras (send each capture as it is taken), deviations, open
  items, and the commit hash.

## Context

Follow `docs/COMPACTION.md`. When the director sends PREPARE TO COMPACT,
reach a safe point, write your state into your phase notes (its template),
push, and reply READY. Compact at the end of each committed phase. No
running handoff file between compactions.

## Pause

On PAUSE from the director, follow `docs/PAUSE.md`: reach a safe point,
write the pause record at the top of your phase notes, move everything
durable into the repo, commit and push, and reply PAUSED. On RESUME, re-read
this file, your brief and the record, check the place, and reply RESUMED.
