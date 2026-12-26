// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// A length measured on a calendar rather than on a clock, represented as whole
// days plus nanoseconds into the day so lengths of millions of years stay exact.

///|
/// The nanoseconds a day holds, which a plain calendar always has.
let day_of_nanos : Int64 = 86_400_000_000_000L

///|
/// The largest value a field of a length may hold: 2^32 - 1.
let largest_field : Int64 = 4_294_967_295L

///|
/// The largest number of seconds the clock part of a length may hold: 2^53.
let largest_seconds : Int64 = 9_007_199_254_740_992L

///|
/// The days 2^53 seconds reaches.
let reach_in_days : Int64 = 104_249_991_374L

///|
/// The years a date can name, both ways from the epoch.
let longest_year : Int64 = 5_877_641L

///|
/// `n` divided by `d`, rounded down, so the remainder is never negative.
fn floor_div(n : Int64, d : Int64) -> Int64 {
  let q = n / d
  if n % d < 0L {
    q - 1L
  } else {
    q
  }
}

///|
/// Where a length lands, counted in whole days from the date it started on and
/// nanoseconds into the day (`0 <= nanos < day_of_nanos`).
priv struct Landing {
  days : Int64
  nanos : Int64
}

///|
fn landing_of(days : Int64, nanos : Int64) -> Landing {
  let carried = floor_div(nanos, day_of_nanos)
  { days: days + carried, nanos: nanos - carried * day_of_nanos, }
}

///|
fn landing_of_nanos(total : Int64) -> Landing {
  landing_of(0L, total)
}

///|
fn landing_of_field(n : Int64, per : Int64, unit_nanos : Int64) -> Landing {
  let whole = floor_div(n, per)
  landing_of(whole, (n - whole * per) * unit_nanos)
}

///|
fn Landing::plus(self : Landing, other : Landing) -> Landing {
  landing_of(self.days + other.days, self.nanos + other.nanos)
}

///|
fn Landing::minus(self : Landing, other : Landing) -> Landing {
  landing_of(self.days - other.days, self.nanos - other.nanos)
}

///|
fn landing_of_clock(length : Period) -> Landing {
  landing_of_field(length.hours, 24L, 3_600_000_000_000L)
  .plus(landing_of_field(length.minutes, 1_440L, 60_000_000_000L))
  .plus(landing_of_field(length.seconds, 86_400L, 1_000_000_000L))
  .plus(landing_of_nanos(length.nanos))
}

///|
fn Landing::compare(self : Landing, other : Landing) -> Int32 {
  if self.days < other.days {
    -1
  } else if self.days > other.days {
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
fn Landing::is_negative(self : Landing) -> Bool {
  self.days < 0L
}

///|
fn Landing::as_nanos(self : Landing) -> Int64? {
  let reach = 106_751L
  if self.days > reach || self.days < -reach {
    return None
  }
  Some(self.days * day_of_nanos + self.nanos)
}

///|
/// A date moved by whole months and whole days, honoring `overflow` for days
/// beyond the end of the resulting month.
fn shifted(
  start : Date,
  months : Int64,
  days : Int64,
  overflow~ : Overflow = Constrain,
) -> Date raise Refused {
  let total = start.year.to_int64() * 12L +
    (start.month - 1).to_int64() +
    months
  let year = floor_div(total, 12L)
  if year > longest_year || year < -longest_year {
    raise Malformed("the length reaches past the years a date can name")
  }
  let month = total - year * 12L + 1L
  let last = length(year.to_int(), month.to_int())
  let landed_day = if start.day > last {
    match overflow {
      Constrain => last
      Reject => raise Range(field="day", got=start.day, low=1, high=last)
    }
  } else {
    start.day
  }
  let landed = { year: year.to_int(), month: month.to_int(), day: landed_day, }
  let at = landed.days().to_int64() + days
  if at > 2_147_483_647L || at < -2_147_483_648L {
    raise Malformed("the length reaches past the days a date can name")
  }
  Date::of_days(at.to_int())
}

///|
fn lands_on(start : Date, length : Period) -> Landing raise Refused {
  let clock = landing_of_clock(length)
  let (carried, rest) = truncated(clock)
  let moved = shifted(
    start,
    length.years * 12L + length.months,
    length.weeks * 7L + length.days + carried,
  )
  landing_of(moved.days().to_int64() - start.days().to_int64(), rest)
}

///|
fn balanced(
  start : Date,
  length : Period,
  largest : TimeUnit,
) -> Period raise Refused {
  let clock = landing_of_clock(length)
  let (carried, rest) = truncated(clock)
  let moved = shifted(
    start,
    length.years * 12L + length.months,
    length.weeks * 7L + length.days + carried,
  )
  if largest.order() <= Hours.order() {
    return balanced_from(lands_on(start, length), largest)
  }
  let dates = start.until(moved, largest_unit=largest)
  let fields = balanced_from(landing_of(0L, rest), Hours)
  {
    ..dates,
    hours: fields.hours,
    minutes: fields.minutes,
    seconds: fields.seconds,
    nanos: fields.nanos,
  }
}

///|
fn truncated(clock : Landing) -> (Int64, Int64) {
  if clock.nanos == 0L {
    (clock.days, 0L)
  } else if clock.is_negative() {
    (clock.days + 1L, clock.nanos - day_of_nanos)
  } else {
    (clock.days, clock.nanos)
  }
}

///|
fn balanced_from(total : Landing, largest : TimeUnit) -> Period raise Refused {
  let negative = total.is_negative()
  let sign = if negative { -1L } else { 1L }
  let mut days = if negative { -total.days } else { total.days }
  let mut nanos = total.nanos
  if negative && nanos != 0L {
    days = days - 1L
    nanos = day_of_nanos - nanos
  }
  let top = largest.order()
  if top < 6 {
    let unit = largest.nanos().unwrap()
    let per_day = day_of_nanos / unit
    if days > reach_in_days / per_day {
      raise Malformed("the length is more than a field of it can state")
    }
    let count = days * per_day + nanos / unit
    let rest = nanos % unit
    let fields = spread(count, rest, top)
    return {
      years: 0L,
      months: 0L,
      weeks: 0L,
      days: 0L,
      hours: fields.hours * sign,
      minutes: fields.minutes * sign,
      seconds: fields.seconds * sign,
      nanos: fields.nanos * sign,
    }
  }
  let hours = nanos / 3_600_000_000_000L
  nanos = nanos % 3_600_000_000_000L
  let minutes = nanos / 60_000_000_000L
  nanos = nanos % 60_000_000_000L
  let seconds = nanos / 1_000_000_000L
  nanos = nanos % 1_000_000_000L
  {
    years: 0L,
    months: 0L,
    weeks: 0L,
    days: days * sign,
    hours: hours * sign,
    minutes: minutes * sign,
    seconds: seconds * sign,
    nanos: nanos * sign,
  }
}

///|
fn spread(count : Int64, rest : Int64, top : Int32) -> Period {
  let mut rest = rest
  let mut hours = 0L
  let mut minutes = 0L
  let mut seconds = 0L
  if top >= 5 {
    hours = count
    minutes = rest / 60_000_000_000L
    rest = rest % 60_000_000_000L
    seconds = rest / 1_000_000_000L
    rest = rest % 1_000_000_000L
  } else if top >= 4 {
    minutes = count
    seconds = rest / 1_000_000_000L
    rest = rest % 1_000_000_000L
  } else if top >= 3 {
    seconds = count
  } else {
    rest = count * 1_000_000L + rest
  }
  {
    years: 0L,
    months: 0L,
    weeks: 0L,
    days: 0L,
    hours,
    minutes,
    seconds,
    nanos: rest,
  }
}

///|
fn checked(length : Period) -> Unit raise Refused {
  for
    (n, name) in [
      (length.years, "years"),
      (length.months, "months"),
      (length.weeks, "weeks"),
    ] {
    if n > largest_field || n < -largest_field {
      raise Malformed("\{name} is past the largest a field of a length holds")
    }
  }
  let clock = landing_of(length.days, 0L).plus(landing_of_clock(length))
  let days = if clock.days < 0L { -clock.days } else { clock.days }
  if days > reach_in_days {
    raise Malformed("the length is more than a duration holds")
  }
  if days == reach_in_days {
    let seconds = clock.days * 86_400L + clock.nanos / 1_000_000_000L
    if seconds >= largest_seconds || seconds <= -largest_seconds {
      raise Malformed("the length is more than a duration holds")
    }
  }
}

///|
/// The whole length as a count of one unit: how many days, or hours, a length is.
///
/// The answer is a fraction when the unit does not divide the length, which is
/// why it is a number rather than a count: eleven months is 0.91 of a year, and
/// the number of days in it depends on the date it started. A length with a date
/// part needs `start`, and an exact unit does not.
///
///     let length = @moondate.Period::parse("PT1H30M")
///     assert_eq(length.total(unit=@moondate.TimeUnit::Hours), 1.5)
pub fn Period::total(
  self : Period,
  unit~ : TimeUnit,
  start? : Date,
) -> Double raise Refused {
  checked(self)
  if !self.has_date() && unit.is_exact() {
    let whole = landing_of_clock(self)
    let per_day = day_of_nanos / unit.nanos().unwrap()
    return whole.days.to_double() * per_day.to_double() +
      whole.nanos.to_double() / unit.nanos().unwrap().to_double()
  }
  let date = match start {
    Some(date) => date
    None =>
      raise Malformed(
        "a length in days, weeks, months or years needs the date it starts from",
      )
  }
  let destination = lands_on(date, self)
  if unit.is_exact() {
    let per_day = day_of_nanos / unit.nanos().unwrap()
    return destination.days.to_double() * per_day.to_double() +
      destination.nanos.to_double() / unit.nanos().unwrap().to_double()
  }
  if self.is_zero() {
    return 0.0
  }
  let exact = balanced(date, self, unit)
  let whole = field_of(exact, unit)
  let base = shorter_than(exact, unit)
  let lower_at = lands_on(date, with_field_of(base, unit, whole))
  let step = if exact.sign() < 0 { -1L } else { 1L }
  let upper_at = lands_on(date, with_field_of(base, unit, whole + step))
  let fraction = ratio_within(destination, lower_at, upper_at)
  whole.to_double() + fraction * step.to_double()
}

///|
/// Two lengths ordered by how long they are.
///
/// A length in hours or less is a count of nanoseconds and needs nothing else. A
/// length with days, months or years in it is only a length once it has a date to
/// start from, and two lengths of eleven months can be different numbers of days
/// from different dates — which is the whole reason this takes one.
///
///     let short = @moondate.Period::parse("P1M")
///     let long = @moondate.Period::parse("P31D")
///     assert_eq(short.compare(long, start=@moondate.Date::new(2024, 2, 1)), -1)
pub fn Period::compare(
  self : Period,
  other : Period,
  start? : Date,
) -> Int32 raise Refused {
  checked(self)
  checked(other)
  if !self.has_date() && !other.has_date() {
    return landing_of_clock(self).compare(landing_of_clock(other))
  }
  let date = match start {
    Some(date) => date
    None =>
      raise Malformed(
        "a length in days, weeks, months or years needs the date it starts from",
      )
  }
  lands_on(date, self).compare(lands_on(date, other))
}
