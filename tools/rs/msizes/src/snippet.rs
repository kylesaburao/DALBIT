//! The place snippet `msizes snippet` prints (tools/rs/README.md "msizes"): Luau for `execute_luau` in Edit that lists
//! the scripts under the disk TSV's roots as place TSV rows ([`crate::tsv`]) and returns page N of the sorted rows.
//! Pure.

use crate::error::Error;
use crate::tsv::DiskTable;

/// Rows per page when `--page-size` is not given.
pub const DEFAULT_PAGE_SIZE: usize = 400;
/// The first page's number.
pub const FIRST_PAGE: usize = 1;
/// The template's field for the root list (Luau string literals).
const ROOTS_FIELD: &str = "{roots}";
/// The template's field for the first row's index.
const FROM_FIELD: &str = "{from}";
/// The template's field for the rows per page.
const COUNT_FIELD: &str = "{count}";
/// The template's field for the first line.
const HEADER_FIELD: &str = "{header}";
/// Separates the root names.
const ROOTS_SEPARATOR: &str = ", ";

/// The template's field for the folder list of [`render_folders`] (Luau string literals).
const FOLDERS_FIELD: &str = "{folders}";
/// The template's field for the hash's start value.
const OFFSET_FIELD: &str = "{offset}";
/// The template's field for the hash's prime, less its power of two.
const PRIME_LOW_FIELD: &str = "{prime_low}";
/// The template's field for the hash's prime's power of two, as a shift.
const PRIME_SHIFT_FIELD: &str = "{prime_shift}";
/// The template's field for the hash's modulus.
const MODULUS_FIELD: &str = "{modulus}";

/// The digest hash, FNV-1a 32-bit, defined once here. `hash(text)` starts at [`FNV_OFFSET`]; for each byte of the
/// text's UTF-8 it xors the byte in, then multiplies by [`FNV_PRIME`] modulo 2^32. A folder's text is its rows
/// `<name><TAB><class><TAB><size>` (the name is the last segment of the full name), sorted bytewise and joined by LF
/// with no trailing LF. The Luau of [`DIGEST_TAIL`] computes the same hash (the product split as `h << 24` plus
/// `h * (prime - 2^24)`, so no step passes 2^53), and a digest line is `<folder><TAB><row count><TAB><hash as 8
/// lower-case hex digits>`, where the folder is the scripts' parent's full name.
pub const FNV_OFFSET: u32 = 2_166_136_261;
/// The hash's prime.
pub const FNV_PRIME: u32 = 16_777_619;
/// The power of two [`FNV_PRIME`] holds: it is `1 << PRIME_SHIFT` plus a small remainder.
const PRIME_SHIFT: u32 = 24;

/// The digest hash of `text` (the definition above).
pub fn fnv1a(text: &str) -> u32 {
    text.bytes().fold(FNV_OFFSET, |hash, byte| {
        (hash ^ u32::from(byte)).wrapping_mul(FNV_PRIME)
    })
}

/// The Luau every mode starts with: the roots' scripts, in `scripts`.
const HEAD: &str = r##"{header}
local ROOTS = { {roots} }
local scripts = {}
for _, full in ROOTS do
	local names = string.split(full, ".")
	local root = game:GetService(names[1])
	for i = 2, #names do
		root = root:FindFirstChild(names[i]) or error("msizes: no root " .. full)
	end
	local list = root:GetDescendants()
	table.insert(list, root)
	for _, s in list do
		if s:IsA("LuaSourceContainer") then
			table.insert(scripts, s)
		end
	end
end
"##;

/// The paged mode's rows are `<full name><TAB><class><TAB><size>` under a `# <total> rows` line (the place TSV of
/// [`crate::tsv::parse_place_files`]) and a `# page P of M (<total> place rows)` line, where M is the place's own
/// page count: the place holds rows the disk doesn't map, so the disk's count can fall short of it.
const PAGE_TAIL: &str = r##"local FROM, COUNT = {from}, {count}
local rows = {}
for _, s in scripts do
	table.insert(rows, s:GetFullName() .. "\t" .. s.ClassName .. "\t" .. #s.Source)
end
table.sort(rows)
local pages = math.max(1, math.ceil(#rows / COUNT))
return "# " .. #rows .. " rows\n# page " .. math.ceil(FROM / COUNT) .. " of " .. pages .. " (" .. #rows .. " place rows)\n"
	.. table.concat(rows, "\n", FROM, math.min(#rows, FROM + COUNT - 1))
"##;

/// The folder mode: the paged mode's rows, for the scripts whose parent's full name is in `FOLDERS`.
const FOLDER_TAIL: &str = r##"local FOLDERS = {}
local requested = { {folders} }
for _, name in requested do
	FOLDERS[name] = true
end
local rows = {}
for _, s in scripts do
	if s.Parent and FOLDERS[s.Parent:GetFullName()] then
		table.insert(rows, s:GetFullName() .. "\t" .. s.ClassName .. "\t" .. #s.Source)
	end
end
table.sort(rows)
return "# " .. #rows .. " rows\n#folders\t" .. table.concat(requested, "\t") .. "\n" .. table.concat(rows, "\n")
"##;

/// The digest mode: one `<folder><TAB><count><TAB><hash>` line per folder (see [`FNV_OFFSET`]).
const DIGEST_TAIL: &str = r##"local function fnv1a(text)
	local hash = {offset}
	for i = 1, #text do
		hash = bit32.bxor(hash, string.byte(text, i))
		hash = (bit32.lshift(hash, {prime_shift}) + hash * {prime_low}) % {modulus}
	end
	return hash
end
local folders = {}
for _, s in scripts do
	local folder = s.Parent and s.Parent:GetFullName() or ""
	folders[folder] = folders[folder] or {}
	table.insert(folders[folder], s.Name .. "\t" .. s.ClassName .. "\t" .. #s.Source)
end
local names = {}
for folder in folders do
	table.insert(names, folder)
end
table.sort(names)
local lines = {}
for _, folder in names do
	local rows = folders[folder]
	table.sort(rows)
	table.insert(lines, string.format("%s\t%d\t%08x", folder, #rows, fnv1a(table.concat(rows, "\n"))))
end
return table.concat(lines, "\n")
"##;

/// The pages `rows` script rows make at `page_size` rows each (at least one).
pub fn page_count(rows: usize, page_size: usize) -> usize {
    rows.div_ceil(page_size).max(FIRST_PAGE)
}

fn roots_list(table: &DiskTable) -> String {
    let roots: Vec<String> = table.roots.iter().map(|root| format!("{root:?}")).collect();
    roots.join(ROOTS_SEPARATOR)
}

fn assemble(header: &str, table: &DiskTable, tail: &str) -> String {
    format!("{HEAD}{tail}")
        .replace(HEADER_FIELD, header)
        .replace(ROOTS_FIELD, &roots_list(table))
        .replace(OFFSET_FIELD, &FNV_OFFSET.to_string())
        .replace(PRIME_SHIFT_FIELD, &PRIME_SHIFT.to_string())
        .replace(PRIME_LOW_FIELD, &(FNV_PRIME - (1 << PRIME_SHIFT)).to_string())
        .replace(MODULUS_FIELD, &(1u64 << u32::BITS).to_string())
}

/// The snippet for page `page` (from 1) at `page_size` rows each. Its first line says to read the place's page count
/// from the result's second line: pages 1 to that count make the whole place, which may exceed the disk's rows.
pub fn render(table: &DiskTable, page: usize, page_size: usize) -> String {
    let header = format!(
        "-- page {page} ({page_size} rows per page, {} disk rows): the result's second line gives the place's page count; run every page up to it, save them one after another",
        table.rows.len()
    );
    assemble(&header, table, PAGE_TAIL)
        .replace(
            FROM_FIELD,
            &((page.max(FIRST_PAGE) - FIRST_PAGE) * page_size + 1).to_string(),
        )
        .replace(COUNT_FIELD, &page_size.to_string())
}

/// The kit module's field for the root list (`opts.roots` of PlayKitSizes, the Luau side of
/// [`render_kit_opts`]).
const KIT_ROOTS_KEY: &str = "roots";

/// The opts table of the PlayKit's size module (`studio/services/ServerStorage/DalbitPlayKit/PlayKitSizes.luau`), the
/// one thing the snippets embed from the disk TSV: the roots, as a Luau table literal to paste as the call's argument.
pub fn render_kit_opts(table: &DiskTable) -> String {
    format!("{{ {KIT_ROOTS_KEY} = {{ {} }} }}\n", roots_list(table))
}

/// The digest snippet: one line per folder (see [`FNV_OFFSET`]), short enough to paste by hand.
pub fn render_digest(table: &DiskTable) -> String {
    assemble(
        &format!(
            "-- digest of {} disk rows: one line per folder, paste it into a file",
            table.rows.len()
        ),
        table,
        DIGEST_TAIL,
    )
}

/// The row snippet for the scripts in `folders` (their parents' full names), the paged mode's rows for those folders
/// only. An empty `folders` or a folder with no disk row is an error.
pub fn render_folders(table: &DiskTable, folders: &[String]) -> Result<String, Error> {
    if folders.is_empty() {
        return Err(Error::Folder(String::new()));
    }
    for folder in folders {
        if !table
            .rows
            .iter()
            .any(|row| crate::digest::folder_of(&row.path) == folder)
        {
            return Err(Error::Folder(folder.clone()));
        }
    }
    let list: Vec<String> = folders.iter().map(|folder| format!("{folder:?}")).collect();
    let header = format!(
        "-- rows of {} folder(s): run it and save the rows, then compare with --folders",
        folders.len()
    );
    Ok(assemble(&header, table, FOLDER_TAIL).replace(FOLDERS_FIELD, &list.join(ROOTS_SEPARATOR)))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::tsv::DiskRow;

    fn table(rows: usize) -> DiskTable {
        DiskTable {
            roots: (1..=13).map(|n| format!("Root{n}")).collect(),
            rows: (0..rows)
                .map(|n| DiskRow {
                    path: format!("Root1.S{n}"),
                    class: "ModuleScript".to_owned(),
                    size: 1,
                    file: "f.luau".to_owned(),
                })
                .collect(),
        }
    }

    #[test]
    fn roots_come_from_the_table() {
        let text = render(&table(3), 1, DEFAULT_PAGE_SIZE);
        let expected: Vec<String> = (1..=13).map(|n| format!("\"Root{n}\"")).collect();
        assert!(
            text.contains(&format!("local ROOTS = {{ {} }}", expected.join(", "))),
            "{text}"
        );
        assert!(!text.contains("ReplicatedFirst"));
    }

    #[test]
    fn kit_opts_hold_the_roots_the_snippets_embed() {
        let text = render_kit_opts(&table(1));
        let expected: Vec<String> = (1..=13).map(|n| format!("\"Root{n}\"")).collect();
        assert_eq!(text, format!("{{ roots = {{ {} }} }}\n", expected.join(", ")));
        assert!(render_digest(&table(1)).contains(&format!("local ROOTS = {{ {} }}", expected.join(", "))));
    }

    #[test]
    fn pages_have_boundaries() {
        assert_eq!(page_count(0, 400), 1);
        assert_eq!(page_count(400, 400), 1);
        assert_eq!(page_count(401, 400), 2);
        assert_eq!(page_count(1330, 400), 4);
        let text = render(&table(401), 2, 400);
        assert!(text.starts_with("-- page 2 "), "{text}");
        assert!(text.contains("local FROM, COUNT = 401, 400"));
        assert!(render(&table(400), 1, 400).contains("local FROM, COUNT = 1, 400"));
        // The place may hold more than the disk: a page past the disk's last still renders.
        assert!(render(&table(400), 5, 400).contains("local FROM, COUNT = 1601, 400"));
        assert!(text.contains("# page \" .. math.ceil(FROM / COUNT) .. \" of \" .. pages"));
    }
}
