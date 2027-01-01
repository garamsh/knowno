//! A study day not studied yet: which of its cards are missed, and what each is left with.

use knowno_engine::{
    DayAhead, FuzzFactor, FuzzedReview, Memory, Model, ModelChange, Rating, Review, Schedule,
    Studied, Timestamp, schedule, study_ahead,
};

const MINUTE: i64 = 60;
const DAY: i64 = 24 * 60 * MINUTE;

/// A day answered at its middle, with an hour of study.
fn day(misses: f64, before: u32) -> DayAhead {
    DayAhead {
        at: Timestamp(10 * DAY),
        until: Timestamp(10 * DAY + 60 * MINUTE),
        end: Timestamp(10 * DAY + DAY / 2),
        misses,
        before,
    }
}

/// The schedule of a card answered so, the first card's fuzz drawn for each answer.
fn answered(answers: &[(Rating, i64)], model: Model) -> Schedule {
    let history: Vec<FuzzedReview> = answers
        .iter()
        .map(|&(rating, at)| FuzzedReview {
            review: Review {
                rating,
                at: Timestamp(at),
            },
            fuzz: Some(FuzzFactor::new(0.0).expect("in range")),
        })
        .collect();
    let since = Timestamp(i64::MIN);
    schedule(&history, &[ModelChange { since, model }])
        .expect("the reviews are in order")
        .expect("a reviewed card")
}

fn studied(cards: &[Option<Memory>], day: DayAhead, model: Model) -> Vec<Studied> {
    study_ahead(cards, day, model).expect("the cards are studied")
}

fn missed(cards: &[Studied]) -> usize {
    cards.iter().filter(|card| card.missed).count()
}

#[test]
fn the_share_of_misses_holds_over_the_days_however_few_cards_each_takes() {
    let whole = studied(&[None; 100], day(0.07, 0), Model::Fsrs7);
    assert_eq!(missed(&whole), 7);

    let by_day: usize = (0..20)
        .map(|taken| missed(&studied(&[None; 5], day(0.07, taken * 5), Model::Fsrs7)))
        .sum();
    assert_eq!(by_day, 7);
    // Control: with no card counted as taken before, no day of five misses one.
    assert_eq!(missed(&studied(&[None; 5], day(0.07, 0), Model::Fsrs7)), 0);
}

#[test]
fn a_card_known_is_left_as_the_same_answer_schedules_it() {
    let known = [(Rating::Good, 3 * DAY)];
    for model in [Model::Fsrs6, Model::Fsrs7] {
        let before = answered(&known, model).memory;
        let after = studied(&[Some(before)], day(0.0, 0), model);
        let answers = [known[0], (Rating::Good, 10 * DAY)];
        assert_eq!(after[0].schedule, answered(&answers, model));
        assert_eq!((after[0].missed, after[0].answers), (false, 1));
    }
}

#[test]
fn a_card_missed_is_answered_until_it_is_known_and_leaves_the_day() {
    let known = [(Rating::Good, 3 * DAY)];
    for model in [Model::Fsrs6, Model::Fsrs7] {
        let before = answered(&known, model).memory;
        let after = studied(&[Some(before)], day(1.0, 0), model);
        assert!(after[0].missed);
        assert!(after[0].answers > 1);
        assert!(after[0].schedule.due >= day(1.0, 0).end);
        // Control: known at once, the same card stays away longer.
        let kept = studied(&[Some(before)], day(0.0, 0), model);
        assert!(after[0].schedule.due < kept[0].schedule.due);
    }
}

#[test]
fn a_card_last_answered_after_the_day_is_studied_from_that_answer() {
    let late = answered(&[(Rating::Good, 20 * DAY)], Model::Fsrs7).memory;
    let after = studied(&[Some(late)], day(1.0, 0), Model::Fsrs7);
    assert!(after[0].schedule.due > Timestamp(20 * DAY));
}

#[test]
fn a_card_missed_as_the_day_ends_is_known_once_after_it() {
    let last_second = DayAhead {
        at: Timestamp(11 * DAY - 1),
        until: Timestamp(11 * DAY + 20 * MINUTE),
        end: Timestamp(11 * DAY),
        misses: 1.0,
        before: 0,
    };
    for model in [Model::Fsrs6, Model::Fsrs7] {
        let cards = studied(&[None], last_second, model);
        assert_eq!((cards[0].missed, cards[0].answers), (true, 2));
    }
}
