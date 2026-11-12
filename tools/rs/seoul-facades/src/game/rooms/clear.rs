//! Glass with a real room behind it, which players stand in and see out of: it gets no lit rooms and no backing.
//!
//! NEEDLE's first crown tier (the 470 octagon's glass) is NEEDLE's sky stop (the plan's section 8 item 6; b6's ruling
//! for brief 64 wave 2), a room like the lobby hall behind the collar's glass. Its glass is the first prism NEEDLE
//! draws at its crown glass site; the second and third crown tiers keep their rooms as the study draws them.

use crate::names::Builder;
use crate::study::PieceTag;
use crate::study::needle::sites::CROWN_GLASS;

/// The first piece a site draws in its tower.
const FIRST_CALL: u32 = 0;

/// One clear glass prism, by the tag of its first piece.
struct ClearGlass {
    /// The builder that draws it.
    builder: Builder,
    /// Its drawing call's html line.
    site: u32,
    /// Its first piece's index among its site's pieces.
    call: u32,
}

/// The clear glass prisms: NEEDLE's sky stop, its first crown tier.
const CLEAR_GLASS: [ClearGlass; 1] = [ClearGlass {
    builder: Builder::Needle,
    site: CROWN_GLASS,
    call: FIRST_CALL,
}];

/// Whether the glass prism tagged `tag` is clear glass (no lit rooms, no backing).
pub fn is_clear(tag: &PieceTag) -> bool {
    CLEAR_GLASS
        .iter()
        .any(|c| c.builder == tag.builder && c.site == tag.site && c.call == tag.call)
}
