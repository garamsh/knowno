//! The engine's operations as a WebAssembly module, for the web app: scheduling, today's list,
//! and the card text markup and cloze parser.
//!
//! Times are whole seconds since the Unix epoch (UTC), as the engine's `Timestamp` holds
//! them, and `bigint` in TypeScript. Every engine refusal is returned as an [`EngineError`]
//! inside the [`Outcome`], never thrown. An argument TypeScript's types rule out, such as a
//! `number` for a time, is thrown, as a programming error.

#![deny(
    missing_docs,
    clippy::panic,
    clippy::unwrap_used,
    clippy::expect_used,
    clippy::indexing_slicing
)]

use knowno_engine as engine;
use serde::{Deserialize, Serialize};
use tsify::{Ts, Tsify};
use wasm_bindgen::prelude::*;

/// The app's two answer buttons.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum Answer {
    /// "Know": rated `Good`.
    Know,
    /// "Don't know": rated `Again`.
    DontKnow,
}

/// The parts of a card's memory state that a caller persists.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
#[tsify(large_number_types_as_bigints)]
pub struct MemoryStateParts {
    /// Days until retrievability falls to 0.9.
    pub stability: f64,
    /// Difficulty, from 1 to 10.
    pub difficulty: f64,
    /// Time of the review that produced this state.
    pub last_review: i64,
}

/// A card's state after a review, and when it is next due.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
#[tsify(large_number_types_as_bigints)]
pub struct Scheduled {
    /// The new memory state.
    pub state: MemoryStateParts,
    /// When the card is next due.
    pub due: i64,
}

/// One review in a card's history.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
#[tsify(large_number_types_as_bigints)]
pub struct ReviewRecord {
    /// The answer given.
    pub answer: Answer,
    /// When it was given.
    pub at: i64,
}

/// A version of the FSRS memory model.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum Model {
    /// FSRS-6.
    Fsrs6,
    /// FSRS-7.
    Fsrs7,
}

/// The model an account runs from a time on, until its next change.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
#[tsify(large_number_types_as_bigints)]
pub struct ModelChange {
    /// When the model came into force.
    pub since: i64,
    /// The model.
    pub model: Model,
}

/// One review in a card's history, with the draw its interval was fuzzed by.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
#[tsify(large_number_types_as_bigints, missing_as_null)]
pub struct FuzzedReviewRecord {
    /// The answer given.
    pub answer: Answer,
    /// When it was given.
    pub at: i64,
    /// The draw, in `[0, 1)`; `null` when the interval was not fuzzed.
    pub fuzz_factor: Option<f64>,
}

/// The parts of a card's memory that a caller persists, by the model that computed it, told
/// apart by `model`.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
#[serde(
    tag = "model",
    rename_all = "camelCase",
    rename_all_fields = "camelCase"
)]
#[tsify(large_number_types_as_bigints)]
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

/// A card's next showing within the study day it was answered in.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
#[tsify(large_number_types_as_bigints)]
pub struct Repeat {
    /// When it is shown again.
    pub at: i64,
    /// Whether an answer of the day was "Know".
    pub known: bool,
    /// Whether it was answered in the day before the time an earlier "Know" of the day set.
    pub early: bool,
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

/// A reviewed card's memory, and when it is next due.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
#[tsify(large_number_types_as_bigints)]
pub struct Schedule {
    /// The memory's parts.
    pub memory: MemoryParts,
    /// When the card is next due.
    pub due: i64,
}

/// A card once a study day ahead is over.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
#[tsify(large_number_types_as_bigints)]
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

/// A study day ahead, and its cards of one kind, reviewed or new.
#[derive(Tsify, Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
#[tsify(large_number_types_as_bigints, missing_as_null)]
pub struct DayAhead {
    /// The cards, each its memory, or `null` for a new card.
    pub cards: Vec<Option<MemoryParts>>,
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

/// A card as today's list reads it: when it is due, absent for a card never reviewed, and its
/// reviews, in any order, those outside the study day included or not.
#[derive(Tsify, Serialize, Deserialize, Clone, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
#[tsify(large_number_types_as_bigints, missing_as_null)]
pub struct TodayCard {
    /// When the card is due.
    pub due: Option<i64>,
    /// The card's reviews.
    pub reviews: Vec<ReviewRecord>,
}

/// Where a card stands in today's list.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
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
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub enum Quantity {
    /// Stability: at least 0.001 days in FSRS-6; from 0.0001 to 36500 in FSRS-7.
    Stability,
    /// Difficulty: from 1 to 10.
    Difficulty,
    /// Fuzz factor: from 0, inclusive, to 1, exclusive.
    FuzzFactor,
}

/// Why the engine refused its input; one variant per engine `Error` variant, told apart by `kind`.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
#[serde(
    tag = "kind",
    rename_all = "camelCase",
    rename_all_fields = "camelCase"
)]
#[tsify(large_number_types_as_bigints)]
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

/// What an operation returns: its value under `ok`, or the engine's refusal under `error`.
#[derive(Tsify, Serialize, Deserialize, Clone, Copy, Debug, PartialEq)]
#[serde(rename_all = "camelCase")]
#[tsify(large_number_types_as_bigints, missing_as_null)]
pub enum Outcome<T> {
    /// The operation's value.
    Ok(T),
    /// Why the engine refused the input.
    Error(EngineError),
}

/// Reviews a new card for the first time, its interval fuzzed by the fuzz factor, a value
/// in `[0, 1)`, or not fuzzed when it is absent.
#[wasm_bindgen(js_name = reviewNewCard, unchecked_return_type = "Outcome<Scheduled>")]
pub fn review_new_card(
    answer: Ts<Answer>,
    at: i64,
    #[wasm_bindgen(js_name = fuzzFactor)] fuzz_factor: Option<f64>,
) -> Result<Ts<Outcome<Scheduled>>, JsError> {
    let answer = answer.to_rust()?;
    let scheduled = fuzz(fuzz_factor).and_then(|fuzz| {
        engine::review(None, answer.into(), engine::Timestamp(at), fuzz).map(scheduled)
    });
    Ok(outcome(scheduled).into_ts()?)
}

/// Reviews a card whose state the caller persisted as `state`, its interval fuzzed by
/// the fuzz factor, a value in `[0, 1)`, or not fuzzed when it is absent.
#[wasm_bindgen(js_name = reviewCard, unchecked_return_type = "Outcome<Scheduled>")]
pub fn review_card(
    state: Ts<MemoryStateParts>,
    answer: Ts<Answer>,
    at: i64,
    #[wasm_bindgen(js_name = fuzzFactor)] fuzz_factor: Option<f64>,
) -> Result<Ts<Outcome<Scheduled>>, JsError> {
    let state = state.to_rust()?;
    let answer = answer.to_rust()?;
    let scheduled = engine::MemoryState::try_from(state).and_then(|state| {
        let fuzz = fuzz(fuzz_factor)?;
        engine::review(Some(&state), answer.into(), engine::Timestamp(at), fuzz).map(scheduled)
    });
    Ok(outcome(scheduled).into_ts()?)
}

/// Replays a history, in the order the reviews happened, into the card's state; `null` when empty.
#[wasm_bindgen(unchecked_return_type = "Outcome<MemoryStateParts | null>")]
pub fn replay(
    history: Vec<Ts<ReviewRecord>>,
) -> Result<Ts<Outcome<Option<MemoryStateParts>>>, JsError> {
    let history = history
        .into_iter()
        .map(|record| record.to_rust().map(engine::Review::from))
        .collect::<Result<Vec<_>, _>>()?;
    let state = engine::replay(&history).map(|state| state.map(MemoryStateParts::from));
    Ok(outcome(state).into_ts()?)
}

/// Probability of recall at `at` of a card whose state the caller persisted as `state`.
#[wasm_bindgen(unchecked_return_type = "Outcome<number>")]
pub fn retrievability(state: Ts<MemoryStateParts>, at: i64) -> Result<Ts<Outcome<f64>>, JsError> {
    let state = state.to_rust()?;
    let recall = engine::MemoryState::try_from(state)
        .and_then(|state| state.retrievability(engine::Timestamp(at)));
    Ok(outcome(recall).into_ts()?)
}

/// Schedules a card from all its reviews, in the order they happened, under the models its account
/// has run; `null` when it has none. Without a change the account runs FSRS-7.
#[wasm_bindgen(unchecked_return_type = "Outcome<Schedule | null>")]
pub fn schedule(
    history: Vec<Ts<FuzzedReviewRecord>>,
    changes: Vec<Ts<ModelChange>>,
) -> Result<Ts<Outcome<Option<Schedule>>>, JsError> {
    let history = history
        .into_iter()
        .map(|record| record.to_rust())
        .collect::<Result<Vec<_>, _>>()?;
    let changes = changes
        .into_iter()
        .map(|change| change.to_rust().map(engine::ModelChange::from))
        .collect::<Result<Vec<_>, _>>()?;
    let schedule = history
        .into_iter()
        .map(engine::FuzzedReview::try_from)
        .collect::<Result<Vec<_>, _>>()
        .and_then(|history| engine::schedule(&history, &changes))
        .map(|schedule| schedule.map(Schedule::from));
    Ok(outcome(schedule).into_ts()?)
}

/// Probability of recall at `at` of a card whose memory the caller persisted as `memory`.
#[wasm_bindgen(js_name = memoryRetrievability, unchecked_return_type = "Outcome<number>")]
pub fn memory_retrievability(
    memory: Ts<MemoryParts>,
    at: i64,
) -> Result<Ts<Outcome<f64>>, JsError> {
    let memory = memory.to_rust()?;
    let recall = engine::Memory::try_from(memory)
        .and_then(|memory| memory.retrievability(engine::Timestamp(at)));
    Ok(outcome(recall).into_ts()?)
}

/// When a card is shown again in the study day from `dayStart`, inclusive, to `dayEnd`, exclusive.
///
/// `before` is its memory before `answers`, `null` for a new card or when `answers` are all its
/// reviews; `answers` are in the order they happened and hold every answer of the day. `null` when
/// it is not shown again in the day, and under FSRS-6, `model` being the account's latest.
#[wasm_bindgen(js_name = repeatAt, unchecked_return_type = "Outcome<Repeat | null>")]
pub fn repeat_at(
    #[wasm_bindgen(unchecked_param_type = "MemoryParts | null")] before: Option<Ts<MemoryParts>>,
    answers: Vec<Ts<ReviewRecord>>,
    #[wasm_bindgen(js_name = dayStart)] day_start: i64,
    #[wasm_bindgen(js_name = dayEnd)] day_end: i64,
    model: Ts<Model>,
) -> Result<Ts<Outcome<Option<Repeat>>>, JsError> {
    let before = before.map(|before| before.to_rust()).transpose()?;
    let answers = answers
        .into_iter()
        .map(|answer| answer.to_rust().map(engine::Review::from))
        .collect::<Result<Vec<_>, _>>()?;
    let day = engine::StudyDay {
        start: engine::Timestamp(day_start),
        end: engine::Timestamp(day_end),
    };
    let model = engine::Model::from(model.to_rust()?);
    let repeat = before
        .map(engine::Memory::try_from)
        .transpose()
        .and_then(|before| engine::repeat_at(before.as_ref(), &answers, day, model))
        .map(|repeat| repeat.map(Repeat::from));
    Ok(outcome(repeat).into_ts()?)
}

/// Studies the cards of a `day` ahead under `model`, the account's latest, and returns each as the
/// day is expected to leave it, in the order given.
#[wasm_bindgen(js_name = studyAhead, unchecked_return_type = "Outcome<Studied[]>")]
pub fn study_ahead(
    day: Ts<DayAhead>,
    model: Ts<Model>,
) -> Result<Ts<Outcome<Vec<Studied>>>, JsError> {
    let DayAhead {
        cards,
        at,
        until,
        end,
        misses,
        before,
    } = day.to_rust()?;
    let day = engine::DayAhead {
        at: engine::Timestamp(at),
        until: engine::Timestamp(until),
        end: engine::Timestamp(end),
        misses,
        before,
    };
    let model = engine::Model::from(model.to_rust()?);
    let studied = cards
        .into_iter()
        .map(|memory| memory.map(engine::Memory::try_from).transpose())
        .collect::<Result<Vec<_>, _>>()
        .and_then(|cards| engine::study_ahead(&cards, day, model))
        .map(|studied| studied.into_iter().map(Studied::from).collect());
    Ok(outcome(studied).into_ts()?)
}

/// Where each card stands in the list of the study day from `dayStart`, inclusive, to `dayEnd`,
/// exclusive, in the order given.
#[wasm_bindgen(js_name = todaysList, unchecked_return_type = "Today[]")]
pub fn todays_list(
    cards: Vec<Ts<TodayCard>>,
    #[wasm_bindgen(js_name = dayStart)] day_start: i64,
    #[wasm_bindgen(js_name = dayEnd)] day_end: i64,
) -> Result<Vec<Ts<Today>>, JsError> {
    let day = engine::StudyDay {
        start: engine::Timestamp(day_start),
        end: engine::Timestamp(day_end),
    };
    cards
        .into_iter()
        .map(|card| {
            let card = card.to_rust()?;
            let reviews: Vec<engine::Review> =
                card.reviews.into_iter().map(engine::Review::from).collect();
            let today = engine::today(card.due.map(engine::Timestamp), &reviews, day);
            Ok(Today::from(today).into_ts()?)
        })
        .collect()
}

/// A block of a parsed text: a paragraph or a list.
#[derive(Tsify, Serialize, Deserialize, Clone, Debug, PartialEq, Eq)]
#[serde(tag = "type", rename_all = "camelCase")]
#[tsify(missing_as_null)]
pub enum Block {
    /// Lines of text up to a blank line or a list.
    Paragraph {
        /// The paragraph's text.
        content: Vec<Inline>,
    },
    /// A run of list items of one kind.
    List {
        /// Numbered, counted from 1, rather than bulleted.
        ordered: bool,
        /// The items, at least one.
        items: Vec<ListItem>,
    },
}

/// An item of a list, with the lists nested under it.
#[derive(Tsify, Serialize, Deserialize, Clone, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
#[tsify(missing_as_null)]
pub struct ListItem {
    /// The item's line.
    pub content: Vec<Inline>,
    /// The indented lists under the item.
    pub sublists: Vec<SubList>,
}

/// A list one level down; its items hold no list.
#[derive(Tsify, Serialize, Deserialize, Clone, Debug, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
#[tsify(missing_as_null)]
pub struct SubList {
    /// Numbered, counted from 1, rather than bulleted.
    pub ordered: bool,
    /// The items' lines, at least one.
    pub items: Vec<Vec<Inline>>,
}

/// Text inside a block.
#[derive(Tsify, Serialize, Deserialize, Clone, Debug, PartialEq, Eq)]
#[serde(tag = "type", rename_all = "camelCase")]
#[tsify(missing_as_null)]
pub enum Inline {
    /// Literal text.
    Text {
        /// The text.
        text: String,
    },
    /// A newline inside a paragraph.
    LineBreak,
    /// `**...**`.
    Bold {
        /// The bold text.
        content: Vec<Inline>,
    },
    /// `*...*` or `_..._`.
    Italic {
        /// The italic text.
        content: Vec<Inline>,
    },
    /// `` `...` ``.
    Code {
        /// The literal text.
        text: String,
    },
    /// `{{cN::answer}}` or `{{cN::answer::hint}}`.
    Cloze {
        /// The cloze number, from 1.
        number: u32,
        /// The answer.
        answer: Vec<Inline>,
        /// The hint, `null` when none.
        hint: Option<String>,
    },
    /// A cloze hidden by `hideCloze`.
    Blank {
        /// The hint of the hidden cloze, `null` when none.
        hint: Option<String>,
    },
}

/// Parses a card text into its blocks. Every text parses: markup that is not closed, or not in
/// the subset, is literal text.
#[wasm_bindgen(js_name = parseMarkup, unchecked_return_type = "Block[]")]
pub fn parse_markup(text: &str) -> Result<Vec<Ts<Block>>, JsError> {
    blocks(&engine::parse_markup(text))
}

/// The cloze numbers a card text holds, ascending, each once.
#[wasm_bindgen(js_name = clozeNumbers)]
pub fn cloze_numbers(text: &str) -> Vec<u32> {
    engine::parse_markup(text).cloze_numbers()
}

/// A card text with each span of cloze `number` a `blank` carrying its hint, and every other
/// cloze shown as its answer.
#[wasm_bindgen(js_name = hideCloze, unchecked_return_type = "Block[]")]
pub fn hide_cloze(text: &str, number: u32) -> Result<Vec<Ts<Block>>, JsError> {
    blocks(&engine::parse_markup(text).hidden(number))
}

/// A card text with every cloze shown as its answer.
#[wasm_bindgen(js_name = fillCloze, unchecked_return_type = "Block[]")]
pub fn fill_cloze(text: &str) -> Result<Vec<Ts<Block>>, JsError> {
    blocks(&engine::parse_markup(text).filled())
}

/// A card text without marks, clozes filled, for the card key.
#[wasm_bindgen(js_name = plainText)]
pub fn plain_text(text: &str) -> String {
    engine::parse_markup(text).plain_text()
}

/// A text written as markup that reads back as exactly that text, `\r\n` and `\r` as `\n`:
/// the form every literal run is saved in.
#[wasm_bindgen(js_name = escapeLiteral)]
pub fn escape_literal(text: &str) -> String {
    engine::escape_literal(text)
}

fn blocks(document: &engine::Document) -> Result<Vec<Ts<Block>>, JsError> {
    document
        .blocks
        .iter()
        .map(|block| Ok(Block::from(block).into_ts()?))
        .collect()
}

impl From<&engine::Block> for Block {
    fn from(block: &engine::Block) -> Self {
        match block {
            engine::Block::Paragraph(content) => Block::Paragraph {
                content: inlines(content),
            },
            engine::Block::List(list) => Block::List {
                ordered: list.ordered,
                items: list
                    .items
                    .iter()
                    .map(|item| ListItem {
                        content: inlines(&item.content),
                        sublists: item
                            .sublists
                            .iter()
                            .map(|sublist| SubList {
                                ordered: sublist.ordered,
                                items: sublist.items.iter().map(|line| inlines(line)).collect(),
                            })
                            .collect(),
                    })
                    .collect(),
            },
        }
    }
}

fn inlines(content: &[engine::Inline]) -> Vec<Inline> {
    content.iter().map(Inline::from).collect()
}

impl From<&engine::Inline> for Inline {
    fn from(inline: &engine::Inline) -> Self {
        match inline {
            engine::Inline::Text(text) => Inline::Text { text: text.clone() },
            engine::Inline::LineBreak => Inline::LineBreak,
            engine::Inline::Bold(content) => Inline::Bold {
                content: inlines(content),
            },
            engine::Inline::Italic(content) => Inline::Italic {
                content: inlines(content),
            },
            engine::Inline::Code(text) => Inline::Code { text: text.clone() },
            engine::Inline::Cloze(cloze) => Inline::Cloze {
                number: cloze.number,
                answer: inlines(&cloze.answer),
                hint: cloze.hint.clone(),
            },
            engine::Inline::Blank { hint } => Inline::Blank { hint: hint.clone() },
        }
    }
}

fn outcome<T>(result: Result<T, engine::Error>) -> Outcome<T> {
    match result {
        Ok(value) => Outcome::Ok(value),
        Err(error) => Outcome::Error(error.into()),
    }
}

fn fuzz(factor: Option<f64>) -> Result<Option<engine::FuzzFactor>, engine::Error> {
    factor.map(engine::FuzzFactor::new).transpose()
}

fn scheduled((state, due): (engine::MemoryState, engine::Timestamp)) -> Scheduled {
    Scheduled {
        state: state.into(),
        due: due.0,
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

impl TryFrom<MemoryStateParts> for engine::MemoryState {
    type Error = engine::Error;

    fn try_from(parts: MemoryStateParts) -> Result<Self, engine::Error> {
        engine::MemoryState::from_parts(
            parts.stability,
            parts.difficulty,
            engine::Timestamp(parts.last_review),
        )
    }
}

impl From<engine::MemoryState> for MemoryStateParts {
    fn from(state: engine::MemoryState) -> Self {
        MemoryStateParts {
            stability: state.stability(),
            difficulty: state.difficulty(),
            last_review: state.last_review().0,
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
