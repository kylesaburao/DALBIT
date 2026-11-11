//! `Shell.__init__` in its own order: the seats sorted by spine bearing, the tower edges, the return and its cut, the
//! fans, E's ease, the J and E bridges, the tower edges' beak bridges, `r_in`, the K table; then the bearing indexes
//! and the crease lines.

use geom::Vec2;
use geom::pymath::{dist, py_remainder};
use seoul_core::facts::shell::{
    ArrivalFace, BearingIndex, BridgeKind, KTable, ReturnEase, Seat, ShellData, ShellEdge, ShellParams, ShellReturn,
    WindowBridge,
};

use crate::consts::{ARRIVAL_TOL, EPS, SEAT_STEPS, TANGENT_STEP};
use crate::creases::creases;
use crate::error::{Result, ShellError};
use crate::fan::fan;
use crate::index::{self, Arc};
use crate::outline::{bearing, edge_radius, mouth_range};
use crate::plane::{arrival_face, landing, unit2};
use crate::surface::k_exact;
use crate::turn::{TURN, ccw_from, wrap};
use crate::window::{bridge_of, corner_fall, corner_rise};

/// Builds the Shell from its seats (any order) and parameters, as `seoul_roof_geom.Shell(root, seats, params)`.
pub fn build_shell(root: Vec2, mut seats: Vec<Seat>, params: ShellParams) -> Result<ShellData> {
    if seats.is_empty() || seats.iter().any(|s| s.edge.is_empty()) {
        return Err(ShellError::NoSeats);
    }
    seats.sort_by(|a, b| wrap(a.truss.angle).total_cmp(&wrap(b.truss.angle)));
    let empty = BearingIndex {
        breaks: Vec::new(),
        cells: Vec::new(),
    };
    let mut s = ShellData {
        root,
        params,
        edges: Vec::new(),
        returns: Vec::new(),
        eases: Vec::new(),
        bridges: Vec::new(),
        r_in: 0.0,
        table: KTable {
            step: TURN / params.smooth_grid as f64,
            cum: Vec::new(),
            cum2: Vec::new(),
        },
        fans: Vec::new(),
        sector_index: empty.clone(),
        bridge_index: empty,
        creases: Vec::new(),
        seats,
    };
    s.edges = s
        .seats
        .iter()
        .map(|seat| chain_edge(root, seat.edge.iter().map(|v| v.p).collect(), None))
        .collect();
    find_return(&mut s)?;
    s.fans = s.edges.iter().map(|e| fan(root, &e.chain)).collect();
    s.sector_index = index::build(&sector_arcs(&s)?);
    let radius = |t: f64| edge_radius(&s, t);
    let eases = s
        .returns
        .iter()
        .map(|r| {
            Ok(ReturnEase {
                mouth: r.mouth,
                jump: corner_rise(&radius, r.ray, TANGENT_STEP)?,
            })
        })
        .collect::<Result<Vec<_>>>()?;
    let mut bridges = Vec::new();
    for r in &s.returns {
        let (aj, half) = (r.ray + r.width, r.width / 2.0);
        if corner_fall(&radius, aj, TANGENT_STEP)? > 0.0 {
            let kind = BridgeKind::ReturnJ { mouth: r.mouth };
            bridges.push(bridge_of(&radius, kind, aj - half, aj + half, TANGENT_STEP)?);
        }
    }
    for r in &s.returns {
        let half = r.width / 2.0;
        if corner_fall(&radius, r.ray, TANGENT_STEP)? > 0.0 {
            let kind = BridgeKind::ReturnE { mouth: r.mouth };
            bridges.push(bridge_of(&radius, kind, r.ray - half, r.ray + half, TANGENT_STEP)?);
        }
    }
    tower_bridges(&s, &mut bridges)?;
    let r_in = grid_radii_min(&s)? - EPS;
    s.eases = eases;
    s.bridges = bridges;
    s.r_in = r_in;
    s.bridge_index = index::build(
        &s.bridges
            .iter()
            .map(|b| Arc {
                start: b.start,
                width: b.width,
            })
            .collect::<Vec<_>>(),
    );
    s.table = table(&s)?;
    s.creases = creases(&s)?;
    Ok(s)
}

/// `_chain_edge(chain)`.
fn chain_edge(root: Vec2, chain: Vec<Vec2>, cut: Option<usize>) -> ShellEdge {
    let b = |p: Vec2| wrap((p.y - root.y).atan2(p.x - root.x));
    let a0 = chain.first().map_or(0.0, |p| b(*p));
    let span = chain.last().map_or(0.0, |p| ccw_from(a0, b(*p)));
    ShellEdge { chain, a0, span, cut }
}

/// The sector index's arcs: the tower edges, the mouths, the returns.
fn sector_arcs(s: &ShellData) -> Result<Vec<Arc>> {
    let mut arcs: Vec<Arc> = s
        .edges
        .iter()
        .map(|e| Arc {
            start: e.a0,
            width: e.span,
        })
        .collect();
    for k in 0..s.edges.len() {
        let (start, width) = mouth_range(s, k)?;
        arcs.push(Arc { start, width });
    }
    arcs.extend(s.returns.iter().map(|r| Arc {
        start: r.ray,
        width: r.width,
    }));
    Ok(arcs)
}

/// `_find_returns()`: the arrival mouth's return, the next tower's edge cut to start at J.
fn find_return(s: &mut ShellData) -> Result<()> {
    let p = s.params;
    let Some(axis) = p.arrival_axis else {
        return Ok(());
    };
    let gap = p.landing_gap.ok_or(ShellError::NoLandingGap)?;
    let n = s.edges.len();
    let off = |m: usize| -> Result<f64> {
        let (start, width) = mouth_range(s, m)?;
        Ok(py_remainder(start + width / 2.0 - axis, TURN).abs())
    };
    let mut k = 0;
    let mut best = off(0)?;
    for m in 1..n {
        let o = off(m)?;
        if o < best {
            (k, best) = (m, o);
        }
    }
    if best > ARRIVAL_TOL {
        return Err(ShellError::NoArrivalMouth { axis });
    }
    let nxt = (k + 1) % n;
    let (e, seat) = (&s.edges[nxt], &s.seats[nxt]);
    let ra = dist(s.root, *s.edges[k].chain.last().ok_or(ShellError::NoSeats)?);
    let point_e = Vec2::new(s.root.x + ra * e.a0.cos(), s.root.y + ra * e.a0.sin());
    let (at, mut j, member) = landing(&e.chain, &seat.members, point_e, gap)?;
    let mut face = None;
    if let Some(depth) = p.landing_depth {
        let m = seat.members.get(member).ok_or(ShellError::Index {
            what: "member",
            index: member,
        })?;
        let f = arrival_face(m, point_e)?;
        j = on_cut(point_e, j, f, depth)?;
        if let Some(width) = p.landing_width {
            j = seated(point_e, j, f, m.out, depth, width, p.landing_margin)?;
        }
        face = Some(f);
    }
    if ccw_from(e.a0, bearing(s, j)) >= ccw_from(e.a0, seat.truss.angle) {
        return Err(ShellError::PastSpine);
    }
    let (ray, width) = (e.a0, ccw_from(e.a0, bearing(s, j)));
    let chain: Vec<Vec2> = std::iter::once(j).chain(e.chain.iter().skip(at).copied()).collect();
    s.edges[nxt] = chain_edge(s.root, chain, Some(at));
    s.returns.push(ShellReturn {
        mouth: k,
        e: point_e,
        j,
        ray,
        width,
        face,
        member,
    });
    Ok(())
}

/// `_on_cut(e, j0, face)`: where the line from E through J0 crosses the cut plane, `depth` off the arrival face.
fn on_cut(e: Vec2, j0: Vec2, face: ArrivalFace, depth: f64) -> Result<Vec2> {
    let (c, n, d) = (face.corner, face.normal, unit2(j0 - e, "on_cut")?);
    let along = d.x * n.x + d.y * n.y;
    if along > -EPS {
        return Err(ShellError::AlongFace);
    }
    let t = (depth - ((e.x - c.x) * n.x + (e.y - c.y) * n.y)) / along;
    Ok(Vec2::new(e.x + d.x * t, e.y + d.y * t))
}

/// `_seated(e, j, face)`: J moved along the cut plane so the end's shoe seats wholly on the arrival face (SEAT_STEPS
/// passes of the skew).
fn seated(
    e: Vec2,
    mut j: Vec2,
    face: ArrivalFace,
    out: Vec2,
    depth: f64,
    width: f64,
    margin: Option<f64>,
) -> Result<Vec2> {
    let (c, n, back) = (face.corner, face.normal, Vec2::new(-out.x, -out.y));
    for _ in 0..SEAT_STEPS {
        let d = unit2(j - e, "seated")?;
        let cut = width / (d.x * n.x + d.y * n.y).abs();
        let reach = cut + margin.unwrap_or(0.0);
        j = Vec2::new(c.x + n.x * depth + back.x * reach, c.y + n.y * depth + back.y * reach);
    }
    Ok(j)
}

/// `_find_tower_bridges()`: a bridge across each beak inside a tower edge that no other bridge spans.
fn tower_bridges(s: &ShellData, out: &mut Vec<WindowBridge>) -> Result<()> {
    let radius = |t: f64| edge_radius(s, t);
    for (i, e) in s.edges.iter().enumerate() {
        let inner = e.chain.len().saturating_sub(1);
        for (v, p) in e.chain.iter().enumerate().take(inner).skip(1) {
            let a = bearing(s, *p);
            if out.iter().any(|b| ccw_from(b.start, a) < b.width) {
                continue;
            }
            if corner_fall(&radius, a, TANGENT_STEP)? <= 0.0 {
                continue;
            }
            let mut stops = vec![e.a0, e.a0 + e.span, s.seats[i].truss.angle];
            stops.extend(out.iter().flat_map(|b| [b.start, b.start + b.width]));
            let mut half = s.params.outline_band / radius(a)?;
            for st in stops {
                half = half.min(py_remainder(st - a, TURN).abs());
            }
            if half > 0.0 {
                let kind = BridgeKind::Beak { tower: i, vertex: v };
                out.push(bridge_of(&radius, kind, a - half, a + half, TANGENT_STEP)?);
            }
        }
    }
    Ok(())
}

/// The least of `_grid_radii()`: R on the grid (bearing TURN j / n) and every chain point's radius.
fn grid_radii_min(s: &ShellData) -> Result<f64> {
    let n = s.params.smooth_grid;
    let mut least = f64::INFINITY;
    for j in 0..n {
        least = least.min(edge_radius(s, TURN * j as f64 / n as f64)?);
    }
    for p in s.edges.iter().flat_map(|e| &e.chain) {
        least = least.min(dist(s.root, *p));
    }
    Ok(least)
}

/// `_table()`: K's first integral by the trapezoid rule and its second exactly over that.
fn table(s: &ShellData) -> Result<KTable> {
    let n = s.params.smooth_grid;
    let step = TURN / n as f64;
    let mut ks = (0..n)
        .map(|j| k_exact(s, step * j as f64))
        .collect::<Result<Vec<_>>>()?;
    ks.push(k_exact(s, 0.0)?);
    let (mut cum, mut cum2) = (vec![0.0], vec![0.0]);
    for j in 0..n {
        cum.push(cum[j] + (ks[j] + ks[j + 1]) / 2.0 * step);
        cum2.push(cum2[j] + (cum[j] + cum[j + 1]) / 2.0 * step);
    }
    Ok(KTable { step, cum, cum2 })
}
