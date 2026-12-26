// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Add `period` to `date` under month-end `overflow` policy (`Constrain` clamps
/// `2024-01-31 + P1M` to `2024-02-29`; `Reject` raises `@moondate.Refused::Range`).
pub fn add(
  date : @moondate.Date,
  period : Period,
  overflow~ : Overflow = Constrain,
) -> @moondate.Date raise @moondate.Refused {
  date.add(period, overflow~)
}

///|
/// Subtract `period` from `date` under month-end `overflow` policy.
pub fn subtract(
  date : @moondate.Date,
  period : Period,
  overflow~ : Overflow = Constrain,
) -> @moondate.Date raise @moondate.Refused {
  date.subtract(period, overflow~)
}

///|
/// Shift `date` by `months` under `overflow` policy (`Constrain` or `Reject`).
pub fn add_months(
  date : @moondate.Date,
  months : Int32,
  overflow~ : Overflow = Constrain,
) -> @moondate.Date raise @moondate.Refused {
  date.add({ ..zero, months: months.to_int64(), }, overflow~)
}

///|
/// Add `period` to a `@moondate.Moment`, applying date fields with `overflow`
/// and clock fields via nanosecond carry.
pub fn add_moment(
  moment : @moondate.Moment,
  period : Period,
  overflow~ : Overflow = Constrain,
) -> @moondate.Moment raise @moondate.Refused {
  if period.has_mixed_sign() {
    raise @moondate.Malformed(
      "the fields of the period do not run the same way",
    )
  }
  let date_part : Period = {
    ..zero,
    years: period.years,
    months: period.months,
    weeks: period.weeks,
    days: period.days,
  }
  let clock_span = period.span()
  match moment {
    Zoned(date~, time~, zone~) => {
      let moved = date.add(date_part, overflow~)
      @moondate.Moment::Zoned(date=moved, time~, zone~).plus(clock_span)
    }
    Plain(date~, time~) => {
      let moved = date.add(date_part, overflow~)
      @moondate.Moment::Plain(date=moved, time~).plus(clock_span)
    }
    Day(date~) => @moondate.Moment::Day(date=date.add(period, overflow~))
    Clock(_) => moment.plus(clock_span)
  }
}

///|
/// Subtract `period` from a `@moondate.Moment` under `overflow` policy.
pub fn subtract_moment(
  moment : @moondate.Moment,
  period : Period,
  overflow~ : Overflow = Constrain,
) -> @moondate.Moment raise @moondate.Refused {
  add_moment(moment, period.neg(), overflow~)
}
