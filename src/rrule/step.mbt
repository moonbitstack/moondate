// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Sub-daily expansion, time expansion, `BYSETPOS`, and `UNTIL` helpers.

///|
fn resolve_opts(
  fold : @zone.Fold?,
  config : @moondate.DateConfig?,
  max_steps : Int32?,
) -> (@zone.Fold, Int32) {
  let base = config.unwrap_or(@moondate.date_config)
  let resolved = @moondate.DateConfig::resolve(
    config=base,
    rrule_max_steps?=max_steps,
  )
  let f = match fold {
    Some(x) => x
    None => @zone.Fold::from_config(resolved.fold)
  }
  let budget = if resolved.rrule_max_steps > 0 {
    resolved.rrule_max_steps
  } else {
    100000
  }
  (f, budget)
}

///|
fn until_passed(
  u : Until,
  zdt : @zone.ZonedDateTime,
  fold : @zone.Fold,
) -> Bool {
  match u {
    Utc(inst) => zdt.to_instant() > inst
    Local(d, t) => {
      let limit_ep : Int64? = Some(zdt.zone().epoch(d, t, fold~)) catch {
        _ => None
      }
      match limit_ep {
        Some(ep) => zdt.epoch() > ep || (zdt.epoch() == ep && zdt.nanos() > 0)
        None => zdt.date() > d || (zdt.date() == d && zdt.time() > t)
      }
    }
    DateOnly(d) => zdt.date() > d
  }
}

///|
fn expand_times(
  rule : RRule,
  start_time : @moondate.Time,
) -> Array[@moondate.Time] {
  let hs = sort_unique_ints(
    if rule.byhour.length() > 0 {
      rule.byhour
    } else {
      [start_time.hour]
    },
  )
  let ms = sort_unique_ints(
    if rule.byminute.length() > 0 {
      rule.byminute
    } else {
      [start_time.minute]
    },
  )
  let ss = sort_unique_ints(
    if rule.bysecond.length() > 0 {
      rule.bysecond
    } else {
      [start_time.second]
    },
  )
  let out : Array[@moondate.Time] = []
  for h in hs {
    for m in ms {
      for s in ss {
        out.push({ hour: h, minute: m, second: s, nano: start_time.nano, })
      }
    }
  }
  out
}

///|
fn sort_unique_ints(xs : Array[Int32]) -> Array[Int32] {
  let copy : Array[Int32] = []
  for x in xs {
    copy.push(x)
  }
  copy.sort()
  let out : Array[Int32] = []
  for x in copy {
    if out.length() == 0 || out[out.length() - 1] != x {
      out.push(x)
    }
  }
  out
}

///|
fn apply_bysetpos(
  candidates : Array[(@moondate.Date, @moondate.Time)],
  bysetpos : Array[Int32],
) -> Array[(@moondate.Date, @moondate.Time)] {
  if bysetpos.length() == 0 {
    return candidates
  }
  let n = candidates.length()
  let picked : Array[Int32] = []
  for pos in bysetpos {
    let idx = if pos > 0 { pos - 1 } else { n + pos }
    if idx >= 0 && idx < n {
      picked.push(idx)
    }
  }
  let unique = sort_unique_ints(picked)
  let out : Array[(@moondate.Date, @moondate.Time)] = []
  for idx in unique {
    out.push(candidates[idx])
  }
  out
}

///|
fn combine_dates_times(
  rule : RRule,
  dates : Array[@moondate.Date],
  start_time : @moondate.Time,
) -> Array[(@moondate.Date, @moondate.Time)] {
  if dates.length() == 0 {
    return []
  }
  let times = expand_times(rule, start_time)
  let raw : Array[(@moondate.Date, @moondate.Time)] = []
  for d in dates {
    for t in times {
      raw.push((d, t))
    }
  }
  apply_bysetpos(raw, rule.bysetpos)
}

///|
fn step_subdaily(
  rule : RRule,
  sd : @moondate.Date,
  st : @moondate.Time,
  offset : Int32,
) -> Array[(@moondate.Date, @moondate.Time)] {
  let base_sec = sd.days().to_int64() * 86400L +
    (st.hour * 3600 + st.minute * 60 + st.second).to_int64()
  let delta = match rule.freq {
    Hourly => offset.to_int64() * 3600L
    Minutely => offset.to_int64() * 60L
    _ => offset.to_int64()
  }
  let total = base_sec + delta
  let day_num = floor_div64(total, 86400L)
  let rem = (total - day_num * 86400L).to_int()
  let epoch_day : @moondate.Date = { year: 1970, month: 1, day: 1, }
  let dt = epoch_day.plus_days(day_num.to_int())
  if filter_dates(rule, [dt], check_byday_plain=true).length() == 0 {
    return []
  }
  let h0 = rem / 3600
  let m0 = rem / 60 % 60
  let s0 = rem % 60
  if rule.byhour.length() > 0 && !has_int(rule.byhour, h0) {
    return []
  }
  let mins = match rule.freq {
    Hourly =>
      if rule.byminute.length() > 0 {
        sort_unique_ints(rule.byminute)
      } else {
        [m0]
      }
    _ =>
      if rule.byminute.length() > 0 && !has_int(rule.byminute, m0) {
        return []
      } else {
        [m0]
      }
  }
  let secs = match rule.freq {
    Hourly | Minutely =>
      if rule.bysecond.length() > 0 {
        sort_unique_ints(rule.bysecond)
      } else {
        [s0]
      }
    _ =>
      if rule.bysecond.length() > 0 && !has_int(rule.bysecond, s0) {
        return []
      } else {
        [s0]
      }
  }
  let raw : Array[(@moondate.Date, @moondate.Time)] = []
  for m in mins {
    for s in secs {
      raw.push((dt, { hour: h0, minute: m, second: s, nano: st.nano, }))
    }
  }
  apply_bysetpos(raw, rule.bysetpos)
}

///|
fn floor_div32(n : Int32, d : Int32) -> Int32 {
  let q = n / d
  if n % d < 0 {
    q - 1
  } else {
    q
  }
}

///|
fn floor_div64(n : Int64, d : Int64) -> Int64 {
  let q = n / d
  if n % d < 0L {
    q - 1L
  } else {
    q
  }
}

///|
fn week1_start(year : Int32, wkst : Weekday) -> @moondate.Date {
  let jan1 : @moondate.Date = { year, month: 1, day: 1, }
  let offset = (jan1.weekday() - wkst.to_sunday0() + 7) % 7
  if offset <= 3 {
    jan1.plus_days(-offset)
  } else {
    jan1.plus_days(7 - offset)
  }
}

///|
fn weeks_in_year(year : Int32, wkst : Weekday) -> Int32 {
  (week1_start(year + 1, wkst).days() - week1_start(year, wkst).days()) / 7
}

///|
fn week_no_of(date : @moondate.Date, wkst : Weekday) -> (Int32, Int32) {
  let d = date.days()
  let w1_next = week1_start(date.year + 1, wkst).days()
  if d >= w1_next {
    return (date.year + 1, 1)
  }
  let w1_curr = week1_start(date.year, wkst).days()
  if d < w1_curr {
    let w1_prev = week1_start(date.year - 1, wkst).days()
    return (date.year - 1, (d - w1_prev) / 7 + 1)
  }
  (date.year, (d - w1_curr) / 7 + 1)
}
