//! A card's schedule from its reviews and the models its account ran.

use knowno_engine::{
    Error, Fsrs7State, FuzzFactor, FuzzedReview, Memory, Model, ModelChange, Quantity, Rating,
    Review, Schedule, StudyDay, Timestamp, Today, replay, reshow_at, review, schedule, today,
};

const MINUTE: i64 = 60;
const HOUR: i64 = 60 * MINUTE;
const DAY: i64 = 24 * HOUR;

fn reviewed(steps: &[(Rating, i64)]) -> Vec<FuzzedReview> {
    steps
        .iter()
        .map(|&(rating, at)| FuzzedReview {
            review: Review {
                rating,
                at: Timestamp(at),
            },
            fuzz: Some(FuzzFactor::new(0.3).expect("in range")),
        })
        .collect()
}

fn scheduled(history: &[FuzzedReview], changes: &[(i64, Model)]) -> Schedule {
    let changes: Vec<ModelChange> = changes
        .iter()
        .map(|&(since, model)| ModelChange {
            since: Timestamp(since),
            model,
        })
        .collect();
    schedule(history, &changes)
        .expect("the reviews are in order")
        .expect("a reviewed card")
}

/// A card known at once, then a card learned over several answers a day, then a lapse.
fn histories() -> [Vec<FuzzedReview>; 3] {
    use Rating::{Again, Good};
    [
        reviewed(&[(Good, 0), (Good, 5 * DAY), (Good, 30 * DAY)]),
        reviewed(&[
            (Again, 0),
            (Again, 2 * MINUTE),
            (Good, 4 * MINUTE),
            (Good, 2 * HOUR),
            (Good, DAY),
        ]),
        reviewed(&[
            (Good, 0),
            (Good, 6 * DAY),
            (Again, 40 * DAY),
            (Good, 40 * DAY + 90),
        ]),
    ]
}

const FSRS6: [(i64, Model); 1] = [(i64::MIN, Model::Fsrs6)];

#[test]
fn an_fsrs_6_account_is_scheduled_as_review_schedules() {
    for history in histories() {
        let mut state = None;
        let mut due = Timestamp(0);
        for step in &history {
            let (next, at) = review(
                state.as_ref(),
                step.review.rating,
                step.review.at,
                step.fuzz,
            )
            .expect("in order");
            (state, due) = (Some(next), at);
        }
        let schedule = scheduled(&history, &FSRS6);
        assert_eq!(Some(schedule.memory), state.map(Memory::Fsrs6));
        assert_eq!(schedule.due, due);
    }
}

#[test]
fn turning_fsrs_7_on_or_off_moves_no_due_time_until_the_next_review() {
    for history in histories() {
        let last = history.last().expect("reviewed").review.at.0;
        let before = scheduled(&history, &FSRS6);
        let on = scheduled(&history, &[FSRS6[0], (last + 1, Model::Fsrs7)]);
        assert_eq!(on.due, before.due);
        assert!(matches!(on.memory, Memory::Fsrs7(_)));
        // Control: reviewed under FSRS-7, the card keeps that due time when it is turned off.
        let under7 = scheduled(&history, &[FSRS6[0], (last, Model::Fsrs7)]);
        assert_eq!(under7.memory, on.memory);
        let off = scheduled(
            &history,
            &[FSRS6[0], (last, Model::Fsrs7), (last + 1, Model::Fsrs6)],
        );
        assert_eq!(off.due, under7.due);
    }
    // The two models date the first history apart, so the equalities above tell them apart.
    let [known, ..] = histories();
    assert_ne!(scheduled(&known, &FSRS6).due, scheduled(&known, &[]).due);
}

#[test]
fn turned_off_an_account_remembers_as_if_it_had_never_run_fsrs_7() {
    for history in histories() {
        let last = history.last().expect("reviewed").review.at.0;
        let off = scheduled(
            &history,
            &[(last + 1, Model::Fsrs6), FSRS6[0], (last, Model::Fsrs7)],
        );
        let reviews: Vec<Review> = history.iter().map(|step| step.review).collect();
        assert_eq!(
            Some(off.memory),
            replay(&reviews).expect("in order").map(Memory::Fsrs6)
        );
    }
}

#[test]
fn an_account_runs_fsrs_7_before_its_first_change() {
    let [history, ..] = histories();
    let last = history.last().expect("reviewed").review.at.0;
    let changed = scheduled(&history, &[(last + 1, Model::Fsrs6)]);
    assert_eq!(changed.due, scheduled(&history, &[]).due);
    assert!(matches!(changed.memory, Memory::Fsrs6(_)));
}

#[test]
fn a_card_known_today_never_comes_back_the_same_day() {
    // Ten failures leave an FSRS-7 interval of seconds, which is raised to a day.
    let mut steps = vec![(Rating::Again, 0); 10];
    steps.push((Rating::Good, 0));
    let day = StudyDay {
        start: Timestamp(0),
        end: Timestamp(DAY),
    };
    for at in [0, 12 * HOUR, DAY - 1] {
        let steps: Vec<_> = steps.iter().map(|&(rating, _)| (rating, at)).collect();
        let history = reviewed(&steps);
        let due = scheduled(&history, &[]).due;
        assert_eq!(due, Timestamp(at + DAY));
        let reviews: Vec<Review> = history.iter().map(|step| step.review).collect();
        assert_eq!(today(Some(due), &reviews, day), Today::Done);
        assert!(due >= day.end);
        // Control: the next day holds it.
        let next = StudyDay {
            start: day.end,
            end: Timestamp(2 * DAY),
        };
        assert_eq!(today(Some(due), &reviews, next), Today::Left);
    }
}

#[test]
fn fsrs_7_counts_the_time_between_two_answers_of_a_day() {
    let after = |gap| scheduled(&reviewed(&[(Rating::Again, 0), (Rating::Good, gap)]), &[]).memory;
    assert_ne!(after(MINUTE), after(6 * HOUR));
    let recall = |at| {
        after(MINUTE)
            .retrievability(Timestamp(at))
            .expect("after the last review")
    };
    assert!(recall(2 * HOUR) < recall(HOUR));
}

#[test]
fn a_history_out_of_order_is_refused_and_an_empty_one_has_no_schedule() {
    let history = reviewed(&[(Rating::Good, DAY), (Rating::Good, 0)]);
    for changes in [
        &[][..],
        &[ModelChange {
            since: Timestamp(0),
            model: Model::Fsrs6,
        }][..],
    ] {
        assert_eq!(
            schedule(&history, changes),
            Err(Error::ReviewBeforeLastReview {
                last_review: Timestamp(DAY),
                review: Timestamp(0),
            })
        );
    }
    assert_eq!(schedule(&[], &[]), Ok(None));
}

#[test]
fn an_fsrs_7_state_is_rebuilt_from_its_parts_and_refuses_what_no_review_gives() {
    for history in histories() {
        let Memory::Fsrs7(state) = scheduled(&history, &[]).memory else {
            panic!("an account without a change runs FSRS-7");
        };
        let (stability, fast) = (state.stability(), state.stability_fast());
        let (difficulty, at) = (state.difficulty(), state.last_review());
        assert_eq!(
            Fsrs7State::from_parts(stability, fast, difficulty, at),
            Ok(state)
        );
        for value in [0.000_09, 36_500.1] {
            let refused = Err(Error::OutOfRange {
                quantity: Quantity::Stability,
                value,
            });
            assert_eq!(Fsrs7State::from_parts(value, fast, difficulty, at), refused);
            assert_eq!(
                Fsrs7State::from_parts(stability, value, difficulty, at),
                refused
            );
        }
        assert_eq!(
            Fsrs7State::from_parts(stability, fast, f64::NAN, at),
            Err(Error::NonFinite(Quantity::Difficulty))
        );
    }
}

/// Each history, cut after each of its misses.
fn missed() -> Vec<Vec<Review>> {
    histories()
        .iter()
        .flat_map(|history| {
            let reviews: Vec<Review> = history.iter().map(|step| step.review).collect();
            (1..=reviews.len())
                .filter(|&count| reviews[count - 1].rating == Rating::Again)
                .map(|count| reviews[..count].to_vec())
                .collect::<Vec<_>>()
        })
        .collect()
}

#[test]
fn a_missed_card_is_shown_again_as_its_recall_falls_to_85_percent() {
    assert_eq!(missed().len(), 3);
    for reviews in missed() {
        let at = reshow_at(None, &reviews, Model::Fsrs7)
            .expect("the reviews are in order")
            .expect("a reviewed card");
        let memory = scheduled(
            &reviews
                .iter()
                .map(|&review| FuzzedReview { review, fuzz: None })
                .collect::<Vec<_>>(),
            &[],
        )
        .memory;
        let recall = |at| {
            memory
                .retrievability(Timestamp(at))
                .expect("after the miss")
        };
        assert!(at > reviews[reviews.len() - 1].at);
        assert!(recall(at.0) <= 0.85 + 1e-6, "{}", recall(at.0));
        assert!(recall(at.0 - 1) > 0.85 - 1e-6, "{}", recall(at.0 - 1));
    }
}

#[test]
fn a_reshow_from_a_stored_memory_is_the_one_from_every_review() {
    for reviews in missed() {
        let whole = reshow_at(None, &reviews, Model::Fsrs7).expect("in order");
        for count in 1..=reviews.len() {
            let (stored, since) = reviews.split_at(count);
            let stored: Vec<FuzzedReview> = stored
                .iter()
                .map(|&review| FuzzedReview { review, fuzz: None })
                .collect();
            let before = scheduled(&stored, &[]).memory;
            assert_eq!(reshow_at(Some(&before), since, Model::Fsrs7), Ok(whole));
        }
    }
}

#[test]
fn fsrs_6_gives_no_reshow_time_and_neither_does_a_card_without_a_review() {
    let [_, learned, _] = histories();
    let reviews = [learned[0].review];
    let six = scheduled(&learned[..1], &FSRS6).memory;
    assert_eq!(reshow_at(None, &reviews, Model::Fsrs6), Ok(None));
    assert_eq!(reshow_at(Some(&six), &[], Model::Fsrs7), Ok(None));
    assert_eq!(reshow_at(None, &[], Model::Fsrs7), Ok(None));
}
