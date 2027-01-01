//! The engine functions and types the app calls through the bridge.
//!
//! Times are whole seconds since the Unix epoch (UTC), as the engine's `Timestamp` holds them.
//! Every engine refusal returns as an [`EngineError`]; nothing here panics across the bridge.

#![deny(
    missing_docs,
    clippy::panic,
    clippy::unwrap_used,
    clippy::expect_used,
    clippy::indexing_slicing
)]

use knowno_engine as engine;

/// The two answers a card is given, by a swipe or a screen reader's action.
pub enum Answer {
    /// "Know": rated `Good`.
    Know,
    /// "Don't know": rated `Again`.
    DontKnow,
}

/// One review in a card's history.
pub struct ReviewRecord {
    /// The answer given.
    pub answer: Answer,
    /// When it was given.
    pub at: i64,
}

/// A version of the FSRS memory model.
pub enum Model {
    /// FSRS-6.
    Fsrs6,
    /// FSRS-7.
    Fsrs7,
}

/// The model an account runs from a time on, until its next change.
pub struct ModelChange {
    /// When the model came into force.
    pub since: i64,
    /// The model.
    pub model: Model,
}

/// One review in a card's history, with the draw its interval was fuzzed by.
pub struct FuzzedReviewRecord {
    /// The answer given.
    pub answer: Answer,
    /// When it was given.
    pub at: i64,
    /// The draw, in `[0, 1)`; `None` when the interval was not fuzzed.
    pub fuzz_factor: Option<f64>,
}

/// The parts of a card's memory that the app persists, by the model that computed it.
pub enum MemoryParts {
    /// Computed by FSRS-6.
    Fsrs6 {
        /// Days until retrievability falls to 0.9.
        stability: f64,
        /// Difficulty, from 1 to 10.
        difficulty: f64,
        /// Time of the card's last review.
        last_review: i64,
    },
    /// Computed by FSRS-7.
    Fsrs7 {
        /// The slow stability, in days.
        stability: f64,
        /// The fast stability, in days.
        stability_fast: f64,
        /// Difficulty, from 1 to 10.
        difficulty: f64,
        /// Time of the card's last review.
        last_review: i64,
    },
}

/// A reviewed card's memory, and when it is next due.
pub struct Schedule {
    /// The memory's parts.
    pub memory: MemoryParts,
    /// When the card is next due.
    pub due: i64,
}

/// A card's next showing within the study day it was answered in.
pub struct Repeat {
    /// When it is shown again.
    pub at: i64,
    /// Whether an answer of the day was "Know".
    pub known: bool,
    /// Whether it was answered in the day before the time an earlier "Know" of the day set.
    pub early: bool,
}

/// A card once a study day ahead is over.
pub struct Studied {
    /// Its memory's parts.
    pub memory: MemoryParts,
    /// When it is next due.
    pub due: i64,
    /// Whether it was missed at its first answer of the day.
    pub missed: bool,
    /// How many answers the day took for it.
    pub answers: u32,
}

/// A study day ahead, and how its cards are expected to be answered.
pub struct DayAhead {
    /// When its cards are first answered.
    pub at: i64,
    /// When its study is over.
    pub until: i64,
    /// When the next day begins.
    pub end: i64,
    /// The share of the cards missed at their first answer of the day, from 0 to 1.
    pub misses: f64,
    /// How many cards of the kind the days ahead before this one took.
    pub before: u32,
}

/// A card as today's list reads it: when it is due, `None` for a card never reviewed, and its
/// reviews, in any order, those outside the study day included or not.
pub struct TodayCard {
    /// When the card is due.
    pub due: Option<i64>,
    /// The card's reviews.
    pub reviews: Vec<ReviewRecord>,
}

/// Where a card stands in today's list.
pub enum Today {
    /// Not in today's list: not due before the day ends and not answered in it.
    Absent,
    /// Still to study today: due before the day ends and not answered in it, or answered
    /// "Don't know" every time in it.
    Left,
    /// Done today: answered "Know" in it, whatever the answers after it.
    Done,
}

/// A floating-point quantity the engine takes.
pub enum Quantity {
    /// Stability: at least 0.001 days in FSRS-6; from 0.0001 to 36500 in FSRS-7.
    Stability,
    /// Difficulty: from 1 to 10.
    Difficulty,
    /// Fuzz factor: from 0, inclusive, to 1, exclusive.
    FuzzFactor,
}

/// Why the engine refused its input; one variant per engine `Error` variant.
pub enum EngineError {
    /// A review is dated before the card's last review.
    ReviewBeforeLastReview {
        /// The card's last review.
        last_review: i64,
        /// The refused review time.
        review: i64,
    },
    /// A number that is not one of the four FSRS ratings (1 to 4).
    UnknownRating {
        /// The refused number.
        value: u8,
    },
    /// A NaN or infinite value given for a quantity.
    NonFinite {
        /// The quantity given.
        quantity: Quantity,
    },
    /// A finite value outside the range the quantity allows.
    OutOfRange {
        /// The quantity given.
        quantity: Quantity,
        /// The refused value.
        value: f64,
    },
}

/// Schedules a card from all its reviews, in the order they happened, under the models its account
/// has run; `None` when it has none. Without a change the account runs FSRS-7.
pub fn schedule(
    history: Vec<FuzzedReviewRecord>,
    changes: Vec<ModelChange>,
) -> Result<Option<Schedule>, EngineError> {
    let history = history
        .into_iter()
        .map(engine::FuzzedReview::try_from)
        .collect::<Result<Vec<_>, _>>()?;
    let changes: Vec<engine::ModelChange> =
        changes.into_iter().map(engine::ModelChange::from).collect();
    Ok(engine::schedule(&history, &changes)?.map(Schedule::from))
}

/// Probability of recall at `at` of a card whose memory the app persisted as `memory`.
pub fn retrievability(memory: MemoryParts, at: i64) -> Result<f64, EngineError> {
    Ok(engine::Memory::try_from(memory)?.retrievability(engine::Timestamp(at))?)
}

/// When a card is shown again in the study day from `day_start`, inclusive, to `day_end`,
/// exclusive. `before` is its memory before `answers`, `None` for a new card or when `answers` are
/// all its reviews; `answers` are in the order they happened and hold every answer of the day.
/// `None` when it is not shown again in the day, and under FSRS-6, `model` being the account's
/// latest. Dart calls it synchronously.
#[flutter_rust_bridge::frb(sync)]
pub fn repeat_at(
    before: Option<MemoryParts>,
    answers: Vec<ReviewRecord>,
    day_start: i64,
    day_end: i64,
    model: Model,
) -> Result<Option<Repeat>, EngineError> {
    let before = before.map(engine::Memory::try_from).transpose()?;
    let answers: Vec<engine::Review> = answers.into_iter().map(engine::Review::from).collect();
    let day = engine::StudyDay {
        start: engine::Timestamp(day_start),
        end: engine::Timestamp(day_end),
    };
    Ok(engine::repeat_at(before.as_ref(), &answers, day, model.into())?.map(Repeat::from))
}

/// Studies `cards` through a `day` ahead under `model`, the account's latest: each its memory, or
/// `None` for a new card. Returns each as the day is expected to leave it, in the order given.
pub fn study_ahead(
    cards: Vec<Option<MemoryParts>>,
    day: DayAhead,
    model: Model,
) -> Result<Vec<Studied>, EngineError> {
    let cards = cards
        .into_iter()
        .map(|memory| memory.map(engine::Memory::try_from).transpose())
        .collect::<Result<Vec<_>, _>>()?;
    let studied = engine::study_ahead(&cards, day.into(), model.into())?;
    Ok(studied.into_iter().map(Studied::from).collect())
}

/// Where each card stands in the list of the study day from `day_start`, inclusive, to
/// `day_end`, exclusive, in the order given. Dart calls it synchronously.
#[flutter_rust_bridge::frb(sync)]
pub fn todays_list(cards: Vec<TodayCard>, day_start: i64, day_end: i64) -> Vec<Today> {
    let day = engine::StudyDay {
        start: engine::Timestamp(day_start),
        end: engine::Timestamp(day_end),
    };
    cards
        .into_iter()
        .map(|card| {
            let reviews: Vec<engine::Review> =
                card.reviews.into_iter().map(engine::Review::from).collect();
            engine::today(card.due.map(engine::Timestamp), &reviews, day).into()
        })
        .collect()
}

fn fuzz(factor: Option<f64>) -> Result<Option<engine::FuzzFactor>, engine::Error> {
    factor.map(engine::FuzzFactor::new).transpose()
}

impl From<engine::Repeat> for Repeat {
    fn from(repeat: engine::Repeat) -> Self {
        Repeat {
            at: repeat.at.0,
            known: repeat.known,
            early: repeat.early,
        }
    }
}

impl From<engine::Studied> for Studied {
    fn from(studied: engine::Studied) -> Self {
        Studied {
            memory: studied.schedule.memory.into(),
            due: studied.schedule.due.0,
            missed: studied.missed,
            answers: studied.answers,
        }
    }
}

impl From<DayAhead> for engine::DayAhead {
    fn from(day: DayAhead) -> Self {
        engine::DayAhead {
            at: engine::Timestamp(day.at),
            until: engine::Timestamp(day.until),
            end: engine::Timestamp(day.end),
            misses: day.misses,
            before: day.before,
        }
    }
}

impl From<Answer> for engine::Rating {
    fn from(answer: Answer) -> Self {
        engine::Answer::from(answer).into()
    }
}

impl From<Answer> for engine::Answer {
    fn from(answer: Answer) -> Self {
        match answer {
            Answer::Know => engine::Answer::Know,
            Answer::DontKnow => engine::Answer::DontKnow,
        }
    }
}

impl From<ReviewRecord> for engine::Review {
    fn from(record: ReviewRecord) -> Self {
        engine::Review {
            rating: record.answer.into(),
            at: engine::Timestamp(record.at),
        }
    }
}

impl From<Model> for engine::Model {
    fn from(model: Model) -> Self {
        match model {
            Model::Fsrs6 => engine::Model::Fsrs6,
            Model::Fsrs7 => engine::Model::Fsrs7,
        }
    }
}

impl From<ModelChange> for engine::ModelChange {
    fn from(change: ModelChange) -> Self {
        engine::ModelChange {
            since: engine::Timestamp(change.since),
            model: change.model.into(),
        }
    }
}

impl TryFrom<FuzzedReviewRecord> for engine::FuzzedReview {
    type Error = engine::Error;

    fn try_from(record: FuzzedReviewRecord) -> Result<Self, engine::Error> {
        Ok(engine::FuzzedReview {
            review: engine::Review {
                rating: record.answer.into(),
                at: engine::Timestamp(record.at),
            },
            fuzz: fuzz(record.fuzz_factor)?,
        })
    }
}

impl TryFrom<MemoryParts> for engine::Memory {
    type Error = engine::Error;

    fn try_from(parts: MemoryParts) -> Result<Self, engine::Error> {
        match parts {
            MemoryParts::Fsrs6 {
                stability,
                difficulty,
                last_review,
            } => engine::MemoryState::from_parts(
                stability,
                difficulty,
                engine::Timestamp(last_review),
            )
            .map(engine::Memory::Fsrs6),
            MemoryParts::Fsrs7 {
                stability,
                stability_fast,
                difficulty,
                last_review,
            } => engine::Fsrs7State::from_parts(
                stability,
                stability_fast,
                difficulty,
                engine::Timestamp(last_review),
            )
            .map(engine::Memory::Fsrs7),
        }
    }
}

impl From<engine::Memory> for MemoryParts {
    fn from(memory: engine::Memory) -> Self {
        match memory {
            engine::Memory::Fsrs6(state) => MemoryParts::Fsrs6 {
                stability: state.stability(),
                difficulty: state.difficulty(),
                last_review: state.last_review().0,
            },
            engine::Memory::Fsrs7(state) => MemoryParts::Fsrs7 {
                stability: state.stability(),
                stability_fast: state.stability_fast(),
                difficulty: state.difficulty(),
                last_review: state.last_review().0,
            },
        }
    }
}

impl From<engine::Schedule> for Schedule {
    fn from(schedule: engine::Schedule) -> Self {
        Schedule {
            memory: schedule.memory.into(),
            due: schedule.due.0,
        }
    }
}

impl From<engine::Today> for Today {
    fn from(today: engine::Today) -> Self {
        match today {
            engine::Today::Absent => Today::Absent,
            engine::Today::Left => Today::Left,
            engine::Today::Done => Today::Done,
        }
    }
}

impl From<engine::Quantity> for Quantity {
    fn from(quantity: engine::Quantity) -> Self {
        match quantity {
            engine::Quantity::Stability => Quantity::Stability,
            engine::Quantity::Difficulty => Quantity::Difficulty,
            engine::Quantity::FuzzFactor => Quantity::FuzzFactor,
        }
    }
}

impl From<engine::Error> for EngineError {
    fn from(error: engine::Error) -> Self {
        match error {
            engine::Error::ReviewBeforeLastReview {
                last_review,
                review,
            } => EngineError::ReviewBeforeLastReview {
                last_review: last_review.0,
                review: review.0,
            },
            engine::Error::UnknownRating(value) => EngineError::UnknownRating { value },
            engine::Error::NonFinite(quantity) => EngineError::NonFinite {
                quantity: quantity.into(),
            },
            engine::Error::OutOfRange { quantity, value } => EngineError::OutOfRange {
                quantity: quantity.into(),
                value,
            },
        }
    }
}

/// Installs flutter_rust_bridge's default panic and log handlers when Dart starts the library.
#[flutter_rust_bridge::frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}
