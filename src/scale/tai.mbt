// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Constant offset `TAI - GPS = 19` seconds (GPS never inserts leap seconds).
pub let gps_tai_offset_seconds : Int64 = 19L

///|
/// Unix timestamp of the GPS epoch `1980-01-06T00:00:00 UTC`.
pub let gps_epoch_unix : Int64 = 315_964_800L

///|
/// TAI seconds at the GPS epoch `1980-01-06T00:00:19 TAI`.
pub let gps_epoch_tai : Int64 = gps_epoch_unix + gps_tai_offset_seconds

///|
/// Whole-second part of the exact IAU offset `TT - TAI = 32.184` seconds.
pub let tt_tai_offset_seconds : Int64 = 32L

///|
/// Subsecond nanosecond part of the exact IAU offset `TT - TAI = 32.184` seconds.
pub let tt_tai_offset_nanos : Int32 = 184_000_000

///|
fn floor_div64(n : Int64, d : Int64) -> Int64 {
  let q = n / d
  if n % d < 0L {
    q - 1L
  } else {
    q
  }
}

///|
fn normalize_sn(seconds : Int64, nanos : Int64) -> (Int64, Int32) {
  let carry = floor_div64(nanos, 1_000_000_000L)
  (seconds + carry, (nanos - carry * 1_000_000_000L).to_int())
}

///|
/// International Atomic Time (TAI), monotonic and free of leap seconds, stored
/// as `(seconds, nanos)` since `1970-01-01T00:00:00 TAI`.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct TaiInstant {
  seconds : Int64
  nanos : Int32
}

///|
pub extend TaiInstant with Debug::{to_repr}

///|
pub extend TaiInstant with Eq::{not_equal, equal}

///|
pub extend TaiInstant with Compare::{compare, lt, le, ge, gt}

///|
pub extend TaiInstant with Hash::{hash, hash_combine}

///|
pub extend TaiInstant with ToJson::{to_json}

///|
pub extend TaiInstant with FromJson::{from_json}

///|
pub impl Show for TaiInstant with fn output(self, logger) {
  logger.write_string("TAI(\{self.seconds}s+\{self.nanos}ns)")
}

///|
pub extend TaiInstant with Show::{to_string, output}

///|
/// Construct a normalized `TaiInstant`.
pub fn TaiInstant::new(seconds : Int64, nanos~ : Int32 = 0) -> TaiInstant {
  let (s, n) = normalize_sn(seconds, nanos.to_int64())
  { seconds: s, nanos: n, }
}

///|
/// Convert a UTC `@moondate.Instant` to `TaiInstant` using `leaps`.
pub fn TaiInstant::from_instant(
  instant : @moondate.Instant,
  leaps~ : LeapTable = builtin_leaps,
) -> TaiInstant {
  let off = leaps.offset_at_utc(instant.epoch()).to_int64()
  { seconds: instant.epoch() + off, nanos: instant.subsec_nanos(), }
}

///|
/// Convert a `TaiInstant` back to a UTC `@moondate.Instant` using `leaps`.
///
/// For a TAI instant falling inside a positive leap second (`23:59:60`), the
/// returned UTC `Instant` is anchored to the preceding `23:59:59` second while
/// [`TaiInstant::to_moment`] preserves `second = 60` verbatim.
pub fn TaiInstant::to_instant(
  self : TaiInstant,
  leaps~ : LeapTable = builtin_leaps,
) -> @moondate.Instant {
  let (off, _) = leaps.offset_at_tai(self.seconds)
  @moondate.Instant::from_unix(self.seconds - off.to_int64(), nanos=self.nanos)
}

///|
/// Convert a zoned UTC `@moondate.Moment` — including explicit `:60` positive
/// leap seconds such as `2016-12-31T23:59:60Z` — into an exact `TaiInstant`.
pub fn TaiInstant::from_moment(
  moment : @moondate.Moment,
  leaps~ : LeapTable = builtin_leaps,
) -> TaiInstant raise @moondate.Refused {
  match moment {
    Zoned(date~, time~, zone~) =>
      if time.second == 60 {
        // Shift to UTC wall time of the preceding :59 second, then add +1 TAI second.
        let base_t = @moondate.Time::new(
          time.hour,
          time.minute,
          second=59,
          nano=time.nano,
        )
        let base_m = @moondate.Moment::Zoned(date~, time=base_t, zone~)
        let (sec, nano) = base_m.instant().unwrap()
        let off = leaps.offset_at_utc(sec).to_int64()
        TaiInstant::new(sec + off + 1L, nanos=nano)
      } else {
        let (sec, nano) = moment.instant().unwrap()
        TaiInstant::from_instant(
          @moondate.Instant::from_unix(sec, nanos=nano),
          leaps~,
        )
      }
    _ => raise @moondate.Malformed("a TAI conversion requires a Zoned moment")
  }
}

///|
/// Convert this `TaiInstant` into a UTC `@moondate.Moment`, emitting
/// `23:59:60` verbatim when the instant lies inside a positive leap second.
pub fn TaiInstant::to_moment(
  self : TaiInstant,
  leaps~ : LeapTable = builtin_leaps,
) -> @moondate.Moment {
  let (off, is_leap) = leaps.offset_at_tai(self.seconds)
  if is_leap {
    let prev_utc = self.seconds - off.to_int64()
    let prev_m = @moondate.Moment::of_epoch(
      prev_utc,
      nano=self.nanos,
      zone=@moondate.Utc,
    )
    match prev_m {
      Zoned(date~, time~, zone~) =>
        @moondate.Moment::Zoned(date~, time={ ..time, second: 60, }, zone~)
      other => other
    }
  } else {
    @moondate.Moment::of_epoch(
      self.seconds - off.to_int64(),
      nano=self.nanos,
      zone=@moondate.Utc,
    )
  }
}

///|
/// Advance this `TaiInstant` by `span`.
pub fn TaiInstant::plus(self : TaiInstant, span : @moondate.Span) -> TaiInstant {
  let sec = floor_div64(span.nanos, 1_000_000_000L)
  let rem = span.nanos - sec * 1_000_000_000L
  let (s, n) = normalize_sn(self.seconds + sec, self.nanos.to_int64() + rem)
  { seconds: s, nanos: n, }
}

///|
/// Exact signed difference `self - other` as a `@moondate.Span`.
pub fn TaiInstant::diff(
  self : TaiInstant,
  other : TaiInstant,
) -> @moondate.Span raise @moondate.Refused {
  let (s, n) = normalize_sn(
    self.seconds - other.seconds,
    self.nanos.to_int64() - other.nanos.to_int64(),
  )
  if s > 9_223_372_035L || s < -9_223_372_036L {
    raise @moondate.Malformed("TAI difference exceeds 64-bit nanosecond span")
  }
  { nanos: s * 1_000_000_000L + n.to_int64(), }
}

///|
/// GPS System Time, continuous since `1980-01-06T00:00:00 UTC` (`TAI - GPS = 19s`).
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct GpsTime {
  seconds : Int64
  nanos : Int32
}

///|
pub extend GpsTime with Debug::{to_repr}

///|
pub extend GpsTime with Eq::{not_equal, equal}

///|
pub extend GpsTime with Compare::{compare, lt, le, ge, gt}

///|
pub extend GpsTime with Hash::{hash, hash_combine}

///|
pub extend GpsTime with ToJson::{to_json}

///|
pub extend GpsTime with FromJson::{from_json}

///|
pub impl Show for GpsTime with fn output(self, logger) {
  logger.write_string("GPS(\{self.seconds}s+\{self.nanos}ns)")
}

///|
pub extend GpsTime with Show::{to_string, output}

///|
/// Construct a normalized `GpsTime` from seconds and nanoseconds since the GPS epoch.
pub fn GpsTime::new(seconds : Int64, nanos~ : Int32 = 0) -> GpsTime {
  let (s, n) = normalize_sn(seconds, nanos.to_int64())
  { seconds: s, nanos: n, }
}

///|
/// Construct a `GpsTime` from GPS week number and time-of-week seconds (`0..604799`).
pub fn GpsTime::from_week_tow(
  week : Int32,
  tow_seconds : Int32,
  nanos~ : Int32 = 0,
) -> GpsTime {
  GpsTime::new(week.to_int64() * 604_800L + tow_seconds.to_int64(), nanos~)
}

///|
/// Decompose into `(gps_week, tow_seconds, subsec_nanos)`.
pub fn GpsTime::week_and_tow(self : GpsTime) -> (Int32, Int32, Int32) {
  let week = floor_div64(self.seconds, 604_800L)
  let tow = self.seconds - week * 604_800L
  (week.to_int(), tow.to_int(), self.nanos)
}

///|
/// Convert a `TaiInstant` into `GpsTime` (`TAI - GPS = 19s`).
pub fn GpsTime::from_tai(tai : TaiInstant) -> GpsTime {
  { seconds: tai.seconds - gps_epoch_tai, nanos: tai.nanos, }
}

///|
/// Convert `GpsTime` losslessly into `TaiInstant`.
pub fn GpsTime::to_tai(self : GpsTime) -> TaiInstant {
  { seconds: self.seconds + gps_epoch_tai, nanos: self.nanos, }
}

///|
/// Convert a UTC `@moondate.Instant` into `GpsTime`.
pub fn GpsTime::from_instant(
  instant : @moondate.Instant,
  leaps~ : LeapTable = builtin_leaps,
) -> GpsTime {
  GpsTime::from_tai(TaiInstant::from_instant(instant, leaps~))
}

///|
/// Convert `GpsTime` into a UTC `@moondate.Instant`.
pub fn GpsTime::to_instant(
  self : GpsTime,
  leaps~ : LeapTable = builtin_leaps,
) -> @moondate.Instant {
  self.to_tai().to_instant(leaps~)
}

///|
/// Terrestrial Time (TT), defined by the IAU as exactly `TAI + 32.184` seconds.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct TerrestrialTime {
  seconds : Int64
  nanos : Int32
}

///|
pub extend TerrestrialTime with Debug::{to_repr}

///|
pub extend TerrestrialTime with Eq::{not_equal, equal}

///|
pub extend TerrestrialTime with Compare::{compare, lt, le, ge, gt}

///|
pub extend TerrestrialTime with Hash::{hash, hash_combine}

///|
pub extend TerrestrialTime with ToJson::{to_json}

///|
pub extend TerrestrialTime with FromJson::{from_json}

///|
pub impl Show for TerrestrialTime with fn output(self, logger) {
  logger.write_string("TT(\{self.seconds}s+\{self.nanos}ns)")
}

///|
pub extend TerrestrialTime with Show::{to_string, output}

///|
/// Convert a `TaiInstant` losslessly to `TerrestrialTime` (`TT = TAI + 32.184s`).
pub fn TerrestrialTime::from_tai(tai : TaiInstant) -> TerrestrialTime {
  let (s, n) = normalize_sn(
    tai.seconds + tt_tai_offset_seconds,
    tai.nanos.to_int64() + tt_tai_offset_nanos.to_int64(),
  )
  { seconds: s, nanos: n, }
}

///|
/// Convert `TerrestrialTime` losslessly back to `TaiInstant` (`0 ns` round-trip error).
pub fn TerrestrialTime::to_tai(self : TerrestrialTime) -> TaiInstant {
  let (s, n) = normalize_sn(
    self.seconds - tt_tai_offset_seconds,
    self.nanos.to_int64() - tt_tai_offset_nanos.to_int64(),
  )
  { seconds: s, nanos: n, }
}

///|
/// Convert a UTC `@moondate.Instant` to `TerrestrialTime`.
pub fn TerrestrialTime::from_instant(
  instant : @moondate.Instant,
  leaps~ : LeapTable = builtin_leaps,
) -> TerrestrialTime {
  TerrestrialTime::from_tai(TaiInstant::from_instant(instant, leaps~))
}

///|
/// Convert `TerrestrialTime` back to a UTC `@moondate.Instant`.
pub fn TerrestrialTime::to_instant(
  self : TerrestrialTime,
  leaps~ : LeapTable = builtin_leaps,
) -> @moondate.Instant {
  self.to_tai().to_instant(leaps~)
}

///|
/// Convert `GpsTime` losslessly to `TerrestrialTime`.
pub fn TerrestrialTime::from_gps(gps : GpsTime) -> TerrestrialTime {
  TerrestrialTime::from_tai(gps.to_tai())
}

///|
/// Convert `TerrestrialTime` losslessly to `GpsTime`.
pub fn TerrestrialTime::to_gps(self : TerrestrialTime) -> GpsTime {
  GpsTime::from_tai(self.to_tai())
}
