// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Open seam for statutory holiday and makeup-workday rules.
///
/// Implement `HolidayCalendar` for any regional, exchange, or corporate schedule
/// (including statutory weekend makeup workdays such as China's 调休) to drive
/// [`BusinessCalendar`] without touching core library code.
pub(open) trait HolidayCalendar {
  fn is_holiday(Self, @moondate.Date) -> Bool
  fn is_makeup_workday(Self, @moondate.Date) -> Bool
}

///|
/// Empty holiday calendar with no public holidays and no makeup workdays.
#derive(Default, Eq, Debug)
pub(all) struct NoHolidays {}

///|
pub extend NoHolidays with Debug::{to_repr}

///|
pub extend NoHolidays with Eq::{not_equal, equal}

///|
pub extend NoHolidays with Default::{default}

///|
pub impl HolidayCalendar for NoHolidays with fn is_holiday(_self, _date) {
  false
}

///|
pub impl HolidayCalendar for NoHolidays with fn is_makeup_workday(_self, _date) {
  false
}

///|
pub extend NoHolidays with HolidayCalendar::{is_holiday, is_makeup_workday}

///|
/// Concrete `HolidayCalendar` backed by explicit lists of public holidays and
/// makeup workdays (dates that override a weekend to become working days).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct FixedHolidays {
  holidays : Array[@moondate.Date]
  makeup_workdays : Array[@moondate.Date]
}

///|
pub extend FixedHolidays with Debug::{to_repr}

///|
pub extend FixedHolidays with Eq::{not_equal, equal}

///|
pub extend FixedHolidays with ToJson::{to_json}

///|
pub extend FixedHolidays with FromJson::{from_json}

///|
/// Build a `FixedHolidays` calendar from optional holiday and makeup-workday lists.
pub fn FixedHolidays::new(
  holidays~ : Array[@moondate.Date] = [],
  makeup_workdays~ : Array[@moondate.Date] = [],
) -> FixedHolidays {
  { holidays: holidays.copy(), makeup_workdays: makeup_workdays.copy(), }
}

///|
pub impl HolidayCalendar for FixedHolidays with fn is_holiday(self, date) {
  for h in self.holidays {
    if h == date {
      return true
    }
  }
  false
}

///|
pub impl HolidayCalendar for FixedHolidays with fn is_makeup_workday(self, date) {
  for m in self.makeup_workdays {
    if m == date {
      return true
    }
  }
  false
}

///|
pub extend FixedHolidays with HolidayCalendar::{is_holiday, is_makeup_workday}

///|
/// A configurable business-day calendar composed from a weekend bitmask
/// (`bit d` set for Sunday=0 .. Saturday=6) and any `&HolidayCalendar`.
struct BusinessCalendar {
  weekend_mask : Int32
  holidays : &HolidayCalendar
}

///|
/// Build a `BusinessCalendar` with explicit `weekend_mask` (default `65` =
/// Sunday + Saturday) and `&HolidayCalendar`.
pub fn BusinessCalendar::new(
  weekend_mask~ : Int32 = 65,
  holidays~ : &HolidayCalendar = NoHolidays::{ },
) -> BusinessCalendar {
  { weekend_mask, holidays, }
}

///|
/// Standard Monday–Friday business calendar (Saturday and Sunday weekend).
pub fn BusinessCalendar::mon_fri(
  holidays~ : &HolidayCalendar = NoHolidays::{ },
) -> BusinessCalendar {
  { weekend_mask: (1 << 0) | (1 << 6), holidays, }
}

///|
/// Sunday–Thursday business calendar (Friday and Saturday weekend).
pub fn BusinessCalendar::sun_thu(
  holidays~ : &HolidayCalendar = NoHolidays::{ },
) -> BusinessCalendar {
  { weekend_mask: (1 << 5) | (1 << 6), holidays, }
}

///|
/// Whether `date` falls on a configured weekend day (ignoring makeup overrides).
pub fn BusinessCalendar::is_weekend(
  self : BusinessCalendar,
  date : @moondate.Date,
) -> Bool {
  ((self.weekend_mask >> date.weekday()) & 1) == 1
}

///|
/// Whether `date` is a working business day.
///
/// Precedence: `is_makeup_workday` takes priority over weekends, then
/// `is_holiday` and `is_weekend` exclude non-working days.
pub fn BusinessCalendar::is_business_day(
  self : BusinessCalendar,
  date : @moondate.Date,
) -> Bool {
  if self.holidays.is_makeup_workday(date) {
    return true
  }
  if self.holidays.is_holiday(date) || self.is_weekend(date) {
    return false
  }
  true
}

///|
/// The first business day strictly after `date`.
pub fn BusinessCalendar::next_business_day(
  self : BusinessCalendar,
  date : @moondate.Date,
) -> @moondate.Date {
  let mut cur = date.plus_days(1)
  while !self.is_business_day(cur) {
    cur = cur.plus_days(1)
  }
  cur
}

///|
/// The last business day strictly before `date`.
pub fn BusinessCalendar::prev_business_day(
  self : BusinessCalendar,
  date : @moondate.Date,
) -> @moondate.Date {
  let mut cur = date.plus_days(-1)
  while !self.is_business_day(cur) {
    cur = cur.plus_days(-1)
  }
  cur
}

///|
/// Advance (or step back for negative `days`) by `days` business days.
pub fn BusinessCalendar::add_business_days(
  self : BusinessCalendar,
  date : @moondate.Date,
  days : Int32,
) -> @moondate.Date {
  if days == 0 {
    return date
  }
  let step = if days > 0 { 1 } else { -1 }
  let mut remaining = if days > 0 { days } else { -days }
  let mut cur = date
  while remaining > 0 {
    cur = cur.plus_days(step)
    if self.is_business_day(cur) {
      remaining = remaining - 1
    }
  }
  cur
}

///|
/// Count business days inclusively between `start` and `end` (spreadsheet
/// `NETWORKDAYS` convention; negative when `start > end`).
pub fn BusinessCalendar::networkdays(
  self : BusinessCalendar,
  start : @moondate.Date,
  end : @moondate.Date,
) -> Int32 {
  let sign = if start <= end { 1 } else { -1 }
  let (lo, hi) = if start <= end { (start, end) } else { (end, start) }
  let mut count = 0
  let mut cur = lo
  while cur <= hi {
    if self.is_business_day(cur) {
      count = count + 1
    }
    cur = cur.plus_days(1)
  }
  count * sign
}

///|
/// Signed number of business-day steps from `start` to `end`, forming an exact
/// inverse of [`BusinessCalendar::add_business_days`] on business days:
/// `business_days_between(d, add_business_days(d, n)) == n`.
pub fn BusinessCalendar::business_days_between(
  self : BusinessCalendar,
  start : @moondate.Date,
  end : @moondate.Date,
) -> Int32 {
  if start == end {
    return 0
  }
  let step = if start < end { 1 } else { -1 }
  let mut count = 0
  let mut cur = start
  while cur != end {
    cur = cur.plus_days(step)
    if self.is_business_day(cur) {
      count = count + step
    }
  }
  count
}
