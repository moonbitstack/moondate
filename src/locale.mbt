// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Locale-specific month, weekday, and meridiem names for `strftime` and
/// `strptime`, enabling upper layers such as `mooni18n` to plug in translated
/// calendar tables without modifying the parser or formatter.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct LocaleNames {
  months_short : Array[String]
  months_long : Array[String]
  weekdays_short : Array[String]
  weekdays_long : Array[String]
  am : String
  pm : String
}

///|
pub extend LocaleNames with Debug::{to_repr}

///|
pub extend LocaleNames with Eq::{not_equal, equal}

///|
pub extend LocaleNames with ToJson::{to_json}

///|
pub extend LocaleNames with FromJson::{from_json}

///|
let long_days : Array[String] = [
  "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday",
]

///|
let long_months : Array[String] = [
  "January", "February", "March", "April", "May", "June", "July", "August", "September",
  "October", "November", "December",
]

///|
/// Default English / C-locale month, weekday, and meridiem names.
pub let english_names : LocaleNames = {
  months_short: months,
  months_long: long_months,
  weekdays_short: weekdays,
  weekdays_long: long_days,
  am: "AM",
  pm: "PM",
}

///|
priv struct Spec {
  conv : Char
  minus : Bool
  under : Bool
  zero : Bool
  upper : Bool
  swap : Bool
  dot : Bool
  modifier : Char
  width : Int32
  colon : Int32
}

///|
fn decompose(m : Moment) -> (Date, Time, Zone?, Int64) {
  match m {
    Zoned(date~, time~, zone~) => (date, time, Some(zone), unwrap(m.epoch()))
    Plain(date~, time~) => (date, time, None, wall_epoch(date, time))
    Day(date~) => (date, midnight, None, wall_epoch(date, midnight))
    Clock(time~) =>
      (
        { year: 1900, month: 1, day: 1, },
        time,
        None,
        wall_epoch({ year: 1900, month: 1, day: 1, }, time),
      )
  }
}

///|
fn unwrap(x : Int64?) -> Int64 {
  match x {
    Some(v) => v
    None => 0L
  }
}

///|
fn wall_epoch(d : Date, t : Time) -> Int64 {
  d.days().to_int64() * 86400L + t.nanos() / 1_000_000_000L
}

///|
fn directive(f : String, i : Int32) -> (Spec, Int32)? {
  let mut k = i + 1
  let mut minus = false
  let mut under = false
  let mut zero = false
  let mut upper = false
  let mut swap = false
  let mut dot = false
  let mut modifier = ' '
  while k < f.length() {
    match f[k].to_int() {
      0x2d => {
        minus = true
        k = k + 1
      }
      0x5f => {
        under = true
        k = k + 1
      }
      0x30 => {
        zero = true
        k = k + 1
      }
      0x5e => {
        upper = true
        k = k + 1
      }
      0x23 => {
        swap = true
        k = k + 1
      }
      0x2e => {
        dot = true
        k = k + 1
      }
      0x45 | 0x4f => {
        modifier = f[k].unsafe_to_char()
        k = k + 1
      }
      _ => break
    }
  }
  let start = k
  let mut width = 0
  while k < f.length() && is_digit(f[k].to_int()) {
    width = width * 10 + (f[k].to_int() - 48)
    k = k + 1
  }
  let width = if k == start { -1 } else { width }
  let mut colon = 0
  while k < f.length() && f[k].to_int() == 0x3a {
    colon = colon + 1
    k = k + 1
  }
  guard k < f.length() else { return None }
  Some(
    (
      {
        conv: f[k].unsafe_to_char(),
        minus,
        under,
        zero,
        upper,
        swap,
        dot,
        modifier,
        width,
        colon,
      },
      k + 1,
    ),
  )
}

///|
fn expand(f : String) -> String {
  let out = StringBuilder()
  let mut i = 0
  while i < f.length() {
    if f[i].to_int() == 0x25 && i + 1 < f.length() {
      let first = f[i + 1].unsafe_to_char()
      if i + 2 < f.length() && (first == 'E' || first == 'O') {
        guard composite(f[i + 2].unsafe_to_char()) is Some(body) else {
          out.write_char('%')
          out.write_char(first)
          i = i + 2
          continue
        }
        out.write_string(body)
        i = i + 3
        continue
      }
      guard composite(first) is Some(body) else {
        out.write_char('%')
        out.write_char(first)
        i = i + 2
        continue
      }
      out.write_string(body)
      i = i + 2
    } else {
      out.write_char(f[i].unsafe_to_char())
      i = i + 1
    }
  }
  out.to_string()
}

///|
fn composite(c : Char) -> String? {
  match c {
    'F' => Some("%Y-%m-%d")
    'T' => Some("%H:%M:%S")
    'D' => Some("%m/%d/%y")
    'R' => Some("%H:%M")
    'r' => Some("%I:%M:%S %p")
    'v' => Some("%e-%b-%Y")
    'c' => Some("%a %b %e %H:%M:%S %Y")
    'x' => Some("%m/%d/%y")
    'X' => Some("%H:%M:%S")
    '+' => Some("%Y-%m-%dT%H:%M:%S%.f%:z")
    _ => None
  }
}

///|
fn take(s : String, j : Int32, n : Int32) -> (Int32, Int32) raise Refused {
  let mut v = 0
  let mut k = j
  while k < s.length() && k - j < n && is_digit(s[k].to_int()) {
    v = v * 10 + (s[k].to_int() - 48)
    k = k + 1
  }
  if k == j {
    raise Malformed("expected a digit at \{j}")
  }
  (v, k)
}

///|
fn take_int(s : String, j : Int32) -> (Int64, Int32) raise Refused {
  let mut k = j
  let mut sign = 1L
  if k < s.length() && (s[k].to_int() == 0x2d || s[k].to_int() == 0x2b) {
    sign = if s[k].to_int() == 0x2d { -1L } else { 1L }
    k = k + 1
  }
  let start = k
  let mut v = 0L
  while k < s.length() && is_digit(s[k].to_int()) {
    v = v * 10L + (s[k].to_int() - 48).to_int64()
    k = k + 1
  }
  if k == start {
    raise Malformed("expected digits for %s at \{j}")
  }
  (sign * v, k)
}

///|
fn is_digit(c : Int32) -> Bool {
  c >= 0x30 && c <= 0x39
}

///|
fn skip_name(s : String, j : Int32) -> Int32 {
  let mut k = j
  while k < s.length() {
    let c = s[k].to_int()
    let letter = (c >= 0x41 && c <= 0x5a) || (c >= 0x61 && c <= 0x7a)
    if !letter {
      break
    }
    k = k + 1
  }
  k
}

///|
fn match_ci_prefix(s : String, j : Int32, target : String) -> Int32? {
  if target.length() == 0 || j + target.length() > s.length() {
    return None
  }
  let slice = s[j:j + target.length()].to_owned()
  if slice.to_lower() == target.to_lower() {
    Some(j + target.length())
  } else {
    None
  }
}

///|
fn read_month(s : String, j : Int32) -> (Int32, Int32) raise Refused {
  let end = skip_name(s, j)
  if end == j {
    raise Malformed("expected a month name at \{j}")
  }
  let word = s[j:end].to_owned()
  for k = 0; k < 12; k = k + 1 {
    if long_months[k] == word {
      return (k + 1, end)
    }
  }
  if word.length() >= 3 {
    let three = word[0:3].to_owned()
    for k = 0; k < 12; k = k + 1 {
      if months[k] == three {
        return (k + 1, j + 3)
      }
    }
  }
  raise Malformed("not a month name: " + word)
}

///|
fn read_offset(s : String, j : Int32) -> (Int32, Int32) raise Refused {
  if j < s.length() && (s[j].to_int() == 0x5a || s[j].to_int() == 0x7a) {
    return (0, j + 1)
  }
  if j + 2 > s.length() {
    raise Truncated("an offset")
  }
  let sign = s[j].to_int()
  if sign != 0x2b && sign != 0x2d {
    raise Malformed("an offset begins with a sign at \{j}")
  }
  let (h, a) = take(s, j + 1, 2)
  let mut m = 0
  let mut d = a
  if a < s.length() && (s[a].to_int() == 0x3a || is_digit(s[a].to_int())) {
    let b = if s[a].to_int() == 0x3a { a + 1 } else { a }
    let (mm, c) = take(s, b, 2)
    m = mm
    d = c
  }
  if d < s.length() && s[d].to_int() == 0x3a {
    let (_sec, e) = take(s, d + 1, 2)
    d = e
  }
  let total = h * 60 + m
  (if sign == 0x2d { -total } else { total }, d)
}
