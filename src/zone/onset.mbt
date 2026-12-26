// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// The day a daylight-saving rule changes the clocks on, as POSIX TZ strings
/// write it.
#derive(Eq, Hash, Debug, ToJson, FromJson)
pub(all) enum Onset {
  /// `Mm.w.d`: the `d`th weekday of the `w`th week of month `m`, week 5 being the
  /// last one however many it has.
  MonthWeekDay(month~ : Int32, week~ : Int32, weekday~ : Int32)
  /// `Jn`: day `n` of the year, counting February the twenty-eighth every year, so
  /// a leap day never shifts it.
  Julian(n~ : Int32)
  /// `n`: day `n` of the year, counting from zero and including February the
  /// twenty-ninth, so a leap day does shift it.
  Days(n~ : Int32)
}

///|
pub extend Onset with Debug::{to_repr}

///|
pub extend Onset with Eq::{not_equal, equal}

///|
pub extend Onset with Hash::{hash, hash_combine}

///|
pub extend Onset with ToJson::{to_json}

///|
pub extend Onset with FromJson::{from_json}

///|
/// When a change happens: which day, and how long after local midnight.
///
/// The seconds can pass a day — Ireland's rules once changed the clocks at
/// twenty-five hundred hours — because a rule is read as "so many hours after the
/// start of that day", not as a time of day.
#derive(Eq, Hash, Debug, ToJson, FromJson)
pub(all) struct ClockRule {
  onset : Onset
  seconds : Int32
}

///|
pub extend ClockRule with Debug::{to_repr}

///|
pub extend ClockRule with Eq::{not_equal, equal}

///|
pub extend ClockRule with Hash::{hash, hash_combine}

///|
pub extend ClockRule with ToJson::{to_json}

///|
pub extend ClockRule with FromJson::{from_json}

///|
fn instant_of(rule : ClockRule, year : Int32, before : Int32) -> Int64 {
  let day = day_of(rule.onset, year)
  day.days().to_int64() * 86400L + rule.seconds.to_int64() - before.to_int64()
}

///|
fn day_of(onset : Onset, year : Int32) -> @moondate.Date {
  let jan1 : @moondate.Date = { year, month: 1, day: 1, }
  match onset {
    MonthWeekDay(month~, week~, weekday~) => {
      let first : @moondate.Date = { year, month, day: 1, }
      let mut day = 1 + (weekday - first.weekday() + 7) % 7 + (week - 1) * 7
      let last = @moondate.length(year, month)
      while day > last {
        day = day - 7
      }
      { year, month, day, }
    }
    Julian(n~) => {
      let shift = if n >= 60 && @moondate.leap(year) { 1 } else { 0 }
      jan1.plus_days(n - 1 + shift)
    }
    Days(n~) => jan1.plus_days(n)
  }
}

///|
fn year_of(epoch : Int64) -> Int32 {
  @moondate.Date::of_days((epoch / 86400L).to_int()).year
}

///|
fn offset_of(
  s : String,
  from : Int32,
  what : String,
) -> (Int32, Int32) raise Refused {
  let mut i = from
  let mut sign = 1
  if at(s, i) == '-' {
    sign = -1
    i = i + 1
  } else if at(s, i) == '+' {
    i = i + 1
  }
  let (hours, next) = number_of(s, i, what)
  i = next
  let mut minutes = 0
  let mut seconds = 0
  if at(s, i) == ':' {
    let (value, next) = number_of(s, i + 1, what)
    minutes = value
    i = next
    if at(s, i) == ':' {
      let (value, next) = number_of(s, i + 1, what)
      seconds = value
      i = next
    }
  }
  if hours > 167 || minutes > 59 || seconds > 59 {
    raise Malformed(
      kind="a POSIX TZ offset: hours, minutes and seconds",
      at=from,
    )
  }
  (sign * (hours * 3600 + minutes * 60 + seconds), i)
}

///|
fn clock_rule_of(s : String, from : Int32) -> (ClockRule, Int32) raise Refused {
  let mut i = from
  let onset = match at(s, i) {
    'M' => {
      let (month, after) = number_of(s, i + 1, "a Mm.w.d month")
      if at(s, after) != '.' {
        raise Malformed(kind="a POSIX TZ onset: Mm.w.d", at=after)
      }
      let (week, after) = number_of(s, after + 1, "a Mm.w.d week")
      if at(s, after) != '.' {
        raise Malformed(kind="a POSIX TZ onset: Mm.w.d", at=after)
      }
      let (weekday, after) = number_of(s, after + 1, "a Mm.w.d weekday")
      if month < 1 || month > 12 {
        raise Malformed(kind="a POSIX TZ onset: a month of 1 to 12", at=from)
      }
      if week < 1 || week > 5 {
        raise Malformed(kind="a POSIX TZ onset: a week of 1 to 5", at=from)
      }
      if weekday > 6 {
        raise Malformed(kind="a POSIX TZ onset: a weekday of 0 to 6", at=from)
      }
      i = after
      MonthWeekDay(month~, week~, weekday~)
    }
    'J' => {
      let (n, after) = number_of(s, i + 1, "a Jn day")
      if n < 1 || n > 365 {
        raise Malformed(kind="a POSIX TZ onset: a Jn day of 1 to 365", at=from)
      }
      i = after
      Julian(n~)
    }
    _ => {
      let (n, after) = number_of(s, i, "a day of the year")
      if n > 365 {
        raise Malformed(kind="a POSIX TZ onset: a day of 0 to 365", at=from)
      }
      i = after
      Days(n~)
    }
  }
  let mut seconds = 7200
  if at(s, i) == '/' {
    let (value, after) = offset_of(s, i + 1, "a POSIX TZ time of day")
    seconds = value
    i = after
  }
  ({ onset, seconds, }, i)
}

///|
fn number_of(
  s : String,
  from : Int32,
  what : String,
) -> (Int32, Int32) raise Refused {
  let mut i = from
  let mut out = 0
  while i < s.length() && at(s, i) >= '0' && at(s, i) <= '9' {
    out = out * 10 + (at(s, i).to_int() - 48)
    i = i + 1
  }
  if i == from {
    raise Malformed(kind=what, at=from)
  }
  (out, i)
}

///|
fn is_letter(c : Char) -> Bool {
  (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')
}

///|
fn at(s : String, i : Int32) -> Char {
  if i >= 0 && i < s.length() {
    s[i].unsafe_to_char()
  } else {
    ' '
  }
}

///|
fn posix_offset(east : Int32) -> String {
  let west = -east
  let sign = if west < 0 { "-" } else { "" }
  sign + posix_duration(if west < 0 { -west } else { west })
}

///|
fn posix_duration(seconds : Int32) -> String {
  let hh = seconds / 3600
  let mm = seconds % 3600 / 60
  let ss = seconds % 60
  let head = hh.to_string()
  if ss != 0 {
    head + ":" + two(mm) + ":" + two(ss)
  } else if mm != 0 {
    head + ":" + two(mm)
  } else {
    head
  }
}

///|
fn two(n : Int32) -> String {
  if n < 10 {
    "0" + n.to_string()
  } else {
    n.to_string()
  }
}

///|
fn posix_clock_rule(rule : ClockRule) -> String {
  let head = match rule.onset {
    MonthWeekDay(month~, week~, weekday~) =>
      "M" +
      month.to_string() +
      "." +
      week.to_string() +
      "." +
      weekday.to_string()
    Julian(n~) => "J" + n.to_string()
    Days(n~) => n.to_string()
  }
  if rule.seconds == 7200 {
    head
  } else {
    let sign = if rule.seconds < 0 { "-" } else { "" }
    head +
    "/" +
    sign +
    posix_duration(if rule.seconds < 0 { -rule.seconds } else { rule.seconds })
  }
}
