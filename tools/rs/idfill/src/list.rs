//! An upload list: `upload_list.tsv` (tab-separated, a header line) or `upload_list.md` (a pipe table), written by the
//! mesh pipelines (tools/meshes/lib/export.py) with the id column blank. Columns are found by header name. Lines that
//! aren't table rows pass through a rewrite unchanged, and so does every row that gets no id.

use std::collections::BTreeMap;

use crate::error::Error;

/// The name column's header.
pub const NAME_HEADER: &str = "upload name";
/// The type column's header.
pub const TYPE_HEADER: &str = "type";
/// The id column's header.
pub const ID_HEADER: &str = "id";
/// The TSV file extension.
pub const TSV_EXTENSION: &str = "tsv";
/// The Markdown file extension.
pub const MD_EXTENSION: &str = "md";
/// The TSV's field separator.
const TAB: char = '\t';
/// The Markdown table's cell separator.
const PIPE: char = '|';

/// How a list is written.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Format {
    /// Tab-separated.
    Tsv,
    /// A pipe table.
    Markdown,
}

impl Format {
    /// The format of a file with extension `extension`, if it is one.
    pub fn of_extension(extension: &str) -> Option<Self> {
        match extension {
            TSV_EXTENSION => Some(Self::Tsv),
            MD_EXTENSION => Some(Self::Markdown),
            _ => None,
        }
    }
}

/// One upload.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Entry {
    /// The upload name.
    pub name: String,
    /// The asset type: `Mesh` or `Image`.
    pub kind: String,
    /// Its id when the list already has one.
    pub id: Option<String>,
    /// The line it is on, from 0.
    line: usize,
}

/// A parsed list.
#[derive(Debug)]
pub struct List {
    format: Format,
    lines: Vec<String>,
    id_column: usize,
    /// The uploads, in list order.
    pub entries: Vec<Entry>,
}

fn cells(format: Format, line: &str) -> Vec<String> {
    match format {
        Format::Tsv => line.split(TAB).map(|cell| cell.trim().to_owned()).collect(),
        Format::Markdown => {
            let inner = line.trim();
            let inner = inner.strip_prefix(PIPE).unwrap_or(inner);
            let inner = inner.strip_suffix(PIPE).unwrap_or(inner);
            inner.split(PIPE).map(|cell| cell.trim().to_owned()).collect()
        }
    }
}

/// Whether a Markdown line is the header's rule line (`|---|---|`).
fn is_rule(line: &str) -> bool {
    line.chars().all(|c| matches!(c, '|' | '-' | ':' | ' '))
}

/// Parses `text` (the file `file`, for messages) as a list in `format`.
pub fn parse(text: &str, format: Format, file: &str) -> Result<List, Error> {
    let lines: Vec<String> = text.lines().map(str::to_owned).collect();
    let is_row = |line: &str| match format {
        Format::Tsv => !line.trim().is_empty(),
        Format::Markdown => line.trim_start().starts_with(PIPE) && !is_rule(line.trim()),
    };
    // The exporter separates its reused-swatches table with prose. Stop
    // at the end of the upload table, keeping all following lines intact.
    let mut rows = lines
        .iter()
        .enumerate()
        .skip_while(|(_, line)| !is_row(line))
        .take_while(|(_, line)| format == Format::Tsv || line.trim_start().starts_with(PIPE))
        .filter(|(_, line)| is_row(line));
    let Some((_, header)) = rows.next() else {
        return Err(Error::format(file, 0, "no header line"));
    };
    let columns = cells(format, header);
    let find = |wanted: &str| {
        columns
            .iter()
            .position(|column| column == wanted)
            .ok_or_else(|| Error::format(file, 1, format!("the header has no {wanted:?} column")))
    };
    let (name_at, kind_at, id_column) = (find(NAME_HEADER)?, find(TYPE_HEADER)?, find(ID_HEADER)?);
    let mut entries = Vec::new();
    for (line, text) in rows {
        let fields = cells(format, text);
        let name = fields.get(name_at).map(String::as_str).unwrap_or_default();
        let kind = fields.get(kind_at).map(String::as_str).unwrap_or_default();
        if name.is_empty() || kind.is_empty() {
            return Err(Error::format(file, line + 1, "a row with no upload name or type"));
        }
        let id = fields.get(id_column).filter(|id| !id.is_empty()).cloned();
        entries.push(Entry {
            name: name.to_owned(),
            kind: kind.to_owned(),
            id,
            line,
        });
    }
    Ok(List {
        format,
        lines,
        id_column,
        entries,
    })
}

impl List {
    /// The list's text with `ids` (entry index to id) written into the id column; every other line as it was.
    pub fn render(&self, ids: &BTreeMap<usize, String>) -> String {
        let mut lines = self.lines.clone();
        for (index, id) in ids {
            let Some(entry) = self.entries.get(*index) else {
                continue;
            };
            let mut fields = cells(self.format, &self.lines[entry.line]);
            fields.resize(fields.len().max(self.id_column + 1), String::new());
            fields[self.id_column] = id.clone();
            lines[entry.line] = match self.format {
                Format::Tsv => fields.join(&TAB.to_string()),
                Format::Markdown => format!("{PIPE} {} {PIPE}", fields.join(&format!(" {PIPE} "))),
            };
        }
        let mut text = lines.join("\n");
        text.push('\n');
        text
    }
}
