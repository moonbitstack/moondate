// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A single IERS leap-second transition: at `utc_epoch` (Unix seconds of the
/// UTC instant immediately following the leap second), `TAI - UTC` becomes
/// `tai_minus_utc` seconds.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct LeapEntry {
  utc_epoch : Int64
  tai_minus_utc : Int32
}

///|
pub extend LeapEntry with Debug::{to_repr}

///|
pub extend LeapEntry with Eq::{not_equal, equal}

///|
pub extend LeapEntry with Compare::{compare, lt, le, ge, gt}

///|
pub extend LeapEntry with Hash::{hash, hash_combine}

///|
pub extend LeapEntry with ToJson::{to_json}

///|
pub extend LeapEntry with FromJson::{from_json}

///|
/// An explicit, injectable IERS leap-second table used to convert losslessly
/// between UTC, TAI, GPS, and Terrestrial Time without hidden global state.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct LeapTable {
  entries : Array[LeapEntry]
}

///|
pub extend LeapTable with Debug::{to_repr}

///|
pub extend LeapTable with Eq::{not_equal, equal}

///|
pub extend LeapTable with ToJson::{to_json}

///|
pub extend LeapTable with FromJson::{from_json}

///|
fn ymd_epoch(year : Int32, month : Int32, day : Int32) -> Int64 {
  ({ year, month, day, } : @moondate.Date).days().to_int64() * 86_400L
}

///|
/// Built-in official IERS Bulletin C leap-second snapshot from 1972-01-01
/// (`TAI - UTC = 10s`) through 2017-01-01 (`TAI - UTC = 37s`).
pub let builtin_leaps : LeapTable = {
  entries: [
    { utc_epoch: ymd_epoch(1972, 1, 1), tai_minus_utc: 10, },
    { utc_epoch: ymd_epoch(1972, 7, 1), tai_minus_utc: 11, },
    { utc_epoch: ymd_epoch(1973, 1, 1), tai_minus_utc: 12, },
    { utc_epoch: ymd_epoch(1974, 1, 1), tai_minus_utc: 13, },
    { utc_epoch: ymd_epoch(1975, 1, 1), tai_minus_utc: 14, },
    { utc_epoch: ymd_epoch(1976, 1, 1), tai_minus_utc: 15, },
    { utc_epoch: ymd_epoch(1977, 1, 1), tai_minus_utc: 16, },
    { utc_epoch: ymd_epoch(1978, 1, 1), tai_minus_utc: 17, },
    { utc_epoch: ymd_epoch(1979, 1, 1), tai_minus_utc: 18, },
    { utc_epoch: ymd_epoch(1980, 1, 1), tai_minus_utc: 19, },
    { utc_epoch: ymd_epoch(1981, 7, 1), tai_minus_utc: 20, },
    { utc_epoch: ymd_epoch(1982, 7, 1), tai_minus_utc: 21, },
    { utc_epoch: ymd_epoch(1983, 7, 1), tai_minus_utc: 22, },
    { utc_epoch: ymd_epoch(1985, 7, 1), tai_minus_utc: 23, },
    { utc_epoch: ymd_epoch(1988, 1, 1), tai_minus_utc: 24, },
    { utc_epoch: ymd_epoch(1990, 1, 1), tai_minus_utc: 25, },
    { utc_epoch: ymd_epoch(1991, 1, 1), tai_minus_utc: 26, },
    { utc_epoch: ymd_epoch(1992, 7, 1), tai_minus_utc: 27, },
    { utc_epoch: ymd_epoch(1993, 7, 1), tai_minus_utc: 28, },
    { utc_epoch: ymd_epoch(1994, 7, 1), tai_minus_utc: 29, },
    { utc_epoch: ymd_epoch(1996, 1, 1), tai_minus_utc: 30, },
    { utc_epoch: ymd_epoch(1997, 7, 1), tai_minus_utc: 31, },
    { utc_epoch: ymd_epoch(1999, 1, 1), tai_minus_utc: 32, },
    { utc_epoch: ymd_epoch(2006, 1, 1), tai_minus_utc: 33, },
    { utc_epoch: ymd_epoch(2009, 1, 1), tai_minus_utc: 34, },
    { utc_epoch: ymd_epoch(2012, 7, 1), tai_minus_utc: 35, },
    { utc_epoch: ymd_epoch(2015, 7, 1), tai_minus_utc: 36, },
    { utc_epoch: ymd_epoch(2017, 1, 1), tai_minus_utc: 37, },
  ],
}

///|
/// Return the built-in official IERS leap-second snapshot.
pub fn LeapTable::builtin() -> LeapTable {
  builtin_leaps
}

///|
/// Construct a validated `LeapTable` from explicit entries, sorting by
/// `utc_epoch` and rejecting duplicate transition timestamps.
pub fn LeapTable::from_entries(
  entries : Array[LeapEntry],
) -> LeapTable raise @moondate.Refused {
  let sorted = entries.copy()
  sorted.sort_by((a, b) => a.utc_epoch.compare(b.utc_epoch))
  for i = 1; i < sorted.length(); i = i + 1 {
    if sorted[i].utc_epoch == sorted[i - 1].utc_epoch {
      raise @moondate.Malformed(
        "duplicate leap-second transition at utc_epoch=\{sorted[i].utc_epoch}",
      )
    }
  }
  { entries: sorted, }
}

///|
/// Return `TAI - UTC` in seconds at `utc_epoch` (whole Unix UTC seconds).
///
/// Returns `0` prior to the earliest entry in the table (before 1972-01-01 in
/// the built-in IERS table).
pub fn LeapTable::offset_at_utc(self : LeapTable, utc_epoch : Int64) -> Int32 {
  let mut offset = 0
  for entry in self.entries {
    if entry.utc_epoch <= utc_epoch {
      offset = entry.tai_minus_utc
    } else {
      break
    }
  }
  offset
}

///|
/// Given a TAI timestamp `tai_seconds`, return `(tai_minus_utc, is_leap_second)`.
///
/// When `tai_seconds` falls inside a positive leap second (e.g., TAI second
/// `1483228836` corresponding to `2016-12-31T23:59:60Z`), returns `(37, true)`
/// so callers can reconstruct `:60` losslessly.
pub fn LeapTable::offset_at_tai(
  self : LeapTable,
  tai_seconds : Int64,
) -> (Int32, Bool) {
  let mut offset = 0
  for i = 0; i < self.entries.length(); i = i + 1 {
    let entry = self.entries[i]
    let next_off = entry.tai_minus_utc
    let tai_start_of_next = entry.utc_epoch + next_off.to_int64()
    if i > 0 && next_off > offset {
      let delta = (next_off - offset).to_int64()
      let leap_begin = entry.utc_epoch + offset.to_int64()
      if tai_seconds >= leap_begin && tai_seconds < leap_begin + delta {
        return (next_off, true)
      }
    }
    if tai_seconds >= tai_start_of_next {
      offset = next_off
    } else {
      break
    }
  }
  (offset, false)
}

///|
/// Check whether the given UTC `(date, time)` falls on a positive leap second
/// (`23:59:60`) recorded in this table.
pub fn LeapTable::is_leap_second(
  self : LeapTable,
  date : @moondate.Date,
  time : @moondate.Time,
) -> Bool {
  if time.hour != 23 || time.minute != 59 || time.second != 60 {
    return false
  }
  let next_midnight = date.plus_days(1).days().to_int64() * 86_400L
  for i = 1; i < self.entries.length(); i = i + 1 {
    if self.entries[i].utc_epoch == next_midnight &&
      self.entries[i].tai_minus_utc > self.entries[i - 1].tai_minus_utc {
      return true
    }
  }
  false
}

///|
/// Return the first leap-second transition strictly after `utc_epoch`, if any.
pub fn LeapTable::next_leap_after(
  self : LeapTable,
  utc_epoch : Int64,
) -> LeapEntry? {
  for entry in self.entries {
    if entry.utc_epoch > utc_epoch {
      return Some(entry)
    }
  }
  None
}
