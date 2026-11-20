//! The Studio side: the `execute_luau` snippet that reads each waiting Model's MeshId, and the read-back of what it
//! prints. A bulk import's `Model` asset holds one MeshPart whose `MeshId` is the Mesh asset's id, which is what a
//! template needs. The snippet loads each Model by the id the export gives it (`InsertService:LoadAsset`: asset data,
//! no code over HTTP), so it needs no place and writes nothing to it. It prints one `name<TAB>id` line per Model.

use std::collections::BTreeMap;

/// The read-back: upload name to the ids printed for it, once each.
pub type Studio = BTreeMap<String, Vec<String>>;

/// What a printed `MeshId` starts with when it is an asset URL.
const ASSET_PREFIX: &str = "rbxassetid://";
/// The field separator of the printed lines.
const TAB: char = '\t';

/// The snippet that reads the MeshIds of `models` (upload name, Model asset id).
pub fn snippet(models: &[(&str, &str)]) -> String {
    let mut text = String::from(
        "-- idfill: one name<TAB>mesh id line per Model, read back with `idfill ... --studio <file holding these lines>`.\n\
         local InsertService = game:GetService(\"InsertService\")\n\
         local MODELS = {\n",
    );
    for (name, model) in models {
        text.push_str(&format!("\t{{ \"{name}\", {model} }},\n"));
    }
    text.push_str(
        "}\n\
         local lines = {}\n\
         for _, row in MODELS do\n\
         \tlocal name, model = row[1], row[2]\n\
         \tlocal ok, loaded = pcall(InsertService.LoadAsset, InsertService, model)\n\
         \tif not ok then\n\
         \t\ttable.insert(lines, \"-- \" .. name .. \": LoadAsset failed: \" .. tostring(loaded))\n\
         \t\tcontinue\n\
         \tend\n\
         \tlocal parts = {}\n\
         \tfor _, item in loaded:GetDescendants() do\n\
         \t\tif item:IsA(\"MeshPart\") then\n\
         \t\t\ttable.insert(parts, item)\n\
         \t\tend\n\
         \tend\n\
         \tif #parts == 1 and string.match(parts[1].MeshId, \"%d+$\") then\n\
         \t\ttable.insert(lines, name .. \"\\t\" .. string.match(parts[1].MeshId, \"%d+$\"))\n\
         \telse\n\
         \t\ttable.insert(lines, \"-- \" .. name .. \": \" .. #parts .. \" MeshParts, no single MeshId\")\n\
         \tend\n\
         \tloaded:Destroy()\n\
         end\n\
         return table.concat(lines, \"\\n\")\n",
    );
    text
}

/// The ids in the printed lines `text`: a line with a tab holds a name (the last word before it) and an id (digits,
/// or `rbxassetid://` and digits) after it. Any other line is skipped (the snippet's `--` lines, output prefixes).
pub fn parse_readback(text: &str) -> Studio {
    let mut found = Studio::new();
    for line in text.lines() {
        let Some((left, right)) = line.split_once(TAB) else {
            continue;
        };
        let Some(name) = left.split_whitespace().next_back() else {
            continue;
        };
        let id = right.trim();
        let id = id.strip_prefix(ASSET_PREFIX).unwrap_or(id);
        if id.is_empty() || !id.bytes().all(|byte| byte.is_ascii_digit()) {
            continue;
        }
        let ids = found.entry(name.to_owned()).or_default();
        if !ids.iter().any(|seen| seen == id) {
            ids.push(id.to_owned());
        }
    }
    found
}
