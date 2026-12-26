// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Token scanning and formatting helpers for RFC 5545 / RFC 7529 `RRULE`.

///|
fn parse_freq(s : String) -> Freq raise Refused {
  match s.to_upper() {
    "YEARLY" => Yearly
    "MONTHLY" => Monthly
    "WEEKLY" => Weekly
    "DAILY" => Daily
    "HOURLY" => Hourly
    "MINUTELY" => Minutely
    "SECONDLY" => Secondly
    _ => raise Malformed("unknown FREQ: " + s)
  }
}

///|
fn parse_until(s : String) -> Until raise Refused {
  let u = s.to_upper()
  if u.length() == 8 {
    return DateOnly(parse_basic_date(u))
  }
  if (u.length() == 15 || u.length() == 16) && u[8].unsafe_to_char() == 'T' {
    let d = parse_basic_date(u[:8].to_owned())
    let h = parse_uint_fixed(u[9:11].to_owned(), "UNTIL hour")
    let m = parse_uint_fixed(u[11:13].to_owned(), "UNTIL minute")
    let sec = parse_uint_fixed(u[13:15].to_owned(), "UNTIL second")
    let t = @moondate.Time::new(h, m, second=sec) catch {
      e => raise Malformed(e.to_string())
    }
    if u.length() == 16 {
      if u[15].unsafe_to_char() != 'Z' {
        raise Malformed("expected Z suffix in UNTIL: " + s)
      }
      let ep = d.days().to_int64() * 86400L +
        (h * 3600 + m * 60 + sec).to_int64()
      return Utc(@moondate.Instant::from_unix(ep))
    }
    return Local(d, t)
  }
  let parsed = @moondate.parse(s) catch {
    e => raise Malformed("invalid UNTIL: " + e.to_string())
  }
  match parsed {
    @moondate.Day(date~) => DateOnly(date)
    @moondate.Plain(date~, time~) => Local(date, time)
    @moondate.Zoned(..) =>
      match @moondate.Instant::from_moment(parsed) {
        Some(inst) => Utc(inst)
        None => raise Malformed("invalid zoned UNTIL: " + s)
      }
    @moondate.Clock(_) => raise Malformed("UNTIL cannot be clock-only")
  }
}

///|
fn parse_basic_date(s : String) -> @moondate.Date raise Refused {
  let y = parse_uint_fixed(s[:4].to_owned(), "UNTIL year")
  let m = parse_uint_fixed(s[4:6].to_owned(), "UNTIL month")
  let d = parse_uint_fixed(s[6:8].to_owned(), "UNTIL day")
  @moondate.Date::new(y, m, d) catch {
    e => raise Malformed(e.to_string())
  }
}

///|
fn format_until(u : Until) -> String {
  match u {
    DateOnly(d) => pad4(d.year) + pad2(d.month) + pad2(d.day)
    Local(d, t) =>
      pad4(d.year) +
      pad2(d.month) +
      pad2(d.day) +
      "T" +
      pad2(t.hour) +
      pad2(t.minute) +
      pad2(t.second)
    Utc(inst) =>
      match inst.to_moment() {
        @moondate.Zoned(date~, time~, ..) =>
          pad4(date.year) +
          pad2(date.month) +
          pad2(date.day) +
          "T" +
          pad2(time.hour) +
          pad2(time.minute) +
          pad2(time.second) +
          "Z"
        _ => ""
      }
  }
}

///|
fn parse_month_list(s : String) -> Array[MonthSpec] raise Refused {
  let out : Array[MonthSpec] = []
  for item in split_char(s, ',') {
    let up = item.to_upper()
    let leap = up.has_suffix("L")
    let num_str = if leap { up[:up.length() - 1].to_owned() } else { up }
    let m = parse_int_range(num_str, 1, 13, "BYMONTH")
    out.push({ month: m, leap, })
  }
  out
}

///|
fn parse_byday_list(s : String) -> Array[NWeekday] raise Refused {
  let out : Array[NWeekday] = []
  for item in split_char(s, ',') {
    let up = item.to_upper()
    if up.length() < 2 {
      raise Malformed("invalid BYDAY item: " + item)
    }
    let wd = Weekday::from_code(up[up.length() - 2:].to_owned())
    let nth = if up.length() == 2 {
      None
    } else {
      let n = parse_int_range(up[:up.length() - 2].to_owned(), -53, 53, "BYDAY")
      if n == 0 {
        raise Range(field="BYDAY", got=0, low=-53, high=53)
      }
      Some(n)
    }
    out.push({ nth, weekday: wd, })
  }
  out
}

///|
fn parse_int_list(
  s : String,
  low : Int32,
  high : Int32,
  field : String,
) -> Array[Int32] raise Refused {
  let out : Array[Int32] = []
  for item in split_char(s, ',') {
    out.push(parse_int_range(item, low, high, field))
  }
  out
}

///|
fn parse_nonzero_list(
  s : String,
  low : Int32,
  high : Int32,
  field : String,
) -> Array[Int32] raise Refused {
  let out : Array[Int32] = []
  for item in split_char(s, ',') {
    let n = parse_int_range(item, low, high, field)
    if n == 0 {
      raise Range(field~, got=0, low~, high~)
    }
    out.push(n)
  }
  out
}

///|
fn parse_int_range(
  s : String,
  low : Int32,
  high : Int32,
  field : String,
) -> Int32 raise Refused {
  if s.length() == 0 {
    raise Malformed("empty integer in " + field)
  }
  let mut sign = 1
  let mut i = 0
  if s[0].unsafe_to_char() == '-' {
    sign = -1
    i = 1
  } else if s[0].unsafe_to_char() == '+' {
    i = 1
  }
  if i >= s.length() {
    raise Malformed("invalid integer in " + field + ": " + s)
  }
  let mut acc : Int64 = 0L
  while i < s.length() {
    let d = s[i].to_int() - 48
    if d < 0 || d > 9 {
      raise Malformed("invalid integer in " + field + ": " + s)
    }
    acc = acc * 10L + d.to_int64()
    if acc > 2147483648L {
      raise Range(field~, got=2147483647, low~, high~)
    }
    i = i + 1
  }
  let signed = (acc * sign.to_int64()).to_int()
  if signed < low || signed > high {
    raise Range(field~, got=signed, low~, high~)
  }
  signed
}

///|
fn parse_uint_fixed(s : String, field : String) -> Int32 raise Refused {
  parse_int_range(s, 0, 9999, field)
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0" + n.to_string()
  } else {
    n.to_string()
  }
}

///|
fn pad4(n : Int32) -> String {
  let s = n.to_string()
  if s.length() >= 4 {
    s
  } else {
    let sb = StringBuilder()
    for _ in s.length()..<4 {
      sb.write_char('0')
    }
    sb.write_string(s)
    sb.to_string()
  }
}

///|
fn trim_ascii(s : String) -> String {
  let mut a = 0
  let mut b = s.length()
  while a < b && s[a].to_int() <= 0x20 {
    a = a + 1
  }
  while b > a && s[b - 1].to_int() <= 0x20 {
    b = b - 1
  }
  s[a:b].to_owned()
}

///|
fn find_char(s : String, c : Char) -> Int32 {
  for i = 0; i < s.length(); i = i + 1 {
    if s[i].unsafe_to_char() == c {
      return i
    }
  }
  -1
}

///|
fn split_char(s : String, c : Char) -> Array[String] {
  let out : Array[String] = []
  let mut start = 0
  for i = 0; i <= s.length(); i = i + 1 {
    if i == s.length() || s[i].unsafe_to_char() == c {
      out.push(s[start:i].to_owned())
      start = i + 1
    }
  }
  out
}

///|
fn join_ints(xs : Array[Int32]) -> String {
  let sb = StringBuilder()
  for i = 0; i < xs.length(); i = i + 1 {
    if i > 0 {
      sb.write_char(',')
    }
    sb.write_string(xs[i].to_string())
  }
  sb.to_string()
}

///|
fn join_months(xs : Array[MonthSpec]) -> String {
  let sb = StringBuilder()
  for i = 0; i < xs.length(); i = i + 1 {
    if i > 0 {
      sb.write_char(',')
    }
    sb.write_string(xs[i].to_string())
  }
  sb.to_string()
}

///|
fn join_days(xs : Array[NWeekday]) -> String {
  let sb = StringBuilder()
  for i = 0; i < xs.length(); i = i + 1 {
    if i > 0 {
      sb.write_char(',')
    }
    sb.write_string(xs[i].to_string())
  }
  sb.to_string()
}
