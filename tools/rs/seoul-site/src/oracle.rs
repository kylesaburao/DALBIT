//! The packages' shared page oracle (design section 7): the held Python Site page ([`STAGE_A_PAGE`]) decoded as
//! seoul-core's reader decodes a committed page ([`stage_a_section`]) into rows keyed by their Meta (sourceId,
//! component, placement) and their model's family ([`OracleKey`]), each key's rows sorted ([`OracleRow`], on the page's
//! lattice: pyround to 3 places), and the page's Pieces, Lowest and the entries after the rows. A package compares its
//! element's rows with the keys it owns as a multiset ([`compare`]): page assembly numbers parts and chunk models in
//! element-id order, so neither the page's order nor a chunk's number is compared; a part's family is. The Python's
//! last Site page is held byte for byte at [`STAGE_A_PAGE`] (its README names the commit): Stage A's oracle with no
//! Python run, and the held inputs the run reads from it ([`stage_a_texts`]), never the Rust page written over
//! `studio/context`.

use std::collections::BTreeMap;
use std::path::Path;

use geom::Milli;
use luaupage::Value;
use luaupage::{TypedKey, parse_page};
use seoul_core::ElementRows;
use seoul_core::decode::{DecodedSection, decode_section, read_section};
use seoul_core::peers::{PageText, PageTexts};
use seoul_core::rows::{Finish, Flags, Part, Ref, Shape};

use crate::error::SiteError;
use crate::facts::PieceRow;
use crate::names::rows::{PIECE_KINDS, family, key};

/// The folder of the committed pages, under the repo.
pub const PAGES: &str = "studio/context";
/// The section key (`SeoulPlanSite`).
pub const SECTION: &str = "Site";
/// The page module (`SeoulPlan<SECTION>`).
const MODULE: &str = "SeoulPlanSite";
/// The held Python Site page under the repo: `studio/context/SeoulPlanSite.luau` as the Python last wrote it, byte for
/// byte, under a neutral name so no tool takes it for a live page.
pub const STAGE_A_PAGE: &str = "tools/rs/seoul-site/tests/fixtures/stage_a/seoul_plan_site.luau.txt";
/// A Pieces row's cells: kind, x, y, z, yaw, seed.
const PIECE_CELLS: usize = 6;

/// What a page row is keyed by: its Meta row's sourceId, component and placement, and its model's family.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct OracleKey {
    /// The sourceId (`house.site.path.001`, `operations.exit_route.007`).
    pub source_id: String,
    /// The component (the house role, `exit_paving`).
    pub component: String,
    /// The placement (a path's name, `plaza`, a head's name).
    pub placement: String,
    /// The model's family (`names::rows::family`).
    pub family: String,
}

/// A part's geometry and finish, as compared.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct OracleRow {
    /// The shape.
    pub shape: Shape,
    /// The centre.
    pub centre: [Milli; 3],
    /// The size.
    pub size: [Milli; 3],
    /// Yaw, pitch, roll.
    pub angles: [Milli; 3],
    /// The finish.
    pub finish: Finish,
    /// The flags.
    pub flags: Flags,
}

impl From<&Part> for OracleRow {
    fn from(p: &Part) -> Self {
        Self {
            shape: p.shape,
            centre: p.centre,
            size: p.size,
            angles: p.angles,
            finish: p.finish.clone(),
            flags: p.flags.clone(),
        }
    }
}

/// A multiset comparison's result.
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct RowDiff {
    /// Rows both hold.
    pub same: usize,
    /// The page's rows the build lacks.
    pub missing: Vec<OracleRow>,
    /// The build's rows the page lacks.
    pub extra: Vec<OracleRow>,
}

impl RowDiff {
    /// Whether the two sides hold the same rows.
    #[must_use]
    pub fn is_equal(&self) -> bool {
        self.missing.is_empty() && self.extra.is_empty()
    }
}

/// The page's rows `page` against the build's `built`, as multisets (each sorted first).
#[must_use]
pub fn compare(page: &[OracleRow], built: &[OracleRow]) -> RowDiff {
    let (mut a, mut b) = (page.to_vec(), built.to_vec());
    a.sort();
    b.sort();
    let mut out = RowDiff::default();
    let (mut i, mut j) = (0, 0);
    while i < a.len() && j < b.len() {
        match a[i].cmp(&b[j]) {
            std::cmp::Ordering::Equal => {
                out.same += 1;
                i += 1;
                j += 1;
            }
            std::cmp::Ordering::Less => {
                out.missing.push(a[i].clone());
                i += 1;
            }
            std::cmp::Ordering::Greater => {
                out.extra.push(b[j].clone());
                j += 1;
            }
        }
    }
    out.missing.extend_from_slice(&a[i..]);
    out.extra.extend_from_slice(&b[j..]);
    out
}

/// A chunk model's family: its name less its trailing number (`PlazaSlabs2` is `PlazaSlabs`); a door's gate model
/// (`<head name>Door`) is [`family::DOOR`].
#[must_use]
pub fn family_of(model: &str) -> &str {
    if model.ends_with(family::DOOR) {
        return family::DOOR;
    }
    model.trim_end_matches(|c: char| c.is_ascii_digit())
}

/// A Site page decoded: the held Python page's ([`PageOracle::load`]) or a written one's ([`PageOracle::read`]).
#[derive(Clone, Debug)]
pub struct PageOracle {
    rows: BTreeMap<OracleKey, Vec<OracleRow>>,
    unkeyed: Vec<OracleRow>,
    pieces: Vec<PieceRow>,
    lowest: f64,
    after: Vec<(String, Value)>,
}

fn page_error(reason: impl Into<String>) -> SiteError {
    SiteError::Page {
        page: MODULE.to_owned(),
        reason: reason.into(),
    }
}

/// The held Python Site page ([`STAGE_A_PAGE`]) as the page source item's files: the one module, under its page name
/// (it requires none).
pub fn stage_a_texts(repo: &Path) -> Result<PageTexts, SiteError> {
    let path = repo.join(STAGE_A_PAGE);
    let text = std::fs::read_to_string(&path).map_err(|e| page_error(format!("{}: {e}", path.display())))?;
    if !parse_page(&text)
        .map_err(seoul_core::SeoulError::from)?
        .requires
        .is_empty()
    {
        return Err(page_error(format!("{STAGE_A_PAGE} requires a module")));
    }
    Ok(PageTexts {
        modules: vec![PageText {
            name: MODULE.to_owned(),
            text,
        }],
    })
}

/// The held Python Site page ([`STAGE_A_PAGE`]) decoded, as `read_section` decodes a committed page.
pub fn stage_a_section(repo: &Path) -> Result<DecodedSection, SiteError> {
    let texts = stage_a_texts(repo)?;
    let typed: Vec<TypedKey> = texts
        .modules
        .first()
        .map(|m| parse_page(&m.text))
        .transpose()
        .map_err(seoul_core::SeoulError::from)?
        .map(|p| {
            p.typed
                .iter()
                .map(|t| TypedKey {
                    key: t.type_name.clone(),
                    ty: t.ty.clone(),
                })
                .collect()
        })
        .unwrap_or_default();
    let mut out = decode_section(SECTION, &texts.tree()?.table)?;
    out.typed = typed;
    Ok(out)
}

impl PageOracle {
    /// The held Python Site page's oracle ([`stage_a_section`]).
    pub fn load(repo: &Path) -> Result<Self, SiteError> {
        Self::of(&stage_a_section(repo)?)
    }

    /// The oracle of the Site page in `folder` (its `SeoulPlanSite.luau`: a page the run wrote).
    pub fn read(folder: &Path) -> Result<Self, SiteError> {
        Self::of(&read_section(folder, SECTION)?)
    }

    /// The oracle of a decoded Site page.
    pub fn of(decoded: &DecodedSection) -> Result<Self, SiteError> {
        let whole = &decoded.rows;
        let mut rows: BTreeMap<OracleKey, Vec<OracleRow>> = BTreeMap::new();
        let mut unkeyed = Vec::new();
        for p in &whole.parts {
            match key_of(whole, p) {
                Some(k) => rows.entry(k).or_default().push(OracleRow::from(p)),
                None => unkeyed.push(OracleRow::from(p)),
            }
        }
        for list in rows.values_mut() {
            list.sort();
        }
        unkeyed.sort();
        let find = |k: &str| decoded.after.iter().find(|(name, _)| name == k).map(|(_, v)| v);
        let pieces = match find(key::PIECES) {
            Some(v) => pieces_of(v)?,
            None => Vec::new(),
        };
        let lowest = match find(key::LOWEST) {
            Some(Value::Number(n)) => n.value(),
            _ => return Err(page_error(format!("no number {}", key::LOWEST))),
        };
        Ok(Self {
            rows,
            unkeyed,
            pieces,
            lowest,
            after: decoded.after.clone(),
        })
    }

    /// Every key, in order.
    pub fn keys(&self) -> impl Iterator<Item = &OracleKey> {
        self.rows.keys()
    }

    /// A key's rows, sorted (none when the page has no such key).
    #[must_use]
    pub fn rows(&self, k: &OracleKey) -> &[OracleRow] {
        self.rows.get(k).map_or(&[], Vec::as_slice)
    }

    /// The rows of every key `pick` takes, sorted.
    #[must_use]
    pub fn select(&self, pick: impl Fn(&OracleKey) -> bool) -> Vec<OracleRow> {
        let mut out: Vec<OracleRow> = self
            .rows
            .iter()
            .filter(|(k, _)| pick(k))
            .flat_map(|(_, v)| v.iter().cloned())
            .collect();
        out.sort();
        out
    }

    /// The parts with no Meta row or no model (the Site writes none).
    #[must_use]
    pub fn unkeyed(&self) -> &[OracleRow] {
        &self.unkeyed
    }

    /// How many parts the page holds.
    #[must_use]
    pub fn part_count(&self) -> usize {
        self.rows.values().map(Vec::len).sum::<usize>() + self.unkeyed.len()
    }

    /// The Pieces rows, in the page's order (`seoul_landscape.generate`'s: `names::kinds::FILL_ORDER`).
    #[must_use]
    pub fn pieces(&self) -> &[PieceRow] {
        &self.pieces
    }

    /// `Lowest`.
    #[must_use]
    pub fn lowest(&self) -> f64 {
        self.lowest
    }

    /// An entry after the rows by key (`District`, `PieceKinds`, `Lights`, `Gates`, `Signs`), as the page holds it.
    #[must_use]
    pub fn after(&self, name: &str) -> Option<&Value> {
        self.after.iter().find(|(k, _)| k == name).map(|(_, v)| v)
    }
}

/// Part `p`'s key in `rows`, a decoded section's (global references): its Meta row's sourceId, component and placement
/// and its model's family; none when it has no Meta row or no model of the section's.
#[must_use]
pub fn key_of(rows: &ElementRows, p: &Part) -> Option<OracleKey> {
    let row = |i: u32| usize::try_from(i).ok().and_then(|i| i.checked_sub(1));
    let meta = row(p.meta).and_then(|m| rows.meta.get(m))?;
    let model = match &p.model {
        Ref::Local(m) => row(*m).and_then(|m| rows.models.get(m))?,
        _ => return None,
    };
    Some(OracleKey {
        source_id: meta.source_id.clone(),
        component: meta.component.clone(),
        placement: meta.placement.clone(),
        family: family_of(&model.name).to_owned(),
    })
}

/// The Pieces rows of a page's `Pieces` table.
pub fn pieces_of(v: &Value) -> Result<Vec<PieceRow>, SiteError> {
    let rows = v
        .to_rows()
        .ok_or_else(|| page_error(format!("{} isn't numeric rows", key::PIECES)))?;
    rows.iter()
        .map(|r| {
            let cells: Vec<f64> = r.iter().map(|n| n.value()).collect();
            let [kind, x, y, z, yaw, seed]: [f64; PIECE_CELLS] = cells
                .try_into()
                .map_err(|_| page_error(format!("a {} row isn't {PIECE_CELLS} cells", key::PIECES)))?;
            let kind = PIECE_KINDS
                .iter()
                .enumerate()
                .find(|(i, _)| (i + 1) as f64 == kind)
                .map(|(_, k)| (*k).to_owned())
                .ok_or_else(|| page_error(format!("a piece kind {kind} past PieceKinds")))?;
            let seed = u64::try_from(seed as i64).map_err(|_| page_error(format!("a piece seed {seed}")))?;
            Ok(PieceRow {
                kind,
                at: [x, y, z],
                yaw,
                seed,
            })
        })
        .collect()
}
