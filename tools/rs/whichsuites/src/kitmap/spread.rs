//! The worklist of what a Kit change reaches, block by block (which_suites_kit.py `_Spread`, `_seed_comment` and
//! `_seed_reads`).

use std::collections::{BTreeMap, BTreeSet};

use super::parse::{Item, Kind, Parsed, Statement, is_comment_or_blank};
use crate::patterns::Patterns;
use crate::py::re::group;

/// The chain separator in `Kit.X.y`.
const DOT: char = '.';

/// What changed: (block, key or None for the whole block) and top-level local names.
pub struct Spread<'a, 't> {
    p: &'a Patterns,
    parsed: &'a Parsed<'t>,
    /// The blocks reached.
    pub blocks: BTreeSet<String>,
    /// The keys reached.
    pub keys: BTreeSet<String>,
    /// Every item added.
    pub seen: BTreeSet<Item>,
    pending: Vec<Item>,
    /// block -> [(line index, its segments after the block)]
    chains: BTreeMap<String, Vec<(usize, Vec<String>)>>,
    /// word -> [line indexes]
    words: BTreeMap<String, Vec<usize>>,
    top_locals: BTreeSet<String>,
}

impl<'a, 't> Spread<'a, 't> {
    /// Indexes every line's `Kit.X...` chains and top-level local names.
    pub fn new(p: &'a Patterns, parsed: &'a Parsed<'t>) -> Self {
        let top_locals = parsed.top_locals();
        let mut chains: BTreeMap<String, Vec<(usize, Vec<String>)>> = BTreeMap::new();
        let mut words: BTreeMap<String, Vec<usize>> = BTreeMap::new();
        for (i, line) in parsed.lines.iter().enumerate() {
            if parsed.owner[i].is_none() || is_comment_or_blank(line) {
                continue;
            }
            let code = parsed.code(p, i);
            for m in p.kit_chain.captures_iter(&code) {
                let mut segments = group(&m, 1)[1..].split(DOT).map(str::to_owned);
                let first = segments.next().unwrap_or_default();
                chains.entry(first).or_default().push((i, segments.collect()));
            }
            let named: BTreeSet<&str> = p.word.find_iter(&code).map(|m| m.as_str()).collect();
            for word in named.into_iter().filter(|w| top_locals.contains(*w)) {
                words.entry(word.to_owned()).or_default().push(i);
            }
        }
        Self {
            p,
            parsed,
            blocks: BTreeSet::new(),
            keys: BTreeSet::new(),
            seen: BTreeSet::new(),
            pending: Vec::new(),
            chains,
            words,
            top_locals,
        }
    }

    /// Adds an item to the worklist once.
    pub fn add(&mut self, item: Item) {
        if self.seen.insert(item.clone()) {
            self.pending.push(item);
        }
    }

    fn statement(&self, i: usize) -> Option<&'a Statement> {
        let parsed: &'a Parsed<'t> = self.parsed;
        parsed.owner[i].map(|n| &parsed.statements[n])
    }

    /// The change a changed line `i` makes; false when it reaches no block or local (`seed_line`).
    pub fn seed_line(&mut self, i: usize) -> bool {
        match self.statement(i) {
            Some(statement) => self.define(statement, i),
            None => false,
        }
    }

    /// Adds what `statement` defines through line `i`; false when it defines nothing (`define`).
    fn define(&mut self, statement: &Statement, i: usize) -> bool {
        match statement.kind {
            Kind::Block => {
                let key = self.parsed.changed_key(self.p, statement, i);
                self.add(Item::Field(statement.block.clone().unwrap_or_default(), key));
                true
            }
            Kind::Local => {
                for name in &statement.locals {
                    self.add(Item::Local(name.clone()));
                }
                !statement.locals.is_empty()
            }
            Kind::Compound => {
                let items = self.parsed.compound_defines(self.p, statement, i, &self.top_locals);
                let any = !items.is_empty();
                for item in items {
                    self.add(item);
                }
                any
            }
        }
    }

    fn lines_reading(&self, item: &Item) -> Vec<usize> {
        match item {
            Item::Local(name) => self.words.get(name).cloned().unwrap_or_default(),
            Item::Field(block, key) => self
                .chains
                .get(block)
                .map(|found| {
                    found
                        .iter()
                        .filter(|(_, segments)| key.as_ref().is_none_or(|k| segments.contains(k)))
                        .map(|(i, _)| *i)
                        .collect()
                })
                .unwrap_or_default(),
        }
    }

    /// Spreads until nothing new appears (`run`).
    pub fn run(&mut self) {
        while let Some(item) = self.pending.pop() {
            if let Item::Field(block, key) = &item {
                self.blocks.insert(block.clone());
                if let Some(key) = key {
                    self.keys.insert(key.clone());
                }
            }
            for i in self.lines_reading(&item) {
                if let Some(statement) = self.statement(i) {
                    self.define(statement, i);
                }
            }
        }
    }

    /// A comment-only line lists the block it sits in or above; it spreads nowhere (`_seed_comment`).
    pub fn seed_comment(&mut self, i: usize) {
        if let Some(block) = self.statement(i).and_then(|s| s.block.clone()) {
            self.blocks.insert(block);
        }
    }

    /// A compound statement that writes nothing lists the blocks it reads; false if it names none (`_seed_reads`).
    pub fn seed_reads(&mut self, i: usize) -> bool {
        let Some(statement) = self.statement(i) else {
            return false;
        };
        let mut named = BTreeSet::new();
        for j in statement.start..=statement.end {
            for m in self.p.kit_chain.captures_iter(&self.parsed.code(self.p, j)) {
                named.insert(group(&m, 1)[1..].split(DOT).next().unwrap_or_default().to_owned());
            }
        }
        let any = !named.is_empty();
        self.blocks.extend(named);
        any
    }
}
