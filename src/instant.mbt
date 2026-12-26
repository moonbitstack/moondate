// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A strong-typed physical point on the UTC timeline with nanosecond precision.
///
/// Stored as `(seconds, nanos)` relative to `1970-01-01T00:00:00Z` with
/// `0 <= nanos < 1_000_000_000` so instants span billions of years without the
/// 292-year limit of a single 64-bit nanosecond count.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct Instant {
  seconds : Int64
  nanos : Int32
}

///|
pub extend Instant with Debug::{to_repr}

///|
pub extend Instant with Eq::{not_equal, equal}

///|
pub extend Instant with Compare::{compare, lt, le, ge, gt}

///|
pub extend Instant with Hash::{hash, hash_combine}

///|
pub extend Instant with ToJson::{to_json}

///|
pub extend Instant with FromJson::{from_json}

///|
pub impl Show for Instant with fn output(self, logger) {
  logger.write_string(self.to_iso_string())
}

///|
pub extend Instant with Show::{to_string, output}

///|
/// The Unix epoch `1970-01-01T00:00:00Z`.
pub let unix_epoch : Instant = { seconds: 0L, nanos: 0, }

///|
/// Construct a normalized `Instant` from Unix seconds and subsecond nanoseconds.
///
/// Nanoseconds outside `0..1_000_000_000` carry cleanly into `seconds` using
/// floor division so `nanos` always stays in `[0, 999_999_999]`.
pub fn Instant::from_unix(seconds : Int64, nanos~ : Int32 = 0) -> Instant {
  let n = nanos.to_int64()
  let carry = floor_div(n, 1_000_000_000L)
  { seconds: seconds + carry, nanos: (n - carry * 1_000_000_000L).to_int(), }
}

///|
/// Construct an `Instant` from a single signed count of nanoseconds since the
/// Unix epoch.
pub fn Instant::from_unix_nanos(total : Int64) -> Instant {
  let sec = floor_div(total, 1_000_000_000L)
  { seconds: sec, nanos: (total - sec * 1_000_000_000L).to_int(), }
}

///|
/// Extract an `Instant` from a zoned `Moment`, or `None` for wall-clock shapes.
pub fn Instant::from_moment(moment : Moment) -> Instant? {
  match moment.instant() {
    Some((seconds, nanos)) => Some(Instant::from_unix(seconds, nanos~))
    None => None
  }
}

///|
/// Whole seconds since `1970-01-01T00:00:00Z` (floored).
pub fn Instant::epoch(self : Instant) -> Int64 {
  self.seconds
}

///|
/// Subsecond nanoseconds in `0..999_999_999`.
pub fn Instant::subsec_nanos(self : Instant) -> Int32 {
  self.nanos
}

///|
/// Single 64-bit nanosecond count since the Unix epoch, or `None` when outside
/// the representable `Int64` range (~1677–2262).
pub fn Instant::to_unix_nanos(self : Instant) -> Int64? {
  if self.seconds > 9_223_372_035L || self.seconds < -9_223_372_036L {
    return None
  }
  Some(self.seconds * 1_000_000_000L + self.nanos.to_int64())
}

///|
/// Project this instant onto a `Zoned` `Moment` in `zone` (UTC by default).
pub fn Instant::to_moment(self : Instant, zone~ : Zone = Utc) -> Moment {
  Moment::of_epoch(self.seconds, nano=self.nanos, zone~)
}

///|
/// Advance this instant by an exact physical `Span`.
pub fn Instant::plus(self : Instant, span : Span) -> Instant {
  let sec_delta = floor_div(span.nanos, 1_000_000_000L)
  let rem = span.nanos - sec_delta * 1_000_000_000L
  let total_nanos = self.nanos.to_int64() + rem
  let carry = floor_div(total_nanos, 1_000_000_000L)
  {
    seconds: self.seconds + sec_delta + carry,
    nanos: (total_nanos - carry * 1_000_000_000L).to_int(),
  }
}

///|
/// Move this instant backward by an exact physical `Span`.
pub fn Instant::minus(self : Instant, span : Span) -> Instant {
  self.plus(span.neg())
}

///|
/// Exact signed span from `self` to `other` (`other - self`), raising `Refused`
/// when the difference exceeds what a 64-bit nanosecond `Span` can hold.
pub fn Instant::until(self : Instant, other : Instant) -> Span raise Refused {
  let dsec = other.seconds - self.seconds
  let dnano = other.nanos.to_int64() - self.nanos.to_int64()
  let carry = floor_div(dnano, 1_000_000_000L)
  let secs = dsec + carry
  let rem = dnano - carry * 1_000_000_000L
  if secs > 9_223_372_035L || secs < -9_223_372_036L {
    raise Malformed("the instant difference exceeds a 64-bit nanosecond span")
  }
  { nanos: secs * 1_000_000_000L + rem, }
}

///|
/// Exact signed span from `other` to `self` (`self - other`).
pub fn Instant::since(self : Instant, other : Instant) -> Span raise Refused {
  other.until(self)
}

///|
/// Signed difference `(self - other)` as `(seconds, nanos)` with `0 <= nanos < 10^9`,
/// valid across the full 64-bit second range.
pub fn Instant::diff_parts(self : Instant, other : Instant) -> (Int64, Int32) {
  let dsec = self.seconds - other.seconds
  let dnano = self.nanos.to_int64() - other.nanos.to_int64()
  let carry = floor_div(dnano, 1_000_000_000L)
  (dsec + carry, (dnano - carry * 1_000_000_000L).to_int())
}

///|
/// Round this instant to the nearest multiple of `increment` of an exact
/// `TimeUnit` (`Hours` down to `Nanos`) using any of the nine `Rounding` modes.
pub fn Instant::round(
  self : Instant,
  smallest_unit~ : TimeUnit,
  increment~ : Int64 = 1L,
  rounding~ : Rounding = HalfExpand,
) -> Instant raise Refused {
  if !smallest_unit.is_exact() {
    raise Malformed(
      "an instant rounds only to exact units (hours down to nanoseconds)",
    )
  }
  if increment < 1L {
    raise Malformed("the increment is not a positive number")
  }
  let step = smallest_unit.nanos().unwrap() * increment
  if day_of_nanos % step != 0L {
    raise Malformed("the rounding step must divide a 24-hour day")
  }
  let day_idx = floor_div(self.seconds, 86_400L)
  let day_sec = self.seconds - day_idx * 86_400L
  let in_day = day_sec * 1_000_000_000L + self.nanos.to_int64()
  let rounded = round_landing({ days: day_idx, nanos: in_day, }, step, rounding)
  let sec = rounded.days * 86_400L + rounded.nanos / 1_000_000_000L
  let nano = (rounded.nanos % 1_000_000_000L).to_int()
  { seconds: sec, nanos: nano, }
}

///|
/// Format this instant as a UTC ISO 8601 string with trailing `Z` and minimal
/// fractional digits.
pub fn Instant::to_iso_string(self : Instant) -> String {
  self.to_moment(zone=Utc).isoformat()
}
