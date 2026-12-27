//! Today's list: which cards a study day still holds, from its reviews and the cards' due times.
//!
//! This is today's learning, apart from the long-term memory FSRS keeps: a card failed today
//! stays in today's list until it is passed today, and once passed is done for the day, whatever its state's due time says.

use crate::{Rating, Review, Timestamp};

/// A study day: from `start`, inclusive, to `end`, exclusive. The caller sets its bounds,
/// such as 04:00 to 04:00 in the user's zone; a day whose end is not after its start holds
/// no review.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct StudyDay {
    /// When the day begins.
    pub start: Timestamp,
    /// When the next day begins.
    pub end: Timestamp,
}

impl StudyDay {
    pub(crate) fn holds(&self, at: Timestamp) -> bool {
        self.start <= at && at < self.end
    }
}

/// Where a card stands in today's list.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Today {
    /// Not in today's list: not due before the day ends and not reviewed in it.
    Absent,
    /// In today's list and still to study: due before the day ends and not reviewed in it, or
    /// reviewed in it and failed (`Again`) every time.
    Left,
    /// In today's list and done: a review of the day passed it, rated above `Again`, whatever
    /// the reviews after it.
    Done,
}

/// Where a card stands in `day`'s list, from its due time, `None` for a card never reviewed,
/// and its reviews, in any order; those outside the day are ignored.
pub fn today(due: Option<Timestamp>, reviews: &[Review], day: StudyDay) -> Today {
    let mut held = reviews
        .iter()
        .filter(|review| day.holds(review.at))
        .peekable();
    if held.peek().is_none() {
        return match due {
            Some(due) if due < day.end => Today::Left,
            _ => Today::Absent,
        };
    }
    if held.any(|review| review.rating != Rating::Again) {
        Today::Done
    } else {
        Today::Left
    }
}
