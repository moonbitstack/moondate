// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
priv struct PToken {
  is_lit : Bool
  lit : String
  letter : Char
  count : Int32
}

///|
/// A precompiled Unicode UTS #35 LDML date pattern token stream for hot-path
/// formatting and parsing without re-tokenizing the pattern on every call.
struct CompiledPattern {
  text : String
  tokens : Array[PToken]
}

///|
/// Compile a Unicode LDML date pattern into a reusable `CompiledPattern`.
pub fn CompiledPattern::compile(pattern : StringView) -> CompiledPattern {
  let text = pattern.to_owned()
  { text, tokens: scan_pattern(text), }
}

///|
/// Return the original LDML pattern string from which `self` was compiled.
pub fn CompiledPattern::source(self : CompiledPattern) -> String {
  self.text
}

///|
/// Format `moment` using this precompiled Unicode LDML date pattern.
pub fn CompiledPattern::format(
  self : CompiledPattern,
  moment : Moment,
) -> String {
  let (d, t, z, _) = decompose(moment)
  let off = match z {
    Some(zone) => zone.minutes()
    None => 0
  }
  let out = StringBuilder()
  for i = 0; i < self.tokens.length(); i = i + 1 {
    write_ptoken(out, self.tokens[i], d, t, off, z)
  }
  out.to_string()
}

///|
fn scan_pattern(pattern : String) -> Array[PToken] {
  let toks = []
  let mut i = 0
  while i < pattern.length() {
    let c = pattern[i].to_int()
    if c == 0x27 {
      let run = StringBuilder()
      i = i + 1
      while i < pattern.length() && pattern[i].to_int() != 0x27 {
        run.write_char(pattern[i].unsafe_to_char())
        i = i + 1
      }
      if i < pattern.length() {
        i = i + 1
      }
      toks.push({ is_lit: true, lit: run.to_string(), letter: ' ', count: 0, })
    } else if is_letter(c) {
      let letter = pattern[i].unsafe_to_char()
      let mut k = i + 1
      while k < pattern.length() && pattern[k].to_int() == c {
        k = k + 1
      }
      toks.push({ is_lit: false, lit: "", letter, count: k - i, })
      i = k
    } else {
      let run = StringBuilder()
      while i < pattern.length() &&
            !is_letter(pattern[i].to_int()) &&
            pattern[i].to_int() != 0x27 {
        run.write_char(pattern[i].unsafe_to_char())
        i = i + 1
      }
      toks.push({ is_lit: true, lit: run.to_string(), letter: ' ', count: 0, })
    }
  }
  toks
}

///|
fn write_ptoken(
  out : StringBuilder,
  tok : PToken,
  d : Date,
  t : Time,
  off : Int32,
  z : Zone?,
) -> Unit {
  if tok.is_lit {
    out.write_string(tok.lit)
    return
  }
  let count = tok.count
  let wd = d.weekday()
  let q = (d.month - 1) / 3 + 1
  match tok.letter {
    'G' =>
      if count <= 3 {
        out.write_string("AD")
      } else if count == 4 {
        out.write_string("Anno Domini")
      } else {
        out.write_string("A")
      }
    'y' => out.write_string(year_digits(d.year, count))
    'Y' => out.write_string(year_digits(week_year(d).0, count))
    'u' => out.write_string(year_digits(d.year, count))
    'Q' | 'q' =>
      if count == 1 {
        out.write_string(q.to_string())
      } else if count == 2 {
        out.write_string(pad(q, 2))
      } else if count == 3 {
        out.write_string("Q" + q.to_string())
      } else if count == 4 {
        out.write_string(ordinal(q) + " quarter")
      } else {
        out.write_string(q.to_string())
      }
    'M' | 'L' =>
      if count == 1 {
        out.write_string(d.month.to_string())
      } else if count == 2 {
        out.write_string(pad(d.month, 2))
      } else if count == 3 {
        out.write_string(months[d.month - 1])
      } else if count == 4 {
        out.write_string(long_months[d.month - 1])
      } else {
        out.write_string(first_chars(long_months[d.month - 1], 1))
      }
    'w' => out.write_string(pad(week_year(d).1, count))
    'W' => out.write_string(pad(week_of_month(d), count))
    'd' => out.write_string(pad(d.day, count))
    'D' => out.write_string(pad(d.yearday(), count))
    'F' => out.write_string(pad((d.day - 1) / 7 + 1, count))
    'E' =>
      if count <= 3 {
        out.write_string(weekdays[wd])
      } else if count == 4 {
        out.write_string(long_days[wd])
      } else if count == 5 {
        out.write_string(first_chars(long_days[wd], 1))
      } else {
        out.write_string(first_chars(long_days[wd], 2))
      }
    'e' | 'c' =>
      if count == 1 {
        out.write_string(d.isoweekday().to_string())
      } else if count == 2 {
        out.write_string(pad(d.isoweekday(), 2))
      } else if count == 3 {
        out.write_string(weekdays[wd])
      } else if count == 4 {
        out.write_string(long_days[wd])
      } else if count == 5 {
        out.write_string(first_chars(long_days[wd], 1))
      } else {
        out.write_string(first_chars(long_days[wd], 2))
      }
    'a' =>
      if count >= 5 {
        out.write_string(if t.hour < 12 { "a" } else { "p" })
      } else {
        out.write_string(if t.hour < 12 { "AM" } else { "PM" })
      }
    'b' => out.write_string(day_period(t, false, false))
    'B' => out.write_string(day_period(t, true, count >= 5))
    'h' => out.write_string(pad(hour12(t), count))
    'H' => out.write_string(pad(t.hour, count))
    'K' => out.write_string(pad(t.hour % 12, count))
    'k' => out.write_string(pad(if t.hour == 0 { 24 } else { t.hour }, count))
    'm' => out.write_string(pad(t.minute, count))
    's' => out.write_string(pad(t.second, count))
    'S' => out.write_string(frac_digits(t.nano, count))
    'A' =>
      out.write_string(
        pad(
          (t.hour * 3600 + t.minute * 60 + t.second) * 1000 + t.nano / 1_000_000,
          count,
        ),
      )
    'z' => out.write_string(zone_name_text(z, off, count))
    'Z' => out.write_string(zone_Z(off, count))
    'O' => out.write_string(zone_O(off, count))
    'V' => out.write_string(zone_identity(z, off))
    'v' => out.write_string(zone_name_text(z, off, count))
    'X' => out.write_string(zone_X(off, count, false))
    'x' => out.write_string(zone_X(off, count, true))
    other =>
      for _ in 0..<count {
        out.write_char(other)
      }
  }
}

///|
fn year_digits(year : Int32, count : Int32) -> String {
  if count == 2 {
    return pad((year % 100 + 100) % 100, 2)
  }
  let width = if count < 1 { 1 } else { count }
  if year < 0 {
    "-" + pad(-year, width)
  } else {
    pad(year, width)
  }
}

///|
fn week_year(d : Date) -> (Int32, Int32) {
  let mut year = d.year
  let mut first = week_start({ year, month: 1, day: 1, })
  if d.days() < first.days() {
    year = year - 1
    first = week_start({ year, month: 1, day: 1, })
  } else {
    let next = week_start({ year: year + 1, month: 1, day: 1, })
    if d.days() >= next.days() {
      year = year + 1
      first = next
    }
  }
  (year, (d.days() - first.days()) / 7 + 1)
}

///|
fn week_start(jan1 : Date) -> Date {
  jan1.plus_days(-((jan1.weekday() + 6) % 7))
}

///|
fn week_of_month(d : Date) -> Int32 {
  let first = { year: d.year, month: d.month, day: 1, }
  let offset = (first.weekday() + 6) % 7
  (d.day - 1 + offset) / 7 + 1
}

///|
fn day_period(t : Time, long : Bool, narrow : Bool) -> String {
  if t.minute == 0 && t.second == 0 && (t.hour == 0 || t.hour == 12) {
    let name = if t.hour == 0 { "midnight" } else { "noon" }
    if narrow {
      return if t.hour == 0 { "mi" } else { "n" }
    }
    return name
  }
  let (short, wide) = if t.hour < 6 {
    ("night", "at night")
  } else if t.hour < 12 {
    ("morning", "in the morning")
  } else if t.hour < 18 {
    ("afternoon", "in the afternoon")
  } else if t.hour < 21 {
    ("evening", "in the evening")
  } else {
    ("night", "at night")
  }
  if long {
    wide
  } else {
    short
  }
}

///|
fn first_chars(s : String, n : Int32) -> String {
  let mut k = if n > s.length() { s.length() } else { n }
  if k < 0 {
    k = 0
  }
  s[0:k].to_owned()
}

///|
fn frac_digits(nano : Int32, count : Int32) -> String {
  let full = pad(nano, 9)
  if count <= 9 {
    return full[0:count].to_owned()
  }
  let out = StringBuilder()
  out.write_string(full)
  for _ in 9..<count {
    out.write_char('0')
  }
  out.to_string()
}

///|
fn ordinal(n : Int32) -> String {
  let suffix = if n % 100 == 11 || n % 100 == 12 || n % 100 == 13 {
    "th"
  } else {
    match n % 10 {
      1 => "st"
      2 => "nd"
      3 => "rd"
      _ => "th"
    }
  }
  n.to_string() + suffix
}
