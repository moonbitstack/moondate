// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// How far ahead of this value another one is, in the units asked for.
///
/// `largest_unit` is the biggest field the answer may use — a difference of
/// thirty days is `P1M` or `P30D` depending on it, and only the calendar can tell
/// which — and is an hour when left out, since an instant is a count of time
/// first. `smallest_unit` with `rounding` is how finely it is measured: a
/// difference of 25 hours is 1 day when asked for in days, and 2 when rounded up.
///
/// The answer's sign is the direction from this value to the other one.
pub fn ZonedDateTime::until(
  self : ZonedDateTime,
  other : ZonedDateTime,
  largest_unit? : @moondate.TimeUnit,
  smallest_unit? : @moondate.TimeUnit,
  rounding~ : @moondate.Rounding = Trunc,
  increment~ : Int64 = 1L,
) -> @moondate.Period raise Refused {
  difference(self, other, largest_unit?, smallest_unit?, rounding~, increment~)
}

///|
/// How far behind this value another one is.
///
/// The reading is [`until`]'s, negated: a difference is not symmetric in a
/// calendar — a month forward from the thirty-first of January lands on the
/// twenty-eighth of February, and the way back is thirty-one days — so the count
/// is taken from this value's side and then turned round, which is what makes
/// `a.since(b)` the negative of `a.until(b)`.
pub fn ZonedDateTime::since(
  self : ZonedDateTime,
  other : ZonedDateTime,
  largest_unit? : @moondate.TimeUnit,
  smallest_unit? : @moondate.TimeUnit,
  rounding~ : @moondate.Rounding = Trunc,
  increment~ : Int64 = 1L,
) -> @moondate.Period raise Refused {
  difference(
    self,
    other,
    largest_unit?,
    smallest_unit?,
    rounding=mirrored(rounding),
    increment~,
  ).neg()
}

///|
fn mirrored(rounding : @moondate.Rounding) -> @moondate.Rounding {
  match rounding {
    Ceil => Floor
    Floor => Ceil
    HalfCeil => HalfFloor
    HalfFloor => HalfCeil
    _ => rounding
  }
}

///|
fn largest_unit_of(
  largest_unit : @moondate.TimeUnit?,
  smallest_unit : @moondate.TimeUnit?,
) -> @moondate.TimeUnit raise Refused {
  match (largest_unit, smallest_unit) {
    (Some(largest), Some(smallest)) =>
      if rank(smallest) > rank(largest) {
        raise Range(text="the smallest unit is larger than the largest one")
      } else {
        largest
      }
    (Some(largest), None) => largest
    (None, Some(smallest)) =>
      if rank(smallest) > rank(Hours) {
        smallest
      } else {
        Hours
      }
    (None, None) => Hours
  }
}

///|
fn check_step(
  unit : @moondate.TimeUnit,
  increment : Int64,
  largest : @moondate.TimeUnit,
) -> Unit raise Refused {
  if increment < 1L {
    raise Range(text="the increment is not a positive number")
  }
  if !unit.is_exact() {
    if increment != 1L && unit != largest {
      raise Range(
        text="a calendar unit is stepped by one unless it is the whole answer",
      )
    }
    return
  }
  let limit = match unit {
    Hours => 24L
    Minutes | Seconds => 60L
    _ => 1000L
  }
  if increment >= limit || limit % increment != 0L {
    raise Range(text="the increment does not divide the unit it steps by")
  }
}

///|
fn difference(
  start : ZonedDateTime,
  end : ZonedDateTime,
  largest_unit? : @moondate.TimeUnit,
  smallest_unit? : @moondate.TimeUnit,
  rounding~ : @moondate.Rounding,
  increment~ : Int64,
) -> @moondate.Period raise Refused {
  if increment < 1L || increment > 1_000_000_000L {
    raise Range(text="the increment is not a number of steps a unit can take")
  }
  let largest = largest_unit_of(largest_unit, smallest_unit)
  if start.epoch == end.epoch && start.nano == end.nano {
    return @moondate.zero
  }
  let exact = difference_exact(start, end, largest)
  match smallest_unit {
    None => exact
    Some(unit) => {
      check_step(unit, increment, largest)
      if largest.is_exact() {
        let span = nanos_between(start, end)
        balance(
          @moondate.round_increment(
            span,
            unit.nanos().unwrap() * increment,
            rounding,
          ),
          largest,
        )
      } else {
        round_difference(
          origin_of(start),
          nanos_between(start, end),
          exact,
          largest,
          unit,
          rounding,
          increment,
        )
      }
    }
  }
}

///|
fn difference_exact(
  start : ZonedDateTime,
  end : ZonedDateTime,
  largest : @moondate.TimeUnit,
) -> @moondate.Period raise Refused {
  if largest.is_exact() {
    return balance_between(start, end, largest)
  }
  let sign = end.compare(start)
  if sign == 0 {
    return @moondate.zero
  }
  let (start_date, start_time) = wall_of(start)
  let (end_date, end_time) = wall_of(end)
  if start_date == end_date {
    return balance_between(start, end, Hours)
  }
  let mut correction = 0
  if (end_time.nanos() - start_time.nanos()) * sign.to_int64() < 0L {
    correction = 1
  }
  let limit = if sign > 0 { 2 } else { 1 }
  while true {
    let middle = end_date.plus_days(-correction * sign)
    let middle_epoch = start.tz.epoch(middle, start_time)
    let towards = apart_of(middle_epoch - start.epoch, 0L).compare(
      apart_between(start, end),
    )
    let reached = if sign > 0 { towards <= 0 } else { towards >= 0 }
    if correction == limit || reached {
      let dates = start_date.until(middle, largest_unit=largest)
      let rest = (end.epoch - middle_epoch) * 1_000_000_000L +
        end.nano.to_int64() -
        start.nano.to_int64()
      let time = balance(rest, Hours)
      return {
        years: dates.years,
        months: dates.months,
        weeks: dates.weeks,
        days: dates.days,
        hours: time.hours,
        minutes: time.minutes,
        seconds: time.seconds,
        nanos: time.nanos,
      }
    }
    correction = correction + 1
  }
  @moondate.zero
}

///|
fn rank(unit : @moondate.TimeUnit) -> Int32 {
  match unit {
    Nanos => 0
    Micros => 1
    Millis => 2
    Seconds => 3
    Minutes => 4
    Hours => 5
    Days => 6
    Weeks => 7
    Months => 8
    Years => 9
  }
}

///|
fn balance_between(
  start : ZonedDateTime,
  end : ZonedDateTime,
  largest : @moondate.TimeUnit,
) -> @moondate.Period raise Refused {
  let apart = apart_between(start, end)
  if rank(largest) < rank(Seconds) {
    match apart.as_nanos() {
      Some(total) => return balance(total, largest)
      None =>
        raise Range(
          text="the difference is longer than a count of nanoseconds holds",
        )
    }
  }
  if rank(largest) > rank(Days) {
    raise Range(text="the unit a difference is written in is a calendar one")
  }
  let negative = apart.seconds < 0L
  let sign = if negative { -1L } else { 1L }
  let mut seconds = if negative { -apart.seconds } else { apart.seconds }
  let mut nanos = apart.nanos
  if negative && nanos != 0L {
    seconds = seconds - 1L
    nanos = 1_000_000_000L - nanos
  }
  let days = seconds / 86_400L
  let rest = seconds % 86_400L
  let hours = rest / 3_600L
  let minutes = rest % 3_600L / 60L
  let seconds_field = rest % 60L
  if rank(largest) >= rank(Days) {
    {
      ..@moondate.zero,
      days: days * sign,
      hours: hours * sign,
      minutes: minutes * sign,
      seconds: seconds_field * sign,
      nanos: nanos * sign,
    }
  } else if largest == Hours {
    {
      ..@moondate.zero,
      hours: (days * 24L + hours) * sign,
      minutes: minutes * sign,
      seconds: seconds_field * sign,
      nanos: nanos * sign,
    }
  } else if largest == Minutes {
    {
      ..@moondate.zero,
      minutes: (days * 1_440L + hours * 60L + minutes) * sign,
      seconds: seconds_field * sign,
      nanos: nanos * sign,
    }
  } else {
    {
      ..@moondate.zero,
      seconds: (days * 86_400L + rest) * sign,
      nanos: nanos * sign,
    }
  }
}

///|
fn balance(total : Int64, largest : @moondate.TimeUnit) -> @moondate.Period {
  let sign = if total < 0L { -1L } else { 1L }
  let mut rest = if total < 0L { -total } else { total }
  let top = rank(largest)
  let mut days = 0L
  let mut hours = 0L
  let mut minutes = 0L
  let mut seconds = 0L
  if top >= 6 {
    days = rest / 86_400_000_000_000L
    rest = rest % 86_400_000_000_000L
  }
  if top >= 5 {
    hours = rest / 3_600_000_000_000L
    rest = rest % 3_600_000_000_000L
  }
  if top >= 4 {
    minutes = rest / 60_000_000_000L
    rest = rest % 60_000_000_000L
  }
  if top >= 3 {
    seconds = rest / 1_000_000_000L
    rest = rest % 1_000_000_000L
  }
  {
    years: 0L,
    months: 0L,
    weeks: 0L,
    days: days * sign,
    hours: hours * sign,
    minutes: minutes * sign,
    seconds: seconds * sign,
    nanos: rest * sign,
  }
}

///|
let longest_span : Int64 = 9_223_372_036L

///|
priv struct Apart {
  seconds : Int64
  nanos : Int64
}

///|
fn apart_of(seconds : Int64, nanos : Int64) -> Apart {
  let carried = floor_div(nanos, 1_000_000_000L)
  { seconds: seconds + carried, nanos: nanos - carried * 1_000_000_000L, }
}

///|
fn apart_between(start : ZonedDateTime, end : ZonedDateTime) -> Apart {
  apart_of(end.epoch - start.epoch, end.nano.to_int64() - start.nano.to_int64())
}

///|
fn Apart::compare(self : Apart, other : Apart) -> Int32 {
  if self.seconds < other.seconds {
    -1
  } else if self.seconds > other.seconds {
    1
  } else if self.nanos < other.nanos {
    -1
  } else if self.nanos > other.nanos {
    1
  } else {
    0
  }
}

///|
fn Apart::as_nanos(self : Apart) -> Int64? {
  if self.seconds > longest_span || self.seconds < -longest_span {
    None
  } else {
    Some(self.seconds * 1_000_000_000L + self.nanos)
  }
}

///|
fn nanos_between(
  start : ZonedDateTime,
  end : ZonedDateTime,
) -> Int64 raise Refused {
  match apart_between(start, end).as_nanos() {
    Some(nanos) => nanos
    None =>
      raise Range(
        text="the difference is longer than a count of nanoseconds holds",
      )
  }
}
