// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "japanese regnal era exact day transitions and roundtrip" {
  let cases : Array[(Int32, Int32, Int32, String, Int32)] = [
    (1868, 10, 22, "ce", 1868),
    (1868, 10, 23, "meiji", 1),
    (1912, 7, 29, "meiji", 45),
    (1912, 7, 30, "taisho", 1),
    (1926, 12, 24, "taisho", 15),
    (1926, 12, 25, "showa", 1),
    (1989, 1, 7, "showa", 64),
    (1989, 1, 8, "heisei", 1),
    (2019, 4, 30, "heisei", 31),
    (2019, 5, 1, "reiwa", 1),
    (2026, 12, 26, "reiwa", 8),
  ]
  for c in cases {
    let (y, m, d, era, ey) = c
    let iso = @moondate.Date::new(y, m, d)
    let cal = @cal.from_iso(iso, Japanese)
    assert_eq(cal.era, era)
    assert_eq(cal.era_year, ey)
    assert_eq(cal.to_iso(), iso)
  }
}

///|
test "buddhist, roc, gregory and iso8601 conversions roundtrip" {
  let d2026 = @moondate.Date::new(2026, 12, 26)
  let bud = @cal.from_iso(d2026, Buddhist)
  assert_eq(bud.era, "be")
  assert_eq(bud.era_year, 2569)
  assert_eq(bud.to_iso(), d2026)

  let roc = @cal.from_iso(d2026, Roc)
  assert_eq(roc.era, "roc")
  assert_eq(roc.era_year, 115)
  assert_eq(roc.to_iso(), d2026)

  let before_roc = @cal.from_iso(@moondate.Date::new(1911, 10, 10), Roc)
  assert_eq(before_roc.era, "broc")
  assert_eq(before_roc.era_year, 1)
  assert_eq(before_roc.to_iso(), @moondate.Date::new(1911, 10, 10))

  let bce1 = @cal.from_iso(@moondate.Date::new(0, 3, 15), Gregory)
  assert_eq(bce1.era, "bce")
  assert_eq(bce1.era_year, 1)
  assert_eq(bce1.to_iso(), @moondate.Date::new(0, 3, 15))

  let bce2 = @cal.from_iso(@moondate.Date::new(-1, 6, 1), Gregory)
  assert_eq(bce2.era, "bce")
  assert_eq(bce2.era_year, 2)
  assert_eq(bce2.to_iso(), @moondate.Date::new(-1, 6, 1))

  let iso_cal = @cal.convert(d2026, Iso8601)
  assert_eq(iso_cal.to_iso(), d2026)
  assert_eq(iso_cal.format(), "iso-2026-12-26[u-ca=iso8601]")
}

///|
test "calendar parse and out-of-range era rejection" {
  assert_eq(@cal.Calendar::parse("Japanese"), Japanese)
  assert_eq(@cal.Calendar::parse("minguo"), Roc)
  let bad_cal = try {
    ignore(@cal.Calendar::parse("martian"))
    false
  } catch {
    @moondate.Malformed(_) => true
    _ => false
  }
  assert_true(bad_cal)

  // Showa 64 ended on 1989-01-07; 1989-01-08 belongs to Heisei 1.
  let bad_era : @cal.CalDate = {
    calendar: Japanese,
    era: "showa",
    era_year: 64,
    month: 1,
    day: 8,
  }
  let rejected = try {
    ignore(@cal.to_iso(bad_era))
    false
  } catch {
    @moondate.Malformed(_) => true
    _ => false
  }
  assert_true(rejected)
}
