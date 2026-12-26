// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A length of time written in calendar units as well as clock units.
///
/// [`Span`] is a number of nanoseconds: an hour is sixty minutes and nothing
/// else. A period is what a calendar adds — a month is the same day of the next
/// month, a day is the same clock reading tomorrow, and both are a different
/// number of nanoseconds depending on where and when they are added. That is why
/// adding one needs a zone and a starting point, and why the answer to "how far
/// apart are these two dates" depends on the units it is asked for.
///
/// The fields are not normalized against each other: `Period::new(months=25)` is
/// twenty-five months and not two years and a month, because that is what was
/// asked for and what a round trip has to give back.
#derive(Eq, Hash, Debug, ToJson, FromJson)
pub(all) struct Period {
  years : Int64
  months : Int64
  weeks : Int64
  days : Int64
  hours : Int64
  minutes : Int64
  seconds : Int64
  nanos : Int64
}

///|
pub extend Period with Debug::{to_repr}

///|
pub extend Period with Eq::{not_equal, equal}

///|
pub extend Period with Hash::{hash, hash_combine}

///|
pub extend Period with ToJson::{to_json}

///|
pub extend Period with FromJson::{from_json}

///|
pub impl Add for Period with fn add(self, other) {
  self.add(other)
}

///|
pub impl Sub for Period with fn sub(self, other) {
  self.add(other.neg())
}

///|
pub impl Neg for Period with fn neg(self) {
  self.neg()
}

///|
/// A period of each named field.
pub fn Period::new(
  years~ : Int64 = 0L,
  months~ : Int64 = 0L,
  weeks~ : Int64 = 0L,
  days~ : Int64 = 0L,
  hours~ : Int64 = 0L,
  minutes~ : Int64 = 0L,
  seconds~ : Int64 = 0L,
  millis~ : Int64 = 0L,
  micros~ : Int64 = 0L,
  nanos~ : Int64 = 0L,
) -> Period {
  {
    years,
    months,
    weeks,
    days,
    hours,
    minutes,
    seconds,
    nanos: millis * 1_000_000L + micros * 1_000L + nanos,
  }
}

///|
/// The period of no length at all.
pub let zero : Period = {
  years: 0L,
  months: 0L,
  weeks: 0L,
  days: 0L,
  hours: 0L,
  minutes: 0L,
  seconds: 0L,
  nanos: 0L,
}

///|
/// `n` of one unit.
pub fn Period::of(unit : TimeUnit, n : Int64) -> Period {
  match unit {
    Years => { ..zero, years: n, }
    Months => { ..zero, months: n, }
    Weeks => { ..zero, weeks: n, }
    Days => { ..zero, days: n, }
    Hours => { ..zero, hours: n, }
    Minutes => { ..zero, minutes: n, }
    Seconds => { ..zero, seconds: n, }
    Millis => { ..zero, nanos: n * 1_000_000L, }
    Micros => { ..zero, nanos: n * 1_000L, }
    Nanos => { ..zero, nanos: n, }
  }
}

///|
/// Whether every field is zero.
pub fn Period::is_zero(self : Period) -> Bool {
  self.years == 0L &&
  self.months == 0L &&
  self.weeks == 0L &&
  self.days == 0L &&
  self.hours == 0L &&
  self.minutes == 0L &&
  self.seconds == 0L &&
  self.nanos == 0L
}

///|
/// The same period the other way round.
pub fn Period::neg(self : Period) -> Period {
  {
    years: -self.years,
    months: -self.months,
    weeks: -self.weeks,
    days: -self.days,
    hours: -self.hours,
    minutes: -self.minutes,
    seconds: -self.seconds,
    nanos: -self.nanos,
  }
}

///|
/// One period added to another, field by field.
pub fn Period::add(self : Period, other : Period) -> Period {
  {
    years: self.years + other.years,
    months: self.months + other.months,
    weeks: self.weeks + other.weeks,
    days: self.days + other.days,
    hours: self.hours + other.hours,
    minutes: self.minutes + other.minutes,
    seconds: self.seconds + other.seconds,
    nanos: self.nanos + other.nanos,
  }
}

///|
/// The clock part as a span: the fields from hours down, which are exact.
///
/// A span is a count of nanoseconds, so it reaches a little over 292 years and a
/// length does not: a clock part longer than that has no span to be, and this
/// aborts rather than return one that looks like a number. Every function that
/// measures a length — [`Period::round`], [`Period::total`], [`Period::compare`]
/// — takes the whole length instead and has no such limit.
pub fn Period::span(self : Period) -> Span {
  let whole = landing_of_clock(self)
  match whole.as_nanos() {
    Some(nanos) => { nanos, }
    None => panic()
  }
}

///|
/// Whether the period has a part a calendar has to place: years, months, weeks
/// or days.
pub fn Period::has_date(self : Period) -> Bool {
  self.years != 0L || self.months != 0L || self.weeks != 0L || self.days != 0L
}

///|
/// The sign of the whole period: 1, -1, or 0 when it is empty. A period whose
/// fields disagree has no single sign, and the largest field that is not zero
/// is what a difference between two values gives.
pub fn Period::sign(self : Period) -> Int32 {
  for
    n in [
      self.years,
      self.months,
      self.weeks,
      self.days,
      self.hours,
      self.minutes,
      self.seconds,
      self.nanos,
    ] {
    if n > 0L {
      return 1
    }
    if n < 0L {
      return -1
    }
  }
  0
}

///|
/// Whether the fields disagree about which way the period runs.
///
/// A period is a thing to add, and a calendar cannot add one that both goes
/// forward and back: the answer would depend on the order the fields were taken
/// in, which is not a length. A difference between two values never has this
/// shape; a period written by hand can.
pub fn Period::has_mixed_sign(self : Period) -> Bool {
  let mut forward = false
  let mut backward = false
  for
    n in [
      self.years,
      self.months,
      self.weeks,
      self.days,
      self.hours,
      self.minutes,
      self.seconds,
      self.nanos,
    ] {
    if n > 0L {
      forward = true
    }
    if n < 0L {
      backward = true
    }
  }
  forward && backward
}

///|
/// A period as a sentence: the ISO 8601 text for a duration.
pub impl Show for Period with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub extend Period with Show::{output}

///|
/// The period as the ISO 8601 text for a duration: `P1Y2M3DT4H5M6.007S`.
///
/// A period whose fields all run the same way is written with one sign in front
/// and the fields in absolute value, which is how a reader expects a duration to
/// look; a period that mixes them — `until` never gives one, a caller can — is
/// written with each field signed, which is the only way to say it in the
/// grammar.
pub fn Period::to_string(self : Period) -> String {
  if self.is_zero() {
    return "PT0S"
  }
  let sign = self.sign()
  let mut mixed = false
  for
    n in [
      self.years,
      self.months,
      self.weeks,
      self.days,
      self.hours,
      self.minutes,
      self.seconds,
      self.nanos,
    ] {
    if n != 0L && (if n > 0L { 1 } else { -1 }) != sign {
      mixed = true
    }
  }
  let put = fn(n : Int64) -> String {
    if mixed {
      n.to_string()
    } else {
      (if n < 0L { -n } else { n }).to_string()
    }
  }
  let out = StringBuilder()
  if !mixed && sign < 0 {
    out.write_string("-")
  }
  out.write_string("P")
  for
    (n, letter) in [
      (self.years, "Y"),
      (self.months, "M"),
      (self.weeks, "W"),
      (self.days, "D"),
    ] {
    if n != 0L {
      out.write_string(put(n))
      out.write_string(letter)
    }
  }
  let carried = self.nanos / 1_000_000_000L
  let seconds = self.seconds + carried
  let nanos = self.nanos - carried * 1_000_000_000L
  if self.hours != 0L || self.minutes != 0L || seconds != 0L || nanos != 0L {
    out.write_string("T")
    if self.hours != 0L {
      out.write_string(put(self.hours))
      out.write_string("H")
    }
    if self.minutes != 0L {
      out.write_string(put(self.minutes))
      out.write_string("M")
    }
    if seconds != 0L || nanos != 0L {
      out.write_string(put(seconds))
      if nanos != 0L {
        let rest = if nanos < 0L { -nanos } else { nanos }
        let mut digits = rest.to_string()
        while digits.length() < 9 {
          digits = "0" + digits
        }
        while digits.length() > 1 &&
              digits[digits.length() - 1].unsafe_to_char() == '0' {
          digits = digits[:digits.length() - 1].to_owned()
        }
        out.write_string(".")
        out.write_string(digits)
      }
      out.write_string("S")
    }
  }
  out.to_string()
}

///|
/// A period added to a date.
///
/// The months are added first and clamp to a day the month has under `Constrain`
/// (or raise `Refused::Range` under `Reject`), then the days,
/// and the clock part is carried as whole days — truncating, so twelve hours move
/// no date and thirty-six move it by one — because a date has no time of day to
/// keep the remainder in. A period whose fields do not all run the same way is
/// refused: a calendar cannot add one that goes forward and back at once, since
/// the answer would depend on the order the fields were taken in.
///
///     let date = @moondate.Date::new(2024, 1, 31)
///     assert_eq(date.add(@moondate.Period::parse("P1M")).to_string(), "2024-02-29")
///     assert_eq(date.add(@moondate.Period::parse("PT36H")).to_string(), "2024-02-01")
pub fn Date::add(
  self : Date,
  period : Period,
  overflow~ : Overflow = Constrain,
) -> Date raise Refused {
  checked(period)
  if period.has_mixed_sign() {
    raise Malformed("the fields of the period do not run the same way")
  }
  let (carried, _) = truncated(landing_of_clock(period))
  shifted(
    self,
    period.years * 12L + period.months,
    period.weeks * 7L + period.days + carried,
    overflow~,
  )
}

///|
/// A period taken away from a date.
///
/// The subtraction is the addition of every field negated, which is not the same
/// as taking away the number of days the period happens to be: a month back from
/// the thirty-first of March is the twenty-ninth of February, and thirty-one days
/// back is the twenty-ninth of February only in a leap year.
pub fn Date::subtract(
  self : Date,
  period : Period,
  overflow~ : Overflow = Constrain,
) -> Date raise Refused {
  self.add(period.neg(), overflow~)
}
