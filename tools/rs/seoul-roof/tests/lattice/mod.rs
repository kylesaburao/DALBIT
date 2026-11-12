//! The whole lattice built in Rust from the rib parts oracle's inputs (`oracle/dump_ribparts.py`): the Shell from its
//! seats, the members' `structure` keep-outs from its spine and edge rows (as packages P9 and P10 reserve them: every
//! row of a spine, mouth, return and tower edge as written; the crown's rows make the `hub` cylinder, `HUB_CLEAR` about
//! the root over their heights, as `roof.spine_crown.main` reserves it), then per lobe its lines, rib frames, kept
//! crossings, node groups, ribs (first family by index, then second) and cross pieces, each placed against what the
//! nodes before it reserved, as the graph's nodes are.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use geom::solid::Cylinder;
use geom::{Aabb3, Frame, Solid, Vec2, Vec3};
use graph::NodeId;
use keepout::{Clearance, KeepOut, Registry, bounds_of};
use kit::Kit;
use seoul_core::consts::RoofDims;
use seoul_core::consts::kit_refs::KitDetail;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_ASPECT_PATH, JOINT_SECTION_PATH, JOINT_TOL_PATH};
use seoul_core::facts::shell::{Seat, ShellData, ShellParams};
use seoul_core::oracle::{self, OracleInput};
use seoul_core::rows::{ElementWriter, PartSpec, Ref, Shape as RowShape};
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use seoul_core::{ElementId, ElementRows};
use seoul_roof::joint::{JointRules, Section};
use seoul_roof::lattice::crossings::KeptCrossings;
use seoul_roof::lattice::lines::{LobeLines, lobe_lines};
use seoul_roof::names::ids;
use seoul_roof::names::keepout::{HUB, LATTICE, NODE, STRUCTURE, class, row};
use seoul_roof::names::rows::component::{SPINE_HUB, SPINE_HUB_BOLT_CAP, SPINE_HUB_BOSS, SPINE_HUB_MEDALLION};
use seoul_roof::names::rows::family::{CROSS, FIRST, SECOND};
use seoul_roof::names::rows::{model, rib_id as rib_source};
use seoul_roof::peers::rows::solid_of;
use seoul_roof::ribs::cross::{CrossCtx, CrossOut, LobeRib, lobe_cross};
use seoul_roof::ribs::emit::{LatticeRows, keep_outs};
use seoul_roof::ribs::frames::{LobeCtx, RibFrames, crossings_of, rib_frames};
use seoul_roof::ribs::lay::fill_back;
use seoul_roof::ribs::members::Members;
use seoul_roof::ribs::nodes::{NodesOut, node_group, nodes_id, write_nodes};
use seoul_roof::ribs::parts::{Landed, Landing, RibOut, classes, rib_id, rib_parts, write_parts};
use seoul_roof::ribs::pieces::{PadRule, PartCtx};
use seoul_roof::ribs::reads::Both;
use seoul_roof::ribs::reads::{REGISTRY_CELL, rules_of};
use seoul_roof::ribs::reserve::Reserve;
use seoul_roof::ribs::rib::RibRules;
use seoul_roof::ribs::runs::rib_line;
use seoul_roofshell::build_shell;
use serde_json::Value;

/// The env var naming a dump to read instead of [`FIXTURE`].
pub const ENV: &str = "SEOUL_ORACLE_RIBPARTS";
/// The committed sample of the dump (under 1 MB).
pub const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/ribparts.json");
/// The fixture's name in a STALE line.
pub const NAME: &str = "ribparts";
/// The repo inputs the tests read: Kit.Detail's five values (the seats, params and rows are the dump's, the roof dims
/// code).
pub const INPUTS: [OracleInput; 5] = [
    OracleInput::Kit(&JOINT_TOL_PATH),
    OracleInput::Kit(&COPLANAR_SET_PATH),
    OracleInput::Kit(&COPLANAR_TOL_PATH),
    OracleInput::Kit(&JOINT_SECTION_PATH),
    OracleInput::Kit(&JOINT_ASPECT_PATH),
];

/// The dump, or `None` when the fixture is stale (its line printed).
pub fn dump(check: bool) -> Option<Value> {
    let repo = crate::support::repo();
    if check && !oracle::fresh(NAME, Path::new(FIXTURE), &repo, &INPUTS).unwrap() {
        return None;
    }
    let path = std::env::var(ENV).unwrap_or_else(|_| FIXTURE.to_owned());
    Some(serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap())
}

/// The inputs: the Shell, the rules and the members' keep-outs.
pub struct Inputs {
    pub shell: ShellData,
    pub rules: RibRules,
    pub joint: JointRules,
    pub coplanar_tol: f64,
    pub members: Members,
    /// The `structure` keep-outs (spines, then edges) and the `hub`.
    pub reserved: Vec<Vec<KeepOut>>,
}

fn arr(v: &Value) -> &Vec<Value> {
    v.as_array().expect("an array")
}
fn num(v: &Value) -> f64 {
    v.as_f64().expect("a number")
}

/// The Shell, the rules from Kit.Detail and the members from the dump.
pub fn inputs(dump: &Value, repo: &std::path::Path) -> Inputs {
    let root: Vec2 = serde_json::from_value(dump["root"].clone()).unwrap();
    let params: ShellParams = serde_json::from_value(dump["params"].clone()).unwrap();
    let seats: Vec<Seat> = serde_json::from_value(dump["seats"].clone()).unwrap();
    let shell = build_shell(root, seats, params).unwrap();
    let kit = Kit::load(repo).unwrap();
    let d = KitDetail::load(&kit).unwrap();
    let (rules, joint) = rules_of(
        d.joint_tol.value,
        d.coplanar_set.value,
        d.coplanar_tol.value,
        d.joint_section.value,
        d.joint_aspect.value,
    );
    let sections: Vec<Section> = shell
        .seats
        .iter()
        .map(|s| Section {
            w: s.spine_section.w,
            h: s.spine_section.h,
        })
        .collect();
    let members = Members::stand_ins(&shell, &sections).unwrap();
    let reserved = reserved(dump, &shell);
    Inputs {
        shell,
        rules,
        joint,
        coplanar_tol: d.coplanar_tol.value,
        members,
        reserved,
    }
}

/// A sampled row (`[shape, cx, cy, cz, sx, sy, sz, yaw, pitch, roll, component, model]`) written on the lattice.
fn write_row(w: &mut ElementWriter, r: &[Value]) {
    let n = |i: usize| num(&r[i]);
    w.part(&PartSpec {
        shape: RowShape::parse(r[0].as_str().unwrap()).unwrap(),
        centre: Vec3::new(n(1), n(2), n(3)),
        size: Vec3::new(n(4), n(5), n(6)),
        angles: [n(7), n(8), n(9)],
        finish: "P:Oak",
        meta: 0,
        flags: "s",
        model: Ref::None,
    })
    .unwrap();
}

const CROWN: [&str; 4] = [SPINE_HUB, SPINE_HUB_BOSS, SPINE_HUB_MEDALLION, SPINE_HUB_BOLT_CAP];

/// The members' keep-outs (module doc).
fn reserved(dump: &Value, sh: &ShellData) -> Vec<Vec<KeepOut>> {
    let structure = class(STRUCTURE).unwrap();
    let clear = Clearance::new(row(STRUCTURE).unwrap().clearance, 0.0).unwrap();
    let mut out = Vec::new();
    let (mut z0, mut z1) = (f64::INFINITY, f64::NEG_INFINITY);
    for (list, kind) in [("spines", "spine"), ("edges", "mouth")] {
        let owner = ids::roof(kind, "oracle").unwrap();
        let mut w = ElementWriter::new(ElementId::new(owner.as_str()).unwrap());
        for r in arr(&dump["structure"][list]) {
            let r = arr(r);
            let (component, model_name) = (r[10].as_str().unwrap(), r[11].as_str().unwrap());
            if CROWN.contains(&component) {
                let reach = num(&r[4]).max(num(&r[5])).max(num(&r[6])) / 2.0;
                z0 = z0.min(num(&r[3]) - reach);
                z1 = z1.max(num(&r[3]) + reach);
                continue;
            }
            if model_name.starts_with(model::SPINE_LIGHTS) {
                continue;
            }
            write_row(&mut w, r);
        }
        let rows = w.finish();
        out.push(
            rows.parts
                .iter()
                .map(|p| {
                    KeepOut::inflated(owner.clone(), structure.clone(), &solid_of(p).unwrap(), clear.clone()).unwrap()
                })
                .collect(),
        );
    }
    let (frame, length) = Frame::from_member(sh.root.at_z(z0), sh.root.at_z(z1)).unwrap();
    let hub = Solid::Cylinder(Cylinder::new(frame, length, RoofDims::HUB_CLEAR).unwrap());
    let owner = ids::roof("spine_crown", "main").unwrap();
    let hub_clear = Clearance::new(row(HUB).unwrap().clearance, 0.0).unwrap();
    out.push(vec![
        KeepOut::inflated(owner, class(HUB).unwrap(), &hub, hub_clear).unwrap(),
    ]);
    out
}

/// One element built: its rows and keep-outs.
pub struct Element<F> {
    pub id: NodeId,
    pub facts: F,
    pub rows: ElementRows,
    pub keep_outs: Vec<KeepOut>,
}

/// One lobe built.
pub struct Lobe {
    pub lines: LobeLines,
    pub frames: [Vec<RibFrames>; 2],
    pub kept: KeptCrossings,
    pub nodes: Vec<Element<NodesOut>>,
    pub ribs: Vec<Element<RibOut>>,
    pub cross: Element<CrossOut>,
}

/// The box a rib's frames lie in, grown by its reach (its section and its ends' slack).
fn frames_box(f: &RibFrames, grow: f64) -> Option<Aabb3> {
    let mut pts = Vec::new();
    for run in &f.runs {
        for fr in &run.frames {
            pts.push(fr.o);
            pts.push(fr.o + fr.t * fr.length);
        }
    }
    let b = Aabb3::from_points(&pts).ok()?;
    b.expand(grow).ok()
}

/// Lobe `k`'s lines, rib frames (first family, then second) and kept crossings.
pub fn frames_of(i: &Inputs, k: usize) -> (LobeLines, [Vec<RibFrames>; 2], KeptCrossings) {
    let lines = lobe_lines(&i.shell, k).unwrap();
    let lc = LobeCtx {
        sh: &i.shell,
        rules: &i.rules,
        members: &i.members,
        lines: &lines,
        back: fill_back,
    };
    let firsts: Vec<RibFrames> = (0..lines.families[0].len())
        .map(|p| rib_frames(&lc, FIRST, p, &[]).unwrap())
        .collect();
    let seconds: Vec<RibFrames> = (0..lines.families[1].len())
        .map(|p| rib_frames(&lc, SECOND, p, &firsts).unwrap())
        .collect();
    let all: Vec<RibFrames> = firsts.iter().chain(&seconds).cloned().collect();
    let kept = crossings_of(&lines, &all).unwrap();
    (lines, [firsts, seconds], kept)
}

/// Lobe `k` built whole (module doc).
pub fn build_lobe(i: &Inputs, k: usize) -> Lobe {
    let sh = &i.shell;
    let (lines, [firsts, seconds], kept) = frames_of(i, k);
    let lc = LobeCtx {
        sh,
        rules: &i.rules,
        members: &i.members,
        lines: &lines,
        back: fill_back,
    };
    let all: Vec<RibFrames> = firsts.iter().chain(&seconds).cloned().collect();
    let lobe = u32::try_from(k).unwrap();
    let base_lists: Vec<&[KeepOut]> = i.reserved.iter().map(Vec::as_slice).collect();
    let base = Registry::from_lists(&base_lists, REGISTRY_CELL).unwrap();
    let node_classes = [class(STRUCTURE).unwrap(), class(HUB).unwrap()];
    let mut nodes = Vec::new();
    for f in &firsts {
        let out = node_group(sh, &i.rules, (&lines, &kept), (f, &seconds), (&base, &node_classes)).unwrap();
        let id = nodes_id(lobe, f.rib.index).unwrap();
        let mut rows = LatticeRows::new(&id).unwrap();
        write_nodes(&mut rows, lobe, &out.nodes).unwrap();
        let rows = rows.finish();
        let keep = keep_outs(&id, &class(NODE).unwrap(), &rows).unwrap();
        nodes.push(Element {
            id,
            facts: out,
            rows,
            keep_outs: keep,
        });
    }
    let mut lists: Vec<&[KeepOut]> = i.reserved.iter().map(Vec::as_slice).collect();
    lists.extend(nodes.iter().map(|n| n.keep_outs.as_slice()));
    let base = Registry::from_lists(&lists, REGISTRY_CELL).unwrap();
    let pc = PartCtx {
        sh,
        rules: &i.rules,
        joint: &i.joint,
    };
    let [clear, pad, land] = classes().unwrap();
    let own = class(LATTICE).unwrap();
    let grow = i.rules.slack + i.rules.sec.w + i.rules.sec.h;
    let mut ribs: Vec<Element<RibOut>> = Vec::new();
    for f in &all {
        let id = rib_id(f.rib).unwrap();
        let reach = frames_box(f, grow);
        let near: Vec<&Element<RibOut>> = ribs
            .iter()
            .filter(|r| match (reach, bounds_of(&r.keep_outs).unwrap()) {
                (Some(a), Some(b)) => a.intersects(&b),
                _ => false,
            })
            .collect();
        let local_lists: Vec<&[KeepOut]> = near.iter().map(|r| r.keep_outs.as_slice()).collect();
        let local = Registry::from_lists(&local_lists, REGISTRY_CELL).unwrap();
        let both = Both(&base, &local);
        let mut landed = Vec::new();
        if f.rib.family == SECOND {
            for r in near.iter().filter(|r| r.facts.rib.family == FIRST) {
                for p in &r.facts.parts {
                    landed.push(Landed::of(r.facts.pos, p).unwrap());
                }
            }
        }
        let landing = Landing {
            source: &both,
            classes: &land,
            landed: &landed,
        };
        let pads = PadRule {
            source: &both,
            classes: &pad,
            owner: &id,
            own: &own,
        };
        let reserve = Reserve {
            source: &both,
            classes: &clear,
            least: i.rules.coplanar_set,
            tol: i.joint.tol,
        };
        let out = rib_parts(&pc, f, &landing, &pads, &reserve).unwrap();
        let mut rows = LatticeRows::new(&id).unwrap();
        write_parts(&mut rows, &out.parts, &rib_source(lobe, f.rib.family, f.rib.index)).unwrap();
        let rows = rows.finish();
        let keep = keep_outs(&id, &own, &rows).unwrap();
        ribs.push(Element {
            id,
            facts: out,
            rows,
            keep_outs: keep,
        });
    }
    let mut lists: Vec<&[KeepOut]> = i.reserved.iter().map(Vec::as_slice).collect();
    lists.extend(nodes.iter().map(|n| n.keep_outs.as_slice()));
    lists.extend(ribs.iter().map(|r| r.keep_outs.as_slice()));
    let everything = Registry::from_lists(&lists, REGISTRY_CELL).unwrap();
    let lobe_ribs: Vec<LobeRib<'_>> = all
        .iter()
        .zip(&ribs)
        .map(|(f, r)| LobeRib {
            line: rib_line(
                &i.members,
                f.rib.family,
                f.pos,
                &lines.families[f.rib.family as usize][f.pos],
            )
            .unwrap(),
            frames: f,
            out: &r.facts,
        })
        .collect();
    let id = ids::roof("cross", &ids::lobe_key(lobe)).unwrap();
    let cc = CrossCtx {
        lobe: lc,
        parts: pc,
        source: &everything,
        owner: &id,
    };
    let out = lobe_cross(&cc, lobe, &lobe_ribs).unwrap();
    let mut rows = LatticeRows::new(&id).unwrap();
    for (index, parts) in &out.pieces {
        write_parts(&mut rows, parts, &rib_source(lobe, CROSS, *index)).unwrap();
    }
    let rows = rows.finish();
    let keep = keep_outs(&id, &own, &rows).unwrap();
    let cross = Element {
        id,
        facts: out,
        rows,
        keep_outs: keep,
    };
    Lobe {
        lines,
        frames: [firsts, seconds],
        kept,
        nodes,
        ribs,
        cross,
    }
}
