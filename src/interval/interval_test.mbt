// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn i(sec : Int64) -> @moondate.Instant {
  @moondate.Instant::from_unix(sec)
}

///|
fn ho(a : Int64, b : Int64) -> @interval.Interval raise @moondate.Refused {
  @interval.Interval::half_open(i(a), i(b))
}

///|
test "all 13 allen relations and converse involution" {
  let cases : Array[(@interval.Interval, @interval.Interval, @interval.Allen)] = [
    (ho(0L, 10L), ho(20L, 30L), @interval.Precedes),
    (ho(0L, 10L), ho(10L, 20L), @interval.Meets),
    (ho(0L, 15L), ho(10L, 25L), @interval.Overlaps),
    (ho(0L, 20L), ho(10L, 20L), @interval.FinishedBy),
    (ho(0L, 30L), ho(10L, 20L), @interval.Contains),
    (ho(10L, 20L), ho(10L, 30L), @interval.Starts),
    (ho(10L, 20L), ho(10L, 20L), @interval.Equals),
    (ho(10L, 30L), ho(10L, 20L), @interval.StartedBy),
    (ho(10L, 20L), ho(0L, 30L), @interval.During),
    (ho(10L, 20L), ho(0L, 20L), @interval.Finishes),
    (ho(10L, 25L), ho(0L, 15L), @interval.OverlappedBy),
    (ho(10L, 20L), ho(0L, 10L), @interval.MetBy),
    (ho(20L, 30L), ho(0L, 10L), @interval.PrecededBy),
  ]
  for item in cases {
    let (a, b, expected) = item
    assert_eq(a.allen(b), expected)
    assert_eq(b.allen(a), expected.converse())
    assert_eq(expected.converse().converse(), expected)
  }
  assert_eq(ho(0L, 10L).gap(ho(20L, 30L)), Some(ho(10L, 20L)))
  assert_eq(ho(0L, 10L).hull(ho(20L, 30L)), ho(0L, 30L))
  assert_eq(ho(0L, 15L).intersect(ho(10L, 25L)), Some(ho(10L, 15L)))
  assert_eq(ho(0L, 30L).difference(ho(10L, 20L)), [ho(0L, 10L), ho(20L, 30L)])
}

///|
test "canonical disjoint interval set algebra" {
  let a = @interval.IntervalSet::of([ho(20L, 30L), ho(0L, 10L), ho(10L, 15L)])
  // [0,10) + [10,15) coalesce into [0,15)
  assert_eq(a.intervals(), [ho(0L, 15L), ho(20L, 30L)])
  assert_eq(a.total_span(), @moondate.Span::new(seconds=25L))
  let b = @interval.IntervalSet::of([ho(12L, 25L)])
  assert_eq(a.union(b).intervals(), [ho(0L, 30L)])
  assert_eq(a.intersection(b).intervals(), [ho(12L, 15L), ho(20L, 25L)])
  assert_eq(a.difference(b).intervals(), [ho(0L, 12L), ho(25L, 30L)])
  let comp = a.complement(ho(0L, 40L))
  assert_eq(comp.intervals(), [ho(15L, 20L), ho(30L, 40L)])
}

///|
struct CustomCnHoliday {
  holidays : Array[@moondate.Date]
  makeups : Array[@moondate.Date]
}

///|
impl @interval.HolidayCalendar for CustomCnHoliday with fn is_holiday(
  self,
  date,
) {
  for d in self.holidays {
    if d == date {
      return true
    }
  }
  false
}

///|
impl @interval.HolidayCalendar for CustomCnHoliday with fn is_makeup_workday(
  self,
  date,
) {
  for d in self.makeups {
    if d == date {
      return true
    }
  }
  false
}

///|
test "business calendar with custom holiday and weekend makeup workday" {
  // Golden week style: Oct 1-3 (Thu-Sat) holidays, Sun Oct 4 makeup workday
  let d = fn(y, m, day) -> @moondate.Date { { year: y, month: m, day, } }
  let custom : CustomCnHoliday = {
    holidays: [d(2026, 10, 1), d(2026, 10, 2), d(2026, 10, 3)],
    makeups: [d(2026, 10, 4)],
  }
  let cal = @interval.BusinessCalendar::new(holidays=custom)
  assert_true(cal.is_business_day(d(2026, 9, 30))) // Wed
  assert_false(cal.is_business_day(d(2026, 10, 1))) // Thu holiday
  assert_false(cal.is_business_day(d(2026, 10, 2))) // Fri holiday
  assert_false(cal.is_business_day(d(2026, 10, 3))) // Sat holiday
  assert_true(cal.is_business_day(d(2026, 10, 4))) // Sun makeup workday!
  assert_true(cal.is_business_day(d(2026, 10, 5))) // Mon
  // Add 1 business day from Wed Sep 30 lands on Sun Oct 4 (makeup workday)
  assert_eq(cal.add_business_days(d(2026, 9, 30), 1), d(2026, 10, 4))
  assert_eq(cal.add_business_days(d(2026, 9, 30), 2), d(2026, 10, 5))
  assert_eq(cal.add_business_days(d(2026, 10, 5), -2), d(2026, 9, 30))
  // Inclusive Excel NETWORKDAYS & signed exclusive business_days_between
  assert_eq(cal.networkdays(d(2026, 9, 30), d(2026, 10, 5)), 3)
  assert_eq(cal.business_days_between(d(2026, 9, 30), d(2026, 10, 5)), 2)
  assert_eq(cal.business_days_between(d(2026, 10, 5), d(2026, 9, 30)), -2)
  // Exact inverse across a 40-day sweep
  let start = d(2026, 9, 15)
  for k = -15; k <= 25; k = k + 1 {
    let landed = cal.add_business_days(start, k)
    assert_eq(cal.business_days_between(start, landed), k)
  }
}
