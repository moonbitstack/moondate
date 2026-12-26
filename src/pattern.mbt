// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A moment written by an LDML date pattern.
///
/// `pattern("yyyy-MM-dd")` is the calendar date, `pattern("EEEE, MMMM d, yyyy")`
/// is `Tuesday, September 22, 2026`, and text in single quotes is literal, so
/// `pattern("yyyy-MM-dd'T'HH:mm:ss")` writes an ISO-style timestamp.
pub fn Moment::pattern(self : Moment, pattern : StringView) -> String {
  CompiledPattern::compile(pattern).format(self)
}

///|
/// Parse `src` using this precompiled Unicode LDML date pattern.
pub fn CompiledPattern::parse(
  self : CompiledPattern,
  src : StringView,
) -> Moment raise Refused {
  let s = src.to_owned()
  let toks = self.tokens
  let mut year = 1900
  let mut month = 1
  let mut mday = 1
  let mut hour = 0
  let mut minute = 0
  let mut sec = 0
  let mut nano = 0
  let mut pm : Bool? = None
  let mut off : Int32? = None
  let mut doy : Int32? = None
  let mut week_year_value : Int32? = None
  let mut week_value : Int32? = None
  let mut weekday_value : Int32? = None
  let mut saw_date = false
  let mut saw_time = false
  let mut j = 0
  for i = 0; i < toks.length(); i = i + 1 {
    let tok = toks[i]
    if tok.is_lit {
      j = plit(s, j, tok.lit)
      continue
    }
    let letter = tok.letter
    let count = tok.count
    match letter {
      'G' => j = skip_name(s, j)
      'y' | 'u' => {
        let n = if count == 2 { 2 } else { 4 }
        let (v, k) = take(s, j, n)
        year = if count == 2 && v < 69 {
          2000 + v
        } else if count == 2 {
          1900 + v
        } else {
          v
        }
        j = k
        saw_date = true
      }
      'Y' => {
        let (v, k) = take(s, j, if count == 2 { 2 } else { 4 })
        week_year_value = Some(
          if count == 2 && v < 69 {
            2000 + v
          } else if count == 2 {
            1900 + v
          } else {
            v
          },
        )
        j = k
      }
      'M' | 'L' => {
        if count <= 2 {
          let (v, k) = take(s, j, 2)
          month = v
          j = k
        } else {
          let (m, k) = read_month(s, j)
          month = m
          j = k
        }
        saw_date = true
      }
      'Q' | 'q' => j = skip_digits_or_name(s, j)
      'd' => {
        let (v, k) = take(s, j, 2)
        mday = v
        j = k
        saw_date = true
      }
      'D' => {
        let (v, k) = take(s, j, 3)
        doy = Some(v)
        j = k
      }
      'w' => {
        let (v, k) = take(s, j, 2)
        week_value = Some(v)
        j = k
      }
      'F' | 'W' => j = skip_digits_or_name(s, j)
      'E' => j = skip_name(s, j)
      'e' | 'c' =>
        if count >= 3 {
          j = skip_name(s, j)
        } else {
          let (v, k) = take(s, j, if count == 2 { 2 } else { 1 })
          weekday_value = Some(v)
          j = k
        }
      'a' => {
        if j + 2 > s.length() {
          raise Truncated("expected AM or PM")
        }
        let word = s[j:j + 2].to_owned().to_upper()
        pm = match word {
          "AM" => Some(false)
          "PM" => Some(true)
          _ => raise Malformed("expected AM or PM at \{j}")
        }
        j = j + 2
      }
      'h' | 'K' => {
        let (v, k) = take(s, j, 2)
        hour = v
        j = k
        saw_time = true
      }
      'H' | 'k' => {
        let (v, k) = take(s, j, 2)
        hour = if letter == 'k' && v == 24 { 0 } else { v }
        j = k
        saw_time = true
      }
      'm' => {
        let (v, k) = take(s, j, 2)
        minute = v
        j = k
        saw_time = true
      }
      's' => {
        let (v, k) = take(s, j, 2)
        sec = v
        j = k
        saw_time = true
      }
      'S' => {
        let most = if count > 9 { 9 } else { count }
        let start = j
        let mut v = 0
        while j < s.length() && is_digit(s[j].to_int()) && j - start < most {
          v = v * 10 + (s[j].to_int() - 48)
          j = j + 1
        }
        if j == start {
          raise Malformed("expected a fraction at \{start}")
        }
        for _ in (j - start)..<9 {
          v = v * 10
        }
        nano = v
        saw_time = true
      }
      'A' => j = skip_digits_or_name(s, j)
      'b' | 'B' => j = skip_words(s, j)
      'z' | 'Z' | 'O' | 'v' | 'V' | 'X' | 'x' => {
        if j + 3 <= s.length() && s[j:j + 3].to_owned() == "GMT" {
          j = j + 3
        }
        let (o, k) = read_offset(s, j)
        off = Some(o)
        j = k
      }
      _ => ()
    }
  }
  match pm {
    Some(true) => if hour < 12 { hour = hour + 12 }
    Some(false) => if hour == 12 { hour = 0 }
    None => ()
  }
  match (week_year_value, week_value, weekday_value) {
    (Some(y), Some(w), Some(wd)) => {
      let first = week_start({ year: y, month: 1, day: 1, })
      let dd = first.plus_days((w - 1) * 7 + (wd - 1))
      year = dd.year
      month = dd.month
      mday = dd.day
      saw_date = true
    }
    _ => ()
  }
  match doy {
    Some(v) => {
      let dd = { year, month: 1, day: 1, }.plus_days(v - 1)
      year = dd.year
      month = dd.month
      mday = dd.day
      saw_date = true
    }
    None => ()
  }
  let time = Time::new(hour, minute, second=sec, nano~)
  if !saw_date {
    return Clock(time~)
  }
  let date = Date::new(year, month, mday)
  if !saw_time {
    return Day(date~)
  }
  match off {
    Some(0) => Zoned(date~, time~, zone=Utc)
    Some(m) => Zoned(date~, time~, zone=Offset(m))
    None => Plain(date~, time~)
  }
}

///|
/// A moment read by an LDML date pattern.
///
/// The inverse of [`Moment::pattern`] for the field letters that carry a value:
/// years, months (numeric or named), days, hours, minutes, seconds, fractions and
/// zone offsets. A pattern that names an offset yields `Zoned`; one that does not
/// yields `Plain`, `Day` or `Clock`.
pub fn parse_pattern(
  src : StringView,
  pattern : StringView,
) -> Moment raise Refused {
  CompiledPattern::compile(pattern).parse(src)
}

///|
fn zone_z(off : Int32, count : Int32) -> String {
  if count >= 4 {
    if off == 0 {
      "Coordinated Universal Time"
    } else {
      "GMT" + offset_colon(off)
    }
  } else if off == 0 {
    "UTC"
  } else {
    offset_plain(off, false)
  }
}

///|
fn zone_name_text(z : Zone?, off : Int32, count : Int32) -> String {
  match z {
    Some(Named(zone)) => zone.abbrev
    _ => zone_z(off, count)
  }
}

///|
fn zone_identity(z : Zone?, off : Int32) -> String {
  match z {
    Some(zone) => zone.name()
    None => offset_plain(off, false)
  }
}

///|
fn zone_Z(off : Int32, count : Int32) -> String {
  if count >= 5 {
    if off == 0 {
      "Z"
    } else {
      offset_colon(off)
    }
  } else if count == 4 {
    "GMT" + offset_colon(off)
  } else {
    offset_plain(off, false)
  }
}

///|
fn zone_O(off : Int32, count : Int32) -> String {
  if count >= 4 {
    "GMT" + offset_colon(off)
  } else {
    let sign = if off < 0 { "-" } else { "+" }
    let a = if off < 0 { -off } else { off }
    "GMT" + sign + (a / 60).to_string()
  }
}

///|
fn zone_X(off : Int32, count : Int32, minus : Bool) -> String {
  let a = if off < 0 { -off } else { off }
  let hh = a / 60
  let mm = a % 60
  if off == 0 && !minus {
    return "Z"
  }
  let sign = if off < 0 { "-" } else { "+" }
  if count == 1 {
    if mm == 0 {
      sign + pad(hh, 2)
    } else {
      sign + pad(hh, 2) + pad(mm, 2)
    }
  } else if count == 2 || count == 4 {
    sign + pad(hh, 2) + pad(mm, 2)
  } else {
    sign + pad(hh, 2) + ":" + pad(mm, 2)
  }
}

///|
fn offset_plain(off : Int32, _with_seconds : Bool) -> String {
  let sign = if off < 0 { "-" } else { "+" }
  let a = if off < 0 { -off } else { off }
  sign + pad(a / 60, 2) + pad(a % 60, 2)
}

///|
fn offset_colon(off : Int32) -> String {
  let sign = if off < 0 { "-" } else { "+" }
  let a = if off < 0 { -off } else { off }
  sign + pad(a / 60, 2) + ":" + pad(a % 60, 2)
}

///|
fn is_letter(c : Int32) -> Bool {
  (c >= 0x41 && c <= 0x5a) || (c >= 0x61 && c <= 0x7a)
}

///|
fn plit(s : String, j : Int32, text : String) -> Int32 raise Refused {
  let mut k = j
  for c = 0; c < text.length(); c = c + 1 {
    let ch = text[c].to_int()
    if ch == 0x20 {
      while k < s.length() && s[k].to_int() == 0x20 {
        k = k + 1
      }
    } else {
      if k >= s.length() || s[k].to_int() != ch {
        raise Malformed("text does not match the pattern at \{k}")
      }
      k = k + 1
    }
  }
  k
}

///|
fn skip_words(s : String, j : Int32) -> Int32 {
  let mut k = skip_name(s, j)
  let mut words = 1
  while words < 3 &&
        k + 1 < s.length() &&
        s[k].to_int() == 0x20 &&
        is_letter(s[k + 1].to_int()) {
    k = skip_name(s, k + 1)
    words = words + 1
  }
  k
}

///|
fn skip_digits_or_name(s : String, j : Int32) -> Int32 {
  let mut k = j
  while k < s.length() && is_digit(s[k].to_int()) {
    k = k + 1
  }
  if k > j {
    return k
  }
  skip_name(s, j)
}
