// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Fast field-jumping forward (`next`) and backward (`prev`) search over wall clocks.

///|
fn next_bit32(mask : Int32, from : Int32, max : Int32) -> Int32? {
  for v = from; v <= max; v = v + 1 {
    if has(mask, v) {
      return Some(v)
    }
  }
  None
}

///|
fn prev_bit32(mask : Int32, from : Int32, min : Int32) -> Int32? {
  for v = from; v >= min; v = v - 1 {
    if has(mask, v) {
      return Some(v)
    }
  }
  None
}

///|
fn next_bit64(mask : Int64, from : Int32, max : Int32) -> Int32? {
  for v = from; v <= max; v = v + 1 {
    if !not64(mask, v) {
      return Some(v)
    }
  }
  None
}

///|
fn prev_bit64(mask : Int64, from : Int32, min : Int32) -> Int32? {
  for v = from; v >= min; v = v - 1 {
    if !not64(mask, v) {
      return Some(v)
    }
  }
  None
}

///|
fn first_time_of_day(cron : Cron) -> @moondate.Time? {
  match
    (
      next_bit32(cron.hours, 0, 23),
      next_bit64(cron.minutes, 0, 59),
      next_bit64(cron.seconds, 0, 59),
    ) {
    (Some(h), Some(m), Some(s)) =>
      Some({ hour: h, minute: m, second: s, nano: 0, })
    _ => None
  }
}

///|
fn last_time_of_day(cron : Cron) -> @moondate.Time? {
  match
    (
      prev_bit32(cron.hours, 23, 0),
      prev_bit64(cron.minutes, 59, 0),
      prev_bit64(cron.seconds, 59, 0),
    ) {
    (Some(h), Some(m), Some(s)) =>
      Some({ hour: h, minute: m, second: s, nano: 0, })
    _ => None
  }
}

///|
/// Find the earliest matching `(date, time)` at or after `(date, time)`.
fn next_wall_ge(
  cron : Cron,
  start_date : @moondate.Date,
  start_time : @moondate.Time,
) -> (@moondate.Date, @moondate.Time)? {
  let first_t = match first_time_of_day(cron) {
    Some(t) => t
    None => return None
  }
  let max_year = start_date.year + 28
  let mut date = start_date
  let mut h = start_time.hour
  let mut m = start_time.minute
  let mut s = start_time.second
  while date.year <= max_year {
    if !has(cron.months, date.month) {
      match next_bit32(cron.months, date.month + 1, 12) {
        Some(nm) => date = { year: date.year, month: nm, day: 1, }
        None =>
          match next_bit32(cron.months, 1, 12) {
            Some(nm) => date = { year: date.year + 1, month: nm, day: 1, }
            None => return None
          }
      }
      h = first_t.hour
      m = first_t.minute
      s = first_t.second
      continue
    }
    if !date_matches(cron, date) {
      date = date.plus_days(1)
      h = first_t.hour
      m = first_t.minute
      s = first_t.second
      continue
    }
    match next_bit32(cron.hours, h, 23) {
      None => {
        date = date.plus_days(1)
        h = first_t.hour
        m = first_t.minute
        s = first_t.second
        continue
      }
      Some(nh) => {
        if nh > h {
          h = nh
          m = first_t.minute
          s = first_t.second
        }
        match next_bit64(cron.minutes, m, 59) {
          None => {
            h = h + 1
            m = first_t.minute
            s = first_t.second
            continue
          }
          Some(nm) => {
            if nm > m {
              m = nm
              s = first_t.second
            }
            match next_bit64(cron.seconds, s, 59) {
              None => {
                m = m + 1
                s = first_t.second
                continue
              }
              Some(ns) =>
                return Some(
                  (date, { hour: h, minute: m, second: ns, nano: 0, }),
                )
            }
          }
        }
      }
    }
  }
  None
}

///|
/// Find the latest matching `(date, time)` at or before `(date, time)`.
fn prev_wall_le(
  cron : Cron,
  start_date : @moondate.Date,
  start_time : @moondate.Time,
) -> (@moondate.Date, @moondate.Time)? {
  let last_t = match last_time_of_day(cron) {
    Some(t) => t
    None => return None
  }
  let min_year = start_date.year - 28
  let mut date = start_date
  let mut h = start_time.hour
  let mut m = start_time.minute
  let mut s = start_time.second
  while date.year >= min_year {
    if !has(cron.months, date.month) {
      match prev_bit32(cron.months, date.month - 1, 1) {
        Some(pm) =>
          date = {
            year: date.year,
            month: pm,
            day: @moondate.length(date.year, pm),
          }
        None =>
          match prev_bit32(cron.months, 12, 1) {
            Some(pm) => {
              let py = date.year - 1
              date = { year: py, month: pm, day: @moondate.length(py, pm), }
            }
            None => return None
          }
      }
      h = last_t.hour
      m = last_t.minute
      s = last_t.second
      continue
    }
    if !date_matches(cron, date) {
      date = date.plus_days(-1)
      h = last_t.hour
      m = last_t.minute
      s = last_t.second
      continue
    }
    match prev_bit32(cron.hours, h, 0) {
      None => {
        date = date.plus_days(-1)
        h = last_t.hour
        m = last_t.minute
        s = last_t.second
        continue
      }
      Some(ph) => {
        if ph < h {
          h = ph
          m = last_t.minute
          s = last_t.second
        }
        match prev_bit64(cron.minutes, m, 0) {
          None => {
            h = h - 1
            m = last_t.minute
            s = last_t.second
            continue
          }
          Some(pm) => {
            if pm < m {
              m = pm
              s = last_t.second
            }
            match prev_bit64(cron.seconds, s, 0) {
              None => {
                m = m - 1
                s = last_t.second
                continue
              }
              Some(ps) =>
                return Some(
                  (date, { hour: h, minute: m, second: ps, nano: 0, }),
                )
            }
          }
        }
      }
    }
  }
  None
}

///|
fn step_wall_forward(
  date : @moondate.Date,
  time : @moondate.Time,
) -> (@moondate.Date, @moondate.Time) {
  let total = time.hour * 3600 + time.minute * 60 + time.second + 1
  if total >= 86400 {
    (date.plus_days(1), @moondate.midnight)
  } else {
    (
      date,
      {
        hour: total / 3600,
        minute: total / 60 % 60,
        second: total % 60,
        nano: 0,
      },
    )
  }
}

///|
fn step_wall_backward(
  date : @moondate.Date,
  time : @moondate.Time,
) -> (@moondate.Date, @moondate.Time) {
  let total = time.hour * 3600 + time.minute * 60 + time.second - 1
  if total < 0 {
    (date.plus_days(-1), { hour: 23, minute: 59, second: 59, nano: 0, })
  } else {
    (
      date,
      {
        hour: total / 3600,
        minute: total / 60 % 60,
        second: total % 60,
        nano: 0,
      },
    )
  }
}

///|
/// The first moment strictly after `m` that this expression fires on.
///
/// `None` when it never does. An expression can name a day that does not exist —
/// `0 0 30 2 *` is the thirtieth of February — so the search is bounded at four
/// years, which is past any leap-year cycle a real schedule turns on.
///
/// With extended Quartz weekday-anchored rules, the search scans up to a full
/// 28-year calendar cycle before returning `None`.
pub fn Cron::next(self : Cron, m : @moondate.Moment) -> @moondate.Moment? {
  let (d0, t0) = match m {
    Zoned(date~, time~, ..) | Plain(date~, time~) => (date, time)
    Day(date~) => (date, @moondate.midnight)
    Clock(_) => return None
  }
  let (sd, st) = step_wall_forward(d0, { ..t0, nano: 0, })
  match next_wall_ge(self, sd, st) {
    None => None
    Some((date, time)) =>
      match m {
        Zoned(zone~, ..) => Some(@moondate.Moment::Zoned(date~, time~, zone~))
        Plain(..) => Some(@moondate.Moment::Plain(date~, time~))
        Day(_) => Some(@moondate.Moment::Plain(date~, time~))
        Clock(_) => None
      }
  }
}

///|
/// The last moment strictly before `m` that this expression fired on, or `None`
/// when it never does.
pub fn Cron::prev(self : Cron, m : @moondate.Moment) -> @moondate.Moment? {
  let (d0, t0) = match m {
    Zoned(date~, time~, ..) | Plain(date~, time~) => (date, time)
    Day(date~) => (date, @moondate.midnight)
    Clock(_) => return None
  }
  let (sd, st) = if t0.nano > 0 {
    (d0, { ..t0, nano: 0, })
  } else {
    step_wall_backward(d0, t0)
  }
  match prev_wall_le(self, sd, st) {
    None => None
    Some((date, time)) =>
      match m {
        Zoned(zone~, ..) => Some(@moondate.Moment::Zoned(date~, time~, zone~))
        Plain(..) | Day(_) => Some(@moondate.Moment::Plain(date~, time~))
        Clock(_) => None
      }
  }
}
