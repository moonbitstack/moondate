// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// The 13 mutually exclusive, collectively exhaustive temporal interval
/// relations defined by James F. Allen (CACM 1983).
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Allen {
  Precedes
  Meets
  Overlaps
  FinishedBy
  Contains
  Starts
  Equals
  StartedBy
  During
  Finishes
  OverlappedBy
  MetBy
  PrecededBy
}

///|
pub extend Allen with Debug::{to_repr}

///|
pub extend Allen with Eq::{not_equal, equal}

///|
pub extend Allen with Compare::{compare, lt, le, ge, gt}

///|
pub extend Allen with Hash::{hash, hash_combine}

///|
pub extend Allen with ToJson::{to_json}

///|
pub extend Allen with FromJson::{from_json}

///|
pub impl Show for Allen with fn output(self, logger) {
  logger.write_string(
    match self {
      Precedes => "Precedes"
      Meets => "Meets"
      Overlaps => "Overlaps"
      FinishedBy => "FinishedBy"
      Contains => "Contains"
      Starts => "Starts"
      Equals => "Equals"
      StartedBy => "StartedBy"
      During => "During"
      Finishes => "Finishes"
      OverlappedBy => "OverlappedBy"
      MetBy => "MetBy"
      PrecededBy => "PrecededBy"
    },
  )
}

///|
pub extend Allen with Show::{to_string, output}

///|
/// The exact converse relation: `a.allen(b) == b.allen(a).converse()`.
pub fn Allen::converse(self : Allen) -> Allen {
  match self {
    Precedes => PrecededBy
    Meets => MetBy
    Overlaps => OverlappedBy
    FinishedBy => Finishes
    Contains => During
    Starts => StartedBy
    Equals => Equals
    StartedBy => Starts
    During => Contains
    Finishes => FinishedBy
    OverlappedBy => Overlaps
    MetBy => Meets
    PrecededBy => Precedes
  }
}

///|
/// Classify the exact Allen (1983) interval relation of `self` relative to
/// `other` using their endpoints `(start, end)`.
pub fn Interval::allen(self : Interval, other : Interval) -> Allen {
  if self.end < other.start {
    Precedes
  } else if self.end == other.start {
    Meets
  } else if self.start > other.end {
    PrecededBy
  } else if self.start == other.end {
    MetBy
  } else if self.start == other.start && self.end == other.end {
    Equals
  } else if self.start == other.start {
    if self.end < other.end {
      Starts
    } else {
      StartedBy
    }
  } else if self.end == other.end {
    if self.start < other.start {
      FinishedBy
    } else {
      Finishes
    }
  } else if self.start < other.start {
    if self.end < other.end {
      Overlaps
    } else {
      Contains
    }
  } else if self.end < other.end {
    During
  } else {
    OverlappedBy
  }
}

///|
/// Whether `self` finishes strictly before `other` starts.
pub fn Interval::precedes(self : Interval, other : Interval) -> Bool {
  self.allen(other) == Precedes
}

///|
/// Whether `self` ends at the exact instant `other` starts (`self.end == other.start`).
pub fn Interval::meets(self : Interval, other : Interval) -> Bool {
  self.allen(other) == Meets
}
