//! FSRS-7 against reference values from fsrs-rs, written by `fixtures/fsrs7/`.

use knowno_engine::{
    FuzzedReview, Memory, Model, ModelChange, Rating, Review, Timestamp, schedule,
};
use serde::Deserialize;

/// Relative tolerance for the stabilities, difficulty and retrievability.
///
/// fsrs-rs computes in binary32 and the engine in binary64, so every review adds a rounding step
/// of about 1e-7 that the next review's powers amplify; over these fixtures the largest error is
/// 6e-4.
const RELATIVE_TOLERANCE: f64 = 2e-3;

/// Relative tolerance for the interval, whose rounding to whole days is binary32's near a half day.
const INTERVAL_TOLERANCE: f64 = 1e-4;

const DAY: i64 = 86_400;

const FIXTURES: &str = include_str!("fixtures/reference-fsrs7.json");

#[derive(Deserialize)]
struct Fixtures {
    generator: String,
    sequences: Vec<Sequence>,
}

#[derive(Deserialize)]
struct Sequence {
    name: String,
    reviews: Vec<Expected>,
}

#[derive(Deserialize)]
struct Expected {
    rating: u8,
    at: i64,
    retrievability: Option<f64>,
    stability: f64,
    stability_fast: f64,
    difficulty: f64,
    /// Days, before rounding to whole ones.
    interval: f64,
}

#[test]
fn every_fixture_review_matches_fsrs_rs() {
    let fixtures: Fixtures = serde_json::from_str(FIXTURES).expect("reference-fsrs7.json parses");
    assert_eq!(fixtures.generator, "fsrs-rs 7.0.0");
    let (mut checked, mut worst, mut near_ties) = (0, 0.0_f64, 0);
    for sequence in &fixtures.sequences {
        let mut history = vec![];
        let mut previous: Option<Memory> = None;
        for (index, expected) in sequence.reviews.iter().enumerate() {
            let what = format!("{} review {index}", sequence.name);
            let mut close = |quantity: &str, actual: f64, reference: f64| {
                let error = ((actual - reference) / reference).abs();
                assert!(
                    error <= RELATIVE_TOLERANCE,
                    "{what} {quantity}: engine {actual}, reference {reference}, error {error:e}"
                );
                worst = worst.max(error);
            };
            let at = Timestamp(expected.at);
            match (previous, expected.retrievability) {
                (None, None) => {}
                (Some(memory), Some(reference)) => close(
                    "retrievability",
                    memory.retrievability(at).expect("the reviews are in order"),
                    reference,
                ),
                _ => panic!("{what}: retrievability is present on one side only"),
            }
            history.push(FuzzedReview {
                review: Review {
                    rating: Rating::try_from(expected.rating).expect("an FSRS rating"),
                    at,
                },
                fuzz: None,
            });
            let scheduled = schedule(&history, &[])
                .expect("the reviews are in order")
                .expect("a reviewed card");
            let Memory::Fsrs7(state) = scheduled.memory else {
                panic!("{what}: an account without a model change runs FSRS-7");
            };
            close("stability", state.stability(), expected.stability);
            close(
                "fast stability",
                state.stability_fast(),
                expected.stability_fast,
            );
            close("difficulty", state.difficulty(), expected.difficulty);

            let days = (scheduled.due.0 - at.0) as f64 / DAY as f64;
            let reference = expected.interval.max(1.0);
            let slack = reference * INTERVAL_TOLERANCE;
            assert!(
                (days - reference).abs() <= 0.5 + slack,
                "{what} interval: engine {days}, reference {}",
                expected.interval
            );
            near_ties += usize::from(days != reference.round());
            previous = Some(scheduled.memory);
            checked += 1;
        }
    }
    assert!(checked > 0, "reference-fsrs7.json holds no review");
    println!(
        "checked {checked} reviews in {} sequences from {}; largest relative error {worst:e}; {near_ties} intervals rounded the other way",
        fixtures.sequences.len(),
        fixtures.generator
    );
}

#[test]
fn an_fsrs_6_account_does_not_get_the_fsrs_7_reference() {
    // Control: the same first review under FSRS-6 is far outside the tolerance.
    let history = [FuzzedReview {
        review: Review {
            rating: Rating::Good,
            at: Timestamp(0),
        },
        fuzz: None,
    }];
    let fsrs6 = [ModelChange {
        since: Timestamp(0),
        model: Model::Fsrs6,
    }];
    let scheduled = schedule(&history, &fsrs6)
        .expect("valid")
        .expect("a reviewed card");
    assert_eq!(scheduled.due, Timestamp(2 * DAY));
    let scheduled = schedule(&history, &[])
        .expect("valid")
        .expect("a reviewed card");
    assert_eq!(scheduled.due, Timestamp(5 * DAY));
}
