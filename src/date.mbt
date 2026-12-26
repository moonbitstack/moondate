// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Why a date, a time or a text form was refused.
///
/// A calendar that accepted the thirty-first of February would be no use as a
/// check, so every constructor here validates and says what was wrong.
#derive(Eq, Debug)
pub(all) suberror Refused {
  Range(field~ : String, got~ : Int32, low~ : Int32, high~ : Int32)
  Malformed(String)
  Truncated(String)
}

///|
pub impl Show for Refused with fn output(self, logger) {
  match self {
    Range(field~, got~, low~, high~) =>
      logger.write_string("\{field} is \{got}, outside \{low}..\{high}")
    Malformed(m) => logger.write_string("malformed: " + m)
    Truncated(m) => logger.write_string("truncated: " + m)
  }
}

///|
pub extend Refused with Debug::{to_repr}

///|
pub extend Refused with Show::{to_string, output}

///|
pub extend Refused with Eq::{not_equal, equal}

///|
/// A day on the proleptic Gregorian calendar.
///
/// Proleptic means the Gregorian rules are applied before 1582 as well, which is
/// what every interchange format in reach assumes and what makes arithmetic over
/// the whole range uniform.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct Date {
  year : Int32
  month : Int32
  day : Int32
}

///|
pub extend Date with Debug::{to_repr}

///|
pub extend Date with Eq::{not_equal, equal}

///|
pub extend Date with Compare::{compare, lt, le, ge, gt}

///|
pub extend Date with Hash::{hash, hash_combine}

///|
pub extend Date with ToJson::{to_json}

///|
pub extend Date with FromJson::{from_json}

///|
pub impl Show for Date with fn output(self, logger) {
  logger.write_string(text_of(self))
}

///|
pub extend Date with Show::{to_string, output}

///|
/// The earliest and latest dates this calendar writes with a four-digit year.
///
/// They are 1-01-01 and 9999-12-31, which is as far as a four-digit year writes;
/// the arithmetic here works outside that range, so these are a convention for
/// writing rather than a limit on computing.
pub let min_date : Date = { year: 1, month: 1, day: 1, }

///|
/// The latest date written with a four-digit year (`9999-12-31`).
pub let max_date : Date = { year: 9999, month: 12, day: 31, }

///|
/// The years this calendar spans.
pub let min_year : Int32 = 1

///|
/// The latest four-digit year (`9999`).
pub let max_year : Int32 = 9999

///|
/// Whether `year` has a twenty-ninth of February.
///
/// Every fourth year, except every hundredth, except every four-hundredth — the
/// rule that makes the calendar year 365.2425 days long.
pub fn leap(year : Int32) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
/// How many days `month` has in `year`.
pub fn length(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if leap(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
/// A date, checked against the calendar.
pub fn Date::new(
  year : Int32,
  month : Int32,
  day : Int32,
) -> Date raise Refused {
  if month < 1 || month > 12 {
    raise Range(field="month", got=month, low=1, high=12)
  }
  let last = length(year, month)
  if day < 1 || day > last {
    raise Range(field="day", got=day, low=1, high=last)
  }
  { year, month, day, }
}

///|
/// Days since 1970-01-01, negative before it.
///
/// Howard Hinnant's `days_from_civil`: shift the year to start in March so the leap
/// day falls at the end, then the month lengths follow a pattern with no table.
pub fn Date::days(self : Date) -> Int32 {
  let y = if self.month <= 2 { self.year - 1 } else { self.year }
  let era = (if y >= 0 { y } else { y - 399 }) / 400
  let yoe = y - era * 400
  let m = self.month
  let doy = (153 * (if m > 2 { m - 3 } else { m + 9 }) + 2) / 5 + self.day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

///|
/// The date `n` days after 1970-01-01, the inverse of [`Date::days`].
pub fn Date::of_days(n : Int32) -> Date {
  let z = n + 719468
  let era = (if z >= 0 { z } else { z - 146096 }) / 146097
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let y = yoe + era * 400
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let d = doy - (153 * mp + 2) / 5 + 1
  let m = if mp < 10 { mp + 3 } else { mp - 9 }
  { year: if m <= 2 { y + 1 } else { y }, month: m, day: d, }
}

///|
/// The day of the week, Sunday being 0.
///
/// 1970-01-01 was a Thursday, which is where the 4 comes from.
pub fn Date::weekday(self : Date) -> Int32 {
  let d = (self.days() + 4) % 7
  if d < 0 {
    d + 7
  } else {
    d
  }
}

///|
/// The day of the week with Monday as 1 and Sunday as 7.
///
/// [`Date::weekday`] counts from Sunday as 0, which is what cron and C's `tm_wday`
/// use; ISO counts from Monday as 1. Both are here because both are asked for, and
/// picking one silently is how an off-by-one gets into a schedule.
pub fn Date::isoweekday(self : Date) -> Int32 {
  let d = self.weekday()
  if d == 0 {
    7
  } else {
    d
  }
}

///|
/// The day of the year, the first of January being 1.
pub fn Date::yearday(self : Date) -> Int32 {
  self.days() - { year: self.year, month: 1, day: 1, }.days() + 1
}

///|
/// Days since 0001-01-01, that day being 1.
///
/// The proleptic Gregorian ordinal, which is what makes two dates subtractable
/// without going through an epoch.
pub fn Date::ordinal(self : Date) -> Int32 {
  self.days() + 719163
}

///|
/// The date with that ordinal.
pub fn Date::of_ordinal(n : Int32) -> Date {
  Date::of_days(n - 719163)
}

///|
/// The ISO 8601 week date: the year the week belongs to, the week number, and the
/// day of the week with Monday as 1.
///
/// The year is not always the calendar year. A week belongs to the year that holds
/// its Thursday, so the first of January can fall in the last week of the year
/// before — which is exactly the case a hand-rolled week number gets wrong.
pub fn Date::isocalendar(self : Date) -> (Int32, Int32, Int32) {
  let weekday = self.isoweekday()
  let thursday = self.plus_days(4 - weekday)
  let year = thursday.year
  let jan1 = { year, month: 1, day: 1, }
  let week = (thursday.days() - jan1.days()) / 7 + 1
  (year, week, weekday)
}

///|
/// The date named by an ISO week date.
pub fn Date::of_isocalendar(
  year : Int32,
  week : Int32,
  weekday : Int32,
) -> Date raise Refused {
  if week < 1 || week > 53 {
    raise Range(field="week", got=week, low=1, high=53)
  }
  if weekday < 1 || weekday > 7 {
    raise Range(field="weekday", got=weekday, low=1, high=7)
  }
  let jan4 : Date = { year, month: 1, day: 4, }
  let week1 = jan4.plus_days(1 - jan4.isoweekday())
  week1.plus_days((week - 1) * 7 + weekday - 1)
}

///|
/// The date `n` days later, or earlier when `n` is negative.
pub fn Date::plus_days(self : Date, n : Int32) -> Date {
  Date::of_days(self.days() + n)
}

///|
/// The date `n` months later, clamped to the end of the month it lands in.
///
/// The thirty-first of January plus one month is the twenty-eighth or
/// twenty-ninth of February, because there is no thirty-first. Every calendar
/// library makes this choice and they all make the same one.
pub fn Date::plus_months(self : Date, n : Int32) -> Date {
  let total = self.year * 12 + (self.month - 1) + n
  let year = if total >= 0 { total / 12 } else { (total - 11) / 12 }
  let month = total - year * 12 + 1
  let last = length(year, month)
  { year, month, day: if self.day < last { self.day } else { last }, }
}

///|
/// The same date with some parts replaced.
pub fn Date::replace(
  self : Date,
  year? : Int32,
  month? : Int32,
  day? : Int32,
) -> Date raise Refused {
  Date::new(
    match year {
      Some(v) => v
      None => self.year
    },
    match month {
      Some(v) => v
      None => self.month
    },
    match day {
      Some(v) => v
      None => self.day
    },
  )
}

///|
/// One date less another, as a span of whole days.
pub fn Date::diff(self : Date, other : Date) -> Span {
  Span::of(day, (self.days() - other.days()).to_int64())
}

///|
/// The era the calendar names this year in: `None`, because this calendar has
/// none.
///
/// The library reads one calendar — the proleptic Gregorian, in the ISO 8601
/// reading every interchange format here uses — and that calendar counts years
/// from 1 and writes the ones before it with a sign: year 0 is 1 BC, year -1 is
/// 2 BC, and a second name for either would say nothing the year does not. A
/// calendar whose years are named twice — the Gregorian era beside a Japanese
/// one, a Buddhist year, a regnal year — is a table of eras with a start date
/// each, which is a database and not a rule, and no such table is carried here.
///
///     assert_eq(@moondate.Date::new(2026, 9, 22).era(), None)
pub fn Date::era(self : Date) -> String? {
  let _ = self
  None
}

///|
/// The year counted inside the era: `None`, for the reason [`Date::era`] gives.
///
/// The year itself is the `year` field, which is signed and needs no era to be
/// unambiguous.
pub fn Date::era_year(self : Date) -> Int32? {
  let _ = self
  None
}

///|
/// How far apart two dates are, in the units asked for.
///
/// From a week down the answer is a count of days. A month is not a number of
/// days, so from a month up the answer is the whole months that fit and what is
/// left over: January the thirty-first to February the twenty-eighth is
/// twenty-eight days, because a month that clamps its day is not a month the
/// other end agrees with.
///
///     let from = @moondate.Date::new(2024, 1, 31)
///     let to = @moondate.Date::new(2024, 3, 1)
///     assert_eq(from.until(to, largest_unit=@moondate.TimeUnit::Months).to_string(), "P1M1D")
///     assert_eq(from.until(to).to_string(), "P30D")
pub fn Date::until(
  self : Date,
  other : Date,
  largest_unit~ : TimeUnit = Days,
) -> Period {
  let days = other.days() - self.days()
  match largest_unit {
    Weeks => {
      let weeks = days / 7
      { ..zero, weeks: weeks.to_int64(), days: (days % 7).to_int64(), }
    }
    Days => { ..zero, days: days.to_int64(), }
    _ => {
      let mut months = other.year.to_int64() * 12L +
        other.month.to_int64() -
        (self.year.to_int64() * 12L + self.month.to_int64())
      if months != 0L {
        let travel = if months > 0L { 1L } else { -1L }
        if (other.day - self.day).to_int64() * travel < 0L {
          months = months - travel
        }
      }
      let anchor = self.plus_months(months.to_int())
      let rest = other.days() - anchor.days()
      let years = if largest_unit == Years { months / 12L } else { 0L }
      { ..zero, years, months: months - years * 12L, days: rest.to_int64(), }
    }
  }
}
