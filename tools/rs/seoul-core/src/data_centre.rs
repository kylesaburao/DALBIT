//! GUST's upper plate. The façade and Edit constructors read the same approved floor study.
use serde::Deserialize;

/// U,V in metres, height above the machine floor. The façade axis is supplied in studs.
pub const STUDY: &str = include_str!("../../../../docs/narae-captures/hall/GUST-layout.json");

#[derive(Deserialize)]
pub struct Window {
    pub upper_studs: [f64; 2],
    pub width: f64,
    pub clear: [f64; 2],
}

pub fn windows() -> Result<Vec<Window>, String> {
    #[derive(Deserialize)]
    struct Layout {
        windows: Vec<Window>,
    }
    serde_json::from_str::<Layout>(STUDY)
        .map(|layout| layout.windows)
        .map_err(|error| format!("GUST outlooks: {error}"))
}
