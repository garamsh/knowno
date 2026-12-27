//! Writes `reference-fsrs7.json`: fsrs-rs 7.0.0 run over fixed and seeded review histories.
//!
//! Regenerate from the repository root with:
//!
//!     cargo run --locked --release --manifest-path engine/tests/fixtures/fsrs7/Cargo.toml
//!
//! The scheduler matches the engine's configuration: default parameters and desired retention 0.9.
//! A review "on due" comes after the interval rounded to whole days and at least one, as fsrs-rs's
//! README rounds it. The recorded interval is not rounded.

use fsrs::{DEFAULT_PARAMETERS, FSRS, MemoryState};
use serde_json::{Value, json};

const START: i64 = 1_767_225_600;
const MINUTE: i64 = 60;
const HOUR: i64 = 60 * MINUTE;
const DAY: i64 = 24 * HOUR;

const RANDOM_HISTORIES: u64 = 50;
const RANDOM_REVIEWS: usize = 20;

const A: u8 = 1;
const H: u8 = 2;
const G: u8 = 3;
const E: u8 = 4;

/// When a review comes: at the due time, or so many seconds after the last one.
#[derive(Clone, Copy)]
enum Delay {
    Due,
    After(i64),
}
use Delay::{After, Due};

/// The histories the FSRS-6 reference has in `generate.py`, and FSRS-7's own cases.
fn sequences() -> Vec<(String, Vec<(u8, Delay)>)> {
    let on_due = |ratings: &[u8]| ratings.iter().map(|&rating| (rating, Due)).collect();
    let mut named: Vec<(&str, Vec<(u8, Delay)>)> = vec![
        ("first-again", vec![(A, Due)]),
        ("first-hard", vec![(H, Due)]),
        ("first-good", vec![(G, Due)]),
        ("first-easy", vec![(E, Due)]),
        ("good-on-due", on_due(&[G; 10])),
        ("again-on-due", on_due(&[A; 8])),
        ("hard-on-due", on_due(&[H; 8])),
        ("easy-on-due-to-maximum-interval", on_due(&[E; 16])),
        ("know-dont-know-alternating", on_due(&[G, A].repeat(5))),
        ("lapse-and-recover", on_due(&[G, G, G, G, A, G, G, G, G])),
        ("hard-easy-mix", on_due(&[H, E, H, E, G, H])),
        (
            "same-day-again-to-minimum-stability",
            std::iter::repeat_n((A, After(MINUTE)), 60)
                .chain([(G, After(DAY))])
                .collect(),
        ),
        (
            "same-day-after-review",
            vec![
                (G, Due),
                (G, Due),
                (G, After(HOUR)),
                (A, After(HOUR)),
                (G, After(23 * HOUR)),
                (G, Due),
            ],
        ),
        (
            "overdue",
            vec![
                (G, Due),
                (G, After(30 * DAY)),
                (G, After(200 * DAY)),
                (A, After(730 * DAY)),
                (G, Due),
            ],
        ),
        (
            "lapse-long-overdue-with-low-stability",
            vec![(A, Due), (A, After(3650 * DAY)), (G, Due)],
        ),
        (
            "two-button-session",
            vec![
                (A, Due),
                (A, After(5 * MINUTE)),
                (G, After(5 * MINUTE)),
                (G, After(DAY)),
                (G, Due),
                (A, Due),
                (G, After(10 * MINUTE)),
                (G, Due),
            ],
        ),
        (
            "same-day-check-an-hour-later",
            vec![(A, Due), (G, After(2 * MINUTE)), (G, After(HOUR)), (G, Due)],
        ),
        ("same-instant", vec![(G, Due), (A, After(0)), (G, After(0))]),
    ];
    let mut all: Vec<_> = named
        .drain(..)
        .map(|(name, steps)| (name.to_owned(), steps))
        .collect();
    all.extend((1..=RANDOM_HISTORIES).map(|seed| (format!("random-{seed}"), random(seed))));
    all
}

/// Reviews of every rating, minutes to years apart and evenly spread between on a log scale.
fn random(seed: u64) -> Vec<(u8, Delay)> {
    let mut state = seed.wrapping_mul(0x9E37_79B9_7F4A_7C15);
    let mut draw = || {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        (state >> 11) as f64 / (1_u64 << 53) as f64
    };
    (0..RANDOM_REVIEWS)
        .map(|_| {
            let rating = match draw() {
                r if r < 0.25 => A,
                r if r < 0.35 => H,
                r if r < 0.9 => G,
                _ => E,
            };
            let delay = if draw() < 0.4 {
                Due
            } else {
                After((60.0 * (draw() * (1_000.0 * 1_440.0_f64).ln()).exp()) as i64)
            };
            (rating, delay)
        })
        .collect()
}

/// `value` in the fewest digits that read back as the same binary32.
fn shortest(value: f32) -> f64 {
    value.to_string().parse().expect("a number prints as one")
}

fn run(model: &FSRS, steps: &[(u8, Delay)]) -> Vec<Value> {
    let mut state: Option<MemoryState> = None;
    let mut at = START;
    let mut due = START;
    let mut reviews = vec![];
    for (index, &(rating, delay)) in steps.iter().enumerate() {
        let last = at;
        if index > 0 {
            at = match delay {
                Due => due,
                After(seconds) => at + seconds,
            };
        }
        let days = (at - last) as f32 / DAY as f32;
        let retrievability = state.map(|state| model.current_retrievability(state, days));
        let next = model
            .next_states_with_elapsed_days(state, 0.9, days)
            .expect("the history is valid");
        let next = [next.again, next.hard, next.good, next.easy][usize::from(rating) - 1].clone();
        due = at + next.interval.round().max(1.0) as i64 * DAY;
        reviews.push(json!({
            "rating": rating,
            "at": at,
            "retrievability": retrievability.map(shortest),
            "stability": shortest(next.memory.stability),
            "stability_fast": shortest(next.memory.stability_fast),
            "difficulty": shortest(next.memory.difficulty),
            "interval": shortest(next.interval),
        }));
        state = Some(next.memory);
    }
    reviews
}

fn main() {
    let model = FSRS::new(&DEFAULT_PARAMETERS).expect("the default parameters are valid");
    let sequences: Vec<String> = sequences()
        .iter()
        .map(|(name, steps)| {
            let reviews: Vec<String> = run(&model, steps)
                .iter()
                .map(|review| format!("      {review}"))
                .collect();
            format!(
                "    {{\n      \"name\": \"{name}\",\n      \"reviews\": [\n{}\n      ]\n    }}",
                reviews.join(",\n")
            )
        })
        .collect();
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../reference-fsrs7.json");
    let text = format!(
        "{{\n  \"generator\": \"fsrs-rs 7.0.0\",\n  \"sequences\": [\n{}\n  ]\n}}\n",
        sequences.join(",\n")
    );
    std::fs::write(path, text).expect("the fixture file is writable");
}
