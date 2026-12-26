// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A time on a twenty-four hour clock, to the nanosecond.
///
/// A second of 60 is allowed: RFC 3339 §5.6 permits it for a leap second, and a
/// timestamp that records one is a real timestamp that a reader should not throw
/// away.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct Time {
  hour : Int32
  minute : Int32
  second : Int32
  nano : Int32
}

///|
pub extend Time with Debug::{to_repr}

///|
pub extend Time with Eq::{not_equal, equal}

///|
pub extend Time with Compare::{compare, lt, le, ge, gt}

///|
pub extend Time with Hash::{hash, hash_combine}

///|
pub extend Time with ToJson::{to_json}

///|
pub extend Time with FromJson::{from_json}

///|
pub impl Show for Time with fn output(self, logger) {
  logger.write_string(text_of_time(self))
}

///|
pub extend Time with Show::{to_string, output}

///|
/// Midnight, and the last representable moment of a day.
pub let midnight : Time = { hour: 0, minute: 0, second: 0, nano: 0, }

///|
/// The last representable nanosecond of a day (`23:59:59.999999999`).
pub let end_of_day : Time = {
  hour: 23,
  minute: 59,
  second: 59,
  nano: 999_999_999,
}

///|
/// A time, checked against the clock.
pub fn Time::new(
  hour : Int32,
  minute : Int32,
  second~ : Int32 = 0,
  nano~ : Int32 = 0,
) -> Time raise Refused {
  if hour < 0 || hour > 23 {
    raise Range(field="hour", got=hour, low=0, high=23)
  }
  if minute < 0 || minute > 59 {
    raise Range(field="minute", got=minute, low=0, high=59)
  }
  // 60 is a leap second (RFC 3339 §5.6), which is a real reading of a real clock.
  if second < 0 || second > 60 {
    raise Range(field="second", got=second, low=0, high=60)
  }
  if nano < 0 || nano > 999_999_999 {
    raise Range(field="nano", got=nano, low=0, high=999_999_999)
  }
  { hour, minute, second, nano, }
}

///|
/// Nanoseconds since midnight.
pub fn Time::nanos(self : Time) -> Int64 {
  (
    (self.hour.to_int64() * 60L + self.minute.to_int64()) * 60L +
    self.second.to_int64()
  ) *
  1_000_000_000L +
  self.nano.to_int64()
}

///|
/// The same time with some parts replaced.
pub fn Time::replace(
  self : Time,
  hour? : Int32,
  minute? : Int32,
  second? : Int32,
  nano? : Int32,
) -> Time raise Refused {
  Time::new(
    match hour {
      Some(v) => v
      None => self.hour
    },
    match minute {
      Some(v) => v
      None => self.minute
    },
    second=match second {
      Some(v) => v
      None => self.second
    },
    nano=match nano {
      Some(v) => v
      None => self.nano
    },
  )
}

///|
/// A wall-clock time moved forward or backward by `span`, wrapping modulo 24 hours.
pub fn Time::plus(self : Time, span : Span) -> Time {
  let total = (self.nanos() + span.nanos) % day.nanos
  clock_of(if total < 0L { total + day.nanos } else { total })
}

///|
/// One wall-clock time less another, as a signed nanosecond span.
pub fn Time::diff(self : Time, other : Time) -> Span {
  { nanos: self.nanos() - other.nanos(), }
}
