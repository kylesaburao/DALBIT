//! What a game row can't carry and the page writer writes for it (brief 64 R1, item 3), as typed hooks a package puts
//! on an element ([`Hook`]) and the Kit values they write ([`HookValues`]):
//!
//! - a ceiling-painting panel's tiles: each tagged `Kit.SkyArt.Tag` (the client finds them as they stream), and
//!   `Kit.SkyArt`'s values as attributes on the panel's Model, the glow script's clone and its queue read them there: every
//!   number and string, every colour as a `Color3` (its 0 to 255 components), the materials by name
//!   ([`SKY_ART_MATERIALS`]) and the lists joined by its `ListSeparator` ([`SKY_ART_LISTS`]);
//! - a lift stop's lobby: the rows in its `LiftLobby` Model (the lobby element's [`crate::game::elements::Floor`]
//!   Model holds that Model, so the lifts' path `<Key>.<Floor>.LiftLobby` resolves), and its zone part's Interiors row,
//!   the LiftHall entry;
//! - the street lobby's heads: the rows in its `Heads` Model (Below's landing doors find it there);
//! - a tower door's leaf: its rows in its own `DoorLeaf` Model under the element's, streamed atomic, tagged and given
//!   its entrance, side, track and its open and closed pivots as CFrame attributes, its world pivot the open one
//!   (`names::doors`, the stadium doors runtime's contract);
//! - the jeongja's tablet place ([`Hook::TabletPlace`]): a TabletPlaces row on its tea table at the foot's offset from
//!   the table (seoul-core's `tablet_place_at`), with its place, key and MENU title, and a TabletSeats row per cushion
//!   Seat, each a row of this element: a page grafts each element on its own, so a seat in another element could
//!   dangle, and a seat names only a row of its place's element ([`SeatRow`]);
//! - the painting's one night-glow Model ([`Hook::SkyGlow`], brief 67): every block's and the seams' element Model in
//!   one Model ([`GLOW_MODEL`], the first block's element's first Models row, in the tower's container), which carries
//!   `Kit.SkyArt`'s values as attributes (the blocks don't) and the Scripts row `SkyGlow` (the glow and its queue),
//!   and holds the spill carriers; the tiles, the seams and the carriers tagged `Kit.SkyArt.Tag`.
//!
//! - a sky car bay element's marks ([`Hook::Marks`], brief 68): each ring row written as a ring with its bore, the
//!   stand boxes tagged, the tagged Attachments with their attributes (AttachTags, AttachAttrs) and the pad lights'
//!   tags and attributes (LightTags, LightAttrs);
//! - the jeongja's or the sky car bar's tablet place: [`TabletPlaceHook::tablet`] says whether the runtime builds its
//!   tablet (the bar's is drawn by the bays page, so it builds none).
//!
//! L5's ceiling and park rows are the first to need them; the run passes each element's hooks to the writer
//! ([`super::element`]).

use cache::{Fingerprint, FingerprintBuilder};
use kit::{Key, Kit, Value};
use seoul_core::rows::{AttrValue, CFrame, attr_number};

use crate::game::skycar::marks::Marks;
use crate::names::ElementId;
use crate::run::error::{Result, RunError};

/// Kit's table of the ceiling painting's values (`Kit.SkyArt`).
pub const SKY_ART: [&str; 1] = ["SkyArt"];
/// The tag key in [`SKY_ART`] (`Kit.SkyArt.Tag`).
pub const SKY_ART_TAG: &str = "Tag";
/// The list separator's key in [`SKY_ART`] (`Kit.SkyArt.ListSeparator`).
pub const SKY_ART_SEPARATOR: &str = "ListSeparator";
/// The keys written as their material's name (the client reads them back by name).
pub const SKY_ART_MATERIALS: [&str; 2] = ["DayMaterial", "NightMaterial"];
/// The keys written as their entries joined by the separator (the client splits them on the separator).
pub const SKY_ART_LISTS: [&str; 2] = ["NightNeon", "GardenLights"];
/// The interior entry a lift hall's zone takes: `Kit.Atmosphere.Interiors.Entries.LiftHall`'s key
/// (`seoul_towers_layout.INTERIOR_LIFT_HALL`). Kit knows its entries only when it runs (a loop gives each its `name`),
/// so the name is held here and the code hash keys it.
pub const LIFT_HALL: &str = "LiftHall";
/// The heads hook's text in an element's key (it reads no Kit value).
const HEADS_HOOK: &str = "heads";
/// The door leaf hook's text in an element's key (it reads no Kit value).
const DOOR_LEAF_HOOK: &str = "door-leaf";
/// The tablet place hook's text in an element's key (its values are the tower's, in the tower's fingerprint).
const TABLET_PLACE_HOOK: &str = "tablet-place";
/// The marks hook's text in an element's key (its names are the tower's, in the tower's fingerprint).
const MARKS_HOOK: &str = "marks";
/// The glow hook's text in an element's key, beside `Kit.SkyArt`'s fingerprint.
const SKY_GLOW_HOOK: &str = "sky-glow";
/// The painting's glow Model's name.
pub const GLOW_MODEL: &str = "SkyCeiling";
/// The glow Model's row in its home element's Models rows (from 1): the first, before the element's own Model.
pub const GLOW_MODEL_ROW: u32 = 1;
/// The fingerprint domain of the hooks' Kit values.
const HOOKS_DOMAIN: &str = "seoul-facades.page.hooks";

/// A hook on one element's rows (module doc). Row indices are into the element's rows, from 0.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Hook {
    /// A ceiling-painting panel's tiles: each tagged, and the panel's Model given `Kit.SkyArt`'s values.
    SkyArtTiles(Vec<usize>),
    /// A lift stop's lobby, on its lobby element: the rows in its `LiftLobby` Model and its zone part, which takes the
    /// LiftHall Interiors row.
    LiftLobby {
        /// The rows in the `LiftLobby` Model (the rest stay in the floor's Model).
        rows: Vec<usize>,
        /// The zone part.
        zone: usize,
    },
    /// The street lobby's heads, on its lobby element: the rows in its `Heads` Model, Below's landing.
    Heads(Vec<usize>),
    /// A tower door's leaf: its rows in its own `DoorLeaf` Model.
    DoorLeaf(Box<DoorLeafHook>),
    /// The jeongja's tablet place, on its tea table's element.
    TabletPlace(Box<TabletPlaceHook>),
    /// The painting's glow Model, on each block's and the seams' element.
    SkyGlow(Box<SkyGlowHook>),
    /// A sky car bay element's marks (`game::skycar::marks`): its rings' bores, its tagged rows, its tagged
    /// Attachments and its tagged lights.
    Marks(Box<Marks>),
}

/// The jeongja's tablet place as its rows write it.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct TabletPlaceHook {
    /// The tea table's row: the place's part and parent.
    pub table: usize,
    /// The place's CFrame relative to the table, {x, y, z, yaw, pitch, roll} in the table's plan axes.
    pub offset: CFrame,
    /// Its menu place.
    pub place: String,
    /// Its key.
    pub key: String,
    /// Its MENU title.
    pub title: String,
    /// Whether the runtime builds its tablet (`Kit.tabletPlace`'s `tablet`).
    pub tablet: bool,
    /// Its seats, in order.
    pub seats: Vec<SeatRow>,
}

/// A tablet place's seat: a Seat row of the place's own element (module doc), and its name in the place's seat list.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct SeatRow {
    /// Its row in the element's rows.
    pub row: usize,
    /// Its name in the seat list.
    pub name: &'static str,
}

/// A painting element's part in the glow Model.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct SkyGlowHook {
    /// The element whose first Models row is the glow Model ([`GLOW_MODEL_ROW`]); on that element the hook writes it.
    pub home: ElementId,
    /// The rows tagged `Kit.SkyArt.Tag`: the tiles, the seams, the carriers.
    pub tagged: Vec<usize>,
    /// The spill carriers, in the glow Model itself (the home element's only).
    pub carriers: Vec<usize>,
}

/// A tower door's leaf as its Model's row writes it (`names::doors`).
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct DoorLeafHook {
    /// The rows in its Model.
    pub rows: Vec<usize>,
    /// Its entrance's name.
    pub entrance: String,
    /// The side it shuts on, -1 or 1.
    pub side: i8,
    /// Its track.
    pub track: u8,
    /// Its open pivot, its world pivot as built.
    pub open: CFrame,
    /// Its closed pivot.
    pub closed: CFrame,
}

/// What a hook writes, without its rows: what an element's cache key reads of Kit ([`HookValues::fingerprint_of`]).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, serde::Serialize, serde::Deserialize)]
pub enum HookKind {
    /// [`Hook::SkyArtTiles`]: `Kit.SkyArt`.
    SkyArtTiles,
    /// [`Hook::LiftLobby`]: the LiftHall entry's name.
    LiftLobby,
    /// [`Hook::Heads`]: no Kit value.
    Heads,
    /// [`Hook::DoorLeaf`]: no Kit value.
    DoorLeaf,
    /// [`Hook::TabletPlace`]: no hook value (its values are in the tower's fingerprint).
    TabletPlace,
    /// [`Hook::SkyGlow`]: `Kit.SkyArt`.
    SkyGlow,
    /// [`Hook::Marks`]: no hook value (its names are in the tower's fingerprint).
    Marks,
}

impl Hook {
    /// Its kind.
    pub fn kind(&self) -> HookKind {
        match self {
            Self::SkyArtTiles(_) => HookKind::SkyArtTiles,
            Self::LiftLobby { .. } => HookKind::LiftLobby,
            Self::Heads(_) => HookKind::Heads,
            Self::DoorLeaf(_) => HookKind::DoorLeaf,
            Self::TabletPlace(_) => HookKind::TabletPlace,
            Self::SkyGlow(_) => HookKind::SkyGlow,
            Self::Marks(_) => HookKind::Marks,
        }
    }
}

/// The Kit values the hooks write, read once per run.
#[derive(Clone, Debug, PartialEq)]
pub struct HookValues {
    /// `Kit.SkyArt.Tag`.
    pub sky_art_tag: String,
    /// `Kit.SkyArt`'s values as the panel Model's attributes, by key.
    pub sky_art_attrs: Vec<(String, AttrValue)>,
    /// The LiftHall entry's name.
    pub lift_hall: String,
    /// The fingerprint of `Kit.SkyArt`'s text.
    pub sky_art_fingerprint: Fingerprint,
}

impl HookValues {
    /// Reads them from Kit.
    pub fn read(kit: &Kit) -> Result<Self> {
        let table = kit.table(&SKY_ART)?;
        let text = |key: &str| -> Result<String> {
            match table.field(key) {
                Some(Value::Str(s)) => Ok(s.clone()),
                _ => Err(RunError::Value(format!("Kit.SkyArt.{key} is not a string"))),
            }
        };
        let separator = text(SKY_ART_SEPARATOR)?;
        let mut attrs = Vec::new();
        for (key, value) in &table.entries {
            let Key::Name(name) = key else {
                continue;
            };
            if let Some(attr) = sky_art_attr(name, value, &separator)? {
                attrs.push((name.clone(), attr));
            }
        }
        Ok(Self {
            sky_art_tag: text(SKY_ART_TAG)?,
            sky_art_attrs: attrs,
            lift_hall: LIFT_HALL.to_owned(),
            sky_art_fingerprint: kit.fingerprint(&SKY_ART)?,
        })
    }

    /// The fingerprint of the Kit values hooks of `kinds` write: an element with no hooks reads none.
    pub fn fingerprint_of(&self, kinds: &[HookKind]) -> Fingerprint {
        let mut f = FingerprintBuilder::new(HOOKS_DOMAIN);
        for kind in kinds {
            f = match kind {
                HookKind::SkyArtTiles => f.fingerprint(&self.sky_art_fingerprint),
                HookKind::LiftLobby => f.str(&self.lift_hall),
                HookKind::Heads => f.str(HEADS_HOOK),
                HookKind::DoorLeaf => f.str(DOOR_LEAF_HOOK),
                HookKind::TabletPlace => f.str(TABLET_PLACE_HOOK),
                HookKind::SkyGlow => f.str(SKY_GLOW_HOOK).fingerprint(&self.sky_art_fingerprint),
                HookKind::Marks => f.str(MARKS_HOOK),
            };
        }
        f.finish()
    }
}

/// One `Kit.SkyArt` entry as an attribute, as the painting's Model carries it, or `None` for one it doesn't (a boolean or
/// a table that is no list it joins). A colour outside `Color3.fromRGB`'s range is an error.
fn sky_art_attr(name: &str, value: &Value, separator: &str) -> Result<Option<AttrValue>> {
    Ok(match value {
        Value::Number(n) => Some(attr_number(*n)?),
        Value::Str(s) => Some(AttrValue::Str(s.clone())),
        Value::Color3(c) => Some(AttrValue::Color3(c.to_rgb8().ok_or_else(|| {
            RunError::Value(format!("Kit.SkyArt.{name} is outside Color3.fromRGB's range"))
        })?)),
        Value::Enum(item) if SKY_ART_MATERIALS.contains(&name) => Some(AttrValue::Str(item.name.clone())),
        Value::Table(t) if SKY_ART_LISTS.contains(&name) => {
            let mut parts = Vec::new();
            for v in t.list() {
                match v {
                    Value::Str(s) => parts.push(s.as_str()),
                    _ => {
                        return Err(RunError::Value(format!(
                            "Kit.SkyArt.{name} holds an entry that isn't a string"
                        )));
                    }
                }
            }
            Some(AttrValue::Str(parts.join(separator)))
        }
        _ => None,
    })
}
