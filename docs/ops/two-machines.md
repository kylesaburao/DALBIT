# Two machines, one main

Brief 84 item 9 (the user, 2026-11-20: "I want to later run Roblox Studio and a copy of this repo on my windows desktop
so we can offload more compute and playtests to there"). Open this when work moves between the Mac and the Windows
desktop, or when you direct on the desktop. Setting the desktop up: [container.md](container.md) "Windows from scratch".

## The machines

- **Two directors.** The desktop runs its own director session, a visible Claude in WSL2, with Remote Control on. It
  is a peer of the Mac director: it has its own builders and test places, and it lands its own work on main with
  `tools/land.sh`, as the Mac does. `land.sh`'s fetch, rebase and push retry already handles two directors landing at once. Both director
  sessions run with Remote Control on, since a session reaches another machine's only while both are on it.
- **MOONLIGHT has one holder: the Mac.** The holder serves 34872 with the main auto-pull and runs the MOONLIGHT turns
  and saves. The desktop never opens MOONLIGHT and never serves 34872, so in [`DIRECTOR.md`](../DIRECTOR.md) "Taking
  the role" its director confirms and serves only its own test places. Only the user moves the hold, and the old holder
  stops its 34872 serve before the new one starts its own.
- **The holder clears what can break a serve.** Its 34872 auto-pulls every landing, so the holder's director is the
  managing director in [`DIRECTOR.md`](../DIRECTOR.md) "Several directors". When `land.sh` stops a range with
  "needs the director", whichever machine made it, that director clears it and lands it.
- **Test places, one machine each.** The Mac opens TestPlace (34874), TestPlace2 (34873) and TestPlace3 (34875). The
  desktop opens TestPlace4 to TestPlace8 (34876 to 34880). Ports, checkouts and placeIds are in the PORTS table of
  `tools/director/places.sh`. A placeId is open on one machine at a time. TestPlace2's HTTP exception for the music band
  logger ([`.claude/agents/builder.md`](../../.claude/agents/builder.md) "Studio") stays on the Mac.
- **Generated pages are made on the Mac** (any `*Plan.luau` or other page a generator writes). The desktop's glibc
  rounds some float results in the last bit differently from the Mac's libm, which can move a page by a milli.
- **Nothing local crosses.** Each machine has its own clone and worktrees, machine pool, `cache/`, hold, logs and
  `/private/tmp`.
- **Keeping the desktop current.** The desktop has no auto-pull. It runs `git fetch` before branching or moving a
  checkout, and moves its test places with `places.sh move` as the Mac does ([rojo.md](rojo.md)).

## Work across machines

- **Code goes by git only.** For a Play or a run on the other machine, the sending director pushes the branch to origin
  (`git push origin <branch>`; builders still never push). It then names the branch, the sha and the task in a
  SendMessage to the other director. The receiver fetches that sha and runs it in its own worktree or test place.
- **Results come back by SendMessage:** the sha tested and the PASS and FAIL lines, quoted. Logs and captures stay on
  the machine that made them, so a report quotes the lines and describes a capture in words
  ([captures.md](captures.md)).
- **Sessions message each other, not builders.** A builder's or helper's send leaves under its director's address, and
  the reply lands with that director, which passes it on. A Remote Control session sends no delivery notice, so the
  sender never reads silence as an answer. A peer never does what was denied on the sending machine.
- **Whole builders.** A builder lives on the machine whose director started it. To move an area, the director that
  wants it starts a builder from the area file on main ([`builders/README.md`](../builders/README.md) "Replacing a
  builder").
- **Same rules.** Plays, runs and builders on the desktop follow the same docs as on the Mac. For Plays, the
  `/moonlight-playtest` skill and [studio-mcp.md](studio-mcp.md) (pick the instance by placeId). For runs,
  [`BUILDER.md`](../BUILDER.md) "Runs and waits" and "Heavy runs". For moving checkouts, [rojo.md](rojo.md).
