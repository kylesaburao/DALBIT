# Phase dashboard: update recipe

The dashboard is https://claude.ai/artifact/6bVrYoKWYz5KAkD19gppX6 ("Dalbit
build board"), a Dashboard artifact. Its page (`index.html`) reads three
attached JSON files: `phases.json`, `budget.json` and `questions.json`.
A Sonnet subagent runs this recipe with the changed rows the director gives
it. The director spawns it once per director session, named
`dash-updater`, and reuses it for every later update with `SendMessage`
(`to: "dash-updater"`) and only the changed rows. It already holds this
recipe and the dataset versions, so a reuse costs a cached read instead of a
fresh context write. Spawn a new one only when the old one is gone (a new
director session) or its context has grown large.

1. Edit the JSON file(s) here in `docs/dashboard/` with the changed rows.
   Each file is an array of row objects; keep its keys (`phases`: order,
   phase, name, builder, status (Done / Building / Planned), review, commit,
   note; `budget`: metric, value, note; `questions`: id, topic, owner,
   detail).
2. For each changed file, upload it with the Artifact tool:
   `action: "publish"`, `url` the dashboard's, `file_path` the file,
   `asset: true` (one JSON file per call). Note the returned `/_blob/<id>`.
3. Read the dataset (ArtifactData `get`, collection `datasets`, doc_id
   `phases` / `budget` / `questions`) for its version, then `update` it with
   `if_version`: `source.url` = the new `/_blob/<id>`, and
   `updated: {at: <ISO time now>, by: "Director"}`. Keep `source.kind`,
   `name` and `format`. Pass those fields directly as `data` (`{source,
   updated}`), not wrapped in another `data` key, and read the dataset back
   to confirm the new `source.url`.
4. Only after that read-back, delete the replaced asset (Artifact `action: "delete"`, `url`, `path` =
   the old blob id).
5. Commit and push the changed JSON files.

Don't change `index.html` in a routine update. A page change is judgment
work for the director: edit `index.html` here, then write it to the store
(`files/index.html`, `{text}`) and read `data/users/me` doc `check` as the
Dashboard type's instructions say.
