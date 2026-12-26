// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "iers leap second 2016-12-31T23:59:60Z tai-utc 37s jump and lossless roundtrip" {
  let leaps = @scale.LeapTable::builtin()
  // 2016-12-31T23:59:59Z -> Unix 1483228799, TAI-UTC = 36s
  let before = @moondate.Instant::from_unix(1483228799L, nanos=500_000_000)
  assert_eq(leaps.offset_at_utc(before.epoch()), 36)
  let tai_before = @scale.TaiInstant::from_instant(before, leaps~)
  assert_eq(tai_before.seconds, 1483228799L + 36L)
  assert_eq(tai_before.nanos, 500_000_000)
  // 2016-12-31T23:59:60Z -> exact positive leap second (TAI = 1483228836, +1s)
  let leap_moment = @moondate.Moment::Zoned(
    date=@moondate.Date::new(2016, 12, 31),
    time={ hour: 23, minute: 59, second: 60, nano: 123_456_789, },
    zone=@moondate.Utc,
  )
  let tai_leap = @scale.TaiInstant::from_moment(leap_moment, leaps~)
  assert_eq(tai_leap.seconds, 1483228799L + 37L)
  assert_eq(tai_leap.nanos, 123_456_789)
  assert_true(
    leaps.is_leap_second(@moondate.Date::new(2016, 12, 31), {
      hour: 23,
      minute: 59,
      second: 60,
      nano: 123_456_789,
    }),
  )
  // Round-trip preserving `:60` leap second verbatim with 0 ns error!
  let moment_back = tai_leap.to_moment(leaps~)
  assert_eq(moment_back, leap_moment)
  // 2017-01-01T00:00:00Z -> Unix 1483228800, TAI-UTC = 37s
  let after = @moondate.Instant::from_unix(1483228800L, nanos=42)
  assert_eq(leaps.offset_at_utc(after.epoch()), 37)
  let tai_after = @scale.TaiInstant::from_instant(after, leaps~)
  assert_eq(tai_after.seconds, 1483228837L)
  assert_eq(tai_after.nanos, 42)
  assert_eq(tai_after.to_instant(leaps~), after)
}

///|
test "tai gps terrestrial time exact lossless offsets" {
  // GPS epoch = 1980-01-06T00:00:00 UTC (Unix 315964800), where TAI - UTC = 19s
  let gps_epoch_utc = @moondate.Instant::from_unix(315964800L)
  let gps0 = @scale.GpsTime::from_instant(gps_epoch_utc)
  assert_eq(gps0.seconds, 0L)
  assert_eq(gps0.nanos, 0)
  assert_eq(gps0.week_and_tow(), (0, 0, 0))
  // TAI - GPS is constant 19 seconds at every epoch
  let inst = @moondate.Instant::from_unix(1700000000L, nanos=987_654_321)
  let tai = @scale.TaiInstant::from_instant(inst)
  let gps = @scale.GpsTime::from_tai(tai)
  assert_eq(tai.seconds - (gps.seconds + 315964800L), 19L)
  assert_eq(gps.to_tai(), tai)
  // TT - TAI is constant 32.184 seconds (32s + 184_000_000 ns)
  let tt = @scale.TerrestrialTime::from_tai(tai)
  assert_eq(tt.to_tai(), tai)
  assert_eq(tt.seconds - tai.seconds, 33L)
  assert_eq(tt.nanos, 171_654_321)
  assert_eq(tt.to_instant(), inst)
  assert_eq(@scale.TerrestrialTime::from_gps(gps), tt)
  assert_eq(tt.to_gps(), gps)
}

///|
test "julian date and modified julian date j2000 and lossless roundtrip" {
  // J2000.0 = 2000-01-01T12:00:00Z -> Unix 946728000 -> JD = 2451545.0, MJD = 51544.5
  let j2000 = @moondate.Instant::from_unix(946728000L)
  let jd = @scale.JulianDate::from_instant(j2000)
  assert_eq(jd.day, 2451545L)
  assert_eq(jd.nanos, 0L)
  assert_eq(jd.to_double(), 2451545.0)
  assert_eq(jd.to_instant(), j2000)
  let mjd = @scale.ModifiedJulianDate::from_instant(j2000)
  assert_eq(mjd.day, 51544L)
  assert_eq(mjd.nanos, 43_200_000_000_000L)
  assert_eq(mjd.to_double(), 51544.5)
  assert_eq(mjd.to_instant(), j2000)
  // Unix epoch 1970-01-01T00:00:00Z -> MJD = 40587.0, JD = 2440587.5
  let unix0 = @moondate.Instant::from_unix(0L)
  let mjd0 = @scale.ModifiedJulianDate::from_instant(unix0)
  assert_eq(mjd0.to_double(), 40587.0)
  assert_eq(mjd0.to_jd().to_double(), 2440587.5)
  assert_eq(jd.to_mjd(), mjd)
  // 0 ns round-trip at arbitrary subsecond Instant
  let sample = @moondate.Instant::from_unix(1798293617L, nanos=765_432_109)
  assert_eq(@scale.JulianDate::from_instant(sample).to_instant(), sample)
  assert_eq(
    @scale.ModifiedJulianDate::from_instant(sample).to_instant(),
    sample,
  )
}

///|
test "custom injectable leap table" {
  let custom = @scale.LeapTable::from_entries([
    { utc_epoch: 1483228800L, tai_minus_utc: 37, },
    { utc_epoch: 1893456000L, tai_minus_utc: 38, },
  ])
  assert_eq(custom.offset_at_utc(1893455999L), 37)
  assert_eq(custom.offset_at_utc(1893456000L), 38)
}
