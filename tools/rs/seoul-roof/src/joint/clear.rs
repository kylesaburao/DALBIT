//! The pad choice by keep-outs (design row B5; director decisions 8 and 13): of a pad's candidate ways in their fixed
//! order, the first that clashes with no keep-out of the caller's classes (`node`, `lattice`, `structure`, from the
//! registry) and none of the turn's own parts (its pieces as written, its caps and the closers laid so far), by
//! `keepout::first_clear`. A pad is chosen, never placed then tested in rounds.
//!
//! The turn's own parts are keep-outs owned by the caller's node, of its own class, at contact (clearance 0).

use graph::NodeId;
use keepout::{Clearance, KeepOut, KeepOutClass, KeepOutSource, first_clear};

use crate::joint::bar::Bar;
use crate::joint::mitre::Shape;
use crate::joint::{JointError, Result};
use crate::names::keepout::CONTACT;

/// The turn's own parts are grown by nothing: contact counts within the chooser's tolerance (the `CONTACT` rows of
/// `names::keepout`).
const NO_CLEARANCE: f64 = 0.0;

/// The pad chooser for one turn.
pub struct PadClear<'a, S: KeepOutSource + ?Sized> {
    /// The keep-outs placed before this element.
    source: &'a S,
    /// The classes a pad must clear in `source`.
    classes: &'a [KeepOutClass],
    /// Contact within this is touching, not a clash (the caller's named tolerance).
    tol: f64,
    /// The caller's node: the owner of the turn's own parts.
    owner: NodeId,
    /// The class of the turn's own parts.
    own_class: KeepOutClass,
    /// The turn's pieces as written and its caps, as keep-outs.
    own: Vec<KeepOut>,
}

impl<'a, S: KeepOutSource + ?Sized> PadClear<'a, S> {
    /// The chooser against `source`'s keep-outs of `classes` and the turn's own `pieces` and `caps` (boxes), owned by
    /// `owner` as `own_class`. An error when a part can't be made a solid.
    pub fn new(
        source: &'a S,
        classes: &'a [KeepOutClass],
        tol: f64,
        owner: NodeId,
        own_class: KeepOutClass,
        parts: &[Bar],
    ) -> Result<Self> {
        let mut chooser = Self {
            source,
            classes,
            tol,
            owner,
            own_class,
            own: Vec::with_capacity(parts.len()),
        };
        for b in parts {
            let k = chooser.keep_out(&b.block()?)?;
            chooser.own.push(k);
        }
        Ok(chooser)
    }

    /// One of the turn's own parts as a keep-out at contact.
    fn keep_out(&self, solid: &geom::Solid) -> Result<KeepOut> {
        let contact = Clearance::new(CONTACT, NO_CLEARANCE)?;
        Ok(KeepOut::inflated(
            self.owner.clone(),
            self.own_class.clone(),
            solid,
            contact,
        )?)
    }

    /// The index of the first of `candidates` (pad wedges, in way order) clear of the source's keep-outs and of the
    /// turn's own parts with the closers already `laid`; `None` when every one clashes.
    pub fn choose(&self, candidates: &[Shape], laid: &[Shape]) -> Result<Option<usize>> {
        let mut own = self.own.clone();
        for s in laid {
            own.push(self.keep_out(&s.wedge_solid()?)?);
        }
        let solids = candidates.iter().map(Shape::wedge_solid).collect::<Result<Vec<_>>>()?;
        let own_classes = [self.own_class.clone()];
        let mut start = 0;
        while let Some(rest) = solids.get(start..) {
            let Some(k) = first_clear(rest, self.source, self.classes, self.tol)? else {
                return Ok(None);
            };
            let pick = start + k;
            let one = solids.get(pick..=pick).ok_or(JointError::Empty("PadClear::choose"))?;
            if first_clear(one, own.as_slice(), &own_classes, self.tol)?.is_some() {
                return Ok(Some(pick));
            }
            start = pick + 1;
        }
        Ok(None)
    }
}
