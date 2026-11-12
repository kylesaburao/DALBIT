//! A lit room's finish: its texture's tone as one of the study's distinct tones, each a `Kit.SeoulTowers.Finish`
//! entry (the plan's section 12, "room tones": `TowerRoom1` to `TowerRoom13`, one entry per tone as drawn).
//!
//! `litTexture`'s three calls ([`LIT`]) name five tones each, and two tones recur (`#9a6e40` in the first two calls,
//! `#cfd6e2` in the last two), so a tone is its texture and its index there. The entries number the distinct tones
//! in the calls' order, each at its first appearance, which is the order of the plan's table and of the entries in
//! `studio/build/Kit.luau`.

use seoul_core::finishes::FinishKey;

use crate::study::rooms::LIT;
use crate::study::rooms::faces::GlassTex;

/// The lit rooms' Kit entries, before each tone's number (the plan's section 12, `TowerRoom1` to `TowerRoom13`).
const ROOM_FINISH: &str = "K:SeoulTowers.TowerRoom";

/// The study's distinct tones in the calls' order, each at its first appearance.
pub fn distinct_tones() -> Vec<&'static str> {
    let mut tones: Vec<&'static str> = Vec::new();
    for tone in LIT.iter().flat_map(|spec| spec.tones) {
        if !tones.contains(&tone) {
            tones.push(tone);
        }
    }
    tones
}

/// The number of the Kit entry for tone `tone` of texture `tex` (1 for the first distinct tone), or `None` for a tone
/// the texture doesn't have.
pub fn tone_entry(tex: GlassTex, tone: usize) -> Option<usize> {
    let colour = LIT.get(tex.index())?.tones.get(tone)?;
    distinct_tones().iter().position(|t| t == colour).map(|i| i + 1)
}

/// Every texture's tones as finishes, by texture and tone: `None` for a key the row writer wouldn't take.
pub fn tone_finishes() -> Option<Vec<Vec<FinishKey>>> {
    GlassTex::ALL
        .iter()
        .map(|tex| {
            let tones = LIT.get(tex.index())?.tones.len();
            (0..tones)
                .map(|tone| FinishKey::parse(&format!("{ROOM_FINISH}{}", tone_entry(*tex, tone)?)).ok())
                .collect()
        })
        .collect()
}
