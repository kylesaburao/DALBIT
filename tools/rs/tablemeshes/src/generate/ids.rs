//! The uploaded ids (`tools/meshes/table_ids.json`): an upload name to its asset id, null until the user fills it.

use std::collections::BTreeMap;

use serde_json::Value;

/// How a Roblox asset id is written where a mesh or image is taken (`MeshPart.MeshId`, `SurfaceAppearance`).
pub const ASSET_PREFIX: &str = "rbxassetid://";

/// Upload name to id (a number or text; null or missing is not yet uploaded).
#[derive(Debug, Default)]
pub struct Ids(BTreeMap<String, Value>);

impl Ids {
    /// Reads the ids file's text; `origin` names it in errors.
    pub fn parse(text: &str, origin: &str) -> Result<Self, String> {
        let map: BTreeMap<String, Value> = serde_json::from_str(text).map_err(|e| format!("{origin}: {e}"))?;
        for (name, id) in &map {
            if !matches!(id, Value::Null | Value::Number(_) | Value::String(_)) {
                return Err(format!("{origin}: the id of {name} is not a number, text or null"));
            }
        }
        Ok(Self(map))
    }

    /// The asset id of the upload `name` as `rbxassetid://<n>`, or none while it has no id.
    #[must_use]
    pub fn asset(&self, name: &str) -> Option<String> {
        match self.0.get(name)? {
            Value::Number(n) => Some(format!("{ASSET_PREFIX}{n}")),
            Value::String(s) if s.is_empty() => None,
            Value::String(s) if s.starts_with(ASSET_PREFIX) => Some(s.clone()),
            Value::String(s) => Some(format!("{ASSET_PREFIX}{s}")),
            _ => None,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_id_is_an_asset_url_and_a_missing_one_is_none() {
        let ids = Ids::parse(
            r#"{"A": 123, "B": null, "C": "456", "D": "rbxassetid://7", "E": ""}"#,
            "x",
        )
        .unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(ids.asset("A").as_deref(), Some("rbxassetid://123"));
        assert_eq!(ids.asset("B"), None);
        assert_eq!(ids.asset("C").as_deref(), Some("rbxassetid://456"));
        assert_eq!(ids.asset("D").as_deref(), Some("rbxassetid://7"));
        assert_eq!(ids.asset("E"), None);
        assert_eq!(ids.asset("missing"), None);
    }

    #[test]
    fn a_bad_id_is_refused() {
        assert!(Ids::parse(r#"{"A": [1]}"#, "x").is_err());
        assert!(Ids::parse("[]", "x").is_err());
    }
}
