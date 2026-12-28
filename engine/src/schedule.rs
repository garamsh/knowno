//! A card's memory and due time from its whole review history, under the models its account ran.

use crate::{
    Error, FuzzFactor, MemoryState, Quantity, Rating, Review, SECONDS_PER_DAY, StudyDay, Timestamp,
    check, fsrs, fsrs7, replay, review,
};

/// A version of the FSRS memory model, with its default parameters.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Model {
    /// FSRS-6, as [`review`](crate::review) schedules.
    Fsrs6,
    /// FSRS-7: a fast and a slow stability, and time counted by the second.
    Fsrs7,
}

/// The recall at which a card missed today is shown again the same day.
const RESHOW_RECALL: f64 = 0.85;

/// The model an account runs from a time on, until its next change.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct ModelChange {
    /// When the model came into force.
    pub since: Timestamp,
    /// The model.
    pub model: Model,
}

/// One review in a card's history, with the draw its interval was fuzzed by, if it was.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct FuzzedReview {
    /// The review.
    pub review: Review,
    /// The factor drawn for it.
    pub fuzz: Option<FuzzFactor>,
}

/// A card's FSRS-7 memory state after at least one review.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Fsrs7State {
    memory: fsrs7::Memory,
    last_review: Timestamp,
}

impl Fsrs7State {
    /// Rebuilds a state from its persisted parts, refusing values no review produces.
    pub fn from_parts(
        stability: f64,
        stability_fast: f64,
        difficulty: f64,
        last_review: Timestamp,
    ) -> Result<Fsrs7State, Error> {
        for value in [stability, stability_fast] {
            check(
                Quantity::Stability,
                value,
                fsrs7::STABILITY_MIN,
                fsrs7::STABILITY_MAX,
            )?;
        }
        check(
            Quantity::Difficulty,
            difficulty,
            fsrs::DIFFICULTY_MIN,
            fsrs::DIFFICULTY_MAX,
        )?;
        Ok(Fsrs7State {
            memory: fsrs7::Memory {
                stability,
                stability_fast,
                difficulty,
            },
            last_review,
        })
    }

    /// The slow stability, in days.
    pub fn stability(&self) -> f64 {
        self.memory.stability
    }

    /// The fast stability, in days.
    pub fn stability_fast(&self) -> f64 {
        self.memory.stability_fast
    }

    /// Difficulty, from 1 to 10.
    pub fn difficulty(&self) -> f64 {
        self.memory.difficulty
    }

    /// Time of the review that produced this state.
    pub fn last_review(&self) -> Timestamp {
        self.last_review
    }

    fn replay(history: &[FuzzedReview]) -> Result<Option<Fsrs7State>, Error> {
        history
            .iter()
            .try_fold(None, |state: Option<Fsrs7State>, step| {
                Fsrs7State::after(state.as_ref(), step.review).map(Some)
            })
    }

    fn after(state: Option<&Fsrs7State>, review: Review) -> Result<Fsrs7State, Error> {
        let Review { rating, at } = review;
        let memory = match state {
            None => fsrs7::Memory::first(rating),
            Some(state) => state.memory.next(state.days_until(at)?, rating),
        };
        Ok(Fsrs7State {
            memory,
            last_review: at,
        })
    }

    /// The first whole second the recall is down to `recall`.
    fn falls_to(&self, recall: f64) -> Timestamp {
        let seconds = self.memory.days_to(recall) * SECONDS_PER_DAY as f64;
        Timestamp(self.last_review.0.saturating_add(seconds.ceil() as i64))
    }

    fn days_until(&self, at: Timestamp) -> Result<f64, Error> {
        Ok(at.seconds_since(self.last_review)? as f64 / SECONDS_PER_DAY as f64)
    }
}

/// A card's memory state, by the model that computed it.
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum Memory {
    /// Computed by FSRS-6.
    Fsrs6(MemoryState),
    /// Computed by FSRS-7.
    Fsrs7(Fsrs7State),
}

impl Memory {
    fn replay(model: Model, history: &[FuzzedReview]) -> Result<Option<Memory>, Error> {
        match model {
            Model::Fsrs6 => {
                let reviews: Vec<Review> = history.iter().map(|step| step.review).collect();
                Ok(replay(&reviews)?.map(Memory::Fsrs6))
            }
            Model::Fsrs7 => Ok(Fsrs7State::replay(history)?.map(Memory::Fsrs7)),
        }
    }

    /// The memory `answer` leaves: a reviewed card's by its own model, a new card's by `model`.
    pub(crate) fn after(
        state: Option<&Memory>,
        answer: Review,
        model: Model,
    ) -> Result<Memory, Error> {
        let fsrs6 = |state: Option<&MemoryState>| {
            review(state, answer.rating, answer.at, None).map(|(next, _)| Memory::Fsrs6(next))
        };
        match (state, model) {
            (Some(Memory::Fsrs6(state)), _) => fsrs6(Some(state)),
            (Some(Memory::Fsrs7(state)), _) => {
                Fsrs7State::after(Some(state), answer).map(Memory::Fsrs7)
            }
            (None, Model::Fsrs6) => fsrs6(None),
            (None, Model::Fsrs7) => Fsrs7State::after(None, answer).map(Memory::Fsrs7),
        }
    }

    pub(crate) fn last_review(&self) -> Timestamp {
        match self {
            Memory::Fsrs6(state) => state.last_review,
            Memory::Fsrs7(state) => state.last_review,
        }
    }

    /// Probability of recall at `now`: FSRS-6 counts whole elapsed days, FSRS-7 seconds.
    pub fn retrievability(&self, now: Timestamp) -> Result<f64, Error> {
        match self {
            Memory::Fsrs6(state) => state.retrievability(now),
            Memory::Fsrs7(state) => Ok(state.memory.retrievability(state.days_until(now)?)),
        }
    }

    pub(crate) fn due(&self, fuzz: Option<FuzzFactor>) -> Timestamp {
        let (days, last_review) = match self {
            Memory::Fsrs6(state) => (fsrs::interval_days(state.stability), state.last_review),
            Memory::Fsrs7(state) => (fsrs::whole_days(state.memory.interval()), state.last_review),
        };
        last_review.plus_days(match fuzz {
            Some(fuzz) => fsrs::fuzzed_interval_days(days, fuzz.value()),
            None => days,
        })
    }
}

/// A reviewed card's memory, and when it is next due.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Schedule {
    /// The memory state.
    pub memory: Memory,
    /// When the card is next due, a whole number of days after its last review and at least one.
    pub due: Timestamp,
}

/// Schedules a card from all its reviews, in the order they happened; `None` when it has none.
///
/// `changes` are the models its account has run, in any order; before the first, and without
/// one, it runs FSRS-7. The memory is the latest model's over the whole history. The due time is
/// that of the model in force at the last review, so a change of model moves no due time and the
/// same reviews and changes give the same schedule wherever it is computed.
pub fn schedule(
    history: &[FuzzedReview],
    changes: &[ModelChange],
) -> Result<Option<Schedule>, Error> {
    let Some(last) = history.last() else {
        return Ok(None);
    };
    let latest = changes.iter().max_by_key(|change| change.since);
    let dating = changes
        .iter()
        .filter(|change| change.since <= last.review.at)
        .max_by_key(|change| change.since);
    let [model, dating] =
        [latest, dating].map(|change| change.map_or(Model::Fsrs7, |change| change.model));

    let Some(memory) = Memory::replay(model, history)? else {
        return Ok(None);
    };
    let dated = if dating == model {
        Some(memory)
    } else {
        Memory::replay(dating, history)?
    };
    Ok(dated.map(|dated| Schedule {
        memory,
        due: dated.due(last.fuzz),
    }))
}

/// A card's next showing within the study day it was answered in.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Repeat {
    /// When it is shown again: after a miss, the first second its recall is down to 0.85; after a
    /// pass, to the desired retention. Neither is rounded to a day.
    pub at: Timestamp,
    /// Whether an answer of the day passed it.
    pub known: bool,
    /// Whether it was answered in the day before the time an earlier pass of the day set.
    pub early: bool,
}

/// When a card is shown again in `day`, the study day it was last answered in.
///
/// `before` is the card's memory before `answers`, `None` for a new card or when `answers` are all
/// its reviews, and `answers` are in the order they happened. They hold every answer of the day, so
/// the result depends on the reviews alone, whichever client computes it.
///
/// `None` when the card is not shown again in the day: it has no answer in it, or its last one
/// passed it and its time comes after the day. `None` too when `model`, the account's latest, or
/// `before` is FSRS-6's, which counts whole days.
pub fn repeat_at(
    before: Option<&Memory>,
    answers: &[Review],
    day: StudyDay,
    model: Model,
) -> Result<Option<Repeat>, Error> {
    let mut state = match (model, before) {
        (Model::Fsrs6, _) | (Model::Fsrs7, Some(Memory::Fsrs6(_))) => return Ok(None),
        (Model::Fsrs7, Some(Memory::Fsrs7(state))) => Some(*state),
        (Model::Fsrs7, None) => None,
    };
    let mut repeat: Option<(Rating, Repeat)> = None;
    for &answer in answers {
        let next = Fsrs7State::after(state.as_ref(), answer)?;
        state = Some(next);
        if !day.holds(answer.at) {
            continue;
        }
        let passed = answer.rating != Rating::Again;
        let recall = if passed {
            fsrs::DESIRED_RETENTION
        } else {
            RESHOW_RECALL
        };
        let earlier = repeat;
        repeat = Some((
            answer.rating,
            Repeat {
                at: next.falls_to(recall),
                known: passed || earlier.is_some_and(|(_, earlier)| earlier.known),
                early: earlier.is_some_and(|(rating, earlier)| {
                    earlier.early || (rating != Rating::Again && answer.at < earlier.at)
                }),
            },
        ));
    }
    Ok(repeat
        .filter(|(rating, repeat)| *rating == Rating::Again || repeat.at < day.end)
        .map(|(_, repeat)| repeat))
}
