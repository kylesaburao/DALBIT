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

/// The Luau, with the fields above. Its rows are `<full name><TAB><class><TAB><size>` under a `# <total> rows` line
/// (the place TSV of [`crate::tsv::parse_place_files`]).
const TEMPLATE: &str = r##"{header}
local ROOTS = { {roots} }
local FROM, COUNT = {from}, {count}
local rows = {}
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
			table.insert(rows, s:GetFullName() .. "\t" .. s.ClassName .. "\t" .. #s.Source)
		end
	end
end
table.sort(rows)
return "# " .. #rows .. " rows\n" .. table.concat(rows, "\n", FROM, math.min(#rows, FROM + COUNT - 1))
"##;

/// The pages `rows` script rows make at `page_size` rows each (at least one).
pub fn page_count(rows: usize, page_size: usize) -> usize {
    rows.div_ceil(page_size).max(FIRST_PAGE)
}

/// The snippet for page `page` (from 1) of `table`'s scripts at `page_size` rows each. Its first line is a comment
/// with the page count, which counts the disk TSV's rows: the place may hold more.
pub fn render(table: &DiskTable, page: usize, page_size: usize) -> Result<String, Error> {
    let pages = page_count(table.rows.len(), page_size);
    if page < FIRST_PAGE || page > pages {
        return Err(Error::Page { page, pages });
    }
    let roots: Vec<String> = table.roots.iter().map(|root| format!("{root:?}")).collect();
    let header = format!(
        "-- page {page} of {pages} ({page_size} rows per page, {} disk rows): run every page, save them one after another",
        table.rows.len()
    );
    Ok(TEMPLATE
        .replace(HEADER_FIELD, &header)
        .replace(ROOTS_FIELD, &roots.join(ROOTS_SEPARATOR))
        .replace(FROM_FIELD, &((page - FIRST_PAGE) * page_size + 1).to_string())
        .replace(COUNT_FIELD, &page_size.to_string()))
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
        let text = render(&table(3), 1, DEFAULT_PAGE_SIZE).unwrap();
        let expected: Vec<String> = (1..=13).map(|n| format!("\"Root{n}\"")).collect();
        assert!(
            text.contains(&format!("local ROOTS = {{ {} }}", expected.join(", "))),
            "{text}"
        );
        assert!(!text.contains("ReplicatedFirst"));
    }

    #[test]
    fn pages_have_boundaries() {
        assert_eq!(page_count(0, 400), 1);
        assert_eq!(page_count(400, 400), 1);
        assert_eq!(page_count(401, 400), 2);
        assert_eq!(page_count(1330, 400), 4);
        let text = render(&table(401), 2, 400).unwrap();
        assert!(text.starts_with("-- page 2 of 2 "), "{text}");
        assert!(text.contains("local FROM, COUNT = 401, 400"));
        assert!(
            render(&table(400), 1, 400)
                .unwrap()
                .contains("local FROM, COUNT = 1, 400")
        );
        assert!(render(&table(400), 2, 400).is_err());
        assert!(render(&table(400), 0, 400).is_err());
        assert_eq!(
            render(&table(400), 3, 400).unwrap_err().to_string(),
            "page 3 is past the last page, 1"
        );
    }
}
