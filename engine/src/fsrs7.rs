//! FSRS-7 formulas, as fsrs-rs 7.0.0 computes them (`src/model_v7.rs`).

use crate::Rating;
use crate::fsrs::{DESIRED_RETENTION, DIFFICULTY_MAX, DIFFICULTY_MIN, MAXIMUM_INTERVAL_DAYS};

/// FSRS-7 default parameters `w[0]..w[33]`.
const W: [f64; 34] = [
    0.1104, 2.2395, 3.9221, 11.7841, 6.1686, 0.6457, 3.6807, 1.9795, 0.0, 1.3826, 0.7024, 0.5999,
    0.8146, 0.6398, 1.0, 1.3207, 0.6707, 3.8668, 0.4416, 0.0934, 1.8631, 0.6162, 1.0869, 0.1567,
    0.0801, 0.2421, 0.9464, 0.1433, 0.7145, 0.0, 0.5667, 0.3734, 0.5333, 0.3048,
];

pub(crate) const STABILITY_MIN: f64 = 0.0001;
pub(crate) const STABILITY_MAX: f64 = 36_500.0;

/// The fast stability's share of the slow one, on a first review and at most after a lapse.
const FAST_SHARE: f64 = 0.8;

const INTERVAL_MIN_DAYS: f64 = 1.0 / 86_400.0;
const NEWTON_STEPS: usize = 7;
/// How far from the recall sought Newton's result may lie before bisection replaces it.
const NEWTON_TOLERANCE: f64 = 1e-3;
const BISECTION_STEPS: usize = 50;

/// What FSRS-7 remembers of a card.
#[derive(Debug, Clone, Copy, PartialEq)]
pub(crate) struct Memory {
    pub(crate) stability: f64,
    pub(crate) stability_fast: f64,
    pub(crate) difficulty: f64,
}

/// The eight parameters one of the two stabilities is updated by, the first at the given index.
#[derive(Clone, Copy)]
enum StabilitySet {
    Slow = 7,
    Fast = 15,
}

fn grade(rating: Rating) -> f64 {
    f64::from(rating as u8)
}

fn clamp_stability(stability: f64) -> f64 {
    stability.clamp(STABILITY_MIN, STABILITY_MAX)
}

fn unclamped_initial_difficulty(rating: Rating) -> f64 {
    W[4] - (W[5] * (grade(rating) - 1.0)).exp() + 1.0
}

fn next_difficulty(difficulty: f64, retrievability: f64, rating: Rating) -> f64 {
    let delta = -W[6] * (grade(rating) - 3.0);
    let delta = match rating {
        Rating::Again => delta * (retrievability + 0.1),
        Rating::Hard | Rating::Good | Rating::Easy => delta,
    };
    let damped = difficulty + (10.0 - difficulty) * delta / 9.0;
    let reverted = 0.01 * unclamped_initial_difficulty(Rating::Easy) + 0.99 * damped;
    reverted.clamp(DIFFICULTY_MIN, DIFFICULTY_MAX)
}

fn next_stability(
    set: StabilitySet,
    stability: f64,
    difficulty: f64,
    retrievability: f64,
    rating: Rating,
) -> f64 {
    let start = set as usize;
    let forgotten = W[start + 3]
        * ((stability + 1.0).powf(W[start + 4]) - 1.0)
        * ((1.0 - retrievability) * W[start + 5]).exp();
    let lapsed = stability.min(forgotten);
    let recalled = |factor: f64| {
        let increase = (W[start] - 1.5).exp()
            * (11.0 - difficulty)
            * stability.powf(-W[start + 1])
            * (((1.0 - retrievability) * W[start + 2]).exp() - 1.0)
            * factor
            + 1.0;
        lapsed.max(stability * increase)
    };
    clamp_stability(match rating {
        Rating::Again => lapsed,
        Rating::Hard => recalled(W[start + 6]),
        Rating::Good => recalled(1.0),
        Rating::Easy => recalled(W[start + 7]),
    })
}

/// A power curve of recall, `(1 + rate * days)^decay`.
struct Curve {
    rate: f64,
    decay: f64,
}

impl Curve {
    fn at(&self, days: f64) -> f64 {
        (1.0 + self.rate * days).powf(self.decay)
    }

    fn slope(&self, days: f64) -> f64 {
        self.decay * self.rate * (1.0 + self.rate * days).powf(self.decay - 1.0)
    }
}

impl Memory {
    /// The memory a new card's first review leaves.
    pub(crate) fn first(rating: Rating) -> Memory {
        let stability = clamp_stability(W[rating as usize - 1]);
        Memory {
            stability,
            stability_fast: clamp_stability(FAST_SHARE * stability),
            difficulty: unclamped_initial_difficulty(rating).clamp(DIFFICULTY_MIN, DIFFICULTY_MAX),
        }
    }

    /// The memory after a review `days`, whole or not, after the last one.
    pub(crate) fn next(&self, days: f64, rating: Rating) -> Memory {
        let retrievability = self.retrievability(days);
        let stability = next_stability(
            StabilitySet::Slow,
            self.stability,
            self.difficulty,
            retrievability,
            rating,
        );
        let fast = next_stability(
            StabilitySet::Fast,
            self.stability_fast,
            self.difficulty,
            self.fast_curve().at(days),
            rating,
        );
        let fast = match rating {
            Rating::Again => fast.min(FAST_SHARE * stability),
            Rating::Hard | Rating::Good | Rating::Easy => fast,
        };
        Memory {
            stability,
            stability_fast: clamp_stability(fast),
            difficulty: next_difficulty(self.difficulty, retrievability, rating),
        }
    }

    fn fast_curve(&self) -> Curve {
        let decay = -(W[23] * self.stability_fast.powf(W[33] - 0.3)).clamp(0.01, 0.95);
        Curve {
            rate: ((W[25].ln() / decay).min(60.0).exp() - 1.0) / self.stability_fast,
            decay,
        }
    }

    fn slow_curve(&self) -> Curve {
        let decay = -W[24].clamp(0.01, 0.95);
        let timescale = ((self.difficulty - 5.0) * (W[32] - 0.3)).exp();
        Curve {
            rate: (W[26].powf(1.0 / decay) - 1.0) * timescale / self.stability,
            decay,
        }
    }

    /// The fast and the slow curve's values, mixed by their weights.
    fn mix(&self, fast: f64, slow: f64) -> f64 {
        let fast_weight = W[27] * self.stability_fast.powf(-W[29]);
        let slow_weight =
            W[28] * self.stability.powf(W[30]) * ((self.difficulty - 5.0) * (W[31] - 0.5)).exp();
        (fast_weight * fast + slow_weight * slow) / (fast_weight + slow_weight) * (1.0 - 2e-5)
    }

    /// Probability of recall `days`, whole or not, after the last review.
    pub(crate) fn retrievability(&self, days: f64) -> f64 {
        self.mix(self.fast_curve().at(days), self.slow_curve().at(days)) + 1e-5
    }

    /// Days, whole or not, until retrievability falls to the desired retention.
    pub(crate) fn interval(&self) -> f64 {
        self.days_to(DESIRED_RETENTION)
    }

    /// Days, whole or not, until retrievability falls to `recall`.
    pub(crate) fn days_to(&self, recall: f64) -> f64 {
        let longest = f64::from(MAXIMUM_INTERVAL_DAYS);
        let (fast, slow) = (self.fast_curve(), self.slow_curve());
        let mut log_days = self.stability.max(self.stability_fast).ln();
        for _ in 0..NEWTON_STEPS {
            log_days = log_days.clamp(INTERVAL_MIN_DAYS.ln(), longest.ln());
            let days = log_days.exp();
            let excess = self.retrievability(days) - recall;
            let slope = (self.mix(fast.slope(days), slow.slope(days)) * days).min(-1e-12);
            log_days -= (excess / slope).clamp(-4.0, 4.0);
        }
        let days = log_days.exp().min(longest);
        if (self.retrievability(days) - recall).abs() <= NEWTON_TOLERANCE {
            days
        } else {
            self.bisected_days_to(recall, longest)
        }
    }

    fn bisected_days_to(&self, recall: f64, longest: f64) -> f64 {
        let mut low = 0.0;
        let mut high = self.stability.max(self.stability_fast).max(1.0);
        while self.retrievability(high) > recall && high < longest {
            high = (high * 2.0).min(longest);
        }
        for _ in 0..BISECTION_STEPS {
            let middle = (low + high) * 0.5;
            if self.retrievability(middle) > recall {
                low = middle;
            } else {
                high = middle;
            }
        }
        (low + high) * 0.5
    }
}
