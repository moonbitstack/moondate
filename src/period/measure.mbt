// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Measure the calendar difference from `start` to `end` in `largest_unit`.
pub fn until(
  start : @moondate.Date,
  end : @moondate.Date,
  largest_unit~ : TimeUnit = Days,
) -> Period {
  start.until(end, largest_unit~)
}

///|
/// Measure the calendar difference from `other` to `date` (`other.until(date)`).
pub fn since(
  date : @moondate.Date,
  other : @moondate.Date,
  largest_unit~ : TimeUnit = Days,
) -> Period {
  other.until(date, largest_unit~)
}

///|
/// Compare two periods by effective length anchored at optional `start` date.
pub fn compare(
  left : Period,
  right : Period,
  start? : @moondate.Date,
) -> Int32 raise @moondate.Refused {
  left.compare(right, start?)
}

///|
/// Total length of `period` expressed as a fractional count of `unit`, anchored
/// at `start` when calendar units are involved.
pub fn total(
  period : Period,
  unit~ : TimeUnit,
  start? : @moondate.Date,
) -> Double raise @moondate.Refused {
  period.total(unit~, start?)
}
