---
name: moonlight-onboarding
description: Walk a new developer through joining the Moonlight project (machine setup, what to read, the roles and their skills, which Roblox places to open and confirm, how Rojo is served and connected, how work flows). Use when someone is new to the project, asks how to get started or onboard, or asks which skills, places or Rojo steps they need.
---

# Moonlight onboarding

The guide is `docs/ops/onboarding.md`; read it section by section and walk the developer through it in order. This skill
is the order of work and its limits.

**You only read and explain.** You never install anything, start, move or stop a Rojo serve, or write to a place
(no `execute_luau`, no `places.sh serve`). You tell the developer what to do, or which role skill does it: setup is
`/moonlight-developer-install`, serves are the director's (`/moonlight-director`).

1. **Setup.** Ask whether the machine is set up. If not, or unsure, hand over to `/moonlight-developer-install`, which
   checks every tool against its pin in `docs/ops/setup.md`. Continue once setup.md's "Verify" passes, apart from its
   Rojo plugin check, which needs a running serve and is finished at step 5.
2. **What the project is.** Give the reading order from onboarding.md section 2. For `Workspace.README` (mirror
   `studio/Workspace.README.lua`) give CLAUDE.md's section list command and the sections to read first; never read
   or ask anyone to read the whole file.
3. **Roles.** Show the skills table from onboarding.md section 3 and ask what the developer will do. Running the
   project means taking the director role.
4. **Places.** Read the `DIR` and `PLACE` arrays in `tools/director/places.sh` now; never quote a port or placeId from
   memory. Tell the developer to open MOONLIGHT (placeId `104997607967276`) and the test places the work needs (zero is
   fine), with what each is for (onboarding.md section 4). Then confirm them: load the tool with ToolSearch
   (`select:mcp__Roblox_Studio__list_roblox_studios`), call `list_roblox_studios`, and match each open window to
   its placeId from the table. Report any place that is missing or unexpected; never pick by name or position.
5. **Rojo.** Explain onboarding.md section 5: the director serves with `tools/director/places.sh`; the developer
   connects the Rojo plugin in each open place to `localhost` and that place's port, with Two-Way Sync off. If no
   director is running, the next step is `/moonlight-director`, which starts the serves and asks for the connect. Once
   the plugin connects, setup.md's last "Verify" check is done. The read-only `places.sh status` shows what is served.
   Name the quirks (a vanishing folder, the probe file, the size compare) and why the main checkout is never written
   to.
6. **How work flows and the rules.** Summarize onboarding.md sections 7 and 8 in a few lines, with their links.
7. **Next.** Go through the first-day checklist, mark what is done, and name the role skill to invoke next:
   `/moonlight-director` to run the project, `/moonlight-designer` to design with the user, `/moonlight-reviewer` for
   a review, `/moonlight-playtest` before a Play run.

If onboarding.md is wrong or out of date against the doc it points to, say what differs and fix onboarding.md in the
same turn (improvements become rules at once).
