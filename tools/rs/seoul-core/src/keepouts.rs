//! The keep-out table's row shape every Seoul section's `names` uses (`docs/detail-notes/62/rust-roof.md` section 4,
//! `docs/detail-notes/62/rust-production-stadium.md` section 4): each class, the node kinds that reserve it, the
//! named clearance its solid is grown by (a pointer to the value's one home, never a copy) and the consumers that must
//! clear it. A consumer's own setback is a constant of the consumer, applied in its rule.

/// Where a clearance's value lives.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ClearanceSource {
    /// A datum constant (`seoul_core::consts`, or the owning section's constants), by the Python file and name it
    /// ports.
    Datum {
        /// The file.
        file: &'static str,
        /// The name.
        name: &'static str,
    },
    /// A Kit value by path.
    Kit(&'static [&'static str]),
    /// No clearance: contact counts within Kit.Detail's `JOINT_TOL`.
    Contact,
}

/// The clearance name of a [`ClearanceSource::Contact`] keep-out.
pub const CONTACT: &str = "CONTACT";

/// One keep-out class.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct KeepOutRow {
    /// The class name (a `keepout::KeepOutClass`).
    pub class: &'static str,
    /// The node kinds that reserve it.
    pub reserved_by: &'static [&'static str],
    /// The clearance's constant name, as the keep-out carries it.
    pub clearance: &'static str,
    /// Where its value lives.
    pub source: ClearanceSource,
    /// The consumers (node kinds) that must clear it.
    pub must_clear: &'static [&'static str],
}
