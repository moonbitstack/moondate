// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub using @moondate {
  type Overflow,
  type Period,
  type Rounding,
  type TimeUnit,
  round_increment,
  zero,
}

///|
/// Build a `Period` from individual calendar and clock fields.
pub fn new(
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
  @moondate.Period::new(
    years~,
    months~,
    weeks~,
    days~,
    hours~,
    minutes~,
    seconds~,
    millis~,
    micros~,
    nanos~,
  )
}

///|
/// Build a `Period` of `n` units.
pub fn of(unit : TimeUnit, n : Int64) -> Period {
  @moondate.Period::of(unit, n)
}

///|
/// Convert an exact physical `@moondate.Span` into a clock-only `Period`.
pub fn from_span(span : @moondate.Span) -> Period {
  let sign = if span.nanos < 0L { -1L } else { 1L }
  let mut rem = if span.nanos < 0L { -span.nanos } else { span.nanos }
  let hours = rem / 3_600_000_000_000L
  rem = rem % 3_600_000_000_000L
  let minutes = rem / 60_000_000_000L
  rem = rem % 60_000_000_000L
  let seconds = rem / 1_000_000_000L
  rem = rem % 1_000_000_000L
  {
    ..zero,
    hours: hours * sign,
    minutes: minutes * sign,
    seconds: seconds * sign,
    nanos: rem * sign,
  }
}

///|
/// Negate every field of `period`.
pub fn neg(period : Period) -> Period {
  period.neg()
}

///|
/// Take the absolute value of every field of `period`.
pub fn abs(period : Period) -> Period {
  let mag = fn(v : Int64) -> Int64 { if v < 0L { -v } else { v } }
  {
    years: mag(period.years),
    months: mag(period.months),
    weeks: mag(period.weeks),
    days: mag(period.days),
    hours: mag(period.hours),
    minutes: mag(period.minutes),
    seconds: mag(period.seconds),
    nanos: mag(period.nanos),
  }
}

///|
/// Scale every field of `period` by an integer factor `k`.
pub fn scale(period : Period, k : Int64) -> Period {
  {
    years: period.years * k,
    months: period.months * k,
    weeks: period.weeks * k,
    days: period.days * k,
    hours: period.hours * k,
    minutes: period.minutes * k,
    seconds: period.seconds * k,
    nanos: period.nanos * k,
  }
}
