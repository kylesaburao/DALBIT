//! A track's structure from its bars' features: each bar full or low against the track's own groove, the runs of
//! those, and the labelled spans. Pure: bar features in, bar spans out.

use crate::bars::Bars;
use crate::consts::{
    BASS_DB, BUILD_BARS, BUILD_HIGH_DB, BUILD_RMS_DB, BUILD_SLACK_DB, DROP_BARS, GAP_BARS, GROOVE_QUANTILE, KICK_MIN,
    KICK_OUT_SHARE, KICK_REF_BARS, KICK_SHARE, LABEL_BREAKDOWN, LABEL_BUILD, LABEL_DROP, LABEL_INTRO, LABEL_MAIN,
    LABEL_OUTRO, LABEL_UNKNOWN, LAND_BARS, LAND_DB, LEVEL_DB, MIN_BREAK_BARS, OUTRO_PHRASES, PEAK_SNAP_DB,
    STRIPE_SHARE,
};
use crate::envelope::Complex;
use crate::py::fsum;

/// A bar against the groove.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum State {
    /// At the groove's level, with its bass and its kick.
    Full,
    /// Under it: the level, the bass or the kick is out.
    Low,
    /// Too little of the bar is known.
    Unknown,
}

/// Bars `[start, end)` under one ShowNames.SectionLabel value.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Span {
    pub start: usize,
    pub end: usize,
    pub label: &'static str,
}

/// The track's own reference: each feature's GROOVE_QUANTILE over its known bars.
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Groove {
    /// dBFS.
    pub rms: Option<f64>,
    /// dBFS; `None` for a track without a bass band.
    pub bass: Option<f64>,
    /// The smaller of the kick's quantile over the track and over the bars at the groove's level, so neither a bare
    /// kick in the quiet bars (an intro's) nor one that only a few loud bars have sets it.
    pub kick: Option<f64>,
    /// Whether the kick goes out in stripes inside the grooves ([`striped`]).
    pub striped: bool,
}

impl Groove {
    /// Whether the kick tells full from low: its groove value reaches KICK_MIN.
    #[must_use]
    pub fn kick_reliable(&self) -> bool {
        !self.striped && self.kick.is_some_and(|k| k >= KICK_MIN)
    }
}

/// What a drop follows.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum DropSource {
    /// The track's intro.
    Intro,
    /// A breakdown.
    Breakdown,
    /// Nothing: the track never breaks down, and this is its peak, the loudest bars of its loudest full run.
    Loudest,
}

/// A drop: its first bar and what it follows.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Drop {
    pub bar: usize,
    pub source: DropSource,
}

/// A track's structure, in bars.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Structure {
    /// The labelled spans, covering every bar in order.
    pub spans: Vec<Span>,
    /// The drops, in order.
    pub drops: Vec<Drop>,
    /// Each bar's state as measured, and with the one-bar blips removed.
    pub raw: Vec<State>,
    pub states: Vec<State>,
    /// Each bar's kick, signed by its phase against the reference.
    pub kick: Vec<Option<f64>>,
    pub groove: Groove,
    /// The first bar of each full run that follows a low run: the kick's returns.
    pub returns: Vec<usize>,
    /// The phrase offset in beats ([`phrase_vote`] of the returns).
    pub phrase: usize,
}

/// The beat grid the bars lie on.
#[derive(Clone, Copy, Debug)]
pub struct Grid<'a> {
    /// The bar edges in beats ([`crate::bars::bar_edges`]): bar `i` starts at `edges[i]`.
    pub edges: &'a [usize],
    /// A bar and a phrase, in beats.
    pub bar_beats: usize,
    pub phrase_beats: usize,
    /// The first downbeat's beat: the phrase offset of a track whose kick never returns.
    pub downbeat: usize,
}

impl Grid<'_> {
    /// A phrase in bars.
    fn phrase_bars(&self) -> usize {
        self.phrase_beats / self.bar_beats.max(1)
    }

    /// Whether bar `bar` starts a phrase whose offset is `phrase` beats.
    fn starts_phrase(&self, bar: usize, phrase: usize) -> bool {
        self.edges
            .get(bar)
            .is_some_and(|beat| beat % self.phrase_beats.max(1) == phrase)
    }
}

/// One run of bars in one state.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Run {
    start: usize,
    end: usize,
    state: State,
}

impl Run {
    fn len(&self) -> usize {
        self.end - self.start
    }
}

/// What a stretch of the track is before its labels.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Kind {
    /// A low run at the start.
    Intro,
    /// Full runs, with the fills between them.
    Groove,
    /// A low run of at least MIN_BREAK_BARS between grooves.
    Break,
    /// A low run at the end.
    Outro,
    Unknown,
}

/// One stretch of bars `[start, end)`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Block {
    start: usize,
    end: usize,
    kind: Kind,
}

impl Block {
    fn len(&self) -> usize {
        self.end - self.start
    }
}

/// The `q` quantile of the known values, linear between the two nearest ranks; `None` when none is known.
#[must_use]
pub fn quantile(values: &[Option<f64>], q: f64) -> Option<f64> {
    let mut known: Vec<f64> = values.iter().flatten().copied().collect();
    known.sort_by(f64::total_cmp);
    let last = known.len().checked_sub(1)?;
    let at = q.clamp(0.0, 1.0) * last as f64;
    let i = at.floor() as usize;
    let next = known[(i + 1).min(last)];
    Some(known[i] + (next - known[i]) * (at - i as f64))
}

/// The mean of the known values, `None` when none is.
fn mean(values: &[Option<f64>]) -> Option<f64> {
    let known: Vec<f64> = values.iter().flatten().copied().collect();
    (!known.is_empty()).then(|| fsum(known.iter().copied()) / known.len() as f64)
}

/// Whether each bar is at the groove's level: its rms within LEVEL_DB of the groove's and its bass within BASS_DB
/// (a track without a bass band is judged by its rms alone). `None` where the bar's rms is unknown.
fn at_level(bars: &Bars, groove: &Groove) -> Vec<Option<bool>> {
    (0..bars.len())
        .map(|i| {
            let (rms, top) = (bars.rms[i]?, groove.rms?);
            let bass = match (bars.bass[i], groove.bass) {
                (Some(b), Some(g)) => b >= g - BASS_DB,
                _ => true,
            };
            Some(rms >= top - LEVEL_DB && bass)
        })
        .collect()
}

/// The direction the kicks of `window` agree on (each weighted by its size), `None` when they have none.
fn reference(window: &[Option<Complex>]) -> Option<Complex> {
    let sum = window
        .iter()
        .flatten()
        .fold(Complex::real(0.0), |s, c| s + c.scale(c.abs()));
    let size = sum.abs();
    (size > 0.0).then(|| sum.scale(1.0 / size))
}

/// Each bar's kick along the reference direction: the track's own, or the bars' within KICK_REF_BARS either side
/// where the grid drifts, whichever reads stronger.
#[must_use]
pub fn signed_kicks(kick: &[Option<Complex>]) -> Vec<Option<f64>> {
    let along = |c: Complex, r: Option<Complex>| r.map_or(0.0, |r| (c * r.conj()).re);
    let track = reference(kick);
    kick.iter()
        .enumerate()
        .map(|(i, c)| {
            let c = (*c)?;
            let a = i.saturating_sub(KICK_REF_BARS);
            let b = (i + KICK_REF_BARS + 1).min(kick.len());
            Some(along(c, reference(&kick[a..b])).max(along(c, track)))
        })
        .collect()
}

/// Each bar's state against the groove. A bar at the groove's level is full with its kick (KICK_SHARE of the
/// groove's). Under that the kick is lighter or out: the bar keeps the state of the bar before it while the kick is
/// only lighter (KICK_OUT_SHARE of the groove's) or the bar is over the groove (`over`: a louder bar with a fuller
/// bass line measures a smaller kick), and a bar over the groove with a lighter kick is full whatever came before.
/// So a full run never starts on a bar whose kick is out. Where the kick is unreliable the level alone decides.
fn raw_states(level: &[Option<bool>], over: &[bool], kick: &[Option<f64>], groove: &Groove) -> Vec<State> {
    let reliable = groove.kick_reliable();
    let mut out: Vec<State> = Vec::with_capacity(level.len());
    for (i, at) in level.iter().enumerate() {
        let state = match (at, kick[i], groove.kick) {
            (None, _, _) => State::Unknown,
            (Some(false), _, _) => State::Low,
            (Some(true), Some(k), Some(g)) if reliable && k < KICK_SHARE * g => {
                let lighter = k >= KICK_OUT_SHARE * g;
                let held = out.last() == Some(&State::Full) && (lighter || over[i]);
                if held || (lighter && over[i]) {
                    State::Full
                } else {
                    State::Low
                }
            }
            (Some(true), _, _) => State::Full,
        };
        out.push(state);
    }
    out
}

/// The states with each unknown run of at most GAP_BARS between known bars taking the state before it (the one
/// after it at the track's start), then each one-bar blip (a bar whose neighbours share another state; the first
/// and the last bar have one neighbour) taking its neighbours' state.
fn without_blips(raw: &[State]) -> Vec<State> {
    let mut out = raw.to_vec();
    for run in runs(raw) {
        if run.state == State::Unknown && run.len() <= GAP_BARS {
            let state = match (run.start.checked_sub(1), raw.get(run.end)) {
                (Some(before), _) => out[before],
                (None, Some(&after)) => after,
                (None, None) => State::Unknown,
            };
            out[run.start..run.end].fill(state);
        }
    }
    let bridged = out.clone();
    for i in 0..out.len() {
        let right = bridged.get(i + 1).copied();
        let left = if i > 0 { Some(out[i - 1]) } else { right };
        if let Some(left) = left
            && right.unwrap_or(left) == left
            && out[i] != left
        {
            out[i] = left;
        }
    }
    out
}

/// Whether the kick is striped: over STRIPE_SHARE of the grooves' bars are fills at the groove's level, so the kick
/// going out for a few bars is the groove's own pattern and tells nothing.
fn striped(blocks: &[Block], states: &[State], level: &[Option<bool>]) -> bool {
    let grooves = || blocks.iter().filter(|b| b.kind == Kind::Groove);
    let bars: usize = grooves().map(Block::len).sum();
    let fills: usize = grooves()
        .map(|b| {
            (b.start..b.end)
                .filter(|&i| states[i] == State::Low && level[i] == Some(true))
                .count()
        })
        .sum();
    fills as f64 > STRIPE_SHARE * bars as f64
}

/// The runs of equal states, in order.
fn runs(states: &[State]) -> Vec<Run> {
    let mut out: Vec<Run> = Vec::new();
    for (i, &state) in states.iter().enumerate() {
        match out.last_mut() {
            Some(run) if run.state == state => run.end = i + 1,
            _ => out.push(Run {
                start: i,
                end: i + 1,
                state,
            }),
        }
    }
    out
}

/// The runs as blocks: a low run at the start is the intro, one at the end the outro, one between of at least
/// MIN_BREAK_BARS a breakdown; a shorter one is a fill, part of the groove around it.
fn blocks(runs: &[Run]) -> Vec<Block> {
    let mut out: Vec<Block> = Vec::new();
    for (j, run) in runs.iter().enumerate() {
        let kind = match run.state {
            State::Unknown => Kind::Unknown,
            State::Full => Kind::Groove,
            State::Low if j == 0 => Kind::Intro,
            State::Low if j + 1 == runs.len() => Kind::Outro,
            State::Low => {
                let between = runs[j - 1].state == State::Full && runs[j + 1].state == State::Full;
                if run.len() < MIN_BREAK_BARS && between {
                    Kind::Groove
                } else {
                    Kind::Break
                }
            }
        };
        match out.last_mut() {
            Some(block) if block.kind == Kind::Groove && kind == Kind::Groove => block.end = run.end,
            _ => out.push(Block {
                start: run.start,
                end: run.end,
                kind,
            }),
        }
    }
    out
}

/// Whether the groove `block` lands at the groove's level: the mean rms of its first LAND_BARS bars that measure
/// full (`raw`, so a fill or a blip in its first bars is passed over) is within LAND_DB of it.
fn lands(block: &Block, bars: &Bars, raw: &[State], groove: &Groove) -> bool {
    let first: Vec<Option<f64>> = (block.start..block.end)
        .filter(|&i| raw[i] == State::Full)
        .take(LAND_BARS)
        .map(|i| bars.rms[i])
        .collect();
    matches!((mean(&first), groove.rms), (Some(land), Some(top)) if land >= top - LAND_DB)
}

/// Whether `values` (dB, one per bar) rise by `by` from their first quarter to their last, no quarter falling more than
/// BUILD_SLACK_DB under the one before.
fn rises(values: &[Option<f64>], by: f64) -> bool {
    let quarter = (values.len() / 4).max(1);
    let means: Vec<Option<f64>> = values.chunks(quarter).map(mean).collect();
    let (Some(Some(first)), Some(Some(last))) = (means.first(), means.last()) else {
        return false;
    };
    let steady = means
        .windows(2)
        .all(|w| matches!((w[0], w[1]), (Some(a), Some(b)) if b >= a - BUILD_SLACK_DB));
    last - first >= by && steady
}

/// The bars at the end of the breakdown `[start, end)` that build: the shortest of BUILD_BARS across which the highs
/// rise BUILD_HIGH_DB or the rms BUILD_RMS_DB (so a riser over the last bars is a short build, and only a rise spread
/// over the whole stretch a long one); 0 when none does.
fn build_bars(start: usize, end: usize, bars: &Bars) -> usize {
    BUILD_BARS
        .iter()
        .copied()
        .find(|&n| {
            end - start >= n
                && (rises(&bars.high[end - n..end], BUILD_HIGH_DB) || rises(&bars.rms[end - n..end], BUILD_RMS_DB))
        })
        .unwrap_or(0)
}

/// Adds the span when it has bars, joined to the last span when that has its label.
fn push(out: &mut Vec<Span>, start: usize, end: usize, label: &'static str) {
    if end <= start {
        return;
    }
    match out.last_mut() {
        Some(last) if last.label == label && last.end == start => last.end = end,
        _ => out.push(Span { start, end, label }),
    }
}

/// The first bar of the drop of a track that never breaks down, its peak: the loudest DROP_BARS bars by mean rms
/// inside its loudest full run (by mean rms, among the runs that can hold a whole drop), in steps of a bar. The
/// loudest window that starts a phrase (`on_phrase`) takes it when it is within PEAK_SNAP_DB of the loudest; the
/// earlier on a tie. With no run that long, the start of the loudest full run.
fn loudest(runs: &[Run], bars: &Bars, on_phrase: impl Fn(usize) -> bool) -> Option<usize> {
    let full = |whole: bool| {
        runs.iter()
            .filter(move |r| r.state == State::Full && (!whole || r.len() >= DROP_BARS))
    };
    let whole = full(true).next().is_some();
    let mut best: Option<(&Run, f64)> = None;
    for run in full(whole) {
        if let Some(level) = mean(&bars.rms[run.start..run.end])
            && best.is_none_or(|(_, b)| level > b)
        {
            best = Some((run, level));
        }
    }
    let run = best?.0;
    if !whole {
        return Some(run.start);
    }
    let windows: Vec<(usize, f64)> = (run.start..=run.end - DROP_BARS)
        .filter_map(|start| Some((start, mean(&bars.rms[start..start + DROP_BARS])?)))
        .collect();
    // the first of the loudest
    let top = |on: &dyn Fn(usize) -> bool| {
        windows
            .iter()
            .filter(|w| on(w.0))
            .fold(None, |best: Option<(usize, f64)>, &w| match best {
                Some(b) if w.1 <= b.1 => Some(b),
                _ => Some(w),
            })
    };
    let Some(peak) = top(&|_| true) else {
        return Some(run.start);
    };
    let snapped = top(&on_phrase).filter(|w| w.1 >= peak.1 - PEAK_SNAP_DB);
    Some(snapped.unwrap_or(peak).0)
}

/// The track's drops: each groove that lands at the groove's level after an intro or a breakdown of at least
/// MIN_BREAK_BARS, or, for a track with none, its peak ([`loudest`]).
fn drops(
    blocks: &[Block],
    runs: &[Run],
    bars: &Bars,
    raw: &[State],
    groove: &Groove,
    on_phrase: impl Fn(usize) -> bool,
) -> Vec<Drop> {
    let mut out = Vec::new();
    for j in 1..blocks.len() {
        let before = &blocks[j - 1];
        let source = match before.kind {
            Kind::Intro => DropSource::Intro,
            Kind::Break => DropSource::Breakdown,
            _ => continue,
        };
        if blocks[j].kind == Kind::Groove && before.len() >= MIN_BREAK_BARS && lands(&blocks[j], bars, raw, groove) {
            out.push(Drop {
                bar: blocks[j].start,
                source,
            });
        }
    }
    if out.is_empty() {
        out.extend(loudest(runs, bars, on_phrase).map(|bar| Drop {
            bar,
            source: DropSource::Loudest,
        }));
    }
    out
}

/// The labelled spans of the blocks. `phrase_bars` is a phrase in bars.
fn spans(blocks: &[Block], drops: &[Drop], bars: &Bars, phrase_bars: usize) -> Vec<Span> {
    let drop_at = |bar: usize| drops.iter().any(|d| d.bar == bar);
    let mut out = Vec::new();
    for (j, block) in blocks.iter().enumerate() {
        match block.kind {
            Kind::Unknown => push(&mut out, block.start, block.end, LABEL_UNKNOWN),
            Kind::Intro => push(&mut out, block.start, block.end, LABEL_INTRO),
            Kind::Groove => {
                // its drop lasts DROP_BARS from the drop's bar; the bars around it are main
                let (from, to) = drops
                    .iter()
                    .find(|d| block.start <= d.bar && d.bar < block.end)
                    .map_or((block.start, block.start), |d| {
                        (d.bar, (d.bar + DROP_BARS).min(block.end))
                    });
                push(&mut out, block.start, from, LABEL_MAIN);
                push(&mut out, from, to, LABEL_DROP);
                push(&mut out, to, block.end, LABEL_MAIN);
            }
            Kind::Break => {
                let builds = j > 0 && drop_at(block.end) && block.len() >= MIN_BREAK_BARS;
                let cut = block.end
                    - if builds {
                        build_bars(block.start, block.end, bars)
                    } else {
                        0
                    };
                push(&mut out, block.start, cut, LABEL_BREAKDOWN);
                push(&mut out, cut, block.end, LABEL_BUILD);
            }
            Kind::Outro => {
                let cut = block.end.saturating_sub(OUTRO_PHRASES * phrase_bars).max(block.start);
                push(&mut out, block.start, cut, LABEL_BREAKDOWN);
                push(&mut out, cut, block.end, LABEL_OUTRO);
            }
        }
    }
    out
}

/// The structure of a track's bars, which lie on `grid`.
#[must_use]
pub fn structure(bars: &Bars, grid: &Grid<'_>) -> Structure {
    let mut groove = Groove {
        rms: quantile(&bars.rms, GROOVE_QUANTILE),
        bass: quantile(&bars.bass, GROOVE_QUANTILE),
        kick: None,
        striped: false,
    };
    let level = at_level(bars, &groove);
    let kick = signed_kicks(&bars.kick);
    let grooved: Vec<Option<f64>> = kick
        .iter()
        .zip(&level)
        .map(|(k, l)| k.filter(|_| *l == Some(true)))
        .collect();
    groove.kick = match (quantile(&kick, GROOVE_QUANTILE), quantile(&grooved, GROOVE_QUANTILE)) {
        (Some(track), Some(level)) => Some(track.min(level)),
        _ => None,
    };
    let over: Vec<bool> = (0..bars.len())
        .map(|i| {
            matches!((bars.rms[i], groove.rms), (Some(v), Some(g)) if v >= g)
                && matches!((bars.bass[i], groove.bass), (Some(v), Some(g)) if v >= g)
        })
        .collect();
    let mut raw = raw_states(&level, &over, &kick, &groove);
    let mut states = without_blips(&raw);
    if striped(&blocks(&runs(&states)), &states, &level) {
        groove.striped = true;
        raw = raw_states(&level, &over, &kick, &groove);
        states = without_blips(&raw);
    }
    let runs = runs(&states);
    let returns: Vec<usize> = runs
        .windows(2)
        .filter(|w| w[0].state == State::Low && w[1].state == State::Full)
        .map(|w| w[1].start)
        .collect();
    let return_beats: Vec<usize> = returns.iter().filter_map(|&bar| grid.edges.get(bar).copied()).collect();
    let phrase = phrase_vote(&return_beats, grid.phrase_beats, grid.downbeat);
    let blocks = blocks(&runs);
    let drops = drops(&blocks, &runs, bars, &raw, &groove, |bar| {
        grid.starts_phrase(bar, phrase)
    });
    let spans = spans(&blocks, &drops, bars, grid.phrase_bars());
    Structure {
        spans,
        drops,
        raw,
        states,
        kick,
        groove,
        returns,
        phrase,
    }
}

/// The phrase offset in beats: the most voted of the kick returns' beats modulo the phrase, the earliest return's on
/// a tie, and `fallback` with no return.
#[must_use]
pub fn phrase_vote(returns: &[usize], phrase_beats: usize, fallback: usize) -> usize {
    let phrase = phrase_beats.max(1);
    let mut votes: Vec<(usize, usize)> = Vec::new();
    for beat in returns {
        let offset = beat % phrase;
        match votes.iter_mut().find(|v| v.0 == offset) {
            Some(vote) => vote.1 += 1,
            None => votes.push((offset, 1)),
        }
    }
    // the votes are in the order of each offset's first return, so the first of the most voted is the earliest
    votes
        .iter()
        .fold(None, |best: Option<(usize, usize)>, &v| match best {
            Some(b) if v.1 <= b.1 => Some(b),
            _ => Some(v),
        })
        .map_or(fallback % phrase, |v| v.0)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A phrase in bars, for the outro's cap.
    const PHRASE_BARS: usize = 8;
    /// dBFS of a groove bar, and a groove bar's kick.
    const TOP: f64 = -10.0;
    const KICK: f64 = 0.5;

    /// One synthetic bar: its rms and bass (dBFS), its highs (dBFS) and its kick.
    #[derive(Clone, Copy)]
    struct Bar {
        level: f64,
        high: f64,
        kick: f64,
    }

    /// A groove bar: at the top level, with the kick.
    const FULL: Bar = Bar {
        level: TOP,
        high: -30.0,
        kick: KICK,
    };
    /// A bar well under the groove with the kick out: an intro's, a breakdown's or a fill's.
    const LOW: Bar = Bar {
        level: TOP - 8.0,
        high: -30.0,
        kick: 0.0,
    };
    /// A bar at the groove's level (within LEVEL_DB of it, not over it) with the kick out.
    const KICKLESS: Bar = Bar {
        level: TOP - 1.0,
        kick: 0.0,
        ..FULL
    };

    /// Beats a bar in the tests' grid.
    const BAR_BEATS: usize = 4;

    /// The structure of bars on an even grid from beat 0, with `phrase_bars` bars a phrase.
    fn structure(bars: &Bars, phrase_bars: usize) -> Structure {
        let edges: Vec<usize> = (0..=bars.len()).map(|bar| bar * BAR_BEATS).collect();
        super::structure(
            bars,
            &Grid {
                edges: &edges,
                bar_beats: BAR_BEATS,
                phrase_beats: phrase_bars * BAR_BEATS,
                downbeat: 0,
            },
        )
    }

    /// The bars of `parts`, each a bar repeated.
    fn track(parts: &[(Bar, usize)]) -> Bars {
        let all: Vec<Bar> = parts.iter().flat_map(|&(bar, n)| vec![bar; n]).collect();
        let level: Vec<Option<f64>> = all.iter().map(|b| Some(b.level)).collect();
        Bars {
            rms: level.clone(),
            bass: level.clone(),
            mid: level,
            high: all.iter().map(|b| Some(b.high)).collect(),
            kick: all.iter().map(|b| Some(Complex::real(b.kick))).collect(),
        }
    }

    /// The structure's spans as (start, end, label).
    fn labels(s: &Structure) -> Vec<(usize, usize, &'static str)> {
        s.spans.iter().map(|x| (x.start, x.end, x.label)).collect()
    }

    #[test]
    fn a_fill_makes_no_drop_and_merges_into_main() {
        let s = structure(&track(&[(LOW, 8), (FULL, 14), (LOW, 3), (FULL, 15)]), PHRASE_BARS);
        assert_eq!(
            labels(&s),
            vec![(0, 8, LABEL_INTRO), (8, 16, LABEL_DROP), (16, 40, LABEL_MAIN)]
        );
        // the kick still returns after the fill: the phrase vote and the report read it
        assert_eq!(s.returns, vec![8, 25]);
        assert_eq!(
            s.drops,
            vec![Drop {
                bar: 8,
                source: DropSource::Intro
            }]
        );
    }

    #[test]
    fn a_breakdown_then_a_groove_gives_a_drop_then_main() {
        let s = structure(&track(&[(FULL, 16), (LOW, 8), (FULL, 16)]), PHRASE_BARS);
        assert_eq!(
            labels(&s),
            vec![
                (0, 16, LABEL_MAIN),
                (16, 24, LABEL_BREAKDOWN),
                (24, 32, LABEL_DROP),
                (32, 40, LABEL_MAIN)
            ]
        );
        assert_eq!(
            s.drops,
            vec![Drop {
                bar: 24,
                source: DropSource::Breakdown
            }]
        );
        // one bar short of a breakdown is a fill
        let s = structure(&track(&[(FULL, 16), (LOW, 7), (FULL, 16)]), PHRASE_BARS);
        assert!(s.spans.iter().all(|x| x.label != LABEL_BREAKDOWN), "{:?}", s.spans);
    }

    #[test]
    fn a_groove_that_comes_back_part_way_is_no_drop() {
        let soft = Bar {
            level: TOP - 2.0,
            ..FULL
        };
        let s = structure(&track(&[(FULL, 32), (LOW, 8), (soft, 8)]), PHRASE_BARS);
        assert_eq!(s.drops[0].source, DropSource::Loudest, "{:?}", s.drops);
        // a fill in the landing's first bars is passed over
        let s = structure(
            &track(&[(FULL, 16), (LOW, 8), (FULL, 2), (LOW, 2), (FULL, 16)]),
            PHRASE_BARS,
        );
        assert_eq!(
            s.drops,
            vec![Drop {
                bar: 24,
                source: DropSource::Breakdown
            }]
        );
    }

    #[test]
    fn a_steady_track_gets_one_drop_at_its_loudest_run() {
        let loud = Bar {
            level: TOP + 1.0,
            ..FULL
        };
        let s = structure(
            &track(&[(FULL, 16), (LOW, 2), (loud, 16), (LOW, 2), (FULL, 12)]),
            PHRASE_BARS,
        );
        assert_eq!(
            labels(&s),
            vec![(0, 18, LABEL_MAIN), (18, 26, LABEL_DROP), (26, 48, LABEL_MAIN)]
        );
        assert_eq!(
            s.drops,
            vec![Drop {
                bar: 18,
                source: DropSource::Loudest
            }]
        );
    }

    #[test]
    fn a_steady_run_gets_its_drop_on_its_loudest_bars() {
        // half the loud bars lie in the phrase either side, each of which is under them by half their rise. Risen
        // by more than twice the snap, the drop is on the bars themselves
        let clear = Bar {
            level: TOP + 3.0 * PEAK_SNAP_DB,
            ..FULL
        };
        let (before, after) = (2 * PHRASE_BARS + DROP_BARS / 2, 2 * PHRASE_BARS);
        let s = structure(
            &track(&[(FULL, before), (clear, DROP_BARS), (FULL, after)]),
            PHRASE_BARS,
        );
        assert_eq!(
            s.drops,
            vec![Drop {
                bar: before,
                source: DropSource::Loudest
            }]
        );
        assert_eq!(
            labels(&s),
            vec![
                (0, before, LABEL_MAIN),
                (before, before + DROP_BARS, LABEL_DROP),
                (before + DROP_BARS, before + DROP_BARS + after, LABEL_MAIN)
            ]
        );
        // risen by less, the phrases either side are within the snap: the drop starts on the earlier
        let near = Bar {
            level: TOP + PEAK_SNAP_DB,
            ..FULL
        };
        let s = structure(&track(&[(FULL, before), (near, DROP_BARS), (FULL, after)]), PHRASE_BARS);
        assert_eq!(
            s.drops,
            vec![Drop {
                bar: 2 * PHRASE_BARS,
                source: DropSource::Loudest
            }]
        );
        // the phrases follow the kick's returns: a fill moves them, and the snapped drop with them
        let s = structure(
            &track(&[(FULL, 6), (LOW, 3), (FULL, before), (near, DROP_BARS), (FULL, after)]),
            PHRASE_BARS,
        );
        assert_eq!(s.returns, vec![9]);
        assert_eq!(s.drops[0].bar, 9 + 2 * PHRASE_BARS);
    }

    #[test]
    fn a_striped_kick_reads_as_one_groove() {
        // four bars off, four on, with one doubled off stripe as long as a breakdown
        let mut parts = Vec::new();
        for stripe in 0..12 {
            parts.push((KICKLESS, if stripe == 5 { 8 } else { 4 }));
            parts.push((FULL, 4));
        }
        let s = structure(&track(&parts), PHRASE_BARS);
        assert!(s.groove.striped);
        assert_eq!(labels(&s), vec![(0, 8, LABEL_DROP), (8, 100, LABEL_MAIN)]);
        // the same kick going out once is a breakdown
        let s = structure(&track(&[(FULL, 40), (KICKLESS, 8), (FULL, 40)]), PHRASE_BARS);
        assert!(!s.groove.striped);
        assert_eq!(
            s.spans[1],
            Span {
                start: 40,
                end: 48,
                label: LABEL_BREAKDOWN
            }
        );
    }

    #[test]
    fn a_lighter_kick_keeps_the_state_before_it() {
        let light = Bar {
            kick: KICK * (KICK_OUT_SHARE + KICK_SHARE) / 2.0,
            ..KICKLESS
        };
        // after the groove a lighter kick is still the groove; after a kickless stretch it isn't the return
        let s = structure(
            &track(&[(FULL, 40), (light, 8), (KICKLESS, 8), (light, 8), (FULL, 40)]),
            PHRASE_BARS,
        );
        assert_eq!(s.returns, vec![64]);
        assert_eq!(
            s.spans[1],
            Span {
                start: 48,
                end: 64,
                label: LABEL_BREAKDOWN
            }
        );
    }

    #[test]
    fn a_bar_over_the_groove_joins_it_with_a_lighter_kick_but_never_without_one() {
        let loud = Bar {
            level: TOP + 1.0,
            ..KICKLESS
        };
        let light = Bar {
            kick: KICK * (KICK_OUT_SHARE + KICK_SHARE) / 2.0,
            ..loud
        };
        // louder bars with the kick out don't start the groove: it starts on the first kick
        let s = structure(&track(&[(FULL, 40), (KICKLESS, 8), (loud, 4), (FULL, 40)]), PHRASE_BARS);
        assert_eq!(s.returns, vec![52]);
        // with a lighter kick they do
        let s = structure(
            &track(&[(FULL, 40), (KICKLESS, 8), (light, 4), (FULL, 40)]),
            PHRASE_BARS,
        );
        assert_eq!(s.returns, vec![48]);
        // and inside a groove a louder bar holds it though its kick measures out
        let s = structure(&track(&[(FULL, 40), (loud, 8), (FULL, 40)]), PHRASE_BARS);
        assert!(s.returns.is_empty(), "{:?}", s.returns);
    }

    #[test]
    fn a_weak_kick_leaves_the_level_to_decide() {
        let (flat, quiet) = (KICKLESS, LOW);
        let s = structure(&track(&[(quiet, 8), (flat, 16), (quiet, 8), (flat, 16)]), PHRASE_BARS);
        assert!(!s.groove.kick_reliable());
        assert_eq!(
            labels(&s),
            vec![
                (0, 8, LABEL_INTRO),
                (8, 16, LABEL_DROP),
                (16, 24, LABEL_MAIN),
                (24, 32, LABEL_BREAKDOWN),
                (32, 40, LABEL_DROP),
                (40, 48, LABEL_MAIN)
            ]
        );
    }

    #[test]
    fn a_build_is_the_rising_end_of_a_breakdown_before_a_drop() {
        let riser = |step: usize| Bar {
            high: LOW.high + 3.0 * step as f64,
            ..LOW
        };
        let rising = [(riser(0), 1), (riser(1), 1), (riser(2), 1), (riser(3), 1)];
        let mut parts = vec![(FULL, 16), (LOW, 8)];
        parts.extend(rising);
        parts.push((FULL, 16));
        let s = structure(&track(&parts), PHRASE_BARS);
        assert_eq!(
            s.spans[1],
            Span {
                start: 16,
                end: 24,
                label: LABEL_BREAKDOWN
            }
        );
        assert_eq!(
            s.spans[2],
            Span {
                start: 24,
                end: 28,
                label: LABEL_BUILD
            }
        );
        assert_eq!(
            s.spans[3],
            Span {
                start: 28,
                end: 36,
                label: LABEL_DROP
            }
        );
        // the same rise in the intro is no build
        let mut parts = vec![(LOW, 8)];
        parts.extend(rising);
        parts.push((FULL, 16));
        let s = structure(&track(&parts), PHRASE_BARS);
        assert_eq!(
            s.spans[0],
            Span {
                start: 0,
                end: 12,
                label: LABEL_INTRO
            }
        );
    }

    #[test]
    fn a_long_low_end_is_a_breakdown_then_the_outro() {
        let s = structure(&track(&[(FULL, 16), (LOW, 3 * PHRASE_BARS)]), PHRASE_BARS);
        assert_eq!(
            labels(&s),
            vec![
                (0, 8, LABEL_DROP),
                (8, 16, LABEL_MAIN),
                (16, 24, LABEL_BREAKDOWN),
                (24, 40, LABEL_OUTRO)
            ]
        );
    }

    #[test]
    fn a_hole_and_a_blip_take_their_neighbours_state() {
        let mut bars = track(&[(LOW, 8), (FULL, 4), (LOW, 1), (FULL, 4), (LOW, 1), (FULL, 14)]);
        bars.rms[17] = None;
        let s = structure(&bars, PHRASE_BARS);
        assert_eq!(s.raw[17], State::Unknown);
        assert_eq!(
            labels(&s),
            vec![(0, 8, LABEL_INTRO), (8, 16, LABEL_DROP), (16, 32, LABEL_MAIN)]
        );
        // a lone full bar at the very start is part of the intro
        let s = structure(&track(&[(FULL, 1), (LOW, 8), (FULL, 16)]), PHRASE_BARS);
        assert_eq!(
            s.spans[0],
            Span {
                start: 0,
                end: 9,
                label: LABEL_INTRO
            }
        );
    }

    #[test]
    fn the_phrase_vote_takes_the_most_common_return() {
        assert_eq!(phrase_vote(&[31, 40, 95, 159], 32, 0), 31);
        // a tie goes to the earliest return, and no return to the fallback
        assert_eq!(phrase_vote(&[40, 31, 72, 63], 32, 0), 8);
        assert_eq!(phrase_vote(&[], 32, 35), 3);
    }

    #[test]
    fn the_quantile_is_linear_between_ranks() {
        assert_eq!(quantile(&[Some(1.0), None, Some(3.0)], 0.5), Some(2.0));
        assert_eq!(quantile(&[None], 0.5), None);
    }
}
