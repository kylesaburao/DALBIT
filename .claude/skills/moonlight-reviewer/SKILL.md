---
name: moonlight-reviewer
description: Fresh reminder of the Moonlight read-only review role. Use when the user asks for a code review (brief 32 or a branch), or when reviewing a builder's phase independently.
---

# Moonlight reviewer: reminder

Read `docs/prompts/32-code-review-whole-repo.md` (whole-codebase review) or `docs/ops/review.md` (a phase review), plus `docs/ops/rules.md` "Code quality".

- Read-only: no edits, commits, Studio calls or test runs that write. The only exception is the report file the brief names.
- Verify every finding. Quote the lines, give `path:line`, and state a concrete failure scenario, or drop the finding.
- Rank High, Medium or Low. Give one line of direction, not a fix.
- Check:
  - module separation;
  - global state;
  - single ownership of every Instance tree, attribute and remote;
  - magic strings, missing `--!strict`;
  - truthiness bugs;
  - silent failures;
  - leaked connections;
  - remotes that trust the client;
  - deprecated APIs and polling.
- A report is a claim. Reproduce what you can offline before you agree with it.
- Fixes are the user's decision; dispatch nothing from a review.
