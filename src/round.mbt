// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// The length rounded to the smallest unit asked for.
///
/// A length in hours or less is a count of time, so it is divided. A length in
/// days, weeks, months or years is not: an hour is sixty minutes wherever it
/// falls, but a month is twenty-eight to thirty-one days depending on where it
/// starts, so the candidates either side have to be placed on a calendar and
/// `start` is the date they are placed from.
///
///     let from = @moondate.Date::new(2022, 1, 1)
///     let length = @moondate.Period::new(years=1, months=11, days=24)
///     assert_eq(
///       length.round(smallest_unit=@moondate.TimeUnit::Months, rounding=@moondate.Rounding::Expand, start=from).to_string(),
///       "P2Y",
///     )
pub fn Period::round(
  self : Period,
  smallest_unit~ : TimeUnit,
  increment~ : Int64 = 1L,
  rounding~ : Rounding = HalfExpand,
  start? : Date,
) -> Period raise Refused {
  checked(self)
  let largest = {
    let stated = largest_of(self)
    if smallest_unit.order() > stated.order() {
      smallest_unit
    } else {
      stated
    }
  }
  step_checked(smallest_unit, increment, largest)
  if self.is_zero() {
    return self
  }
  let answer = match start {
    Some(date) => {
      let destination = lands_on(date, self)
      let exact = balanced(date, self, largest)
      rounded_from(
        date, exact, destination, largest, smallest_unit, increment, rounding,
      )
    }
    None =>
      if self.has_date() || !smallest_unit.is_exact() {
        raise Malformed(
          "a length in days, weeks, months or years needs the date it starts from",
        )
      } else {
        let whole = landing_of_clock(self)
        balanced_from(
          round_landing(
            whole,
            smallest_unit.nanos().unwrap() * increment,
            rounding,
          ),
          largest,
        )
      }
  }
  checked(answer)
  answer
}

///|
fn round_landing(value : Landing, step : Int64, rounding : Rounding) -> Landing {
  if step <= 1L {
    return value
  }
  let rest = value.nanos % step
  if rest == 0L {
    return value
  }
  let down = { days: value.days, nanos: value.nanos - rest, }
  let up = landing_of(down.days, down.nanos + step)
  let negative = value.is_negative()
  let twice = rest * 2L
  let over = twice > step
  let tie = twice == step
  let raise_up = match rounding {
    Ceil => true
    Floor => false
    Expand => !negative
    Trunc => negative
    HalfCeil => over || tie
    HalfFloor => over
    HalfExpand => if tie { !negative } else { over }
    HalfTrunc => if tie { negative } else { over }
    HalfEven =>
      if tie {
        if step == day_of_nanos {
          value.days % 2L != 0L
        } else {
          down.nanos / step % 2L != 0L
        }
      } else {
        over
      }
  }
  if raise_up {
    up
  } else {
    down
  }
}

///|
fn round_landing_days(
  value : Landing,
  increment : Int64,
  rounding : Rounding,
) -> Landing raise Refused {
  if increment <= 1L && value.nanos == 0L {
    return value
  }
  if increment > largest_field {
    raise Malformed("the increment is more than a length holds")
  }
  let down = landing_of(floor_div(value.days, increment) * increment, 0L)
  if value.nanos == 0L && value.days == down.days {
    return value
  }
  let up = landing_of(down.days + increment, 0L)
  let negative = value.is_negative()
  let distance_down = landing_of(value.days - down.days, value.nanos)
  let distance_up = landing_of(up.days - value.days, -value.nanos)
  let nearer_up = distance_down.compare(distance_up) > 0
  let tie = distance_down.compare(distance_up) == 0
  let raise_up = match rounding {
    Ceil => true
    Floor => false
    Expand => !negative
    Trunc => negative
    HalfCeil => if tie { !negative } else { nearer_up }
    HalfFloor => if tie { negative } else { nearer_up }
    HalfExpand => if tie { !negative } else { nearer_up }
    HalfTrunc => if tie { negative } else { nearer_up }
    HalfEven => if tie { down.days / increment % 2L != 0L } else { nearer_up }
  }
  if raise_up {
    up
  } else {
    down
  }
}

///|
fn window_nanos(from : Landing, to : Landing) -> Int64? {
  let days = to.days - from.days
  if days > 106_751L || days < -106_751L {
    return None
  }
  Some(days * day_of_nanos + to.nanos - from.nanos)
}

///|
fn fraction_within(at : Landing, from : Landing, to : Landing) -> Double {
  let numerator = window_nanos(from, at).unwrap_or(0L)
  if numerator == 0L {
    return 0.0
  }
  let denominator = window_nanos(from, to).unwrap_or(0L)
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
fn ratio_within(at : Landing, from : Landing, to : Landing) -> Double {
  window_nanos(from, at).unwrap_or(0L).to_double() /
  window_nanos(from, to).unwrap_or(1L).to_double()
}

///|
fn at_a_half(value : Double) -> Bool {
  let rest = value % 1.0
  (if rest < 0.0 { -rest } else { rest }) == 0.5
}

///|
fn steps_rounded(steps : Double, rounding : Rounding) -> Int64 {
  let answer = match rounding {
    Floor => steps.floor()
    HalfFloor => if at_a_half(steps) { steps.floor() } else { steps.round() }
    Ceil => steps.ceil()
    HalfCeil => if at_a_half(steps) { steps.ceil() } else { steps.round() }
    Trunc => steps.trunc()
    HalfTrunc => if at_a_half(steps) { steps.trunc() } else { steps.round() }
    Expand => if steps < 0.0 { steps.floor() } else { steps.ceil() }
    HalfExpand => if steps < 0.0 { -(-steps).round() } else { steps.round() }
    HalfEven =>
      if at_a_half(steps) {
        let whole = steps.trunc()
        whole + whole % 2.0
      } else {
        steps.round()
      }
  }
  answer.to_int64()
}

///|
fn length_rounded(
  value : Double,
  increment : Int64,
  rounding : Rounding,
) -> Int64 {
  steps_rounded(value / increment.to_double(), rounding) * increment
}

///|
fn rounded_from(
  start : Date,
  exact : Period,
  destination : Landing,
  largest : TimeUnit,
  unit : TimeUnit,
  increment : Int64,
  rounding : Rounding,
) -> Period raise Refused {
  let sign = exact.sign()
  if sign == 0 {
    return exact
  }
  if unit.order() <= Days.order() {
    let whole = landing_of(exact.days, 0L).plus(landing_of_clock(exact))
    let rounded = if unit == Days {
      round_landing_days(whole, increment, rounding)
    } else {
      round_landing(whole, unit.nanos().unwrap() * increment, rounding)
    }
    let fields = balanced_from(
      rounded,
      if largest.order() > Days.order() {
        Days
      } else {
        largest
      },
    )
    let length = {
      ..exact,
      days: fields.days,
      hours: fields.hours,
      minutes: fields.minutes,
      seconds: fields.seconds,
      nanos: fields.nanos,
    }
    let moved = if sign > 0 {
      rounded.days > whole.days
    } else {
      rounded.days < whole.days
    }
    if moved && unit != Weeks {
      let landed = destination.plus(rounded).minus(whole)
      return carried_from(start, sign, length, landed, unit, largest)
    }
    return length
  }
  let folded = match unit {
    Weeks => { ..exact, weeks: exact.weeks + exact.days / 7L, }
    _ => exact
  }
  let base = shorter_than(folded, unit)
  let truncated = field_of(folded, unit) / increment * increment
  let step = increment * sign.to_int64()
  let lower_at = lands_on(start, with_field_of(base, unit, truncated))
  let upper_at = lands_on(start, with_field_of(base, unit, truncated + step))
  let inside = if step > 0L {
    lower_at.compare(destination) <= 0 && destination.compare(upper_at) <= 0
  } else {
    upper_at.compare(destination) <= 0 && destination.compare(lower_at) <= 0
  }
  let lower = if inside { truncated } else { truncated + step }
  let lower_at = if inside { lower_at } else { upper_at }
  let upper = lower + step
  let upper_at = lands_on(start, with_field_of(base, unit, upper))
  let fraction = fraction_within(destination, lower_at, upper_at)
  let total = lower.to_double() + fraction * step.to_double()
  let rounded = length_rounded(total, increment, rounding)
  let answer = with_field_of(base, unit, rounded)
  if rounded != truncated && unit != Weeks {
    carried_from(
      start,
      sign,
      answer,
      if rounded == upper {
        upper_at
      } else {
        lower_at
      },
      unit,
      largest,
    )
  } else {
    answer
  }
}

///|
fn carried_from(
  start : Date,
  sign : Int32,
  length : Period,
  landed : Landing,
  unit : TimeUnit,
  largest : TimeUnit,
) -> Period raise Refused {
  let mut length = length
  let mut order = (if unit.order() < Days.order() { Days } else { unit }).order() +
    1
  let top = largest.order()
  while order <= top {
    let bigger = unit_of_order(order)
    if bigger != Weeks || largest == Weeks {
      let taller = with_field_of(
        shorter_than(length, bigger),
        bigger,
        field_of(length, bigger) + sign.to_int64(),
      )
      let reaches = lands_on(start, taller)
      let towards = landed.compare(reaches)
      if towards != 0 && towards != sign {
        break
      }
      length = taller
    }
    order = order + 1
  }
  length
}
