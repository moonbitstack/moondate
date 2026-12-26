// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "cron prev and quartz L, L-n, nW, LW, dL, d#n extensions" {
  // Last day of month `L` across leap & non-leap Feb
  let last_day = @cron.parse("0 9 L * *")
  let m0 = @moondate.parse("2024-01-31T09:00:00Z")
  assert_eq(last_day.next(m0).unwrap().to_string(), "2024-02-29T09:00:00Z")
  assert_eq(
    last_day.prev(@moondate.parse("2024-03-01T00:00:00Z")).unwrap().to_string(),
    "2024-02-29T09:00:00Z",
  )
  // L-3 (3 days before end of month: Jan 28, Feb 26 in 2024)
  let l_minus_3 = @cron.parse("0 0 L-3 * *")
  assert_eq(
    l_minus_3.next(@moondate.parse("2024-02-01T00:00:00Z")).unwrap().to_string(),
    "2024-02-26T00:00:00Z",
  )
  // 15W (nearest weekday to 15th: 2026-02-15 is Sun -> Mon 2026-02-16)
  let w15 = @cron.parse("0 8 15W * *")
  assert_eq(
    w15.next(@moondate.parse("2026-02-01T00:00:00Z")).unwrap().to_string(),
    "2026-02-16T08:00:00Z",
  )
  // LW (last weekday of month: 2026-01-31 is Sat -> Fri 2026-01-30)
  let lw = @cron.parse("0 17 LW * *")
  assert_eq(
    lw.next(@moondate.parse("2026-01-01T00:00:00Z")).unwrap().to_string(),
    "2026-01-30T17:00:00Z",
  )
  // 5#3 (3rd Friday of month: Jan 2026 Fridays are 2, 9, 16 -> 2026-01-16)
  let third_fri = @cron.parse("0 10 * * 5#3")
  assert_eq(
    third_fri.next(@moondate.parse("2026-01-01T00:00:00Z")).unwrap().to_string(),
    "2026-01-16T10:00:00Z",
  )
  // 5L (last Friday of Jan 2026 -> 2026-01-30)
  let last_fri = @cron.parse("0 10 * * 5L")
  assert_eq(
    last_fri.next(@moondate.parse("2026-01-01T00:00:00Z")).unwrap().to_string(),
    "2026-01-30T10:00:00Z",
  )
  // Macros
  assert_eq(
    @cron.parse("@monthly")
    .prev(@moondate.parse("2026-03-15T12:00:00Z"))
    .unwrap()
    .to_string(),
    "2026-03-01T00:00:00Z",
  )
}

///|
test "cron iter_from across spring-forward gap and fall-back fold" {
  let ny = @zone.Tz::of(
    name="America/New_York",
    readings=[],
    rule=@zone.Rule::parse("EST5EDT,M3.2.0/2,M11.1.0/2"),
  )
  // Spring-forward 2026-03-08: 02:30 does not exist!
  let job_gap = @cron.parse("30 2 * * *")
  let before_gap = @zone.ZonedDateTime::from_unix(
    ny.epoch(@moondate.Date::new(2026, 3, 7), @moondate.Time::new(12, 0)),
    zone=ny,
  )
  // Compatible shifts 02:30 forward to 03:30 EDT; Reject skips 2026-03-08 to 2026-03-09 02:30 EDT
  let compat_hits = job_gap
    .iter_from(before_gap, fold=@zone.Compatible)
    .take(2)
    .collect()
  assert_eq(compat_hits[0].date().to_string(), "2026-03-08")
  assert_eq(compat_hits[0].time().hour, 3)
  assert_eq(compat_hits[0].time().minute, 30)
  assert_eq(compat_hits[1].date().to_string(), "2026-03-09")
  let reject_hits = job_gap
    .iter_from(before_gap, fold=@zone.Reject)
    .take(1)
    .collect()
  assert_eq(reject_hits[0].date().to_string(), "2026-03-09")
  assert_eq(reject_hits[0].time().hour, 2)
  // Fall-back 2026-11-01: 01:30 happens twice! Earlier -> EDT (-04:00), Later -> EST (-05:00)
  let job_fold = @cron.parse("30 1 * * *")
  let before_fold = @zone.ZonedDateTime::from_unix(
    ny.epoch(@moondate.Date::new(2026, 10, 31), @moondate.Time::new(12, 0)),
    zone=ny,
  )
  let earlier_hit = job_fold
    .next_zoned(before_fold, fold=@zone.Earlier)
    .unwrap()
  let later_hit = job_fold.next_zoned(before_fold, fold=@zone.Later).unwrap()
  assert_eq(earlier_hit.offset(), -14400)
  assert_eq(later_hit.offset(), -18000)
  assert_eq(later_hit.epoch() - earlier_hit.epoch(), 3600L)
  // prev_zoned matches backward
  let after_fold = @zone.ZonedDateTime::from_unix(
    ny.epoch(@moondate.Date::new(2026, 11, 2), @moondate.Time::new(0, 0)),
    zone=ny,
  )
  assert_eq(
    job_fold.prev_zoned(after_fold, fold=@zone.Later).unwrap(),
    later_hit,
  )
}
