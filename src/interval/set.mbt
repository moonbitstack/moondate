// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A canonical, sorted set of non-empty, pairwise disjoint and non-adjacent
/// [`Interval`]s supporting closed set algebra (union, intersection,
/// difference, complement, and total effective span).
#derive(Eq, Debug, ToJson, FromJson)
struct IntervalSet {
  items : Array[Interval]
}

///|
pub extend IntervalSet with Debug::{to_repr}

///|
pub extend IntervalSet with Eq::{not_equal, equal}

///|
pub extend IntervalSet with ToJson::{to_json}

///|
pub extend IntervalSet with FromJson::{from_json}

///|
pub impl Show for IntervalSet with fn output(self, logger) {
  logger.write_char('{')
  for i = 0; i < self.items.length(); i = i + 1 {
    if i > 0 {
      logger.write_string(", ")
    }
    logger.write_string(self.items[i].to_string())
  }
  logger.write_char('}')
}

///|
pub extend IntervalSet with Show::{to_string, output}

///|
/// Empty interval set.
pub fn IntervalSet::empty() -> IntervalSet {
  { items: [], }
}

///|
/// Interval set containing a single interval (empty if `interval.is_empty()`).
pub fn IntervalSet::single(interval : Interval) -> IntervalSet {
  if interval.is_empty() {
    { items: [], }
  } else {
    { items: [interval], }
  }
}

///|
fn cmp_interval(a : Interval, b : Interval) -> Int32 {
  let c = a.start.compare(b.start)
  if c != 0 {
    return c
  }
  if a.start_bound != b.start_bound {
    return if a.start_bound == Closed { -1 } else { 1 }
  }
  a.end.compare(b.end)
}

///|
/// Normalize an arbitrary array of intervals into a canonical disjoint set by
/// dropping empty intervals, sorting, and coalescing overlapping or touching runs.
pub fn IntervalSet::of(intervals : Array[Interval]) -> IntervalSet {
  let non_empty : Array[Interval] = []
  for it in intervals {
    if !it.is_empty() {
      non_empty.push(it)
    }
  }
  if non_empty.length() == 0 {
    return { items: [], }
  }
  non_empty.sort_by(cmp_interval)
  let out : Array[Interval] = [non_empty[0]]
  for i = 1; i < non_empty.length(); i = i + 1 {
    let cur = non_empty[i]
    let last = out[out.length() - 1]
    if last.overlaps(cur) || last.adjacent(cur) {
      out[out.length() - 1] = last.hull(cur)
    } else {
      out.push(cur)
    }
  }
  { items: out, }
}

///|
/// Return the canonical disjoint intervals in ascending chronological order.
pub fn IntervalSet::intervals(self : IntervalSet) -> Array[Interval] {
  self.items.copy()
}

///|
/// Number of disjoint intervals in the set.
pub fn IntervalSet::length(self : IntervalSet) -> Int32 {
  self.items.length()
}

///|
/// Whether the set contains no intervals.
pub fn IntervalSet::is_empty(self : IntervalSet) -> Bool {
  self.items.length() == 0
}

///|
/// Iterate over the canonical disjoint intervals in chronological order.
pub fn IntervalSet::iter(self : IntervalSet) -> Iter[Interval] {
  self.items.iter()
}

///|
/// Whether `instant` belongs to any interval in the set.
pub fn IntervalSet::contains(
  self : IntervalSet,
  instant : @moondate.Instant,
) -> Bool {
  for it in self.items {
    if it.contains_instant(instant) {
      return true
    }
    if it.start > instant {
      return false
    }
  }
  false
}

///|
/// Return a new set with `interval` inserted and coalesced.
pub fn IntervalSet::insert(
  self : IntervalSet,
  interval : Interval,
) -> IntervalSet {
  if interval.is_empty() {
    return self
  }
  let combined = self.items.copy()
  combined.push(interval)
  IntervalSet::of(combined)
}

///|
/// Return a new set with `interval` removed.
pub fn IntervalSet::remove(
  self : IntervalSet,
  interval : Interval,
) -> IntervalSet {
  if interval.is_empty() || self.is_empty() {
    return self
  }
  self.difference(IntervalSet::single(interval))
}

///|
/// Set union `self ∪ other`.
pub fn IntervalSet::union(
  self : IntervalSet,
  other : IntervalSet,
) -> IntervalSet {
  let combined = self.items.copy()
  for it in other.items {
    combined.push(it)
  }
  IntervalSet::of(combined)
}

///|
/// Set intersection `self ∩ other`.
pub fn IntervalSet::intersection(
  self : IntervalSet,
  other : IntervalSet,
) -> IntervalSet {
  let out : Array[Interval] = []
  let mut i = 0
  let mut j = 0
  while i < self.items.length() && j < other.items.length() {
    let a = self.items[i]
    let b = other.items[j]
    match a.intersect(b) {
      Some(hit) => out.push(hit)
      None => ()
    }
    if a.end < b.end {
      i = i + 1
    } else if b.end < a.end {
      j = j + 1
    } else {
      i = i + 1
      j = j + 1
    }
  }
  { items: out, }
}

///|
/// Set difference `self \ other`.
pub fn IntervalSet::difference(
  self : IntervalSet,
  other : IntervalSet,
) -> IntervalSet {
  if self.is_empty() || other.is_empty() {
    return self
  }
  let mut current = self.items.copy()
  for cut in other.items {
    let next : Array[Interval] = []
    for it in current {
      for piece in it.difference(cut) {
        next.push(piece)
      }
    }
    current = next
  }
  IntervalSet::of(current)
}

///|
/// Symmetric difference `(self \ other) ∪ (other \ self)`.
pub fn IntervalSet::symmetric_difference(
  self : IntervalSet,
  other : IntervalSet,
) -> IntervalSet {
  self.difference(other).union(other.difference(self))
}

///|
/// Relative complement `within \ self`.
pub fn IntervalSet::complement(
  self : IntervalSet,
  within : Interval,
) -> IntervalSet {
  IntervalSet::single(within).difference(self)
}

///|
/// Sum of the exact spans of all disjoint intervals in `self`.
pub fn IntervalSet::total_span(
  self : IntervalSet,
) -> @moondate.Span raise @moondate.Refused {
  let mut acc : @moondate.Span = { nanos: 0L, }
  for it in self.items {
    acc = acc + it.span()
  }
  acc
}
