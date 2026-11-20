//! The roots a MOONLIGHT turn rebuilds, named as docs/ops/build.md and `.claude/agents/moonlight-writer.md` name them,
//! each with the sums file that records its last live build (docs/ops/rules.md "Build code on main isn't live until its
//! root is rebuilt"), and the folders whose commits every expected diff lists.

/// A root a turn rebuilds.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Root {
    /// The name a command line gives.
    pub name: &'static str,
    /// The root's sums file, relative to the repository.
    pub sums: &'static str,
}

/// Every known root. The Context and the District share their sums file.
pub const ROOTS: [Root; 6] = [
    Root {
        name: "Building",
        sums: "studio/snapshots/building.sums",
    },
    Root {
        name: "Context",
        sums: "studio/snapshots/context.sums",
    },
    Root {
        name: "District",
        sums: "studio/snapshots/context.sums",
    },
    Root {
        name: "VerticalSlice",
        sums: "studio/snapshots/vertical-slice.sums",
    },
    Root {
        name: "SkyMask",
        sums: "studio/snapshots/skymask.sums",
    },
    Root {
        name: "GroundHall",
        sums: "studio/snapshots/groundhall.sums",
    },
];

/// The folders whose commits an expected diff lists, for every root (docs/ops/rules.md).
pub const BUILD_FOLDERS: [&str; 2] = ["studio/build", "studio/context"];

/// The root a command line names, if it is one.
pub fn find(name: &str) -> Option<Root> {
    ROOTS.iter().copied().find(|root| root.name == name)
}

/// The known names, comma separated, for a FAIL line.
pub fn names() -> String {
    ROOTS.iter().map(|root| root.name).collect::<Vec<_>>().join(", ")
}
