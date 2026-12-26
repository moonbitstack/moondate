// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// The instant `span` later, in the same zone.
///
/// The span is added to the point on the line, not to the reading: a day added
/// here is the instant a day later, and if a change falls in between, the reading
/// moves across it. That is what a duration means for an instant, and the one
/// thing that keeps a span added the same however it is split.
pub fn ZonedDateTime::plus(
  self : ZonedDateTime,
  span : @moondate.Span,
) -> ZonedDateTime {
  let total = self.epoch * 1_000_000_000L + self.nano.to_int64() + span.nanos
  let epoch = floor_div(total, 1_000_000_000L)
  let nano = (total - epoch * 1_000_000_000L).to_int()
  { epoch, nano, tz: self.tz, }
}

///|
/// The instant `span` earlier, in the same zone.
pub fn ZonedDateTime::minus(
  self : ZonedDateTime,
  span : @moondate.Span,
) -> ZonedDateTime {
  self.plus(span.neg())
}

///|
/// The instant `days` later, in the same zone.
pub fn ZonedDateTime::plus_days(
  self : ZonedDateTime,
  days : Int64,
) -> ZonedDateTime {
  self.plus(@moondate.Span::of(@moondate.day, days))
}

///|
/// The instant `months` later, in the same zone.
///
/// A month is a calendar step, so the reading is moved rather than the instant:
/// the same day of the month, clamped to one that exists, is read in the month
/// `months` later, and the offset that was in force is kept if it still is.
/// Across a change the result is not the old instant plus a fixed number of days,
/// because that is not what a month is.
pub fn ZonedDateTime::plus_months(
  self : ZonedDateTime,
  months : Int64,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
) -> ZonedDateTime raise Refused {
  let d = self.date().plus_months(months.to_int())
  let t = self.time()
  let epoch = place(d, t, self.tz, Some(self.offset()), offset~, fold~)
  { epoch, nano: self.nano, tz: self.tz, }
}

///|
/// A period added to an instant, the way a calendar adds one.
///
/// The date part is added to the wall clock and read back in the zone, so a day
/// added across a change is a day on the calendar and not twenty-four hours; the
/// clock part is added to the instant, because an hour is an hour wherever it
/// falls. That split is what makes `add(day)` and `add(24 hours)` different
/// answers in most of the world, and both of them right.
pub fn ZonedDateTime::add(
  self : ZonedDateTime,
  period : @moondate.Period,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
  overflow~ : @moondate.Overflow = Constrain,
) -> ZonedDateTime raise Refused {
  if period.has_mixed_sign() {
    raise Missing(text="the fields of the period do not run the same way")
  }
  let (date, time) = wall_of(self)
  let date_only : @moondate.Period = {
    ..@moondate.zero,
    years: period.years,
    months: period.months,
    weeks: period.weeks,
    days: period.days,
  }
  let moved = date.add(date_only, overflow~) catch { e => raise BadDate(e) }
  let epoch = instant_at(self, moved, time, offset~, fold~)
  let total = epoch * 1_000_000_000L +
    self.nano.to_int64() +
    period.span().nanos
  let seconds = floor_div(total, 1_000_000_000L)
  let nano = (total - seconds * 1_000_000_000L).to_int()
  { epoch: seconds, nano, tz: self.tz, }
}

///|
/// A period taken away: the same as [`add`] with every field negated, which is
/// not the same as taking the instant back by the span the period holds.
pub fn ZonedDateTime::subtract(
  self : ZonedDateTime,
  period : @moondate.Period,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
  overflow~ : @moondate.Overflow = Constrain,
) -> ZonedDateTime raise Refused {
  self.add(period.neg(), offset~, fold~, overflow~)
}

///|
/// The instant moved to the nearest multiple of a unit, in this zone.
///
/// A day is the one unit whose length is not fixed: on the day the clocks change
/// it is short or long, and rounding to it means the day the zone is having, so
/// the two boundaries are the start of that day and the start of the next one.
/// Every other unit is a count of time, and rounds the instant itself.
pub fn ZonedDateTime::round(
  self : ZonedDateTime,
  smallest_unit~ : @moondate.TimeUnit,
  increment~ : Int64 = 1L,
  rounding~ : @moondate.Rounding = HalfExpand,
) -> ZonedDateTime raise Refused {
  if increment < 1L {
    raise Missing(text="the increment is not a positive number")
  }
  check_increment(smallest_unit, increment)
  if rank(smallest_unit) >= 7 {
    raise Missing(
      text="a week, a month and a year are not lengths an instant rounds to",
    )
  }
  if smallest_unit == Days {
    let (date, _) = wall_of(self)
    let length = day_length(self.tz, date)
    if length <= 0L {
      raise Missing(text="the day this reading is in has no length")
    }
  }
  self.rounded(smallest_unit~, increment~, rounding~)
}

///|
fn check_increment(
  unit : @moondate.TimeUnit,
  increment : Int64,
) -> Unit raise Refused {
  let limit = match unit {
    Hours => 24L
    Minutes | Seconds => 60L
    Millis | Micros | Nanos => 1000L
    _ => 1L
  }
  if unit == Days {
    if increment != 1L {
      raise Missing(text="a day is not stepped by more than one")
    }
    return
  }
  if rank(unit) >= 7 {
    return
  }
  if increment >= limit || limit % increment != 0L {
    raise Missing(text="the increment does not divide the unit it steps by")
  }
}

///|
fn day_length(tz : Tz, date : @moondate.Date) -> Int64 {
  (
    instant_compatible(tz, date.plus_days(1), @moondate.midnight) -
    instant_compatible(tz, date, @moondate.midnight)
  ) *
  1_000_000_000L
}

///|
fn ZonedDateTime::rounded(
  self : ZonedDateTime,
  smallest_unit~ : @moondate.TimeUnit,
  increment~ : Int64,
  rounding~ : @moondate.Rounding,
) -> ZonedDateTime {
  if rank(smallest_unit) >= 7 {
    return self
  }
  if smallest_unit == Days {
    let (date, _) = wall_of(self)
    let start = instant_compatible(self.tz, date, @moondate.midnight)
    let length = day_length(self.tz, date)
    if length <= 0L {
      return self
    }
    let step = length * increment
    let total = (self.epoch - start) * 1_000_000_000L + self.nano.to_int64()
    let rounded = @moondate.round_increment(total, step, rounding)
    return {
      epoch: start + rounded / 1_000_000_000L,
      nano: (rounded % 1_000_000_000L).to_int(),
      tz: self.tz,
    }
  }
  self.snap(smallest_unit.nanos().unwrap() * increment, rounding~)
}

///|
fn ZonedDateTime::snap(
  self : ZonedDateTime,
  step : Int64,
  rounding~ : @moondate.Rounding,
) -> ZonedDateTime {
  let day = 86_400_000_000_000L
  if step <= 1L {
    return self
  }
  let (date, time) = wall_of(self)
  let landed = @moondate.round_increment(time.nanos(), step, rounding)
  let (moved, rest) = if landed >= day {
    (date.plus_days(1), landed - day)
  } else if landed < 0L {
    (date.plus_days(-1), landed + day)
  } else {
    (date, landed)
  }
  let seconds = rest / 1_000_000_000L
  let clock = @moondate.Time::new(
    (seconds / 3600L).to_int(),
    (seconds / 60L % 60L).to_int(),
    second=(seconds % 60L).to_int(),
    nano=(rest % 1_000_000_000L).to_int(),
  ) catch {
    _ => @moondate.midnight
  }
  {
    epoch: instant_compatible(self.tz, moved, clock),
    nano: (rest % 1_000_000_000L).to_int(),
    tz: self.tz,
  }
}

///|
fn floor_div(n : Int64, d : Int64) -> Int64 {
  let q = n / d
  if n % d < 0L {
    q - 1L
  } else {
    q
  }
}

///|
fn carried(
  origin : Origin,
  sign : Int32,
  length : @moondate.Period,
  destination : Int64,
  unit : @moondate.TimeUnit,
  largest : @moondate.TimeUnit,
) -> @moondate.Period raise Refused {
  let mut length = length
  let mut step = rank(if rank(unit) < rank(Days) { Days } else { unit }) + 1
  let top = rank(largest)
  while step <= top {
    let bigger = unit_at(step)
    if bigger != Weeks || largest == Weeks {
      let taller = with_field(
        below(length, bigger),
        bigger,
        field_of(length, bigger) + sign.to_int64(),
      )
      let lands = lands_at(origin, taller)
      let towards = if destination > lands {
        1
      } else if destination < lands {
        -1
      } else {
        0
      }
      if towards != 0 && towards != sign {
        break
      }
      length = taller
    }
    step = step + 1
  }
  length
}
