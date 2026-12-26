// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Lazy period-by-period evaluator with DST fold resolution and step-budget guard.

///|
priv struct Cursor {
  rule : RRule
  start : @zone.ZonedDateTime
  fold : @zone.Fold
  max_steps : Int32
  start_cal : @cal.CalDate?
  mut step : Int32
  mut emitted : Int32
  mut done : Bool
  mut exceeded : Bool
  mut buffer : Array[@zone.ZonedDateTime]
  mut buf_idx : Int32
}

///|
fn make_cursor(
  rule : RRule,
  start : @zone.ZonedDateTime,
  fold : @zone.Fold,
  max_steps : Int32,
) -> Cursor {
  let start_cal = match rule.rscale {
    Some(cal) =>
      if cal != @cal.Iso8601 && cal != @cal.Gregory {
        Some(@cal.from_iso(start.date(), cal))
      } else {
        None
      }
    None => None
  }
  let empty_count = match rule.count {
    Some(0) => true
    _ => false
  }
  {
    rule,
    start,
    fold,
    max_steps,
    start_cal,
    step: 0,
    emitted: 0,
    done: empty_count,
    exceeded: false,
    buffer: [],
    buf_idx: 0,
  }
}

///|
fn step_period(cur : Cursor) -> Array[(@moondate.Date, @moondate.Time)] {
  let r = cur.rule
  let sd = cur.start.date()
  let st = cur.start.time()
  let k = cur.step
  cur.step = cur.step + 1
  let offset = k * r.interval
  match r.freq {
    Yearly => {
      let dates = match (r.rscale, cur.start_cal) {
        (Some(cal), Some(sc)) =>
          expand_yearly_rscale(r, cal, sc.era, sc.era_year + offset, sc)
        _ => expand_yearly_greg(r, sd.year + offset, sd)
      }
      combine_dates_times(r, dates, st)
    }
    Monthly => {
      let total_m = sd.year * 12 + (sd.month - 1) + offset
      let y = floor_div32(total_m, 12)
      let m = total_m - y * 12 + 1
      let dates = expand_monthly_greg(r, y, m, sd)
      combine_dates_times(r, dates, st)
    }
    Weekly => {
      let off0 = (sd.weekday() - r.wkst.to_sunday0() + 7) % 7
      let w0 = sd.plus_days(-off0)
      let dates = expand_weekly_greg(r, w0.plus_days(offset * 7), sd)
      combine_dates_times(r, dates, st)
    }
    Daily => {
      let dt = sd.plus_days(offset)
      let dates = filter_dates(r, [dt], check_byday_plain=true)
      combine_dates_times(r, dates, st)
    }
    Hourly | Minutely | Secondly => step_subdaily(r, sd, st, offset)
  }
}

///|
fn Cursor::next_item(self : Cursor) -> @zone.ZonedDateTime? {
  while !self.done {
    if self.buf_idx < self.buffer.length() {
      let item = self.buffer[self.buf_idx]
      self.buf_idx = self.buf_idx + 1
      match self.rule.until {
        Some(u) =>
          if until_passed(u, item, self.fold) {
            self.done = true
            return None
          }
        None => ()
      }
      self.emitted = self.emitted + 1
      match self.rule.count {
        Some(c) => if self.emitted >= c { self.done = true }
        None => ()
      }
      return Some(item)
    }
    if self.step >= self.max_steps {
      self.done = true
      self.exceeded = true
      return None
    }
    let pairs = step_period(self)
    let tz = self.start.zone()
    let next_buf : Array[@zone.ZonedDateTime] = []
    for pair in pairs {
      let (d, t) = pair
      let ep : Int64? = Some(tz.epoch(d, t, fold=self.fold)) catch { _ => None }
      match ep {
        Some(e) => {
          let zdt = @zone.ZonedDateTime::from_unix(e, nano=t.nano, zone=tz)
          if zdt >= self.start {
            next_buf.push(zdt)
          }
        }
        None => ()
      }
    }
    if next_buf.length() == 0 {
      match self.rule.until {
        Some(u) =>
          if period_past_until(self, u) {
            self.done = true
            return None
          }
        None => ()
      }
    }
    self.buffer = next_buf
    self.buf_idx = 0
  }
  None
}

///|
fn period_past_until(cur : Cursor, u : Until) -> Bool {
  let limit_date = match u {
    DateOnly(d) => d
    Local(d, _) => d
    Utc(inst) =>
      match inst.to_moment() {
        @moondate.Zoned(date~, ..) => date.plus_days(2)
        _ => return false
      }
  }
  let sd = cur.start.date()
  let off = cur.step * cur.rule.interval
  match cur.rule.freq {
    Yearly => sd.year + off > limit_date.year + 1
    Monthly => {
      let total = sd.year * 12 + (sd.month - 1) + off
      floor_div32(total, 12) > limit_date.year + 1
    }
    Weekly => sd.plus_days(off * 7 - 7) > limit_date
    Daily => sd.plus_days(off) > limit_date
    _ => false
  }
}

///|
/// Lazily iterate DST-aware occurrences of `self` starting from `start`.
///
/// Stops at `COUNT`, `UNTIL`, or the step budget from `config` / `max_steps`.
pub fn RRule::iter(
  self : RRule,
  start : @zone.ZonedDateTime,
  fold? : @zone.Fold,
  config? : @moondate.DateConfig,
  max_steps? : Int32,
) -> Iter[@zone.ZonedDateTime] {
  let (f, budget) = resolve_opts(fold, config, max_steps)
  let cur = make_cursor(self, start, f, budget)
  Iter(fn() { cur.next_item() })
}

///|
/// Materialize all occurrences of `self`, raising `Refused::Exceeded` if the
/// step budget is exhausted before `COUNT` or `UNTIL` terminates the series.
pub fn RRule::all(
  self : RRule,
  start : @zone.ZonedDateTime,
  fold? : @zone.Fold,
  config? : @moondate.DateConfig,
  max_steps? : Int32,
) -> Array[@zone.ZonedDateTime] raise Refused {
  let (f, budget) = resolve_opts(fold, config, max_steps)
  let cur = make_cursor(self, start, f, budget)
  let out : Array[@zone.ZonedDateTime] = []
  while true {
    match cur.next_item() {
      Some(zdt) => out.push(zdt)
      None => break
    }
  }
  if cur.exceeded {
    raise Exceeded(steps=budget)
  }
  out
}

///|
/// Return all occurrences between `after` and `before` (exclusive by default,
/// or inclusive when `inclusive=true`).
pub fn RRule::between(
  self : RRule,
  start : @zone.ZonedDateTime,
  after~ : @zone.ZonedDateTime,
  before~ : @zone.ZonedDateTime,
  inclusive~ : Bool = false,
  fold? : @zone.Fold,
  config? : @moondate.DateConfig,
  max_steps? : Int32,
) -> Array[@zone.ZonedDateTime] raise Refused {
  let (f, budget) = resolve_opts(fold, config, max_steps)
  let cur = make_cursor(self, start, f, budget)
  let out : Array[@zone.ZonedDateTime] = []
  while true {
    match cur.next_item() {
      None => break
      Some(zdt) =>
        if inclusive {
          if zdt > before {
            break
          }
          if zdt >= after {
            out.push(zdt)
          }
        } else {
          if zdt >= before {
            break
          }
          if zdt > after {
            out.push(zdt)
          }
        }
    }
  }
  if cur.exceeded {
    raise Exceeded(steps=budget)
  }
  out
}

///|
/// First occurrence after `dt` (or at-or-after when `inclusive=true`).
pub fn RRule::after(
  self : RRule,
  start : @zone.ZonedDateTime,
  dt : @zone.ZonedDateTime,
  inclusive~ : Bool = false,
  fold? : @zone.Fold,
  config? : @moondate.DateConfig,
  max_steps? : Int32,
) -> @zone.ZonedDateTime? raise Refused {
  let (f, budget) = resolve_opts(fold, config, max_steps)
  let cur = make_cursor(self, start, f, budget)
  while true {
    match cur.next_item() {
      None => break
      Some(zdt) =>
        if (inclusive && zdt >= dt) || (!inclusive && zdt > dt) {
          return Some(zdt)
        }
    }
  }
  if cur.exceeded {
    raise Exceeded(steps=budget)
  }
  None
}

///|
/// Last occurrence before `dt` (or at-or-before when `inclusive=true`).
pub fn RRule::before(
  self : RRule,
  start : @zone.ZonedDateTime,
  dt : @zone.ZonedDateTime,
  inclusive~ : Bool = false,
  fold? : @zone.Fold,
  config? : @moondate.DateConfig,
  max_steps? : Int32,
) -> @zone.ZonedDateTime? raise Refused {
  let (f, budget) = resolve_opts(fold, config, max_steps)
  let cur = make_cursor(self, start, f, budget)
  let mut last : @zone.ZonedDateTime? = None
  while true {
    match cur.next_item() {
      None => break
      Some(zdt) =>
        if (inclusive && zdt > dt) || (!inclusive && zdt >= dt) {
          return last
        } else {
          last = Some(zdt)
        }
    }
  }
  if cur.exceeded {
    raise Exceeded(steps=budget)
  }
  last
}
