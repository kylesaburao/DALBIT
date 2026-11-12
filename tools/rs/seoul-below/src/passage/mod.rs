//! A service lift's passage fitted out as the frozen corridor module builds a Corridor record
//! (`seoul_below_corridor.py`, `seoul_below_corridor_base.py`, read only; brief 64 item 34.5): the slab, tiles, drain
//! and joints, the board-formed walls with the lobby's door and the end wall, the skirting, the lining and roof, the
//! glow line, services, tray and pipes, the plates and blades, the hose cabinets and extinguishers, and the interior
//! zone, each segment a model `<name>/<k>` with its door leaves under it.
//!
//! - [`record`]: the Corridor record, read from and written to the section page, and built from a lift's place
//!   ([`record::Corridor::passage`], `_build_lift`'s passage half).
//! - [`page`]: the page record helpers they read and write through.
//! - [`names`]: the layout's names, which choose the plates' words and what each opening leads to.
//! - [`dims`], [`values`]: the sizes and named values; [`chord`]: the corridor's frame, ends and segments; [`ids`]:
//!   its Meta rows.
//! - [`section`], [`fixtures`], [`kit`]: the build, through the lobby shell's `wall`, `door`, `glow_line`,
//!   `ceiling_services` and `interior_zone` with the corridor's Meta row given ([`Sink::given`]).
//!
//! The port builds a straight corridor whose ends are walls or open; a mitred end (an arc's chords), a riser well,
//! an exit sign over a stair's opening, and the plan check's floor patches aren't ported and stop with a rule error
//! where met. Every helper keeps the Python's float arithmetic in its order, so the rows land on the lattice as the
//! committed ones do.
//!
//! API: [`Fitout::load`] once, then [`passage`] per record: its rows in element form (its Models rows local: the
//! segments in order, each door's leaves after the segments), every Meta row a committed one but where the longer
//! run adds a role's first part.

pub mod chord;
pub mod dims;
pub mod fixtures;
pub mod ids;
pub mod kit;
pub mod names;
pub mod page;
pub mod record;
pub mod section;
pub mod values;

use std::collections::BTreeMap;
use std::path::Path;

use luaupage::Map;
use seoul_core::rows::{ElementWriter, Ref, Stream};
use seoul_core::{Archive, ElementId, ElementRows, Frames};

use crate::error::{Result, rule};
use crate::passage::chord::{Chord, cuts, pieces, seg};
use crate::passage::dims::Dims;
use crate::passage::ids::{Lines, Metas, metas};
use crate::passage::names::Names;
use crate::passage::record::Corridor;
use crate::passage::values::{MODEL_SEP, SERVICES_DEPTH};
use crate::shell::frame::{Frame, Sink};

/// What every passage reads: the sizes, the layout's names and the archive's lines.
#[derive(Clone, Debug)]
pub struct Fitout {
    /// The sizes.
    pub dims: Dims,
    /// The names.
    pub names: Names,
    /// The archive's walls, floors and cable routes.
    pub lines: Lines,
}

impl Fitout {
    /// Reads Kit, the archive and the frames under `repo`, and the names of the section table `section`.
    pub fn load(repo: &Path, section: &Map) -> Result<Self> {
        let kit = ::kit::Kit::load(repo)?;
        let arc = Archive::load(repo)?;
        let frames = Frames::load(repo)?;
        Ok(Self {
            dims: Dims::read(repo, &kit, &arc)?,
            names: Names::read(section)?,
            lines: Lines::of(&arc, &frames),
        })
    }
}

/// A built passage: its rows and the warnings the Python prints (a fixture or sign with no place).
#[derive(Clone, Debug)]
pub struct Built {
    /// The rows.
    pub rows: ElementRows,
    /// The warnings.
    pub warnings: Vec<String>,
}

/// One corridor's build (`seoul_below_corridor.Run`): its chord, a z-0 frame at a, a model per segment, its Meta
/// rows and the sink it writes through.
pub struct Run<'a> {
    /// The sink.
    pub sink: Sink,
    /// The sizes.
    pub d: &'a Dims,
    /// The names.
    pub names: &'a Names,
    /// The chord.
    pub ch: Chord,
    /// Its frame.
    pub f: Frame,
    /// The segment boundaries.
    pub cuts: Vec<f64>,
    /// The segments' models.
    pub models: Vec<Ref>,
    /// The Meta rows.
    pub meta: Metas,
    /// The warnings.
    pub warnings: Vec<String>,
}

impl Run<'_> {
    /// `seg(u)`: the model of the segment holding u.
    #[must_use]
    pub fn seg(&self, u: f64) -> Ref {
        self.models[seg(&self.cuts, u)].clone()
    }

    /// `pieces(lo, hi)`: (u0, u1, model) pieces of lo..hi cut at the segment boundaries.
    #[must_use]
    pub fn pieces(&self, lo: f64, hi: f64) -> Vec<(f64, f64, Ref)> {
        pieces(&self.cuts, lo, hi)
            .into_iter()
            .map(|(a, b, k)| (a, b, self.models[k].clone()))
            .collect()
    }

    /// Runs a shell helper with Meta row `meta` given (the kit's `meta=` argument).
    pub fn given<T>(&mut self, meta: u32, f: impl FnOnce(&mut Self) -> Result<T>) -> Result<T> {
        self.sink.given(Some(meta));
        let out = f(self);
        self.sink.given(None);
        out
    }
}

/// `build_corridor(ctx, w, kit, d, ids, names, ch)`: the record's rows (module doc), its house ids numbered from
/// `seeds` (each role's counter at this corridor, [`ids::seeds`]), written as element `id`.
pub fn passage(fit: &Fitout, rec: &Corridor, seeds: &BTreeMap<String, u32>, id: ElementId) -> Result<Built> {
    let d = &fit.dims;
    let ch = Chord::new(rec, &fit.names)?;
    if ch.h - SERVICES_DEPTH - d.door_open_h - d.casing_w < 0.0 {
        return Err(rule(format!(
            "{} is {:.2} high, too low for a door and its services",
            rec.name, ch.h
        )));
    }
    let mut sink = Sink::new(ElementWriter::new(id), BTreeMap::new());
    let (cuts, warnings) = cuts(&ch, d);
    let models = (1..cuts.len())
        .map(|k| {
            let name = format!("{}{MODEL_SEP}{k}", rec.name);
            sink.w
                .model(&name, Ref::None, Stream::Atomic, Vec::new(), Vec::new(), None)
        })
        .collect::<std::result::Result<Vec<_>, _>>()?;
    let meta = metas(&mut sink, &ch, d, &fit.lines, seeds)?;
    let mut r = Run {
        sink,
        d,
        names: &fit.names,
        f: Frame::new(rec.a.0, rec.a.1, 0.0, ch.yaw),
        ch,
        cuts,
        models,
        meta,
        warnings,
    };
    section::floor(&mut r)?;
    section::walls(&mut r)?;
    section::skirting(&mut r)?;
    section::ceiling(&mut r)?;
    fixtures::signs(&mut r)?;
    fixtures::fire(&mut r)?;
    fixtures::zones(&mut r)?;
    Ok(Built {
        rows: r.sink.w.finish(),
        warnings: r.warnings,
    })
}
