// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
let day_nanos : Int64 = 86_400_000_000_000L

///|
let half_day_nanos : Int64 = 43_200_000_000_000L

///|
/// Julian Day Number at `1970-01-01T12:00:00` (`JD = 2440588.0`).
pub let unix_epoch_jdn : Int64 = 2_440_588L

///|
/// Modified Julian Day at `1970-01-01T00:00:00` (`MJD = 40587.0`).
pub let unix_epoch_mjd : Int64 = 40_587L

///|
/// Lossless two-part Julian Date `(day, nanos)` with `0 <= nanos < 86_400_000_000_000`.
///
/// Storing the integer Julian Day separately from nanoseconds since noon avoids
/// IEEE-754 mantissa loss (~20 microseconds at J2000) while preserving `0 ns`
/// round-trip fidelity with `Instant`, `TaiInstant`, and `TerrestrialTime`.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct JulianDate {
  day : Int64
  nanos : Int64
}

///|
pub extend JulianDate with Debug::{to_repr}

///|
pub extend JulianDate with Eq::{not_equal, equal}

///|
pub extend JulianDate with Compare::{compare, lt, le, ge, gt}

///|
pub extend JulianDate with Hash::{hash, hash_combine}

///|
pub extend JulianDate with ToJson::{to_json}

///|
pub extend JulianDate with FromJson::{from_json}

///|
pub impl Show for JulianDate with fn output(self, logger) {
  logger.write_string("JD(\{self.day},\{self.nanos}ns)")
}

///|
pub extend JulianDate with Show::{to_string, output}

///|
/// Construct a normalized `JulianDate` with `0 <= nanos < 86_400_000_000_000`.
pub fn JulianDate::new(day : Int64, nanos~ : Int64 = 0L) -> JulianDate {
  let carry = floor_div64(nanos, day_nanos)
  { day: day + carry, nanos: nanos - carry * day_nanos, }
}

///|
/// Convert a UTC `@moondate.Instant` to a lossless `JulianDate`.
pub fn JulianDate::from_instant(instant : @moondate.Instant) -> JulianDate {
  let shifted_secs = instant.epoch() + 43_200L
  let days = floor_div64(shifted_secs, 86_400L)
  let rem_secs = shifted_secs - days * 86_400L
  {
    day: unix_epoch_jdn - 1L + days,
    nanos: rem_secs * 1_000_000_000L + instant.subsec_nanos().to_int64(),
  }
}

///|
/// Convert this `JulianDate` losslessly back to `@moondate.Instant`.
pub fn JulianDate::to_instant(self : JulianDate) -> @moondate.Instant {
  let days = self.day - (unix_epoch_jdn - 1L)
  let sec_in_day = self.nanos / 1_000_000_000L
  let sub = (self.nanos % 1_000_000_000L).to_int()
  @moondate.Instant::from_unix(days * 86_400L + sec_in_day - 43_200L, nanos=sub)
}

///|
/// Convert a `TaiInstant` to a lossless TAI `JulianDate`.
pub fn JulianDate::from_tai(tai : TaiInstant) -> JulianDate {
  JulianDate::from_instant(
    @moondate.Instant::from_unix(tai.seconds, nanos=tai.nanos),
  )
}

///|
/// Convert a TAI `JulianDate` losslessly back to `TaiInstant`.
pub fn JulianDate::to_tai(self : JulianDate) -> TaiInstant {
  let inst = self.to_instant()
  { seconds: inst.epoch(), nanos: inst.subsec_nanos(), }
}

///|
/// Convert a `TerrestrialTime` to a lossless TT `JulianDate` (J2000.0 = `2451545.0`).
pub fn JulianDate::from_tt(tt : TerrestrialTime) -> JulianDate {
  JulianDate::from_instant(
    @moondate.Instant::from_unix(tt.seconds, nanos=tt.nanos),
  )
}

///|
/// Convert a TT `JulianDate` losslessly back to `TerrestrialTime`.
pub fn JulianDate::to_tt(self : JulianDate) -> TerrestrialTime {
  let inst = self.to_instant()
  { seconds: inst.epoch(), nanos: inst.subsec_nanos(), }
}

///|
/// Convert to an approximate single `Double` Julian Date.
pub fn JulianDate::to_double(self : JulianDate) -> Double {
  self.day.to_double() + self.nanos.to_double() / day_nanos.to_double()
}

///|
/// Return the SOFA-style two-part `(jd1, jd2)` floating-point pair preserving
/// sub-nanosecond precision.
pub fn JulianDate::to_pair(self : JulianDate) -> (Double, Double) {
  (self.day.to_double(), self.nanos.to_double() / day_nanos.to_double())
}

///|
/// Convert to `ModifiedJulianDate` (`MJD = JD - 2400000.5`, exact `0 ns` error).
pub fn JulianDate::to_mjd(self : JulianDate) -> ModifiedJulianDate {
  ModifiedJulianDate::new(
    self.day - 2_400_000L,
    nanos=self.nanos - half_day_nanos,
  )
}

///|
/// Lossless two-part Modified Julian Date (`MJD = JD - 2400000.5`), where
/// `1858-11-17T00:00:00` is `MJD 0.0` and `1970-01-01T00:00:00` is `MJD 40587.0`.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct ModifiedJulianDate {
  day : Int64
  nanos : Int64
}

///|
pub extend ModifiedJulianDate with Debug::{to_repr}

///|
pub extend ModifiedJulianDate with Eq::{not_equal, equal}

///|
pub extend ModifiedJulianDate with Compare::{compare, lt, le, ge, gt}

///|
pub extend ModifiedJulianDate with Hash::{hash, hash_combine}

///|
pub extend ModifiedJulianDate with ToJson::{to_json}

///|
pub extend ModifiedJulianDate with FromJson::{from_json}

///|
pub impl Show for ModifiedJulianDate with fn output(self, logger) {
  logger.write_string("MJD(\{self.day},\{self.nanos}ns)")
}

///|
pub extend ModifiedJulianDate with Show::{to_string, output}

///|
/// Construct a normalized `ModifiedJulianDate` with `0 <= nanos < 86_400_000_000_000`.
pub fn ModifiedJulianDate::new(
  day : Int64,
  nanos~ : Int64 = 0L,
) -> ModifiedJulianDate {
  let carry = floor_div64(nanos, day_nanos)
  { day: day + carry, nanos: nanos - carry * day_nanos, }
}

///|
/// Convert a UTC `@moondate.Instant` to a lossless `ModifiedJulianDate`.
pub fn ModifiedJulianDate::from_instant(
  instant : @moondate.Instant,
) -> ModifiedJulianDate {
  let days = floor_div64(instant.epoch(), 86_400L)
  let rem_secs = instant.epoch() - days * 86_400L
  {
    day: unix_epoch_mjd + days,
    nanos: rem_secs * 1_000_000_000L + instant.subsec_nanos().to_int64(),
  }
}

///|
/// Convert this `ModifiedJulianDate` losslessly back to `@moondate.Instant`.
pub fn ModifiedJulianDate::to_instant(
  self : ModifiedJulianDate,
) -> @moondate.Instant {
  let days = self.day - unix_epoch_mjd
  let sec_in_day = self.nanos / 1_000_000_000L
  let sub = (self.nanos % 1_000_000_000L).to_int()
  @moondate.Instant::from_unix(days * 86_400L + sec_in_day, nanos=sub)
}

///|
/// Convert to `JulianDate` (`JD = MJD + 2400000.5`, exact `0 ns` error).
pub fn ModifiedJulianDate::to_jd(self : ModifiedJulianDate) -> JulianDate {
  JulianDate::new(self.day + 2_400_000L, nanos=self.nanos + half_day_nanos)
}

///|
/// Convert to an approximate single `Double` Modified Julian Date.
pub fn ModifiedJulianDate::to_double(self : ModifiedJulianDate) -> Double {
  self.day.to_double() + self.nanos.to_double() / day_nanos.to_double()
}
