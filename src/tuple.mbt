// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// The moment in C's `ctime` form: `Sun Nov  6 08:49:37 1994`.
///
/// The day is space-padded rather than zero-padded, which is the one thing that
/// distinguishes this form from every other.
pub fn Moment::ctime(self : Moment) -> String {
  let d = match self.date() {
    Some(d) => d
    None => { year: 1900, month: 1, day: 1, }
  }
  let t = self.time()
  let day_text = if d.day < 10 {
    " " + d.day.to_string()
  } else {
    d.day.to_string()
  }
  weekdays[d.weekday()] +
  " " +
  months[d.month - 1] +
  " " +
  day_text +
  " " +
  pad(t.hour, 2) +
  ":" +
  pad(t.minute, 2) +
  ":" +
  pad(t.second, 2) +
  " " +
  d.year.to_string()
}

///|
/// The nine fields of a broken-down time, in the usual order:
/// year, month, day, hour, minute, second, weekday counted from Monday as 0, day
/// of the year, and whether daylight saving applies — always `-1` here, because
/// that needs a zone database this package does not carry.
pub fn Moment::timetuple(
  self : Moment,
) -> (Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32, Int32) {
  let d = match self.date() {
    Some(d) => d
    None => { year: 1900, month: 1, day: 1, }
  }
  let t = self.time()
  (
    d.year,
    d.month,
    d.day,
    t.hour,
    t.minute,
    t.second,
    d.isoweekday() - 1,
    d.yearday(),
    -1,
  )
}
