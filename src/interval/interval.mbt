// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Whether an interval endpoint is included (`Closed`) or excluded (`Open`).
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Bound {
  Closed
  Open
}

///|
pub extend Bound with Debug::{to_repr}

///|
pub extend Bound with Eq::{not_equal, equal}

///|
pub extend Bound with Compare::{compare, lt, le, ge, gt}

///|
pub extend Bound with Hash::{hash, hash_combine}

///|
pub extend Bound with ToJson::{to_json}

///|
pub extend Bound with FromJson::{from_json}

///|
/// A bounded physical time interval `[start, end)` (half-open by default) or
/// any combination of closed/open endpoints.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct Interval {
  start : @moondate.Instant
  end : @moondate.Instant
  start_bound : Bound
  end_bound : Bound
}

///|
pub extend Interval with Debug::{to_repr}

///|
pub extend Interval with Eq::{not_equal, equal}

///|
pub extend Interval with Compare::{compare, lt, le, ge, gt}

///|
pub extend Interval with Hash::{hash, hash_combine}

///|
pub extend Interval with ToJson::{to_json}

///|
pub extend Interval with FromJson::{from_json}

///|
pub impl Show for Interval with fn output(self, logger) {
  let l = match self.start_bound {
    Closed => "["
    Open => "("
  }
  let r = match self.end_bound {
    Closed => "]"
    Open => ")"
  }
  logger.write_string(
    "\{l}\{self.start.to_iso_string()}, \{self.end.to_iso_string()}\{r}",
  )
}

///|
pub extend Interval with Show::{to_string, output}

///|
/// Construct an `Interval` validating `start <= end`.
pub fn Interval::new(
  start : @moondate.Instant,
  end : @moondate.Instant,
  start_bound~ : Bound = Closed,
  end_bound~ : Bound = Open,
) -> Interval raise @moondate.Refused {
  if start > end {
    raise @moondate.Malformed("interval start must not be after end")
  }
  { start, end, start_bound, end_bound, }
}

///|
/// Construct a half-open interval `[start, end)`.
pub fn Interval::half_open(
  start : @moondate.Instant,
  end : @moondate.Instant,
) -> Interval raise @moondate.Refused {
  Interval::new(start, end, start_bound=Closed, end_bound=Open)
}

///|
/// Construct a closed interval `[start, end]`.
pub fn Interval::closed(
  start : @moondate.Instant,
  end : @moondate.Instant,
) -> Interval raise @moondate.Refused {
  Interval::new(start, end, start_bound=Closed, end_bound=Closed)
}

///|
/// Whether the interval contains no instants at all.
pub fn Interval::is_empty(self : Interval) -> Bool {
  self.start == self.end && (self.start_bound == Open || self.end_bound == Open)
}

///|
/// Exact physical duration `end - start`.
pub fn Interval::span(
  self : Interval,
) -> @moondate.Span raise @moondate.Refused {
  self.start.until(self.end)
}

///|
/// Whether `instant` lies inside `self`.
pub fn Interval::contains_instant(
  self : Interval,
  instant : @moondate.Instant,
) -> Bool {
  let after_start = match self.start_bound {
    Closed => instant >= self.start
    Open => instant > self.start
  }
  let before_end = match self.end_bound {
    Closed => instant <= self.end
    Open => instant < self.end
  }
  after_start && before_end
}

///|
/// Whether `self` and `other` share at least one instant.
pub fn Interval::overlaps(self : Interval, other : Interval) -> Bool {
  self.intersect(other) is Some(_)
}

///|
/// Whether `self` completely contains `other` (including equal endpoints).
pub fn Interval::contains(self : Interval, other : Interval) -> Bool {
  if other.is_empty() {
    return true
  }
  if self.is_empty() {
    return false
  }
  let left_ok = self.start < other.start ||
    (
      self.start == other.start &&
      (self.start_bound == Closed || other.start_bound == Open)
    )
  let right_ok = self.end > other.end ||
    (
      self.end == other.end &&
      (self.end_bound == Closed || other.end_bound == Open)
    )
  left_ok && right_ok
}

///|
/// Whether `self` and `other` touch directly without overlapping or leaving a gap.
pub fn Interval::adjacent(self : Interval, other : Interval) -> Bool {
  (self.end == other.start && self.end_bound != other.start_bound) ||
  (other.end == self.start && other.end_bound != self.start_bound)
}

///|
/// Non-empty intersection of `self` and `other`, or `None` when disjoint.
pub fn Interval::intersect(self : Interval, other : Interval) -> Interval? {
  if self.is_empty() || other.is_empty() {
    return None
  }
  let (s, sb) = if self.start > other.start {
    (self.start, self.start_bound)
  } else if other.start > self.start {
    (other.start, other.start_bound)
  } else {
    let b : Bound = if self.start_bound == Open || other.start_bound == Open {
      Open
    } else {
      Closed
    }
    (self.start, b)
  }
  let (e, eb) = if self.end < other.end {
    (self.end, self.end_bound)
  } else if other.end < self.end {
    (other.end, other.end_bound)
  } else {
    let b : Bound = if self.end_bound == Open || other.end_bound == Open {
      Open
    } else {
      Closed
    }
    (self.end, b)
  }
  if s > e || (s == e && (sb == Open || eb == Open)) {
    None
  } else {
    Some({ start: s, end: e, start_bound: sb, end_bound: eb, })
  }
}

///|
/// Minimal enclosing interval containing both `self` and `other`.
pub fn Interval::hull(self : Interval, other : Interval) -> Interval {
  let (s, sb) = if self.start < other.start {
    (self.start, self.start_bound)
  } else if other.start < self.start {
    (other.start, other.start_bound)
  } else {
    let b : Bound = if self.start_bound == Closed || other.start_bound == Closed {
      Closed
    } else {
      Open
    }
    (self.start, b)
  }
  let (e, eb) = if self.end > other.end {
    (self.end, self.end_bound)
  } else if other.end > self.end {
    (other.end, other.end_bound)
  } else {
    let b : Bound = if self.end_bound == Closed || other.end_bound == Closed {
      Closed
    } else {
      Open
    }
    (self.end, b)
  }
  { start: s, end: e, start_bound: sb, end_bound: eb, }
}

///|
/// The non-empty gap strictly between `self` and `other`, or `None` if they
/// overlap or touch.
pub fn Interval::gap(self : Interval, other : Interval) -> Interval? {
  if self.overlaps(other) || self.adjacent(other) {
    return None
  }
  let (first, second) = if self.end <= other.start {
    (self, other)
  } else {
    (other, self)
  }
  let sb : Bound = if first.end_bound == Closed { Open } else { Closed }
  let eb : Bound = if second.start_bound == Closed { Open } else { Closed }
  let g : Interval = {
    start: first.end,
    end: second.start,
    start_bound: sb,
    end_bound: eb,
  }
  if g.is_empty() {
    None
  } else {
    Some(g)
  }
}

///|
/// Subtract `other` from `self`, returning `0`, `1`, or `2` disjoint intervals.
pub fn Interval::difference(
  self : Interval,
  other : Interval,
) -> Array[Interval] {
  if self.is_empty() {
    return []
  }
  if !self.overlaps(other) {
    return [self]
  }
  let out : Array[Interval] = []
  let left_eb : Bound = if other.start_bound == Closed { Open } else { Closed }
  if self.start < other.start ||
    (
      self.start == other.start &&
      self.start_bound == Closed &&
      left_eb == Closed
    ) {
    let left : Interval = {
      start: self.start,
      end: other.start,
      start_bound: self.start_bound,
      end_bound: left_eb,
    }
    if !left.is_empty() {
      out.push(left)
    }
  }
  let right_sb : Bound = if other.end_bound == Closed { Open } else { Closed }
  if other.end < self.end ||
    (other.end == self.end && right_sb == Closed && self.end_bound == Closed) {
    let right : Interval = {
      start: other.end,
      end: self.end,
      start_bound: right_sb,
      end_bound: self.end_bound,
    }
    if !right.is_empty() {
      out.push(right)
    }
  }
  out
}
