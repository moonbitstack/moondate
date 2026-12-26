// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// An expression, in the five-field form crontab(5) defines or the six-field form
/// that puts seconds in front.
///
/// ```text
/// ┌───────────── second (0-59, six-field form only)
/// │ ┌───────────── minute (0-59)
/// │ │ ┌───────────── hour (0-23)
/// │ │ │ ┌───────────── day of month (1-31, L, L-n, nW, LW)
/// │ │ │ │ ┌───────────── month (1-12 or JAN-DEC)
/// │ │ │ │ │ ┌───────────── day of week (0-7 or SUN-SAT, dL, d#n)
/// * * * * * *
/// ```
///
/// Each field takes `*`, a number, a range `a-b`, a step `*/n` or `a-b/n`, and a
/// comma-separated list of those. `?` reads as `*`, which is how a scheduler
/// spells the day field it is not using.
///
/// The shorthands `@yearly`, `@annually`, `@monthly`, `@weekly`, `@daily`,
/// `@midnight` and `@hourly` are the ones crontab(5) lists. `@reboot` is not here:
/// it names an event rather than a time, and this package answers when something
/// fires, not why.
pub fn parse(expr : StringView) -> Cron raise Refused {
  let text = expr.to_owned()
  let short = match trim(text).to_lower() {
    "@yearly" | "@annually" => Some("0 0 1 1 *")
    "@monthly" => Some("0 0 1 * *")
    "@weekly" => Some("0 0 * * 0")
    "@daily" | "@midnight" => Some("0 0 * * *")
    "@hourly" => Some("0 * * * *")
    _ => None
  }
  let fields = split(
    match short {
      Some(s) => s
      None => text
    },
  )
  let (sec, rest) = match fields.length() {
    5 => (bit64(0), 0)
    6 => (field64(fields[0], 0, 59, "second"), 1)
    n => raise Fields(got=n)
  }
  let (days, day_rules) = parse_dom(fields[rest + 2])
  let (weekdays, week_rules) = parse_dow(fields[rest + 4])
  {
    seconds: sec,
    minutes: field64(fields[rest], 0, 59, "minute"),
    hours: field(fields[rest + 1], 0, 23, "hour"),
    days,
    months: month(fields[rest + 3]),
    weekdays,
    star_day: is_star(fields[rest + 2]),
    star_week: is_star(fields[rest + 4]),
    day_rules,
    week_rules,
  }
}

///|
fn is_star(s : String) -> Bool {
  s == "*" || s == "?"
}

///|
fn parse_dom(s : String) -> (Int32, Array[DayRule]) raise Refused {
  let mut bits = 0
  let rules : Array[DayRule] = []
  for part in split_on(s, ',') {
    let up = part.to_upper()
    if up == "L" {
      rules.push(LastDay)
    } else if up == "LW" {
      rules.push(LastWeekday)
    } else if up.has_prefix("L-") {
      let off = value(up[2:].to_owned(), 1, 30, "day of month L-offset")
      rules.push(LastDayOffset(off))
    } else if up.has_suffix("W") && up.length() > 1 {
      let d = value(up[:up.length() - 1].to_owned(), 1, 31, "nearest weekday")
      rules.push(NearestWeekday(d))
    } else {
      let (from, to, step) = span(part, 1, 31, "day of month")
      for v = from; v <= to; v = v + step {
        bits = bits | (1 << v)
      }
    }
  }
  (bits, rules)
}

///|
fn parse_dow(s : String) -> (Int32, Array[WeekRule]) raise Refused {
  let replaced = names(s, day_names, 0)
  let mut bits = 0
  let rules : Array[WeekRule] = []
  for part in split_on(replaced, ',') {
    let up = part.to_upper()
    let hash = find(up, '#')
    if hash >= 0 {
      let raw_w = value(up[:hash].to_owned(), 0, 7, "day of week")
      let w = if raw_w == 7 { 0 } else { raw_w }
      let nth = value(up[hash + 1:].to_owned(), 1, 5, "nth weekday")
      rules.push(NthOfMonth(weekday=w, nth~))
    } else if up.has_suffix("L") && up.length() > 1 {
      let raw_w = value(
        up[:up.length() - 1].to_owned(),
        0,
        7,
        "last weekday of month",
      )
      let w = if raw_w == 7 { 0 } else { raw_w }
      rules.push(LastOfMonth(w))
    } else {
      let (from, to, step) = span(part, 0, 7, "day of week")
      for v = from; v <= to; v = v + step {
        bits = bits | (1 << (if v == 7 { 0 } else { v }))
      }
    }
  }
  (bits, rules)
}

///|
fn field(
  s : String,
  low : Int32,
  high : Int32,
  name : String,
) -> Int32 raise Refused {
  let mut out = 0
  for part in split_on(s, ',') {
    let (from, to, step) = span(part, low, high, name)
    for v = from; v <= to; v = v + step {
      out = out | (1 << v)
    }
  }
  out
}

///|
fn field64(
  s : String,
  low : Int32,
  high : Int32,
  name : String,
) -> Int64 raise Refused {
  let mut out = 0L
  for part in split_on(s, ',') {
    let (from, to, step) = span(part, low, high, name)
    for v = from; v <= to; v = v + step {
      out = out | (1L << v)
    }
  }
  out
}

///|
fn span(
  s : String,
  low : Int32,
  high : Int32,
  name : String,
) -> (Int32, Int32, Int32) raise Refused {
  let slash = find(s, '/')
  let head = if slash < 0 { s } else { s[0:slash].to_owned() }
  let step = if slash < 0 {
    1
  } else {
    let n = number(s[slash + 1:].to_owned(), name)
    if n < 1 {
      raise Range(field=name + " step", got=n, low=1, high~)
    }
    n
  }
  if is_star(head) {
    return (low, high, step)
  }
  let dash = find_from(head, '-', 1)
  if dash < 0 {
    let v = value(head, low, high, name)
    return if slash < 0 { (v, v, 1) } else { (v, high, step) }
  }
  let from = value(head[0:dash].to_owned(), low, high, name)
  let to = value(head[dash + 1:].to_owned(), low, high, name)
  if to < from {
    raise Malformed("\{name} range runs backwards: \{head}")
  }
  (from, to, step)
}

///|
fn value(
  s : String,
  low : Int32,
  high : Int32,
  name : String,
) -> Int32 raise Refused {
  let v = number(s, name)
  if v < low || v > high {
    raise Range(field=name, got=v, low~, high~)
  }
  v
}

///|
fn month(s : String) -> Int32 raise Refused {
  field(names(s, month_names, 1), 1, 12, "month")
}

///|
fn names(s : String, table : Array[String], base : Int32) -> String {
  let out = StringBuilder()
  let upper = s.to_upper()
  let mut i = 0
  while i < upper.length() {
    let mut hit = -1
    if i + 3 <= upper.length() {
      let three = upper[i:i + 3].to_owned()
      for k = 0; k < table.length(); k = k + 1 {
        if table[k] == three {
          hit = k
          break
        }
      }
    }
    if hit >= 0 {
      out.write_string((hit + base).to_string())
      i = i + 3
    } else {
      out.write_char(upper[i].unsafe_to_char())
      i = i + 1
    }
  }
  out.to_string()
}

///|
let month_names : Array[String] = [
  "JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC",
]

///|
let day_names : Array[String] = [
  "SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT",
]

///|
fn split(s : String) -> Array[String] {
  let out : Array[String] = []
  let sb = StringBuilder()
  for i = 0; i < s.length(); i = i + 1 {
    let c = s[i].to_int()
    if c == 0x20 || c == 0x09 {
      let piece = sb.to_string()
      if piece.length() > 0 {
        out.push(piece)
      }
      sb.reset()
    } else {
      sb.write_char(s[i].unsafe_to_char())
    }
  }
  let piece = sb.to_string()
  if piece.length() > 0 {
    out.push(piece)
  }
  out
}

///|
fn split_on(s : String, c : Char) -> Array[String] {
  let out : Array[String] = []
  let mut start = 0
  for i = 0; i <= s.length(); i = i + 1 {
    if i == s.length() || s[i].to_int() == c.to_int() {
      out.push(s[start:i].to_owned())
      start = i + 1
    }
  }
  out
}

///|
fn find(s : String, c : Char) -> Int32 {
  find_from(s, c, 0)
}

///|
fn find_from(s : String, c : Char, from : Int32) -> Int32 {
  for i = from; i < s.length(); i = i + 1 {
    if s[i].to_int() == c.to_int() {
      return i
    }
  }
  -1
}

///|
fn number(s : String, name : String) -> Int32 raise Refused {
  if s.length() == 0 {
    raise Malformed(name + " has an empty value")
  }
  let mut out = 0
  for i = 0; i < s.length(); i = i + 1 {
    let d = s[i].to_int()
    if d < 0x30 || d > 0x39 {
      raise Malformed(name + " is not a number: " + s)
    }
    out = out * 10 + (d - 0x30)
  }
  out
}

///|
fn trim(s : String) -> String {
  let mut a = 0
  let mut b = s.length()
  while a < b && (s[a].to_int() == 0x20 || s[a].to_int() == 0x09) {
    a = a + 1
  }
  while b > a && (s[b - 1].to_int() == 0x20 || s[b - 1].to_int() == 0x09) {
    b = b - 1
  }
  s[a:b].to_owned()
}
