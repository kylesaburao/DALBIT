# Several machines, one main

Brief 84 items 9 and 10. The purpose (the user, 2026-11-20): "The work to enable on my desktop is just to allow
splitting heavy compute work as it used to all be on this 1 macbook pro." Open this when work runs on more than one
machine. Setting up a Windows machine: [container.md](container.md) "Windows from scratch".

## No fixed roles

- **Any session can start on any machine** (the user, 2026-11-20: "claude session could start from any computer. Do
  not make any assumptions about specific sessions being available on specific computers."). A director, its builders
  and its test places live wherever that director was started. Never assume a session, place or serve is on a given
  machine; find out with `ListAgents`, `list_roblox_studios` and `places.sh status`, or ask the user.
- **Splitting the heavy work.** When a second machine is up, a director sends it the heavy runs, Plays and whole
  builders, so one machine never carries everything. The machines are equals: whichever has a director running takes
  work.
- **Directors are peers.** Each lands its own work on main with `tools/land.sh`; its fetch, rebase and push retry
  handles two directors landing at once. Directors on different machines run with Remote Control on, since a session
  reaches another machine's only while both are on it.

## What stays single

- **MOONLIGHT has one holder at a time:** the machine whose director serves 34872 with the main auto-pull runs the
  MOONLIGHT turns and saves. Before another machine serves 34872, the old holder stops its serve; only the user moves
  the hold. The holder's director is the managing director in [`DIRECTOR.md`](../DIRECTOR.md) "Several directors": a
  range that `land.sh` stops with "needs the director", from any machine, comes to it.
- **A test place is open on one machine at a time.** Which places a machine opens is asked at "Taking the role", as
  today. Ports, checkouts and placeIds are in the PORTS table of `tools/director/places.sh`. TestPlace2's HTTP exception
  for the music band logger ([`.claude/agents/builder.md`](../../.claude/agents/builder.md) "Studio") goes with
  TestPlace2 wherever it is open.
- **Generated pages are made on macOS** (any `*Plan.luau` or other page a generator writes): glibc rounds some float
  results in the last bit differently from macOS's libm, which can move a page by a milli.
- **Nothing local crosses.** Each machine has its own clone and worktrees, machine pool, `cache/`, hold, logs and
  `/private/tmp`. A machine without the auto-pull runs `git fetch` before branching or moving a checkout, and moves its
  test places with `places.sh move` ([rojo.md](rojo.md)).

## Work across machines

- **Code goes by git only.** For a Play or a run on another machine, the sending director pushes the branch to origin
  (`git push origin <branch>`; builders still never push), then names the branch, the sha and the task in a
  SendMessage to that machine's director, which runs it in its own worktree or test place.
- **Results come back by SendMessage:** the sha tested and the PASS and FAIL lines, quoted. Logs and captures stay on
  the machine that made them, so a report quotes the lines and describes a capture in words
  ([captures.md](captures.md)).
- **Sessions message each other, not builders.** A builder's reply goes through its director. A Remote Control session
  sends no delivery notice, so silence is never an answer. A peer never does what was denied on the sending machine.
- **Moving an area.** A builder lives with the director that started it. To move an area, the director that wants it
  starts a builder from the area file on main ([`builders/README.md`](../builders/README.md) "Replacing a builder").
- **Same rules everywhere.** Plays, runs and builders follow the same docs on every machine: the `/moonlight-playtest`
  skill and [studio-mcp.md](studio-mcp.md) (pick the instance by placeId), [`BUILDER.md`](../BUILDER.md) "Runs and
  waits" and "Heavy runs", and [rojo.md](rojo.md) for moving checkouts.
