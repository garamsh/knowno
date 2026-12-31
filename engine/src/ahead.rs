//! A study day not studied yet: the memories its cards are expected to be left with, so a caller
//! can count the days after it.
//!
//! Which cards a user will miss is not known. The user's share of misses is, so that share of the
//! cards is missed, spread evenly over them, and the same input gives the same days on every client.

use crate::schedule::{Memory, Model, Schedule, repeat_at};
use crate::{Error, FuzzFactor, Rating, Review, StudyDay, Timestamp};

/// The step the fuzz factors take from card to card: the golden ratio's fraction, whose multiples
/// spread evenly over 0 to 1 however many there are.
const FUZZ_STEP: f64 = 0.618_033_988_749_894_9;

/// How long after an answer a card missed is shown again under FSRS-6, which sets no time.
const FSRS6_RESHOW_SECONDS: i64 = 60;

/// How long before its time a known card is shown when no other is left (ADR 0329).
const EARLY_REPEAT_SECONDS: i64 = 30 * 60;

/// A study day ahead, and how its cards are expected to be answered.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct DayAhead {
    /// When its cards are first answered.
    pub at: Timestamp,
    /// When its study is over: a missed card is shown again by then.
    pub until: Timestamp,
    /// When the next day begins.
    pub end: Timestamp,
    /// The share of the cards missed at their first answer of the day, from 0 to 1.
    pub misses: f64,
    /// How many cards of the kind the days ahead before this one took, so that a share too small to
    /// miss a card in one day misses one in several.
    pub before: u32,
}

/// A card once the study day ahead is over.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Studied {
    /// Its memory, and when it is next due.
    pub schedule: Schedule,
    /// Whether it was missed at its first answer of the day.
    pub missed: bool,
    /// How many answers the day took for it.
    pub answers: u32,
}

/// Studies `cards`, each its memory or `None` for a new one, through `day` under `model`, and
/// returns each as the day leaves it, in the order given.
///
/// A card missed is known the next time it is shown, and a card known is shown again only at the
/// time [`repeat_at`] sets, when that is within half an hour.
pub fn study_ahead(
    cards: &[Option<Memory>],
    day: DayAhead,
    model: Model,
) -> Result<Vec<Studied>, Error> {
    (u64::from(day.before)..)
        .zip(cards)
        .map(|(position, memory)| {
            let missed_by = |cards: u64| (cards as f64 * day.misses + 0.5).floor();
            let missed = missed_by(position + 1) > missed_by(position);
            let fuzz = FuzzFactor::new((position as f64 * FUZZ_STEP).fract())?;
            study(memory.as_ref(), missed, fuzz, day, model)
        })
        .collect()
}

fn study(
    before: Option<&Memory>,
    missed: bool,
    fuzz: FuzzFactor,
    day: DayAhead,
    model: Model,
) -> Result<Studied, Error> {
    // A clock set back may date the last review after the day's study.
    let at = before.map_or(day.at, |memory| memory.last_review().max(day.at));
    let held = StudyDay {
        start: at,
        end: day.end.max(Timestamp(at.0.saturating_add(1))),
    };
    let first = if missed { Rating::Again } else { Rating::Good };
    let mut answers = vec![Review { rating: first, at }];
    let mut memory = Memory::after(before, answers[0], model)?;
    while let Some(next) = next_answer(before, &answers, held, day.until, model)? {
        memory = Memory::after(Some(&memory), next, model)?;
        answers.push(next);
    }
    Ok(Studied {
        schedule: Schedule {
            memory,
            due: memory.due(Some(fuzz)),
        },
        missed,
        answers: answers.len() as u32,
    })
}

/// The answer a card is given after `answers`, or `None` when it is not shown again, as once one
/// was given past the end of the day.
fn next_answer(
    before: Option<&Memory>,
    answers: &[Review],
    day: StudyDay,
    until: Timestamp,
    model: Model,
) -> Result<Option<Review>, Error> {
    // `repeat_at` leaves out an answer given once the day is over, and would set the same time again.
    let Some(last) = answers.last().filter(|last| day.holds(last.at)) else {
        return Ok(None);
    };
    let after = |seconds: i64| Timestamp(last.at.0.saturating_add(seconds));
    let repeat = repeat_at(before, answers, day, model)?;
    let at = if last.rating == Rating::Again {
        let set = repeat.map_or(after(FSRS6_RESHOW_SECONDS), |repeat| repeat.at);
        Some(set.min(until.max(last.at)))
    } else {
        repeat
            .map(|repeat| repeat.at)
            .filter(|&at| at <= after(EARLY_REPEAT_SECONDS))
    };
    Ok(at.map(|at| Review {
        rating: Rating::Good,
        at,
    }))
}
