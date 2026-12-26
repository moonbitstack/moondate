// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "period subpackage overflow constrain vs reject and round-trip" {
  let jan31 = @moondate.Date::new(2024, 1, 31)
  let p1m = @period.parse("P1M")
  assert_eq(@period.format(p1m), "P1M")
  assert_eq(
    @period.add(jan31, p1m, overflow=@moondate.Overflow::Constrain).to_string(),
    "2024-02-29",
  )
  let rejected = try {
    let _ = @period.add(jan31, p1m, overflow=@moondate.Overflow::Reject)
    false
  } catch {
    @moondate.Range(field="day", got=31, low=1, high=29) => true
    _ => false
  }
  assert_true(rejected)
  let m0 = @moondate.parse("2024-01-31T10:15:00Z")
  let m1 = @period.add_moment(m0, @period.parse("P1MT2H30M"))
  assert_eq(m1.isoformat(), "2024-02-29T12:45:00Z")
  let diff = @period.until(
    jan31,
    @moondate.Date::new(2024, 3, 1),
    largest_unit=@moondate.Months,
  )
  assert_eq(diff.to_string(), "P1M1D")
  let rounded = @period.round(
    @period.parse("PT1H40M"),
    smallest_unit=@moondate.Hours,
    rounding=@moondate.HalfExpand,
  )
  assert_eq(rounded.to_string(), "PT2H")
  assert_eq(@period.total(@period.parse("PT90M"), unit=@moondate.Hours), 1.5)
}
