// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A moment written by a format string of `%` directives.
///
/// The directives are the ones every Unix knows plus the ones chrono and C++ add;
/// the table below is the whole set. Literal text between directives is copied
/// through untouched, and `%%` is a single per cent sign.
///
/// | | |
/// |:--:|:--|
/// | `%Y` `%C` `%y` | year of four digits, century, two-digit year |
/// | `%G` `%g` | ISO week year, two-digit |
/// | `%m` `%B` `%b` `%h` | month, long and short name |
/// | `%d` `%e` | day of month, zero- and space-padded |
/// | `%j` | day of year, `001` to `366` |
/// | `%U` `%W` `%V` | week of year, Sunday-, Monday-, and ISO-based |
/// | `%u` `%w` | weekday, `1` to `7` and `0` to `6` |
/// | `%a` `%A` | short and long weekday name |
/// | `%q` | quarter of the year, `1` to `4` (chrono) |
/// | `%H` `%k` `%I` `%l` | hour, `00` and ` 0`, twelve-hour `01` and ` 1` |
/// | `%M` `%S` | minute, second |
/// | `%p` `%P` | AM/PM and am/pm |
/// | `%f` `%.f` `%.Nf` `%Nf` `%N` | fractional second, dot or not, N digits or auto |
/// | `%s` | seconds since the epoch |
/// | `%z` `%:z` `%::z` `%:::z` `%#z` `%Ez` `%Oz` | offset: `+0800`, `+08:00`, `+08:00:00`, `+08` at the precision it needs, and the two ISO 8601 forms of C++20 |
/// | `%Z` | `UTC`, `UTC±HH:MM` for a fixed offset, or nothing when there is no zone |
/// | `%c` `%x` `%X` `%D` `%F` `%T` `%R` `%r` `%v` `%+` | the composite forms |
/// | `%n` `%t` `%%` | a newline, a tab, a per cent sign |
///
/// A flag may sit between the sign and the letter: `-` drops the padding, `_` pads
/// with spaces, `0` pads with zeros, a number sets the width, `^` upper-cases, and
/// `#` upper-cases a name but lower-cases `%p`. The `E` and `O` selectors are kept
/// as well: `%Ec` is `%c`, and `%Ez` and `%Oz` are the two ISO 8601 spellings of an
/// offset, `+08:00` and `+0800`.
///
/// A moment with no date writes its date directives as 1 January 1900, as Python's
/// `time.strftime` and C's `struct tm` do, so a bare time still formats. Pass
/// `names` to override the month, weekday, and meridiem names for another locale.
pub fn Moment::strftime(
  self : Moment,
  format : StringView,
  names~ : LocaleNames = english_names,
) -> String {
  let (d, t, z, epoch_secs) = decompose(self)
  let f = expand(format.to_owned())
  let out = StringBuilder()
  let mut i = 0
  while i < f.length() {
    guard f[i].to_int() == 0x25 && directive(f, i) is Some((spec, next)) else {
      out.write_char(f[i].unsafe_to_char())
      i = i + 1
      continue
    }
    let start = i
    i = next
    out.write_string(
      write_spec(d, t, z, epoch_secs, spec, f[start:next].to_owned(), names),
    )
  }
  out.to_string()
}

///|
fn render_num(
  spec : Spec,
  value : Int64,
  default_width : Int32,
  default_pad : Char,
) -> String {
  let w = if spec.width > 0 { spec.width } else { default_width }
  let pad = if spec.minus {
    if spec.width > 0 {
      ' '
    } else {
      '\u{0}'
    }
  } else if spec.under {
    ' '
  } else if spec.zero {
    '0'
  } else {
    default_pad
  }
  let s = value.to_string()
  if pad != '\u{0}' {
    let mut out = s
    while out.length() < w {
      out = pad.to_string() + out
    }
    out
  } else {
    s
  }
}

///|
fn render_text(spec : Spec, s : String) -> String {
  if spec.upper || spec.swap {
    s.to_upper()
  } else {
    s
  }
}

///|
fn fraction(nano : Int32, spec : Spec) -> String {
  if spec.conv == 'N' {
    let n = if spec.width > 0 && spec.width < 9 { spec.width } else { 9 }
    return pad_nano(nano, n, false)
  }
  if spec.width > 0 {
    let n = if spec.width > 9 { 9 } else { spec.width }
    return pad_nano(nano, n, spec.dot)
  }
  if !spec.dot {
    return pad_nano(nano, 6, false)
  }
  if nano == 0 {
    ""
  } else if nano % 1_000_000 == 0 {
    "." + pad_nano(nano, 3, false)
  } else if nano % 1000 == 0 {
    "." + pad_nano(nano, 6, false)
  } else {
    "." + pad_nano(nano, 9, false)
  }
}

///|
fn pad_nano(nano : Int32, n : Int32, dot : Bool) -> String {
  let scale = power10(9 - n)
  let digits = pad(nano / scale, n)
  if dot {
    "." + digits
  } else {
    digits
  }
}

///|
fn power10(n : Int32) -> Int32 {
  let mut p = 1
  for _ in 0..<n {
    p = p * 10
  }
  p
}

///|
fn offset_text(seconds : Int32, spec : Spec) -> String {
  let sign = if seconds < 0 { "-" } else { "+" }
  let a = if seconds < 0 { -seconds } else { seconds }
  let hh = a / 3600
  let mm = a % 3600 / 60
  let ss = a % 60
  let colon = match spec.modifier {
    'E' => 1
    'O' => 0
    _ => spec.colon
  }
  if colon == 0 {
    sign + pad(hh, 2) + pad(mm, 2)
  } else if colon == 1 {
    sign + pad(hh, 2) + ":" + pad(mm, 2)
  } else if colon == 2 {
    sign + pad(hh, 2) + ":" + pad(mm, 2) + ":" + pad(ss, 2)
  } else if mm == 0 && ss == 0 {
    sign + pad(hh, 2)
  } else if ss == 0 {
    sign + pad(hh, 2) + ":" + pad(mm, 2)
  } else {
    sign + pad(hh, 2) + ":" + pad(mm, 2) + ":" + pad(ss, 2)
  }
}

///|
fn pick_name(
  table : Array[String],
  fallback : Array[String],
  idx : Int32,
) -> String {
  if idx >= 0 && idx < table.length() {
    table[idx]
  } else {
    fallback[idx]
  }
}

///|
fn write_spec(
  d : Date,
  t : Time,
  z : Zone?,
  epoch_secs : Int64,
  spec : Spec,
  raw : String,
  names : LocaleNames,
) -> String {
  let (iso_year, iso_week, iso_day) = d.isocalendar()
  match spec.conv {
    'Y' => year_text(d.year, spec)
    'C' => render_num(spec, (d.year / 100).to_int64(), 2, '0')
    'y' => render_num(spec, (d.year % 100).to_int64(), 2, '0')
    'G' => render_num(spec, iso_year.to_int64(), 4, '0')
    'g' => render_num(spec, (iso_year % 100).to_int64(), 2, '0')
    'm' => render_num(spec, d.month.to_int64(), 2, '0')
    'B' =>
      render_text(spec, pick_name(names.months_long, long_months, d.month - 1))
    'b' | 'h' =>
      render_text(spec, pick_name(names.months_short, months, d.month - 1))
    'd' => render_num(spec, d.day.to_int64(), 2, '0')
    'e' => render_num(spec, d.day.to_int64(), 2, ' ')
    'j' => render_num(spec, d.yearday().to_int64(), 3, '0')
    'U' => render_num(spec, week_sun(d).to_int64(), 2, '0')
    'W' => render_num(spec, week_mon(d).to_int64(), 2, '0')
    'V' => render_num(spec, iso_week.to_int64(), 2, '0')
    'u' => render_num(spec, iso_day.to_int64(), 1, '0')
    'w' => render_num(spec, d.weekday().to_int64(), 1, '0')
    'a' =>
      render_text(spec, pick_name(names.weekdays_short, weekdays, d.weekday()))
    'A' =>
      render_text(spec, pick_name(names.weekdays_long, long_days, d.weekday()))
    'q' => render_num(spec, ((d.month - 1) / 3 + 1).to_int64(), 1, '0')
    'H' => render_num(spec, t.hour.to_int64(), 2, '0')
    'k' => render_num(spec, t.hour.to_int64(), 2, ' ')
    'I' => render_num(spec, hour12(t).to_int64(), 2, '0')
    'l' => render_num(spec, hour12(t).to_int64(), 2, ' ')
    'M' => render_num(spec, t.minute.to_int64(), 2, '0')
    'S' => render_num(spec, t.second.to_int64(), 2, '0')
    'p' => {
      let label = if t.hour < 12 { names.am } else { names.pm }
      if spec.swap {
        label.to_lower()
      } else {
        render_text(spec, label)
      }
    }
    'P' => {
      let label = if t.hour < 12 { names.am } else { names.pm }
      if spec.upper {
        label.to_upper()
      } else {
        label.to_lower()
      }
    }
    'f' | 'N' => fraction(t.nano, spec)
    's' => epoch_secs.to_string()
    'z' => zone_offset(z, spec)
    'Z' =>
      match z {
        Some(zone) => zone.abbrev()
        None => ""
      }
    'n' => "\n"
    't' => "\t"
    '%' => "%"
    _ => raw
  }
}

///|
fn year_text(year : Int32, spec : Spec) -> String {
  if year < 0 {
    "-" + render_num(spec, (-year).to_int64(), 4, '0')
  } else {
    render_num(spec, year.to_int64(), 4, '0')
  }
}

///|
fn hour12(t : Time) -> Int32 {
  if t.hour % 12 == 0 {
    12
  } else {
    t.hour % 12
  }
}

///|
fn zone_offset(z : Zone?, spec : Spec) -> String {
  match z {
    None => ""
    Some(zone) => offset_text(zone.seconds(), spec)
  }
}

///|
fn week_sun(d : Date) -> Int32 {
  (d.yearday() - 1 + 7 - d.weekday()) / 7
}

///|
fn week_mon(d : Date) -> Int32 {
  (d.yearday() - 1 + 7 - (d.weekday() + 6) % 7) / 7
}
