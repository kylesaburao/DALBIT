//! `idfill`, the upload id fill (tools/rs/README.md "idfill"; docs/prompts/83-tools-over-agents.md item 4). The user
//! bulk-imports an upload list's files, exports the Creator dashboard's asset CSV, and this fills the list's id column
//! from it, so no helper reads ids by hand.
//!
//! - [`csv`]: the Creator export's rows (`Name`, `Asset ID`, `Asset Type`, found by header name);
//! - [`list`]: an upload list (`upload_list.tsv` or `.md`: `upload name`, `type`, `id` columns) and its rewrite;
//! - [`fill`]: the matching, which never guesses;
//! - [`studio`]: the `execute_luau` snippet that reads Models' MeshIds, and the read-back of its output;
//! - [`run`]: the glue that reads the files, runs the fill and words the report;
//! - [`cli`] and [`error`].

pub mod cli;
pub mod csv;
pub mod error;
pub mod fill;
pub mod list;
pub mod run;
pub mod studio;
