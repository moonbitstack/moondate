// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "open TzSource polymorphism, MemoryTzSource, and ZonedDateTime std traits" {
  let ny = Tz::of(
    name="America/New_York",
    readings=[],
    rule=Rule::parse("EST5EDT,M3.2.0/2,M11.1.0/2"),
  )
  let mem = MemoryTzSource::new()
  mem.register(ny)
  mem.register_alias("US/Eastern", "America/New_York")
  let src : &TzSource = mem
  assert_eq(src.load_zone("US/Eastern").name, "America/New_York")
  assert_eq(src.find_zone("Mars/Olympus"), None)
  assert_true(src.list_zones().contains("America/New_York"))
  // Standard Eq / Compare / Hash on ZonedDateTime
  let z1 = ZonedDateTime::from_unix(1700000000L, nano=100, zone=ny)
  let z2 = ZonedDateTime::from_unix(1700000000L, nano=200, zone=ny)
  assert_true(z1 < z2)
  assert_eq(
    z1.hash(),
    ZonedDateTime::from_unix(1700000000L, nano=100, zone=ny).hash(),
  )
  // Overflow::Reject on ZonedDateTime::add
  let jan31 = ZonedDateTime::from_unix(
    ny.epoch(@moondate.Date::new(2024, 1, 31), @moondate.Time::new(10, 0)),
    zone=ny,
  )
  assert_eq(
    jan31
    .add(@moondate.Period::parse("P1M"), overflow=@moondate.Overflow::Constrain)
    .date()
    .to_string(),
    "2024-02-29",
  )
  let rejected = try {
    let _ = jan31.add(
      @moondate.Period::parse("P1M"),
      overflow=@moondate.Overflow::Reject,
    )
    false
  } catch {
    _ => true
  }
  assert_true(rejected)
}
