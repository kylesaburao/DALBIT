//! L5's ceiling painting (`game::ceiling`) on the study's grid (`study::ceiling::ceiling_art`): the rectangles cover
//! every tile exactly once with its own colour and none crosses a block's edge, so each block is one element; each tile part, as it ships (the row
//! writer's lattice, `seoul_core`'s `corners`), has its face on the study's plane over exactly its tiles' corners as the
//! study's own triangles place them (`CeilingGrid::positions` and `uvs`), through SKY GATE's placement; its finish and
//! name are its colour's; the seams are the study's lines.
//!
//! Run: `cargo test -p seoul-facades --test game_ceiling` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec3;
use seoul_core::ElementId as RowsElement;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::geometry::corners;
use seoul_core::rows::{ElementWriter, Ref};
use seoul_facades::game::ceiling::{
    FINISHES, ROLES, SEAM_FINISH, SEAM_LAYER, TILE_T, ceiling,
    rects::{BLOCK, BLOCKS, colour_at, rectangles, side},
};
use seoul_facades::game::{GameOut, GameRow};
use seoul_facades::lower::Placement;
use seoul_facades::names::{ElementId, ElementKind, ElementPart};
use seoul_facades::study::ceiling::{CeilingGrid, SEAM_EVERY, SEAM_WIDTH, ceiling_art};

/// The row writer's lattice and the f64 placement: a shipped corner lies this close to where the study puts it.
const LATTICE: f64 = 2e-3;
/// The study's triangles' corners: `P[0]` is uv (0, 0), `P[1]` uv (1, 0) and `P[5]` uv (0, 1) (html line 1260).
const UV00: usize = 0;
const UV10: usize = 1;
const UV01: usize = 5;

/// SKY GATE turned and moved (the plan's section 7), so every check runs through the frame rule.
fn place() -> Placement {
    Placement {
        tower: TowerKey::SkyGate,
        centre: [1468.864, -616.338],
        yaw_deg: -209.037,
    }
}

/// Plan tile coordinates `q` as the study's triangles place them, in plan space.
fn study_point(grid: &CeilingGrid, q: [f64; 2]) -> Vec3 {
    let n = side(grid) as f64;
    let p = grid.positions;
    let at = std::array::from_fn(|k| {
        p[UV00][k] + (p[UV10][k] - p[UV00][k]) * q[0] / n + (p[UV01][k] - p[UV00][k]) * q[1] / n
    });
    place().point(at)
}

/// A row's corners as it ships.
fn shipped(row: &GameRow) -> Vec<Vec3> {
    let mut w = ElementWriter::new(RowsElement::of("towers", "test", "ceiling").unwrap());
    row.part.write(&mut w, 0, "", Ref::None).unwrap();
    corners(&w.finish().parts[0])
}

/// Every point of `want` has a point of `got` within the lattice.
fn covers(got: &[Vec3], want: &[Vec3]) -> bool {
    want.iter().all(|w| got.iter().any(|g| (*g - *w).length() <= LATTICE))
}

/// A row with its corners as it ships.
type Shipped = (GameRow, Vec<Vec3>);

fn rows_of(out: &GameOut, id: &ElementId) -> Vec<GameRow> {
    out.rows.get(id).cloned().unwrap_or_default()
}

#[test]
fn the_rectangles_cover_every_tile_once_in_its_colour_inside_one_block() {
    let grid = ceiling_art();
    let n = side(&grid);
    let mut hits = vec![0u32; n * n];
    let rects = rectangles(&grid);
    for r in &rects {
        assert!(r.x0 < r.x1 && r.y0 < r.y1 && r.x1 <= n && r.y1 <= n, "{r:?}");
        assert_eq!(r.x0 / BLOCK, (r.x1 - 1) / BLOCK, "{r:?} crosses a block along x");
        assert_eq!(r.y0 / BLOCK, (r.y1 - 1) / BLOCK, "{r:?} crosses a block along y");
        for y in r.y0..r.y1 {
            for x in r.x0..r.x1 {
                assert_eq!(colour_at(&grid, x, y), r.colour, "tile ({x}, {y}) in {r:?}");
                hits[y * n + x] += 1;
            }
        }
    }
    assert!(hits.iter().all(|&h| h == 1), "a tile covered other than once");
    let blocks: std::collections::BTreeSet<(usize, usize)> = rects.iter().map(|r| r.block()).collect();
    assert_eq!(blocks.len(), BLOCKS * BLOCKS);
    println!("ceiling rectangles: {} in {} blocks", rects.len(), blocks.len());
}

#[test]
fn each_tile_part_lies_on_the_study_plane_over_its_tiles_in_its_colour() {
    let grid = ceiling_art();
    let out = ceiling(&grid, &place()).unwrap();
    let rects = rectangles(&grid);
    // Each element's rows with their shipped corners, computed once.
    let mut elements: std::collections::BTreeMap<(usize, usize), Vec<Shipped>> = Default::default();
    let mut seen = 0;
    for r in &rects {
        let (col, row) = r.block();
        let rows = elements.entry((col, row)).or_insert_with(|| {
            let id = ElementId::new(TowerKey::SkyGate, ElementKind::Ceiling, col as u32, row as u32, 0);
            rows_of(&out, &id)
                .into_iter()
                .map(|g| {
                    let c = shipped(&g);
                    (g, c)
                })
                .collect()
        });
        let want: Vec<Vec3> = [[r.x0, r.y0], [r.x1, r.y0], [r.x1, r.y1], [r.x0, r.y1]]
            .iter()
            .map(|q| study_point(&grid, [q[0] as f64, q[1] as f64]))
            .collect();
        let (part, corners) = rows
            .iter()
            .find(|(_, c)| covers(c, &want))
            .unwrap_or_else(|| panic!("no part over {r:?}"));
        assert_eq!(part.part.finish.to_string(), FINISHES[r.colour]);
        assert_eq!(part.name, Some(ROLES[r.colour]));
        assert!((part.part.size.z - TILE_T).abs() < 1e-9);
        assert!(!part.flags.collide && !part.flags.seat && !part.flags.shadow);
        // Its other face is up toward the lintel, not below the plane.
        let plane = study_point(&grid, [0.0, 0.0]).z;
        assert!(corners.iter().all(|c| c.z >= plane - LATTICE));
        seen += 1;
    }
    let tiles: usize = out
        .rows
        .iter()
        .filter(|(id, _)| !matches!(id.part, ElementPart::Element { t, .. } if t == SEAM_LAYER))
        .map(|(_, v)| v.len())
        .sum();
    assert_eq!(tiles, seen);
}

#[test]
fn the_seams_are_the_study_lines_under_the_tiles() {
    let grid = ceiling_art();
    let out = ceiling(&grid, &place()).unwrap();
    let id = ElementId::new(TowerKey::SkyGate, ElementKind::Ceiling, 0, 0, SEAM_LAYER);
    let seams = rows_of(&out, &id);
    let n = side(&grid);
    let lines = (SEAM_EVERY..n).step_by(SEAM_EVERY).count();
    assert_eq!(seams.len(), 2 * lines);
    let nf = n as f64;
    let plane = study_point(&grid, [0.0, 0.0]).z;
    for (k, i) in (SEAM_EVERY..n).step_by(SEAM_EVERY).enumerate() {
        let at = i as f64;
        let along_y = [[at, 0.0], [at + SEAM_WIDTH, 0.0], [at + SEAM_WIDTH, nf], [at, nf]];
        let along_x = [
            [0.0, nf - at - SEAM_WIDTH],
            [nf, nf - at - SEAM_WIDTH],
            [nf, nf - at],
            [0.0, nf - at],
        ];
        for (row, quad) in [(&seams[2 * k], along_y), (&seams[2 * k + 1], along_x)] {
            let want: Vec<Vec3> = quad.iter().map(|q| study_point(&grid, *q)).collect();
            let got = shipped(row);
            assert!(covers(&got, &want), "seam {k}");
            assert!(
                got.iter().all(|c| c.z <= plane + LATTICE),
                "seam {k} reaches into the tiles"
            );
            assert_eq!(row.part.finish.to_string(), SEAM_FINISH);
            assert_eq!(row.name, None);
        }
    }
}
