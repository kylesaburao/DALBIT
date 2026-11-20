//! The Creator dashboard's asset export. Columns are found by their header names, in any order, so the 3-column and
//! 5-column exports both read; the other columns (`Date Modified`, `Creator`) are never read. A bulk import of an FBX
//! makes a `Model` row and a `Mesh` row of the same name (and an `Image` row per PNG): the list's type picks the row.
//! The text filter replaces a name it dislikes with `#`, one for each character.

use crate::error::Error;

/// The name column's header.
pub const NAME_HEADER: &str = "Name";
/// The id column's header.
pub const ID_HEADER: &str = "Asset ID";
/// The type column's header.
pub const TYPE_HEADER: &str = "Asset Type";
/// What the filter writes for each character of a name it replaced.
pub const FILTER_MARK: char = '#';
/// The type of the Model rows a bulk import makes beside each Mesh row.
pub const MODEL: &str = "Model";

/// One exported asset.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Asset {
    /// Its name, filtered or not.
    pub name: String,
    /// Its asset id, digits.
    pub id: String,
    /// Its type: `Mesh`, `Model`, `Image` and so on.
    pub kind: String,
}

impl Asset {
    /// Whether the filter replaced any of the name.
    pub fn filtered(&self) -> bool {
        self.name.contains(FILTER_MARK)
    }
}

/// The assets of the export `text` (the file `file`, for messages). A quoted field is refused: names are plain CamelCase.
pub fn parse(text: &str, file: &str) -> Result<Vec<Asset>, Error> {
    let text = text.strip_prefix('\u{feff}').unwrap_or(text);
    let mut lines = text.lines().enumerate().filter(|(_, line)| !line.trim().is_empty());
    let Some((_, header)) = lines.next() else {
        return Err(Error::format(file, 0, "empty"));
    };
    let columns: Vec<&str> = header.split(',').map(str::trim).collect();
    let find = |wanted: &str| {
        columns
            .iter()
            .position(|column| *column == wanted)
            .ok_or_else(|| Error::format(file, 1, format!("the header has no {wanted:?} column")))
    };
    let (name_at, id_at, kind_at) = (find(NAME_HEADER)?, find(ID_HEADER)?, find(TYPE_HEADER)?);
    let mut assets = Vec::new();
    for (index, line) in lines {
        let number = index + 1;
        if line.contains('"') {
            return Err(Error::format(file, number, "a quoted field"));
        }
        let fields: Vec<&str> = line.split(',').map(str::trim).collect();
        let field = |at: usize| {
            fields
                .get(at)
                .copied()
                .ok_or_else(|| Error::format(file, number, "fewer fields than the header"))
        };
        let id = field(id_at)?;
        if id.is_empty() || !id.bytes().all(|byte| byte.is_ascii_digit()) {
            return Err(Error::format(file, number, format!("asset id {id:?} is not digits")));
        }
        assets.push(Asset {
            name: field(name_at)?.to_owned(),
            id: id.to_owned(),
            kind: field(kind_at)?.to_owned(),
        });
    }
    Ok(assets)
}
