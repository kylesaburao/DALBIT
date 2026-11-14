//! `numerics`: the check of the scene-numerics package (brief 45), a byte-parity port of
//! `python3 docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py --check [--plain] [--first]`. Run through
//! its wrapper from inside the repo (the repo is the working folder's git top folder; `luau` on PATH):
//!
//! ```text
//! tools/rs/bin/numerics check [--plain] [--first]
//! tools/rs/bin/numerics state [--plain]
//! ```
//!
//! The contract:
//! - `check` writes nothing. It prints, on stdout, a `NOTE` when the manifest was generated on native Luau, the
//!   compiler's own lines and a `PHASE parse record start transport_bytes=N` / `... done seconds=S` pair per record, a
//!   `PHASE kit read <path> hashes the whole Kit text: <reason>` line per read function whose closure Kit's text can't
//!   bound, then `PASS scene numerical package: exact inputs, keys, scene stages and file hashes current`, exit 0; or,
//!   on stderr, `FAIL scene numerical package: <message>` with the Python's message (its `str()` of the error), exit 1.
//!   `--plain` runs luau on its plain interpreter and fails on a manifest not generated plain; `--first` checks a
//!   first-song scope. Every line but the PHASE seconds is the Python's byte for byte.
//! - `state` prints the inputs the check computes, one JSON object: `dependencies` (each input's digest by path) and
//!   `sourceDigest` (both on the saved Kit reads' digest), and `kitReads` (the current digest of each saved read path).
//! - The pieces, one module each: the Python semantics the messages and comparisons need (`py`, `pyjson`, `error`),
//!   the input state and its per-file digest seam (`deps`: [`deps::FileDigest`], [`deps::raw_digest`] today), Kit's
//!   tokens and the read digests (`tokens`, `kitreads`), the compiler run (`compiler`, through `luaubundle`), the
//!   generated folder (`inventory`) and the check itself (`check`); the paths and names under their Python names
//!   (`names`).

pub mod check;
pub mod compiler;
pub mod deps;
pub mod error;
pub mod inventory;
pub mod kitreads;
pub mod names;
pub mod py;
pub mod pyjson;
pub mod tokens;
