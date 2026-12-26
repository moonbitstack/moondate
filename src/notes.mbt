// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn spaced(src : String) -> String {
  let n = src.length()
  let mut bracket = n
  for i = 0; i < n; i = i + 1 {
    if at(src, i) == '[' {
      bracket = i
      break
    }
  }
  let mut sep = -1
  for i = 0; i < bracket; i = i + 1 {
    let c = at(src, i)
    if c == 'T' || c == 't' || c == ' ' {
      sep = i
      break
    }
  }
  let date = spaced_date(src[:if sep < 0 { bracket } else { sep }].to_owned())
  let tail = src[bracket:].to_owned()
  if sep < 0 {
    return date + tail
  }
  date + "T" + spaced_clock(src[sep + 1:bracket].to_owned()) + tail
}

///|
fn spaced_date(date : String) -> String {
  if date.contains("-") {
    return date
  }
  let n = date.length()
  let mut from = 0
  if n > 0 && (at(date, 0) == '+' || at(date, 0) == '-') {
    from = 1
  }
  let year_width = if from == 1 { 6 } else { 4 }
  if n - from != year_width + 4 {
    return date
  }
  for i = from; i < n; i = i + 1 {
    let c = at(date, i)
    if c < '0' || c > '9' {
      return date
    }
  }
  let cut = from + year_width
  date[:cut].to_owned() +
  "-" +
  date[cut:cut + 2].to_owned() +
  "-" +
  date[cut + 2:].to_owned()
}

///|
fn spaced_clock(clock : String) -> String {
  let n = clock.length()
  let mut cut = n
  for i = 0; i < n; i = i + 1 {
    let c = at(clock, i)
    if c == 'Z' || c == 'z' || c == '+' || c == '-' {
      cut = i
      break
    }
  }
  spaced_time(clock[:cut].to_owned()) + spaced_offset(clock[cut:].to_owned())
}

///|
fn spaced_time(time : String) -> String {
  if time.contains(":") {
    return time
  }
  let lead = leading_digits(time)
  if lead == 6 {
    time[:2].to_owned() + ":" + time[2:4].to_owned() + ":" + time[4:].to_owned()
  } else if lead == 4 {
    time[:2].to_owned() + ":" + time[2:].to_owned()
  } else {
    time
  }
}

///|
fn spaced_offset(offset : String) -> String {
  let n = offset.length()
  if n == 0 {
    return offset
  }
  let c = at(offset, 0)
  if c == 'Z' || c == 'z' || offset.contains(":") {
    return offset
  }
  let mut cut = n
  for i = 0; i < n; i = i + 1 {
    let mark = at(offset, i)
    if mark == '.' || mark == ',' {
      cut = i
      break
    }
  }
  let body = offset[:cut].to_owned()
  let fraction = offset[cut:].to_owned()
  let spaced = if body.length() == 3 {
    body + ":00"
  } else if body.length() == 5 {
    body[:3].to_owned() + ":" + body[3:].to_owned()
  } else if body.length() == 7 {
    body[:3].to_owned() + ":" + body[3:5].to_owned() + ":" + body[5:].to_owned()
  } else {
    body
  }
  spaced + fraction
}

///|
fn leading_digits(text : String) -> Int32 {
  let n = text.length()
  let mut k = 0
  while k < n && at(text, k) >= '0' && at(text, k) <= '9' {
    k = k + 1
  }
  k
}

///|
priv struct Notes {
  zone : String
}

///|
fn no_notes() -> Notes {
  { zone: "", }
}

///|
fn notes_of(s : String, from : Int32) -> Notes raise Refused {
  if at(s, s.length() - 1) != ']' {
    raise Malformed("an annotation is written [key=value]")
  }
  let mut zone = ""
  let mut seen_calendar = false
  let mut i = from
  while i < s.length() {
    if at(s, i) != '[' {
      raise Malformed("an annotation is written [key=value]")
    }
    let mut end = i + 1
    while end < s.length() && at(s, end) != ']' {
      end = end + 1
    }
    if end >= s.length() {
      raise Malformed("an annotation is written [key=value]")
    }
    let note = s[i + 1:end].to_owned()
    if note.length() == 0 {
      raise Malformed("an empty annotation")
    }
    let mut eq = -1
    for k = 0; k < note.length(); k = k + 1 {
      if at(note, k) == '=' {
        eq = k
        break
      }
    }
    if eq >= 0 {
      let (key, value, critical) = split_key(note, eq)
      if key == "u-ca" {
        if seen_calendar {
          raise Malformed("two calendars in one text")
        }
        if !same_text(value, "iso8601") && !same_text(value, "gregory") {
          raise Malformed(
            "the calendars here are iso8601 and gregory, not " + value,
          )
        }
        seen_calendar = true
      } else if critical {
        raise Malformed("this reader does not understand " + note)
      }
    } else {
      if zone != "" {
        raise Malformed("a text names one zone, not two")
      }
      if seen_calendar {
        raise Malformed("a zone comes before the annotations that follow it")
      }
      zone = if at(note, 0) == '!' { note[1:].to_owned() } else { note }
      if zone.length() == 0 {
        raise Malformed("an empty annotation")
      }
      if at(zone, 0) == '+' || at(zone, 0) == '-' {
        match offset_of_name(zone) {
          Some(_) => ()
          None =>
            raise Malformed(
              "a zone name has no seconds: [+01:35], not [+01:35:00]",
            )
        }
      }
    }
    i = end + 1
  }
  { zone, }
}

///|
fn split_key(
  note : String,
  at_eq : Int32,
) -> (String, String, Bool) raise Refused {
  let mut critical = false
  let mut start = 0
  if at(note, 0) == '!' {
    critical = true
    start = 1
  }
  let key = note[start:at_eq].to_owned()
  let value = note[at_eq + 1:].to_owned()
  if key.length() == 0 || value.length() == 0 {
    raise Malformed("an annotation is key=value")
  }
  for i = 0; i < key.length(); i = i + 1 {
    let c = at(key, i)
    if !(c >= 'a' && c <= 'z') &&
      !(c >= '0' && c <= '9') &&
      c != '-' &&
      c != '_' {
      raise Malformed(
        "an annotation key is lowercase letters, digits and dashes",
      )
    }
  }
  for i = 0; i < value.length(); i = i + 1 {
    let c = at(value, i)
    if !(c >= 'a' && c <= 'z') &&
      !(c >= 'A' && c <= 'Z') &&
      !(c >= '0' && c <= '9') &&
      c != '-' &&
      c != '_' {
      raise Malformed(
        "an annotation value is letters, digits, dashes and underscores",
      )
    }
  }
  (key, value, critical)
}

///|
fn same_text(a : String, b : String) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i = 0; i < a.length(); i = i + 1 {
    let left = at(a, i)
    let right = at(b, i)
    let lower = fn(c : Char) -> Char {
      if c >= 'A' && c <= 'Z' {
        (c.to_int() + 32).unsafe_to_char()
      } else {
        c
      }
    }
    if lower(left) != lower(right) {
      return false
    }
  }
  true
}

///|
fn named(name : String, minutes : Int32) -> Zone {
  Named({ name, offset: minutes * 60, abbrev: "", })
}

///|
fn offset_of_name(name : String) -> Int32? {
  if name == "UTC" {
    return Some(0)
  }
  let n = name.length()
  if n < 3 {
    return None
  }
  let sign = at(name, 0)
  if sign != '+' && sign != '-' {
    return None
  }
  let digit_at = fn(i : Int32) -> Int32? {
    if i >= n {
      return None
    }
    let c = at(name, i)
    if c < '0' || c > '9' {
      return None
    }
    Some(c.to_int() - '0'.to_int())
  }
  let hours = match (digit_at(1), digit_at(2)) {
    (Some(a), Some(b)) => a * 10 + b
    _ => return None
  }
  if hours > 23 {
    return None
  }
  let mut minutes = 0
  if n > 3 {
    if n == 5 {
      minutes = match (digit_at(3), digit_at(4)) {
        (Some(a), Some(b)) => a * 10 + b
        _ => return None
      }
    } else if n == 6 && at(name, 3) == ':' {
      minutes = match (digit_at(4), digit_at(5)) {
        (Some(a), Some(b)) => a * 10 + b
        _ => return None
      }
    } else {
      return None
    }
  }
  if minutes > 59 {
    return None
  }
  let total = hours * 60 + minutes
  Some(if sign == '-' { -total } else { total })
}

///|
fn with_name(zone : Zone, name : String) -> Zone {
  if name == "" {
    zone
  } else {
    Named({ name, offset: zone.seconds(), abbrev: "", })
  }
}
