// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// The predefined layouts Go's `time` package ships with, so a caller need not
/// spell the reference time out by hand.
pub const ANSIC : String = "Mon Jan _2 15:04:05 2006"

///|
/// Go `time.UnixDate` layout (`"Mon Jan _2 15:04:05 MST 2006"`).
pub const UnixDate : String = "Mon Jan _2 15:04:05 MST 2006"

///|
/// Go `time.RubyDate` layout (`"Mon Jan 02 15:04:05 -0700 2006"`).
pub const RubyDate : String = "Mon Jan 02 15:04:05 -0700 2006"

///|
/// Go `time.RFC822` layout (`"02 Jan 06 15:04 MST"`).
pub const RFC822 : String = "02 Jan 06 15:04 MST"

///|
/// Go `time.RFC822Z` layout (`"02 Jan 06 15:04 -0700"`).
pub const RFC822Z : String = "02 Jan 06 15:04 -0700"

///|
/// Go `time.RFC850` layout (`"Monday, 02-Jan-06 15:04:05 MST"`).
pub const RFC850 : String = "Monday, 02-Jan-06 15:04:05 MST"

///|
/// Go `time.RFC1123` layout (`"Mon, 02 Jan 2006 15:04:05 MST"`).
pub const RFC1123 : String = "Mon, 02 Jan 2006 15:04:05 MST"

///|
/// Go `time.RFC1123Z` layout (`"Mon, 02 Jan 2006 15:04:05 -0700"`).
pub const RFC1123Z : String = "Mon, 02 Jan 2006 15:04:05 -0700"

///|
/// Go `time.RFC3339` layout (`"2006-01-02T15:04:05Z07:00"`).
pub const RFC3339 : String = "2006-01-02T15:04:05Z07:00"

///|
/// Go `time.RFC3339Nano` layout (`"2006-01-02T15:04:05.999999999Z07:00"`).
pub const RFC3339Nano : String = "2006-01-02T15:04:05.999999999Z07:00"

///|
/// Go `time.Kitchen` layout (`"3:04PM"`).
pub const Kitchen : String = "3:04PM"

///|
/// Go `time.Stamp` layout (`"Jan _2 15:04:05"`).
pub const Stamp : String = "Jan _2 15:04:05"

///|
/// Go `time.StampMilli` layout (`"Jan _2 15:04:05.000"`).
pub const StampMilli : String = "Jan _2 15:04:05.000"

///|
/// Go `time.StampMicro` layout (`"Jan _2 15:04:05.000000"`).
pub const StampMicro : String = "Jan _2 15:04:05.000000"

///|
/// Go `time.StampNano` layout (`"Jan _2 15:04:05.000000000"`).
pub const StampNano : String = "Jan _2 15:04:05.000000000"

///|
/// Go `time.DateTime` layout (`"2006-01-02 15:04:05"`).
pub const DateTime : String = "2006-01-02 15:04:05"

///|
/// Go `time.DateOnly` layout (`"2006-01-02"`).
pub const DateOnly : String = "2006-01-02"

///|
/// Go `time.TimeOnly` layout (`"15:04:05"`).
pub const TimeOnly : String = "15:04:05"

///|
priv enum GKind {
  GLit
  GYear4
  GYear2
  GMonLong
  GMonShort
  GMon2
  GMon1
  GDay2
  GDay1
  GDaySpace
  GDayYear3
  GDaySpaceYear3
  GWDShort
  GWDLong
  GH24
  GH12z
  GH12
  GMin2
  GMin1
  GSec2
  GSec1
  GFrac
  GTZAbbr
  GTZColon
  GTZSign
  GMeridiem
}

///|
priv struct GToken {
  kind : GKind
  text : String
}

///|
fn scan_layout(layout : String) -> Array[GToken] {
  let toks = []
  let mut i = 0
  while i < layout.length() {
    let (tok, next) = scan_token(layout, i)
    toks.push(tok)
    i = next
  }
  toks
}

///|
fn scan_token(layout : String, i : Int32) -> (GToken, Int32) {
  let c = layout[i].to_int()
  if (c == 0x2e || c == 0x2c) && i + 1 < layout.length() {
    let digit = layout[i + 1].to_int()
    if digit == 0x30 || digit == 0x39 {
      let mut k = i + 1
      while k < layout.length() && layout[k].to_int() == digit {
        k = k + 1
      }
      if k == layout.length() || !is_digit(layout[k].to_int()) {
        return ({ kind: GFrac, text: layout[i:k].to_owned(), }, k)
      }
    }
  }
  if c == 0x5f && starts_at(layout, i + 1, "2006") {
    return ({ kind: GLit, text: "_", }, i + 1)
  }
  let candidates : Array[(String, GKind)] = [
    ("Monday", GWDLong),
    ("January", GMonLong),
    ("Z07:00:00", GTZColon),
    ("Z070000", GTZColon),
    ("Z07:00", GTZColon),
    ("Z0700", GTZColon),
    ("Z07", GTZColon),
    ("-07:00:00", GTZSign),
    ("-070000", GTZSign),
    ("-07:00", GTZSign),
    ("-0700", GTZSign),
    ("-07", GTZSign),
    ("2006", GYear4),
    ("Mon", GWDShort),
    ("Jan", GMonShort),
    ("MST", GTZAbbr),
    ("002", GDayYear3),
    ("06", GYear2),
    ("01", GMon2),
    ("02", GDay2),
    ("15", GH24),
    ("03", GH12z),
    ("PM", GMeridiem),
    ("pm", GMeridiem),
    ("AM", GMeridiem),
    ("am", GMeridiem),
    ("__2", GDaySpaceYear3),
    ("_2", GDaySpace),
    ("04", GMin2),
    ("05", GSec2),
    ("1", GMon1),
    ("2", GDay1),
    ("3", GH12),
    ("4", GMin1),
    ("5", GSec1),
  ]
  for c = 0; c < candidates.length(); c = c + 1 {
    let (s, knd) = candidates[c]
    if starts_at(layout, i, s) {
      return ({ kind: knd, text: s, }, i + s.length())
    }
  }
  ({ kind: GLit, text: layout[i:i + 1].to_owned(), }, i + 1)
}

///|
fn starts_at(layout : String, i : Int32, s : String) -> Bool {
  if i + s.length() > layout.length() {
    return false
  }
  for k = 0; k < s.length(); k = k + 1 {
    if layout[i + k].to_int() != s[k].to_int() {
      return false
    }
  }
  true
}

///|
fn year_field(year : Int32, width : Int32) -> String {
  if year < 0 {
    "-" + pad(-year, width)
  } else {
    pad(year, width)
  }
}

///|
fn pad_space(n : Int32, width : Int32) -> String {
  let s = n.to_string()
  if s.length() >= width {
    return s
  }
  let out = StringBuilder()
  for _ in s.length()..<width {
    out.write_char(' ')
  }
  out.write_string(s)
  out.to_string()
}

///|
fn frac_text(nano : Int32, text : String) -> String {
  let p = text.length() - 1
  let sep = text[0].unsafe_to_char().to_string()
  let scale = power10(9 - p)
  let first = nano / scale
  let digits = pad(first, p)
  if text[1].to_int() == 0x30 {
    sep + digits
  } else {
    let mut s = digits
    while s.length() > 0 && s[s.length() - 1].to_int() == 48 {
      s = s[0:s.length() - 1].to_owned()
    }
    if s.length() == 0 {
      ""
    } else {
      sep + s
    }
  }
}

///|
fn offset_pattern(off : Int32, text : String) -> String {
  let sign = if off < 0 { "-" } else { "+" }
  let a = if off < 0 { -off } else { off }
  let hh = a / 60
  let mm = a % 60
  let colons = count_char(text, 0x3a)
  let mut digits = 0
  for k = 0; k < text.length(); k = k + 1 {
    if is_digit(text[k].to_int()) {
      digits = digits + 1
    }
  }
  if colons == 0 {
    if digits <= 2 {
      sign + pad(hh, 2)
    } else if digits <= 4 {
      sign + pad(hh, 2) + pad(mm, 2)
    } else {
      sign + pad(hh, 2) + pad(mm, 2) + "00"
    }
  } else if colons == 1 {
    sign + pad(hh, 2) + ":" + pad(mm, 2)
  } else {
    sign + pad(hh, 2) + ":" + pad(mm, 2) + ":00"
  }
}

///|
fn count_char(s : String, c : Int32) -> Int32 {
  let mut n = 0
  for i = 0; i < s.length(); i = i + 1 {
    if s[i].to_int() == c {
      n = n + 1
    }
  }
  n
}

///|
fn match_lit(s : String, j : Int32, text : String) -> Int32 raise Refused {
  let mut k = j
  for c = 0; c < text.length(); c = c + 1 {
    let ch = text[c].to_int()
    if ch == 0x20 {
      while k < s.length() && s[k].to_int() == 0x20 {
        k = k + 1
      }
    } else {
      if k >= s.length() || s[k].to_int() != ch {
        raise Malformed("text does not match the layout at \{k}")
      }
      k = k + 1
    }
  }
  k
}
