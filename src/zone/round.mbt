// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
priv struct Origin {
  value : ZonedDateTime
  date : @moondate.Date
  time : @moondate.Time
}

///|
fn origin_of(value : ZonedDateTime) -> Origin {
  let (date, time) = wall_of(value)
  { value, date, time, }
}

///|
fn lands_at(origin : Origin, period : @moondate.Period) -> Int64 raise Refused {
  if !period.has_date() {
    return 0L
  }
  let date = origin.date
    .plus_months((period.years * 12L + period.months).to_int())
    .plus_days((period.weeks * 7L + period.days).to_int())
  let epoch = origin.value.tz.epoch(date, origin.time)
  let seconds = epoch - origin.value.epoch
  if seconds > longest_span || seconds < -longest_span {
    raise Range(text="the length is longer than a count of nanoseconds holds")
  }
  seconds * 1_000_000_000L
}

///|
fn clock_nanos(period : @moondate.Period) -> Int64 {
  period.hours * 3_600_000_000_000L +
  period.minutes * 60_000_000_000L +
  period.seconds * 1_000_000_000L +
  period.nanos
}

///|
fn below(
  period : @moondate.Period,
  unit : @moondate.TimeUnit,
) -> @moondate.Period {
  match unit {
    Years =>
      {
        ..period,
        months: 0L,
        weeks: 0L,
        days: 0L,
        hours: 0L,
        minutes: 0L,
        seconds: 0L,
        nanos: 0L,
      }
    Months =>
      {
        ..period,
        weeks: 0L,
        days: 0L,
        hours: 0L,
        minutes: 0L,
        seconds: 0L,
        nanos: 0L,
      }
    Weeks =>
      { ..period, days: 0L, hours: 0L, minutes: 0L, seconds: 0L, nanos: 0L, }
    Days => { ..period, hours: 0L, minutes: 0L, seconds: 0L, nanos: 0L, }
    Hours => { ..period, minutes: 0L, seconds: 0L, nanos: 0L, }
    Minutes => { ..period, seconds: 0L, nanos: 0L, }
    Seconds => { ..period, nanos: 0L, }
    Millis => { ..period, nanos: period.nanos - period.nanos % 1_000_000L, }
    Micros => { ..period, nanos: period.nanos - period.nanos % 1_000L, }
    Nanos => period
  }
}

///|
fn field_of(period : @moondate.Period, unit : @moondate.TimeUnit) -> Int64 {
  match unit {
    Years => period.years
    Months => period.months
    Weeks => period.weeks
    Days => period.days
    Hours => period.hours
    Minutes => period.minutes
    Seconds => period.seconds
    Millis => period.nanos / 1_000_000L
    Micros => period.nanos / 1_000L
    Nanos => period.nanos
  }
}

///|
fn with_field(
  period : @moondate.Period,
  unit : @moondate.TimeUnit,
  value : Int64,
) -> @moondate.Period {
  match unit {
    Years => { ..period, years: value, }
    Months => { ..period, months: value, }
    Weeks => { ..period, weeks: value, }
    Days => { ..period, days: value, }
    Hours => { ..period, hours: value, }
    Minutes => { ..period, minutes: value, }
    Seconds => { ..period, seconds: value, }
    Millis => { ..period, nanos: value * 1_000_000L, }
    Micros => { ..period, nanos: value * 1_000L, }
    Nanos => { ..period, nanos: value, }
  }
}

///|
fn unit_at(rank : Int32) -> @moondate.TimeUnit {
  match rank {
    0 => Nanos
    1 => Micros
    2 => Millis
    3 => Seconds
    4 => Minutes
    5 => Hours
    6 => Days
    7 => Weeks
    8 => Months
    _ => Years
  }
}

///|
fn sign_of(n : Int64) -> Int32 {
  if n > 0L {
    1
  } else if n < 0L {
    -1
  } else {
    0
  }
}

///|
fn fraction_of(at : Int64, from : Int64, to : Int64) -> Double {
  let numerator = at - from
  if numerator == 0L {
    return 0.0
  }
  let denominator = to - from
  let far = if numerator < 0L { -numerator } else { numerator }
  let wide = if denominator < 0L { -denominator } else { denominator }
  let sense = if (numerator < 0L) == (denominator < 0L) { 1.0 } else { -1.0 }
  if far <= wide {
    if far == wide {
      return sense
    }
    let twice = far * 2L
    let half = if twice > wide {
      1.0
    } else if twice < wide {
      -1.0
    } else {
      0.0
    }
    sense * (0.5 + half / 5.0)
  } else {
    numerator.to_double() / denominator.to_double()
  }
}

///|
fn is_half(value : Double) -> Bool {
  let rest = value % 1.0
  (if rest < 0.0 { -rest } else { rest }) == 0.5
}

///|
fn round_steps(steps : Double, rounding : @moondate.Rounding) -> Int64 {
  let answer = match rounding {
    Floor => steps.floor()
    HalfFloor => if is_half(steps) { steps.floor() } else { steps.round() }
    Ceil => steps.ceil()
    HalfCeil => if is_half(steps) { steps.ceil() } else { steps.round() }
    Trunc => steps.trunc()
    HalfTrunc => if is_half(steps) { steps.trunc() } else { steps.round() }
    Expand => if steps < 0.0 { steps.floor() } else { steps.ceil() }
    HalfExpand => if steps < 0.0 { -(-steps).round() } else { steps.round() }
    HalfEven =>
      if is_half(steps) {
        let whole = steps.trunc()
        whole + whole % 2.0
      } else {
        steps.round()
      }
  }
  answer.to_int64()
}

///|
fn round_length(
  value : Double,
  increment : Int64,
  rounding : @moondate.Rounding,
) -> Int64 {
  round_steps(value / increment.to_double(), rounding) * increment
}

///|
fn nudge_relative(
  origin : Origin,
  sign : Int32,
  length : @moondate.Period,
  destination : Int64,
  unit : @moondate.TimeUnit,
  increment : Int64,
  rounding : @moondate.Rounding,
) -> (@moondate.Period, Int64, Bool) raise Refused {
  let length = match unit {
    Weeks => { ..length, weeks: length.weeks + length.days / 7L, }
    _ => length
  }
  let base = below(length, unit)
  let truncated = field_of(length, unit) / increment * increment
  let step = increment * sign.to_int64()
  let lower = truncated
  let lower_at = lands_at(origin, with_field(base, unit, lower))
  let upper_at = lands_at(origin, with_field(base, unit, lower + step))
  let inside = if step > 0L {
    lower_at <= destination && destination <= upper_at
  } else {
    upper_at <= destination && destination <= lower_at
  }
  let (lower, lower_at) = if inside {
    (lower, lower_at)
  } else {
    (lower + step, upper_at)
  }
  let upper = lower + step
  let upper_at = lands_at(origin, with_field(base, unit, upper))
  let fraction = fraction_of(destination, lower_at, upper_at)
  let total = lower.to_double() + fraction * step.to_double()
  let rounded = round_length(total, increment, rounding)
  (
    with_field(base, unit, rounded),
    if rounded == upper {
      upper_at
    } else {
      lower_at
    },
    rounded != truncated,
  )
}

///|
fn nudge_zoned_time(
  origin : Origin,
  sign : Int32,
  length : @moondate.Period,
  unit : @moondate.TimeUnit,
  increment : Int64,
  rounding : @moondate.Rounding,
) -> (@moondate.Period, Int64, Bool) raise Refused {
  let step = unit.nanos().unwrap() * increment
  let clock = clock_nanos(length)
  let rounded = @moondate.round_increment(clock, step, rounding)
  let dated = below(length, Hours)
  let here = lands_at(origin, dated)
  let there = lands_at(origin, { ..dated, days: dated.days + sign.to_int64(), })
  let span = there - here
  if sign_of(span) != sign {
    raise Missing(text="the day this length falls in has no length")
  }
  let beyond = rounded - span
  let (moved, clock) = if beyond != 0L && sign_of(beyond) != sign {
    (0L, rounded)
  } else {
    (sign.to_int64(), @moondate.round_increment(beyond, step, rounding))
  }
  let clock = balance(clock, Hours)
  (
    {
      ..dated,
      days: dated.days + moved,
      hours: clock.hours,
      minutes: clock.minutes,
      seconds: clock.seconds,
      nanos: clock.nanos,
    },
    (if moved == 0L { here } else { there }) + clock_nanos(clock),
    moved != 0L,
  )
}

///|
fn nudge_uniform_time(
  length : @moondate.Period,
  destination : Int64,
  largest : @moondate.TimeUnit,
  unit : @moondate.TimeUnit,
  increment : Int64,
  rounding : @moondate.Rounding,
) -> (@moondate.Period, Int64, Bool) raise Refused {
  let day = 86_400_000_000_000L
  if length.days > longest_span / day || length.days < -longest_span / day {
    raise Range(text="the length is longer than a count of nanoseconds holds")
  }
  let whole = length.days * day + clock_nanos(length)
  let rounded = @moondate.round_increment(
    whole,
    unit.nanos().unwrap() * increment,
    rounding,
  )
  let grew = sign_of(rounded / day - whole / day) == sign_of(whole)
  let fields = balance(
    rounded,
    if rank(largest) > rank(Days) {
      Days
    } else {
      largest
    },
  )
  (
    {
      ..length,
      days: fields.days,
      hours: fields.hours,
      minutes: fields.minutes,
      seconds: fields.seconds,
      nanos: fields.nanos,
    },
    destination + (rounded - whole),
    grew,
  )
}

///|
fn round_difference(
  origin : Origin,
  destination : Int64,
  exact : @moondate.Period,
  largest : @moondate.TimeUnit,
  unit : @moondate.TimeUnit,
  rounding : @moondate.Rounding,
  increment : Int64,
) -> @moondate.Period raise Refused {
  let sign = exact.sign()
  if sign == 0 {
    return exact
  }
  let (answer, landed, grew) = if unit.is_exact() {
    if rank(largest) >= rank(Days) {
      nudge_zoned_time(origin, sign, exact, unit, increment, rounding)
    } else {
      nudge_uniform_time(exact, destination, largest, unit, increment, rounding)
    }
  } else {
    nudge_relative(origin, sign, exact, destination, unit, increment, rounding)
  }
  if grew && unit != Weeks {
    carried(origin, sign, answer, landed, unit, largest)
  } else {
    answer
  }
}
