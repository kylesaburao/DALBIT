//! The clients' plan's `Towers` table (`page::show_plan`): the committed `SeoulShowPlan.luau` spliced with its own
//! ArchDomains (read back from the file) gives the file's bytes again, so the writer's layout is the generator's; spliced
//! with other runs, every byte outside the value's `Towers` table is the committed file's and the table reads back as
//! those runs; a text with no `Towers` table, or two, is refused.
//!
//! Run: `cargo test -p seoul-facades --test page_show_plan` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use luaupage::{Value, parse_page};
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::show::ShowRole;
use seoul_facades::names::ElementId;
use seoul_facades::page::show_plan::{ARCH_DOMAINS, FIELDS, SHOW_PLAN_PATH, TOWERS, splice, towers_table};
use seoul_facades::run::entries::RunFact;

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn committed() -> String {
    std::fs::read_to_string(repo().join(SHOW_PLAN_PATH)).unwrap()
}

/// The plan table's `Towers` value in a page's text.
fn towers_of(text: &str) -> Value {
    let page = parse_page(text).unwrap();
    let plan = page.typed.first().expect("the page's typed plan local");
    plan.value.as_map().unwrap().get(TOWERS).unwrap().clone()
}

/// A number field of a row.
fn number(row: &luaupage::Map, key: &str) -> f64 {
    match row.get(key).unwrap() {
        Value::Number(n) => n.value(),
        v => panic!("{key} is {v:?}"),
    }
}

/// A string field of a row.
fn string(row: &luaupage::Map, key: &str) -> String {
    match row.get(key).unwrap() {
        Value::Str(s) => s.clone(),
        v => panic!("{key} is {v:?}"),
    }
}

/// The ArchDomains rows of a `Towers` value as run facts (the element is the run's, which the table doesn't hold).
fn facts_of(towers: &Value) -> Vec<RunFact> {
    let [id, group, topology, samples, origin, direction, radius] = FIELDS;
    let Some(Value::List(rows)) = towers.as_map().unwrap().get(ARCH_DOMAINS) else {
        panic!("no ArchDomains list");
    };
    rows.iter()
        .map(|r| {
            let r = r.as_map().unwrap();
            assert_eq!(
                r.keys().collect::<Vec<_>>(),
                FIELDS,
                "a row's fields in DOMAIN_FIELDS order"
            );
            RunFact {
                id: string(r, id),
                element: ElementId::show_run(TowerKey::Gust, ShowRole::Eave, 1),
                group: string(r, group),
                topology: string(r, topology),
                sample_count: number(r, samples) as u32,
                origin: number(r, origin) as u32,
                direction: number(r, direction) as u32,
                radius: number(r, radius),
            }
        })
        .collect()
}

/// The byte ranges before and after the value's `Towers` table.
fn outside(text: &str) -> (&str, &str) {
    let open = text.find("\n\tTowers = {\n").unwrap() + 1;
    let close = open + text[open..].find("\n\t},\n").unwrap() + "\n\t},\n".len();
    (&text[..open], &text[close..])
}

#[test]
fn the_committed_table_splices_back_to_the_same_bytes() {
    let text = committed();
    let facts = facts_of(&towers_of(&text));
    assert!(!facts.is_empty(), "the committed file has ArchDomains");
    let again = splice(&text, &towers_table(&facts).unwrap()).unwrap();
    assert!(again == text, "the committed Towers table rewritten is the same bytes");
}

#[test]
fn other_runs_change_only_the_towers_table() {
    let text = committed();
    let mut facts = facts_of(&towers_of(&text));
    facts.truncate(3);
    for (k, f) in facts.iter_mut().enumerate() {
        f.sample_count += 7 * (k as u32 + 1);
    }
    let extra = RunFact {
        id: "house.Gust.chamfer_line.099".to_owned(),
        element: ElementId::show_run(TowerKey::Gust, ShowRole::Chamfer, 99),
        group: "Gust".to_owned(),
        topology: "path".to_owned(),
        sample_count: 11,
        origin: 0,
        direction: 1,
        radius: 1.0,
    };
    facts.push(extra);
    let out = splice(&text, &towers_table(&facts).unwrap()).unwrap();
    assert_ne!(out, text);
    assert_eq!(
        outside(&out),
        outside(&text),
        "every byte outside the Towers table kept"
    );
    let back = facts_of(&towers_of(&out));
    assert_eq!(back.len(), facts.len());
    for (a, b) in back.iter().zip(&facts) {
        assert_eq!(
            (
                &a.id,
                &a.group,
                &a.topology,
                a.sample_count,
                a.origin,
                a.direction,
                a.radius
            ),
            (
                &b.id,
                &b.group,
                &b.topology,
                b.sample_count,
                b.origin,
                b.direction,
                b.radius
            )
        );
    }
}

#[test]
fn a_text_without_one_towers_table_is_refused() {
    let table = towers_table(&[]).unwrap();
    assert!(splice("local plan = {\n\tRoof = {\n\t},\n}\n", &table).is_err());
    let two = "local plan = {\n\tTowers = {\n\t},\n\tTowers = {\n\t},\n}\n";
    assert!(splice(two, &table).is_err());
    assert!(splice("local plan = {\n\tTowers = {\n", &table).is_err());
}
