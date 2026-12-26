// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Why an expression was refused.
#derive(Eq, Debug)
pub(all) suberror Refused {
  Fields(got~ : Int32)
  Range(field~ : String, got~ : Int32, low~ : Int32, high~ : Int32)
  Malformed(String)
}

///|
pub impl Show for Refused with fn output(self, logger) {
  match self {
    Fields(got~) => logger.write_string("\{got} fields, expected five or six")
    Range(field~, got~, low~, high~) =>
      logger.write_string("\{field} is \{got}, outside \{low}..\{high}")
    Malformed(m) => logger.write_string("malformed: " + m)
  }
}

///|
pub extend Refused with Debug::{to_repr}

///|
pub extend Refused with Show::{to_string, output}

///|
pub extend Refused with Eq::{not_equal, equal}

///|
/// Quartz day-of-month calendar rules beyond plain bitmasks (`L`, `L-n`, `nW`, `LW`).
#derive(Eq, Debug)
pub(all) enum DayRule {
  LastDay
  LastDayOffset(Int32)
  NearestWeekday(Int32)
  LastWeekday
}

///|
pub extend DayRule with Debug::{to_repr}

///|
pub extend DayRule with Eq::{not_equal, equal}

///|
/// Quartz day-of-week calendar rules beyond plain bitmasks (`5L`, `5#3`).
#derive(Eq, Debug)
pub(all) enum WeekRule {
  LastOfMonth(Int32)
  NthOfMonth(weekday~ : Int32, nth~ : Int32)
}

///|
pub extend WeekRule with Debug::{to_repr}

///|
pub extend WeekRule with Eq::{not_equal, equal}

///|
/// A parsed expression: which values of each field it fires on.
///
/// Each field is a bit set, so asking whether a moment matches is six bit tests
/// rather than a search. `star_day` and `star_week` are kept because the two fields
/// interact — see [`Cron::matches`].
///
/// Industrial Quartz rules (`L`, `W`, `#`) are held in `day_rules` and `week_rules`.
#derive(Eq, Debug)
pub(all) struct Cron {
  seconds : Int64
  minutes : Int64
  hours : Int32
  days : Int32
  months : Int32
  weekdays : Int32
  star_day : Bool
  star_week : Bool
  day_rules : Array[DayRule]
  week_rules : Array[WeekRule]
}

///|
pub extend Cron with Debug::{to_repr}

///|
pub extend Cron with Eq::{not_equal, equal}

///|
fn nearest_weekday_day(year : Int32, month : Int32, target : Int32) -> Int32 {
  let last = @moondate.length(year, month)
  let clamped = if target > last { last } else { target }
  let wd = ({ year, month, day: clamped, } : @moondate.Date).weekday()
  if wd == 6 {
    if clamped == 1 {
      3
    } else {
      clamped - 1
    }
  } else if wd == 0 {
    if clamped == last {
      last - 2
    } else {
      clamped + 1
    }
  } else {
    clamped
  }
}

///|
fn last_weekday_day(year : Int32, month : Int32) -> Int32 {
  let last = @moondate.length(year, month)
  let wd = ({ year, month, day: last, } : @moondate.Date).weekday()
  if wd == 6 {
    last - 1
  } else if wd == 0 {
    last - 2
  } else {
    last
  }
}

///|
fn date_matches(cron : Cron, date : @moondate.Date) -> Bool {
  if !has(cron.months, date.month) {
    return false
  }
  let last = @moondate.length(date.year, date.month)
  let mut by_day = has(cron.days, date.day)
  if !by_day {
    for r in cron.day_rules {
      match r {
        LastDay => if date.day == last { by_day = true }
        LastDayOffset(off) => if date.day == last - off { by_day = true }
        NearestWeekday(n) =>
          if n <= last &&
            date.day == nearest_weekday_day(date.year, date.month, n) {
            by_day = true
          }
        LastWeekday =>
          if date.day == last_weekday_day(date.year, date.month) {
            by_day = true
          }
      }
    }
  }
  let wd = date.weekday()
  let mut by_week = has(cron.weekdays, wd)
  if !by_week {
    for r in cron.week_rules {
      match r {
        LastOfMonth(w) => if wd == w && date.day + 7 > last { by_week = true }
        NthOfMonth(weekday~, nth~) =>
          if wd == weekday && (date.day - 1) / 7 + 1 == nth {
            by_week = true
          }
      }
    }
  }
  if cron.star_day && cron.star_week {
    true
  } else if cron.star_day {
    by_week
  } else if cron.star_week {
    by_day
  } else {
    by_day || by_week
  }
}

///|
/// Whether `m` is a moment this expression fires on.
///
/// The day-of-month and day-of-week fields are **or**-ed when both are restricted,
/// which is Vixie cron's rule and surprises everyone once: `0 0 13 * 5` is the
/// thirteenth *or* any Friday, not Friday the thirteenth. When one of them is `*`
/// they are and-ed, which is why `0 0 13 * *` is only the thirteenth.
pub fn Cron::matches(self : Cron, m : @moondate.Moment) -> Bool {
  let (date, time) = match m {
    Zoned(date~, time~, ..) | Plain(date~, time~) => (date, time)
    Day(date~) => (date, { hour: 0, minute: 0, second: 0, nano: 0, })
    Clock(_) => return false
  }
  if not64(self.seconds, time.second) ||
    not64(self.minutes, time.minute) ||
    !has(self.hours, time.hour) {
    return false
  }
  date_matches(self, date)
}

///|
fn bit64(v : Int32) -> Int64 {
  1L << v
}

///|
fn not64(set : Int64, v : Int32) -> Bool {
  ((set >> v) & 1L) == 0L
}

///|
fn has(set : Int32, v : Int32) -> Bool {
  ((set >> v) & 1) == 1
}
