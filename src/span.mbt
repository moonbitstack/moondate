// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A length of time, to the nanosecond, with no calendar attached.
///
/// A span is not a number of months: a month is not a fixed length, so adding one
/// is a calendar operation (`Date::plus_months`) rather than arithmetic.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct Span {
  nanos : Int64
}

///|
pub extend Span with Debug::{to_repr}

///|
pub extend Span with Eq::{not_equal, equal}

///|
pub extend Span with Compare::{compare, lt, le, ge, gt}

///|
pub extend Span with Hash::{hash, hash_combine}

///|
pub extend Span with ToJson::{to_json}

///|
pub extend Span with FromJson::{from_json}

///|
pub impl Add for Span with fn add(self, other) {
  { nanos: self.nanos + other.nanos, }
}

///|
pub impl Sub for Span with fn sub(self, other) {
  { nanos: self.nanos - other.nanos, }
}

///|
pub impl Neg for Span with fn neg(self) {
  { nanos: -self.nanos, }
}

///|
/// Nanoseconds in a second, a minute, an hour and a day.
pub let nanosecond : Span = { nanos: 1L, }

///|
/// One second (`1_000_000_000` ns).
pub let second : Span = { nanos: 1_000_000_000L, }

///|
/// One minute (`60` seconds).
pub let minute : Span = { nanos: 60L * 1_000_000_000L, }

///|
/// One hour (`3600` seconds).
pub let hour : Span = { nanos: 3600L * 1_000_000_000L, }

///|
/// One uniform 24-hour day (`86400` seconds).
pub let day : Span = { nanos: 86400L * 1_000_000_000L, }

///|
/// The smallest difference two moments can have.
///
/// A nanosecond rather than a microsecond: the clock here is finer, which is
/// what a protocol timestamp and a benchmark both want.
pub let resolution : Span = nanosecond

///|
/// A span made of the usual parts: days, hours, minutes, seconds and fractions.
pub fn Span::new(
  days~ : Int64 = 0,
  hours~ : Int64 = 0,
  minutes~ : Int64 = 0,
  seconds~ : Int64 = 0,
  millis~ : Int64 = 0,
  micros~ : Int64 = 0,
  nanos~ : Int64 = 0,
) -> Span {
  {
    nanos: days * day.nanos +
    hours * hour.nanos +
    minutes * minute.nanos +
    seconds * second.nanos +
    millis * 1_000_000L +
    micros * 1_000L +
    nanos,
  }
}

///|
/// A span of `n` of these.
pub fn Span::of(unit : Span, n : Int64) -> Span {
  { nanos: unit.nanos * n, }
}

///|
/// Two spans added.
pub fn Span::add(self : Span, other : Span) -> Span {
  { nanos: self.nanos + other.nanos, }
}

///|
/// One span less another.
pub fn Span::sub(self : Span, other : Span) -> Span {
  { nanos: self.nanos - other.nanos, }
}

///|
/// The span negated.
pub fn Span::neg(self : Span) -> Span {
  { nanos: -self.nanos, }
}

///|
/// The span with its sign dropped.
pub fn Span::abs(self : Span) -> Span {
  { nanos: if self.nanos < 0L { -self.nanos } else { self.nanos }, }
}

///|
/// The span as whole seconds, rounded towards zero.
pub fn Span::seconds(self : Span) -> Int64 {
  self.nanos / 1_000_000_000L
}

///|
/// The span as seconds, fraction included.
pub fn Span::total_seconds(self : Span) -> Double {
  self.nanos.to_double() / 1.0e9
}

///|
/// The whole days in a span, and the seconds and nanoseconds left over — the three
/// fields a duration is usually stored in.
pub fn Span::parts(self : Span) -> (Int32, Int32, Int32) {
  let mut days = self.nanos / day.nanos
  let mut rest = self.nanos % day.nanos
  if rest < 0L {
    rest = rest + day.nanos
    days = days - 1L
  }
  (
    days.to_int(),
    (rest / 1_000_000_000L).to_int(),
    (rest % 1_000_000_000L).to_int(),
  )
}

///|
/// A unit of time, from a year down to a nanosecond.
///
/// The first four have no fixed length — a month is not a number of days and a
/// day is not a number of hours wherever the clocks change — so they are the
/// units a [`Period`] is counted in rather than a [`Span`]. The rest are exact,
/// and are what a span's nanoseconds are read back as.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum TimeUnit {
  Years
  Months
  Weeks
  Days
  Hours
  Minutes
  Seconds
  Millis
  Micros
  Nanos
}

///|
pub extend TimeUnit with Debug::{to_repr}

///|
pub extend TimeUnit with Eq::{not_equal, equal}

///|
pub extend TimeUnit with Compare::{compare, lt, le, ge, gt}

///|
pub extend TimeUnit with Hash::{hash, hash_combine}

///|
pub extend TimeUnit with ToJson::{to_json}

///|
pub extend TimeUnit with FromJson::{from_json}

///|
/// How many nanoseconds the exact units hold. `None` for the four that have no
/// fixed length.
pub fn TimeUnit::nanos(self : TimeUnit) -> Int64? {
  match self {
    Hours => Some(3_600_000_000_000L)
    Minutes => Some(60_000_000_000L)
    Seconds => Some(1_000_000_000L)
    Millis => Some(1_000_000L)
    Micros => Some(1_000L)
    Nanos => Some(1L)
    _ => None
  }
}

///|
/// Whether the unit has a fixed length: everything below a day.
pub fn TimeUnit::is_exact(self : TimeUnit) -> Bool {
  match self {
    Years | Months | Weeks | Days => false
    _ => true
  }
}

///|
/// How long a unit is next to the others: a bigger number is a longer unit.
pub fn TimeUnit::order(self : TimeUnit) -> Int32 {
  match self {
    Nanos => 0
    Micros => 1
    Millis => 2
    Seconds => 3
    Minutes => 4
    Hours => 5
    Days => 6
    Weeks => 7
    Months => 8
    Years => 9
  }
}

///|
/// How calendar arithmetic handles days beyond the end of the target month.
///
/// `Constrain` (the default) clamps `2024-01-31 + P1M` to `2024-02-29`.
/// `Reject` raises `Refused::Range` whenever the day does not exist in the
/// resulting month.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Overflow {
  Constrain
  Reject
}

///|
pub extend Overflow with Debug::{to_repr}

///|
pub extend Overflow with Eq::{not_equal, equal}

///|
pub extend Overflow with Compare::{compare, lt, le, ge, gt}

///|
pub extend Overflow with Hash::{hash, hash_combine}

///|
pub extend Overflow with ToJson::{to_json}

///|
pub extend Overflow with FromJson::{from_json}

///|
pub impl Show for Overflow with fn output(self, logger) {
  match self {
    Constrain => logger.write_string("Constrain")
    Reject => logger.write_string("Reject")
  }
}

///|
pub extend Overflow with Show::{to_string, output}

///|
/// Which way a value that falls between two others is moved.
///
/// `Trunc` is towards zero, `Expand` away from it, which is what a negative
/// value needs to be rounded "up" the way `Ceil` rounds a positive one. The
/// `Half` forms differ only in what they do with an exact half, and `HalfEven`
/// is the banker's rounding that keeps a long sum from drifting.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Rounding {
  Ceil
  Floor
  Expand
  Trunc
  HalfCeil
  HalfFloor
  HalfExpand
  HalfTrunc
  HalfEven
}

///|
pub extend Rounding with Debug::{to_repr}

///|
pub extend Rounding with Eq::{not_equal, equal}

///|
pub extend Rounding with Compare::{compare, lt, le, ge, gt}

///|
pub extend Rounding with Hash::{hash, hash_combine}

///|
pub extend Rounding with ToJson::{to_json}

///|
pub extend Rounding with FromJson::{from_json}

///|
/// `value` moved to the nearest multiple of `increment`.
///
/// The remainder is taken towards zero, so the sign is the value's own and the
/// direction words mean what they say for either sign: `Ceil` is towards
/// positive infinity, `Expand` away from zero.
pub fn round_increment(
  value : Int64,
  increment : Int64,
  rounding : Rounding,
) -> Int64 {
  if increment <= 1L {
    return value
  }
  let rest = value % increment
  if rest == 0L {
    return value
  }
  let down = value - rest
  let up = if value > 0L { down + increment } else { down - increment }
  let twice = (if rest < 0L { -rest } else { rest }) * 2L
  match rounding {
    Ceil => if value > 0L { up } else { down }
    Floor => if value > 0L { down } else { up }
    Expand => up
    Trunc => down
    HalfCeil =>
      if twice > increment || (twice == increment && value > 0L) {
        up
      } else {
        down
      }
    HalfFloor =>
      if twice > increment || (twice == increment && value < 0L) {
        up
      } else {
        down
      }
    HalfExpand => if twice >= increment { up } else { down }
    HalfTrunc => if twice > increment { up } else { down }
    HalfEven =>
      if twice > increment {
        up
      } else if twice < increment {
        down
      } else if down / increment % 2L == 0L {
        down
      } else {
        up
      }
  }
}
