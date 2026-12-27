//! A card's schedule through the exported surface, against fsrs-rs's reference values and as
//! JavaScript reads it.

use knowno_engine_wasm::{
    Answer, FuzzedReviewRecord, MemoryParts, Model, ModelChange, Outcome, ReviewRecord, Schedule,
    memory_retrievability, repeat_at, schedule,
};
use serde::Deserialize;
use tsify::{Ts, Tsify};
use wasm_bindgen::prelude::*;
use wasm_bindgen_test::{console_log, wasm_bindgen_test};

/// The tolerances of `engine/tests/reference_fsrs7.rs`: fsrs-rs computes in binary32.
const RELATIVE_TOLERANCE: f64 = 2e-3;
const INTERVAL_TOLERANCE: f64 = 1e-4;

const DAY: i64 = 86_400;

const FIXTURES: &str = include_str!("../../engine/tests/fixtures/reference-fsrs7.json");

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
    interval: f64,
}

#[wasm_bindgen(inline_js = r#"
export function describe(outcome) {
  if ("error" in outcome) return outcome.error.kind;
  if (outcome.ok === null) return "null";
  const { memory, due } = outcome.ok;
  return `${memory.model} ${"stabilityFast" in memory} ${typeof memory.lastReview} ${typeof due}`;
}
"#)]
extern "C" {
    /// Names what a schedule's `Outcome` holds, as JavaScript sees it.
    fn describe(outcome: JsValue) -> String;
}

fn ts<T: Tsify + serde::Serialize>(value: T) -> Ts<T> {
    value.into_ts().expect("the argument serializes")
}

fn scheduled(
    history: &[FuzzedReviewRecord],
    changes: &[ModelChange],
) -> Ts<Outcome<Option<Schedule>>> {
    schedule(
        history.iter().copied().map(ts).collect(),
        changes.iter().copied().map(ts).collect(),
    )
    .expect("schedule throws nothing")
}

fn know(at: i64) -> FuzzedReviewRecord {
    FuzzedReviewRecord {
        answer: Answer::Know,
        at,
        fuzz_factor: None,
    }
}

const FSRS6: ModelChange = ModelChange {
    since: 0,
    model: Model::Fsrs6,
};

#[wasm_bindgen_test]
fn every_answer_fixture_review_matches_fsrs_rs() {
    let fixtures: Fixtures = serde_json::from_str(FIXTURES).expect("reference-fsrs7.json parses");
    assert_eq!(fixtures.generator, "fsrs-rs 7.0.0");
    let (mut sequences, mut reviews) = (0, 0);
    for sequence in &fixtures.sequences {
        if !sequence.reviews.iter().all(|r| matches!(r.rating, 1 | 3)) {
            continue;
        }
        let mut history = vec![];
        let mut previous: Option<MemoryParts> = None;
        for (index, expected) in sequence.reviews.iter().enumerate() {
            let what = format!("{} review {index}", sequence.name);
            let close = |quantity: &str, actual: f64, reference: f64| {
                assert!(
                    ((actual - reference) / reference).abs() <= RELATIVE_TOLERANCE,
                    "{what} {quantity}: engine {actual}, reference {reference}"
                );
            };
            if let (Some(memory), Some(reference)) = (previous, expected.retrievability) {
                let recall = memory_retrievability(ts(memory), expected.at)
                    .expect("memoryRetrievability throws nothing");
                match recall.to_rust().expect("the outcome deserializes") {
                    Outcome::Ok(recall) => close("retrievability", recall, reference),
                    Outcome::Error(error) => panic!("{what}: refused with {error:?}"),
                }
            }
            history.push(FuzzedReviewRecord {
                answer: if expected.rating == 1 {
                    Answer::DontKnow
                } else {
                    Answer::Know
                },
                ..know(expected.at)
            });
            let returned = scheduled(&history, &[])
                .to_rust()
                .expect("the outcome deserializes");
            let Outcome::Ok(Some(Schedule { memory, due })) = returned else {
                panic!("{what}: no schedule, {returned:?}");
            };
            let MemoryParts::Fsrs7 {
                stability,
                stability_fast,
                difficulty,
                last_review,
            } = memory
            else {
                panic!("{what}: an account without a change runs FSRS-7");
            };
            close("stability", stability, expected.stability);
            close("fast stability", stability_fast, expected.stability_fast);
            close("difficulty", difficulty, expected.difficulty);
            assert_eq!(last_review, expected.at, "{what} last review");
            let days = (due - expected.at) as f64 / DAY as f64;
            let reference = expected.interval.max(1.0);
            assert!(
                (days - reference).abs() <= 0.5 + reference * INTERVAL_TOLERANCE,
                "{what} interval: engine {days}, reference {reference}"
            );
            previous = Some(memory);
            reviews += 1;
        }
        sequences += 1;
    }
    assert!(reviews > 0, "no sequence is made of Again and Good alone");
    console_log!(
        "checked {reviews} reviews in {sequences} of {} sequences from {}, selected as those whose every rating is Again (1) or Good (3)",
        fixtures.sequences.len(),
        fixtures.generator
    );
}

#[wasm_bindgen_test]
fn javascript_tells_the_models_an_empty_history_and_a_refusal_apart() {
    let history = [know(0), know(5 * DAY)];
    let described = |history: &[_], changes: &[_]| describe(scheduled(history, changes).into());
    assert_eq!(described(&history, &[]), "fsrs7 true bigint bigint");
    assert_eq!(described(&history, &[FSRS6]), "fsrs6 false bigint bigint");
    assert_eq!(described(&[], &[]), "null");
    assert_eq!(
        described(&[history[1], history[0]], &[]),
        "reviewBeforeLastReview"
    );
    let out_of_range = FuzzedReviewRecord {
        fuzz_factor: Some(1.0),
        ..history[0]
    };
    assert_eq!(described(&[out_of_range], &[]), "outOfRange");
}

#[wasm_bindgen_test]
fn a_missed_card_is_shown_again_the_same_day_under_fsrs_7_alone() {
    let missed = ReviewRecord {
        answer: Answer::DontKnow,
        at: 5 * DAY,
    };
    let Outcome::Ok(Some(Schedule { memory, .. })) =
        scheduled(&[know(0)], &[]).to_rust().expect("deserializes")
    else {
        panic!("a reviewed card has a schedule");
    };
    let at = |answers: &[ReviewRecord], model| {
        repeat_at(
            Some(ts(memory)),
            answers.iter().copied().map(ts).collect(),
            5 * DAY,
            6 * DAY,
            ts(model),
        )
        .expect("repeatAt throws nothing")
        .to_rust()
        .expect("the outcome deserializes")
    };
    let Outcome::Ok(Some(shown)) = at(&[missed], Model::Fsrs7) else {
        panic!("a missed card has a time under FSRS-7");
    };
    assert!(
        shown.at > missed.at && shown.at < missed.at + DAY,
        "{shown:?}"
    );
    assert!(!shown.known && !shown.early);
    assert_eq!(at(&[missed], Model::Fsrs6), Outcome::Ok(None));
    let earlier = ReviewRecord { at: -1, ..missed };
    assert!(matches!(at(&[earlier], Model::Fsrs7), Outcome::Error(_)));
}
