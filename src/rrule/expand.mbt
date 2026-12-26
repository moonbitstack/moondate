// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 5545 Gregorian date expansion and `BY*` filter pipeline.

///|
fn days_in_year(year : Int32) -> Int32 {
  if @moondate.leap(year) {
    366
  } else {
    365
  }
}

///|
fn has_int(xs : Array[Int32], v : Int32) -> Bool {
  for x in xs {
    if x == v {
      return true
    }
  }
  false
}

///|
fn matches_bymonth_greg(specs : Array[MonthSpec], month : Int32) -> Bool {
  if specs.length() == 0 {
    return true
  }
  for ms in specs {
    if !ms.leap && ms.month == month {
      return true
    }
  }
  false
}

///|
fn matches_bymonthday(spec : Array[Int32], date : @moondate.Date) -> Bool {
  if spec.length() == 0 {
    return true
  }
  let len = @moondate.length(date.year, date.month)
  for d in spec {
    let target = if d > 0 { d } else { len + 1 + d }
    if date.day == target {
      return true
    }
  }
  false
}

///|
fn matches_byyearday(spec : Array[Int32], date : @moondate.Date) -> Bool {
  if spec.length() == 0 {
    return true
  }
  let total = days_in_year(date.year)
  let yd = date.yearday()
  for d in spec {
    let target = if d > 0 { d } else { total + 1 + d }
    if yd == target {
      return true
    }
  }
  false
}

///|
fn matches_byweekno(
  spec : Array[Int32],
  date : @moondate.Date,
  wkst : Weekday,
) -> Bool {
  if spec.length() == 0 {
    return true
  }
  let (wy, wn) = week_no_of(date, wkst)
  let total = weeks_in_year(wy, wkst)
  for w in spec {
    let target = if w > 0 { w } else { total + 1 + w }
    if wn == target {
      return true
    }
  }
  false
}

///|
fn matches_byday_plain(spec : Array[NWeekday], date : @moondate.Date) -> Bool {
  if spec.length() == 0 {
    return true
  }
  let wd = Weekday::from_sunday0(date.weekday())
  for nw in spec {
    if nw.weekday == wd {
      return true
    }
  }
  false
}

///|
fn resolve_greg_day(
  year : Int32,
  month : Int32,
  raw_day : Int32,
  skip : Skip,
) -> @moondate.Date? {
  let len = @moondate.length(year, month)
  let target = if raw_day > 0 { raw_day } else { len + 1 + raw_day }
  if target >= 1 && target <= len {
    return Some({ year, month, day: target, })
  }
  if target > len {
    match skip {
      Omit => None
      Backward => Some({ year, month, day: len, })
      Forward =>
        Some(({ year, month, day: len, } : @moondate.Date).plus_days(1))
    }
  } else {
    None
  }
}

///|
fn expand_byday_in_month(
  year : Int32,
  month : Int32,
  spec : Array[NWeekday],
) -> Array[@moondate.Date] {
  let len = @moondate.length(year, month)
  let out : Array[@moondate.Date] = []
  for nw in spec {
    let target_wd = nw.weekday.to_sunday0()
    let all : Array[@moondate.Date] = []
    for d = 1; d <= len; d = d + 1 {
      let dt : @moondate.Date = { year, month, day: d, }
      if dt.weekday() == target_wd {
        all.push(dt)
      }
    }
    match nw.nth {
      None =>
        for dt in all {
          out.push(dt)
        }
      Some(n) => {
        let idx = if n > 0 { n - 1 } else { all.length() + n }
        if idx >= 0 && idx < all.length() {
          out.push(all[idx])
        }
      }
    }
  }
  out
}

///|
fn expand_byday_in_year(
  year : Int32,
  spec : Array[NWeekday],
) -> Array[@moondate.Date] {
  let total = days_in_year(year)
  let jan1 : @moondate.Date = { year, month: 1, day: 1, }
  let out : Array[@moondate.Date] = []
  for nw in spec {
    let target_wd = nw.weekday.to_sunday0()
    let all : Array[@moondate.Date] = []
    let mut off = (target_wd - jan1.weekday() + 7) % 7
    while off < total {
      all.push(jan1.plus_days(off))
      off = off + 7
    }
    match nw.nth {
      None =>
        for dt in all {
          out.push(dt)
        }
      Some(n) => {
        let idx = if n > 0 { n - 1 } else { all.length() + n }
        if idx >= 0 && idx < all.length() {
          out.push(all[idx])
        }
      }
    }
  }
  out
}

///|
fn expand_yearly_greg(
  rule : RRule,
  year : Int32,
  dtstart : @moondate.Date,
) -> Array[@moondate.Date] {
  let raw : Array[@moondate.Date] = []
  let skip = if rule.rscale is Some(_) { rule.skip } else { Omit }
  if rule.byyearday.length() > 0 {
    let total = days_in_year(year)
    let jan1 : @moondate.Date = { year, month: 1, day: 1, }
    for yd in rule.byyearday {
      let target = if yd > 0 { yd } else { total + 1 + yd }
      if target >= 1 && target <= total {
        raw.push(jan1.plus_days(target - 1))
      }
    }
  } else if rule.byweekno.length() > 0 {
    let total_w = weeks_in_year(year, rule.wkst)
    let w1 = week1_start(year, rule.wkst)
    for w in rule.byweekno {
      let target = if w > 0 { w } else { total_w + 1 + w }
      if target >= 1 && target <= total_w {
        let ws = w1.plus_days((target - 1) * 7)
        for off = 0; off < 7; off = off + 1 {
          let dt = ws.plus_days(off)
          if rule.byday.length() > 0 {
            if matches_byday_plain(rule.byday, dt) {
              raw.push(dt)
            }
          } else if dt.weekday() == dtstart.weekday() {
            raw.push(dt)
          }
        }
      }
    }
  } else if rule.bymonth.length() > 0 {
    for ms in rule.bymonth {
      if ms.leap || ms.month < 1 || ms.month > 12 {
        continue
      }
      if rule.bymonthday.length() > 0 {
        for md in rule.bymonthday {
          match resolve_greg_day(year, ms.month, md, skip) {
            Some(dt) => raw.push(dt)
            None => ()
          }
        }
      } else if rule.byday.length() > 0 {
        for dt in expand_byday_in_month(year, ms.month, rule.byday) {
          raw.push(dt)
        }
      } else {
        match resolve_greg_day(year, ms.month, dtstart.day, skip) {
          Some(dt) => raw.push(dt)
          None => ()
        }
      }
    }
  } else if rule.bymonthday.length() > 0 {
    for md in rule.bymonthday {
      match resolve_greg_day(year, dtstart.month, md, skip) {
        Some(dt) => raw.push(dt)
        None => ()
      }
    }
  } else if rule.byday.length() > 0 {
    for dt in expand_byday_in_year(year, rule.byday) {
      raw.push(dt)
    }
  } else {
    match resolve_greg_day(year, dtstart.month, dtstart.day, skip) {
      Some(dt) => raw.push(dt)
      None => ()
    }
  }
  filter_dates(
    rule,
    raw,
    check_byday_plain=rule.bymonthday.length() > 0 ||
      rule.byyearday.length() > 0,
  )
}

///|
fn expand_monthly_greg(
  rule : RRule,
  year : Int32,
  month : Int32,
  dtstart : @moondate.Date,
) -> Array[@moondate.Date] {
  if !matches_bymonth_greg(rule.bymonth, month) {
    return []
  }
  let skip = if rule.rscale is Some(_) { rule.skip } else { Omit }
  let raw : Array[@moondate.Date] = []
  if rule.bymonthday.length() > 0 {
    for md in rule.bymonthday {
      match resolve_greg_day(year, month, md, skip) {
        Some(dt) => raw.push(dt)
        None => ()
      }
    }
  } else if rule.byday.length() > 0 {
    for dt in expand_byday_in_month(year, month, rule.byday) {
      raw.push(dt)
    }
  } else {
    match resolve_greg_day(year, month, dtstart.day, skip) {
      Some(dt) => raw.push(dt)
      None => ()
    }
  }
  filter_dates(rule, raw, check_byday_plain=rule.bymonthday.length() > 0)
}

///|
fn expand_weekly_greg(
  rule : RRule,
  week_start : @moondate.Date,
  dtstart : @moondate.Date,
) -> Array[@moondate.Date] {
  let raw : Array[@moondate.Date] = []
  for off = 0; off < 7; off = off + 1 {
    let dt = week_start.plus_days(off)
    if rule.byday.length() > 0 {
      if matches_byday_plain(rule.byday, dt) {
        raw.push(dt)
      }
    } else if dt.weekday() == dtstart.weekday() {
      raw.push(dt)
    }
  }
  filter_dates(rule, raw, check_byday_plain=false)
}

///|
fn filter_dates(
  rule : RRule,
  raw : Array[@moondate.Date],
  check_byday_plain~ : Bool,
) -> Array[@moondate.Date] {
  let out : Array[@moondate.Date] = []
  for dt in raw {
    if rule.skip == Omit && !matches_bymonth_greg(rule.bymonth, dt.month) {
      continue
    }
    if rule.byyearday.length() > 0 && !matches_byyearday(rule.byyearday, dt) {
      continue
    }
    if rule.byweekno.length() > 0 &&
      !matches_byweekno(rule.byweekno, dt, rule.wkst) {
      continue
    }
    if rule.bymonthday.length() > 0 &&
      rule.skip == Omit &&
      !matches_bymonthday(rule.bymonthday, dt) {
      continue
    }
    if check_byday_plain && !matches_byday_plain(rule.byday, dt) {
      continue
    }
    out.push(dt)
  }
  sort_unique_dates(out)
}

///|
fn sort_unique_dates(xs : Array[@moondate.Date]) -> Array[@moondate.Date] {
  if xs.length() <= 1 {
    return xs
  }
  xs.sort()
  let out : Array[@moondate.Date] = []
  for d in xs {
    if out.length() == 0 || out[out.length() - 1] != d {
      out.push(d)
    }
  }
  out
}
