// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A moment read by a format string of `%` directives.
///
/// The directives are the ones [`Moment::strftime`] writes. Literal characters in
/// the format must match the text exactly, except that whitespace in the format
/// matches any run of whitespace, which is what C's `strptime` does and what makes
/// a format survive a double space.
///
/// The result is `Zoned` when the text carried an offset or a raw `%s`, `Plain`
/// when it carried a date and a time, `Day` when only a date, and `Clock` when only
/// a time — the same four shapes [`parse`] answers with. Pass `names` to parse
/// month, weekday, or meridiem names in another locale.
pub fn strptime(
  src : StringView,
  format : StringView,
  names~ : LocaleNames = english_names,
) -> Moment raise Refused {
  let s = src.to_owned()
  let f = expand(format.to_owned())
  let mut year = 1900
  let mut month = 1
  let mut mday = 1
  let mut hour = 0
  let mut minute = 0
  let mut sec = 0
  let mut nano = 0
  let mut offset : Int32? = None
  let mut pm : Bool? = None
  let mut saw_date = false
  let mut saw_time = false
  let mut century : Int32? = None
  let mut iso_year : Int32? = None
  let mut iso_week : Int32? = None
  let mut iso_wd : Int32? = None
  let mut week_mode = 0
  let mut week_num = 0
  let mut week_wd : Int32? = None
  let mut epoch_sec : Int64? = None
  let mut full_year = false
  let mut i = 0
  let mut j = 0
  while i < f.length() {
    let fc = f[i].to_int()
    if fc == 0x20 || fc == 0x09 {
      while j < s.length() && (s[j].to_int() == 0x20 || s[j].to_int() == 0x09) {
        j = j + 1
      }
      i = i + 1
      continue
    }
    if fc != 0x25 {
      if j >= s.length() || s[j].to_int() != fc {
        raise Malformed("text does not match the format at \{j}")
      }
      i = i + 1
      j = j + 1
      continue
    }
    guard directive(f, i) is Some((spec, next)) else {
      raise Malformed("a % at the end of the format")
    }
    i = next
    match spec.conv {
      'Y' => {
        let (v, k) = take(s, j, if spec.width > 0 { spec.width } else { 4 })
        year = v
        full_year = true
        j = k
        saw_date = true
      }
      'y' => {
        let (v, k) = take(s, j, 2)
        year = if v >= 69 { 1900 + v } else { 2000 + v }
        j = k
        saw_date = true
      }
      'C' => {
        let (v, k) = take(s, j, 2)
        century = Some(v)
        j = k
      }
      'g' => {
        let (v, k) = take(s, j, 2)
        iso_year = Some(if v >= 69 { 1900 + v } else { 2000 + v })
        j = k
      }
      'G' => {
        let (v, k) = take(s, j, 4)
        iso_year = Some(v)
        full_year = true
        j = k
        saw_date = true
      }
      'm' => {
        let (v, k) = take(s, j, 2)
        month = v
        j = k
        saw_date = true
      }
      'd' | 'e' => {
        if (spec.conv == 'e' || spec.under || spec.zero == false) &&
          j < s.length() &&
          s[j].to_int() == 0x20 {
          j = j + 1
        }
        let (v, k) = take(s, j, 2)
        mday = v
        j = k
        saw_date = true
      }
      'H' | 'I' | 'k' | 'l' => {
        if (spec.conv == 'k' || spec.conv == 'l' || spec.under) &&
          j < s.length() &&
          s[j].to_int() == 0x20 {
          j = j + 1
        }
        let (v, k) = take(s, j, 2)
        hour = v
        j = k
        saw_time = true
      }
      'M' => {
        let (v, k) = take(s, j, 2)
        minute = v
        j = k
        saw_time = true
      }
      'S' => {
        let (v, k) = take(s, j, 2)
        sec = v
        j = k
        saw_time = true
      }
      'f' | 'N' => {
        saw_time = true
        if spec.dot {
          if j < s.length() && s[j].to_int() == 0x2e {
            j = j + 1
          } else if spec.width < 0 {
            continue
          } else {
            raise Malformed("expected a dot before the fraction at \{j}")
          }
        }
        let most = if spec.width > 0 && spec.width < 9 { spec.width } else { 9 }
        let start = j
        let mut v = 0
        while j < s.length() && is_digit(s[j].to_int()) && j - start < most {
          v = v * 10 + (s[j].to_int() - 48)
          j = j + 1
        }
        if j == start {
          raise Malformed("expected digits for %f at \{start}")
        }
        for _ in (j - start)..<9 {
          v = v * 10
        }
        nano = v
      }
      'p' | 'P' => {
        let (is_pm, next_j) = read_meridiem(s, j, names)
        pm = Some(is_pm)
        j = next_j
      }
      'a' | 'A' => j = skip_weekday(s, j, names)
      'b' | 'B' | 'h' => {
        let (m, k) = read_month_names(s, j, names)
        month = m
        j = k
        saw_date = true
      }
      'j' => {
        let (v, k) = take(s, j, 3)
        j = k
        let base : Date = { year, month: 1, day: 1, }
        let dd = base.plus_days(v - 1)
        year = dd.year
        month = dd.month
        mday = dd.day
        saw_date = true
      }
      'U' => {
        let (v, k) = take(s, j, 2)
        week_mode = 1
        week_num = v
        j = k
      }
      'W' => {
        let (v, k) = take(s, j, 2)
        week_mode = 2
        week_num = v
        j = k
      }
      'w' => {
        let (v, k) = take(s, j, 1)
        week_wd = Some(if v == 7 { 0 } else { v })
        j = k
      }
      'u' => {
        let (v, k) = take(s, j, 1)
        week_wd = Some(if v == 7 { 0 } else { v })
        iso_wd = Some(v)
        j = k
      }
      'V' => {
        let (v, k) = take(s, j, 2)
        iso_week = Some(v)
        j = k
      }
      's' => {
        let (v, k) = take_int(s, j)
        epoch_sec = Some(v)
        j = k
      }
      'z' => {
        let (o, k) = read_offset(s, j)
        offset = Some(o)
        j = k
      }
      'Z' => j = skip_name(s, j)
      'n' => {
        if j >= s.length() || s[j].to_int() != 0x0a {
          raise Malformed("expected a newline at \{j}")
        }
        j = j + 1
      }
      't' => {
        if j >= s.length() || s[j].to_int() != 0x09 {
          raise Malformed("expected a tab at \{j}")
        }
        j = j + 1
      }
      '%' => {
        if j >= s.length() || s[j].to_int() != 0x25 {
          raise Malformed("expected a per cent sign at \{j}")
        }
        j = j + 1
      }
      other => raise Malformed("unknown directive %" + other.to_string())
    }
  }
  match pm {
    Some(true) => if hour < 12 { hour = hour + 12 }
    Some(false) => if hour == 12 { hour = 0 }
    None => ()
  }
  match epoch_sec {
    Some(secs) => return Moment::of_epoch(secs, zone=Utc)
    None => ()
  }
  match (iso_year, iso_week, iso_wd) {
    (Some(y), Some(w), Some(wd)) => {
      let dd = Date::of_isocalendar(y, w, wd)
      year = dd.year
      month = dd.month
      mday = dd.day
      saw_date = true
    }
    _ => ()
  }
  if week_mode != 0 {
    match week_wd {
      Some(wd) => {
        let dd = date_from_week(year, week_num, wd, week_mode)
        year = dd.year
        month = dd.month
        mday = dd.day
        saw_date = true
      }
      None => ()
    }
  }
  match century {
    Some(c) => if !full_year { year = c * 100 + year % 100 } else { () }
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
  match offset {
    Some(0) => Zoned(date~, time~, zone=Utc)
    Some(m) => Zoned(date~, time~, zone=Offset(m))
    None => Plain(date~, time~)
  }
}

///|
fn date_from_week(
  year : Int32,
  week : Int32,
  wd_sun : Int32,
  mode : Int32,
) -> Date {
  let jan1 = { year, month: 1, day: 1, }.weekday()
  let (first, day) = if mode == 1 {
    (jan1, wd_sun)
  } else {
    ((jan1 + 6) % 7, (wd_sun + 6) % 7)
  }
  let doy = if week == 0 {
    1 + day - first
  } else {
    1 + (7 - first) % 7 + (week - 1) * 7 + day
  }
  { year, month: 1, day: 1, }.plus_days(doy - 1)
}

///|
fn skip_weekday(s : String, j : Int32, names : LocaleNames) -> Int32 {
  for table in [names.weekdays_long, names.weekdays_short] {
    for w in table {
      if match_ci_prefix(s, j, w) is Some(next) {
        return next
      }
    }
  }
  skip_name(s, j)
}

///|
fn read_meridiem(
  s : String,
  j : Int32,
  names : LocaleNames,
) -> (Bool, Int32) raise Refused {
  if match_ci_prefix(s, j, names.am) is Some(next) {
    return (false, next)
  }
  if match_ci_prefix(s, j, names.pm) is Some(next) {
    return (true, next)
  }
  if j + 2 > s.length() {
    raise Truncated("expected AM, PM, am or pm")
  }
  let word = s[j:j + 2].to_owned().to_upper()
  match word {
    "AM" => (false, j + 2)
    "PM" => (true, j + 2)
    _ => raise Malformed("expected AM/PM at \{j}")
  }
}

///|
fn read_month_names(
  s : String,
  j : Int32,
  names : LocaleNames,
) -> (Int32, Int32) raise Refused {
  for k = 0; k < names.months_long.length() && k < 12; k = k + 1 {
    if match_ci_prefix(s, j, names.months_long[k]) is Some(next) {
      return (k + 1, next)
    }
  }
  for k = 0; k < names.months_short.length() && k < 12; k = k + 1 {
    if match_ci_prefix(s, j, names.months_short[k]) is Some(next) {
      return (k + 1, next)
    }
  }
  read_month(s, j)
}
