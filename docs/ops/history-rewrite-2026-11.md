# History rewrite, 2026-11-02

A dated record. On 2026-11-02 the user had screen captures removed from the
whole git history: they are local diagnostic files, not project assets
([captures.md](captures.md) "Captures are ephemeral").

## What was removed

- Every `.png`/`.jpg`/`.jpeg` under `docs/*-captures/` (other files there,
  such as the two context SVGs and the fitout `.md`, were kept).
- All of `docs/feedback-screenshots/`.
- The old versions of `plans/sky-junction-c3.png`; the version at the rewrite
  is kept.

Kept as committed images: `docs/ui-spec/` (the HUD spec and its icon SVGs),
`reference-images/`, the images in `docs/detail-notes/`, and the plan render.
No Git LFS. The pack went from 287 MB to about 55 MB.

The same rewrite set every commit's author and committer address
`kyle.saburao@gmail.com`, `kyle@Monitor.local` and `nekeinno@gmail.com` to the user's GitHub
noreply address, since GitHub declines pushes that publish a private address.
Commits that then became identical (copies that differed only in that
address) are now one commit, so the map sends several old hashes to the same
new one.

## Commit hashes

Every commit was kept (empty commits included), so commit counts, including
the count in the STAFF panel's build version, are unchanged; every hash
changed. The rewrite also updated hashes in commit messages, and one commit
after it updated the hashes in tracked files. Old hashes elsewhere (chats,
the live place's `BuildVersion`, external notes) map to new ones through
[`history-rewrite-2026-11-commit-map.txt`](history-rewrite-2026-11-commit-map.txt)
(one `old new` pair per line, full hashes).

Branches already merged into main were deleted before the rewrite. The
map's old hashes are the ones from before the rewrite. A bare
mirror of the history before the rewrite (with the captures, the old hashes
and every branch) is at
`~/Documents/MOONLIGHT-archive/DALBIT-pre-rewrite-2026-11.git` on the user's
machine; it is not on GitHub.

## Other clones

A clone made before the rewrite must not push: it would bring the removed
images back. Re-clone, or reset its branches to the rewritten ones.
