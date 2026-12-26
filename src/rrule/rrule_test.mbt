// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn utc_tz() -> @zone.Tz {
  @zone.Tz::of(name="UTC", readings=[
    { epoch: 0L, offset: 0, is_dst: false, abbrev: "UTC", },
  ])
}

///|
fn utc_zdt(
  y : Int32,
  m : Int32,
  d : Int32,
  h~ : Int32 = 9,
  min~ : Int32 = 0,
) -> @zone.ZonedDateTime raise @moondate.Refused {
  let dt = @moondate.Date::new(y, m, d)
  let t = @moondate.Time::new(h, min)
  let ep = dt.days().to_int64() * 86400L +
    (t.hour * 3600 + t.minute * 60).to_int64()
  @zone.ZonedDateTime::from_unix(ep, zone=utc_tz())
}

///|
test "dateutil rrule complex rules: election day, last weekday, wkst, byweekno" {
  // US Election Day: Tuesday after first Monday in November (Nov 2..8 Tue)
  let election = @rrule.RRule::parse(
    "FREQ=YEARLY;BYMONTH=11;BYDAY=TU;BYMONTHDAY=2,3,4,5,6,7,8;COUNT=4",
  )
  let dates = election.all(utc_zdt(2024, 1, 1)).map(z => z.date().to_string())
  assert_eq(dates, ["2024-11-05", "2025-11-04", "2026-11-03", "2027-11-02"])
  // Last weekday (Mon-Fri) of each month via BYSETPOS=-1
  let last_wd = @rrule.RRule::parse(
    "FREQ=MONTHLY;BYDAY=MO,TU,WE,TH,FR;BYSETPOS=-1;COUNT=4",
  )
  let wd_dates = last_wd.all(utc_zdt(2026, 1, 1)).map(z => z.date().to_string())
  assert_eq(wd_dates, ["2026-01-30", "2026-02-27", "2026-03-31", "2026-04-30"])
  // WKST=SU vs WKST=MO on bi-weekly Tuesday/Sunday rule
  let r_mo = @rrule.RRule::parse(
    "FREQ=WEEKLY;INTERVAL=2;WKST=MO;BYDAY=TU,SU;COUNT=4",
  )
  let r_su = @rrule.RRule::parse(
    "FREQ=WEEKLY;INTERVAL=2;WKST=SU;BYDAY=TU,SU;COUNT=4",
  )
  let s_start = utc_zdt(2026, 1, 6) // Tuesday
  assert_eq(r_mo.all(s_start).map(z => z.date().to_string()), [
    "2026-01-06", "2026-01-11", "2026-01-20", "2026-01-25",
  ])
  assert_eq(r_su.all(s_start).map(z => z.date().to_string()), [
    "2026-01-06", "2026-01-18", "2026-01-20", "2026-02-01",
  ])
  // BYWEEKNO=1;BYDAY=MO
  let w1 = @rrule.RRule::parse("FREQ=YEARLY;BYWEEKNO=1;BYDAY=MO;COUNT=3")
  assert_eq(w1.all(utc_zdt(2025, 1, 1)).map(z => z.date().to_string()), [
    "2025-12-29", "2027-01-04", "2028-01-03",
  ])
  // BYYEARDAY=-1 (Dec 31 every year)
  let nye = @rrule.RRule::parse("FREQ=YEARLY;BYYEARDAY=-1;COUNT=3")
  assert_eq(nye.all(utc_zdt(2024, 1, 1)).map(z => z.date().to_string()), [
    "2024-12-31", "2025-12-31", "2026-12-31",
  ])
}

///|
test "rfc 7529 rscale chinese leap month and gregorian feb 29 skip modes" {
  // Gregorian Feb 29 with SKIP=OMIT, BACKWARD, FORWARD
  let omit = @rrule.RRule::parse(
    "RSCALE=GREGORIAN;FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=29;SKIP=OMIT;COUNT=2",
  )
  let back = @rrule.RRule::parse(
    "RSCALE=GREGORIAN;FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=29;SKIP=BACKWARD;COUNT=3",
  )
  let fwd = @rrule.RRule::parse(
    "RSCALE=GREGORIAN;FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=29;SKIP=FORWARD;COUNT=3",
  )
  let s = utc_zdt(2024, 2, 29)
  assert_eq(omit.all(s).map(z => z.date().to_string()), [
    "2024-02-29", "2028-02-29",
  ])
  assert_eq(back.all(s).map(z => z.date().to_string()), [
    "2024-02-29", "2025-02-28", "2026-02-28",
  ])
  assert_eq(fwd.all(s).map(z => z.date().to_string()), [
    "2024-02-29", "2025-03-01", "2026-03-01",
  ])
  // Chinese New Year (M01 day 1) over 3 consecutive years via RSCALE=CHINESE
  let cny = @rrule.RRule::parse(
    "RSCALE=CHINESE;FREQ=YEARLY;BYMONTH=1;BYMONTHDAY=1;COUNT=3",
  )
  let cny_dates = cny.all(utc_zdt(2024, 2, 10)).map(z => z.date().to_string())
  assert_eq(cny_dates, ["2024-02-10", "2025-01-29", "2026-02-17"])
  // Chinese leap month 6L day 1 with SKIP=BACKWARD falls back to non-leap M06 day 1 in 2026
  let leap6 = @rrule.RRule::parse(
    "RSCALE=CHINESE;FREQ=YEARLY;BYMONTH=6L;BYMONTHDAY=1;SKIP=BACKWARD;COUNT=2",
  )
  let leap_dates = leap6
    .all(utc_zdt(2025, 7, 25))
    .map(z => z.date().to_string())
  assert_eq(leap_dates, ["2025-07-25", "2026-07-14"])
}

///|
test "rruleset rrule + rdate - exrule - exdate, dst preservation, and step quota" {
  // America/New_York daily 09:00 across 2026-03-08 spring-forward keeps 09:00 wall clock
  let ny = @zone.Tz::of(
    name="America/New_York",
    readings=[],
    rule=@zone.Rule::parse("EST5EDT,M3.2.0/2,M11.1.0/2"),
  )
  let ep0 = ny.epoch(@moondate.Date::new(2026, 3, 7), @moondate.Time::new(9, 0))
  let start_ny = @zone.ZonedDateTime::from_unix(ep0, zone=ny)
  let daily = @rrule.RRule::parse("FREQ=DAILY;COUNT=3")
  let hits = daily.all(start_ny)
  assert_eq(hits.length(), 3)
  assert_eq(hits[0].offset(), -18000) // EST (-05:00)
  assert_eq(hits[1].offset(), -14400) // EDT (-04:00)
  assert_eq(hits[1].time().hour, 9) // wall clock preserved at 09:00!
  // RRuleSet: daily Jan 1..4 + extra Jan 10 (Sat, excluded by exrule) & Jan 11 (Sun, kept)
  // - exdate Jan 2 - exrule Saturdays (Jan 3, Jan 10)
  let base = utc_zdt(2026, 1, 1)
  let set = @rrule.RRuleSet::new(base)
    .with_rrule(@rrule.RRule::parse("FREQ=DAILY;COUNT=4"))
    .with_rdate(utc_zdt(2026, 1, 10))
    .with_rdate(utc_zdt(2026, 1, 11))
    .with_exdate(utc_zdt(2026, 1, 2))
    .with_exrule(@rrule.RRule::parse("FREQ=WEEKLY;BYDAY=SA;COUNT=2"))
  assert_eq(set.all().map(z => z.date().to_string()), [
    "2026-01-01", "2026-01-04", "2026-01-11",
  ])
  // Step budget quota raises Exceeded on impossible rule (Feb 30)
  let impossible = @rrule.RRule::parse("FREQ=YEARLY;BYMONTH=2;BYMONTHDAY=30")
  let exceeded = try {
    let _ = impossible.all(base, max_steps=50)
    false
  } catch {
    @rrule.Exceeded(steps=50) => true
    _ => false
  }
  assert_true(exceeded)
}
