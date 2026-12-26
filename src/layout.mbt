// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A precompiled Go reference-time layout token stream for hot-path formatting
/// and parsing without re-scanning the layout string on every call.
struct CompiledLayout {
  text : String
  tokens : Array[GToken]
}

///|
/// Compile a Go reference-time layout string into a reusable `CompiledLayout`.
pub fn CompiledLayout::compile(layout : StringView) -> CompiledLayout {
  let text = layout.to_owned()
  { text, tokens: scan_layout(text), }
}

///|
/// Return the original layout string from which `self` was compiled.
pub fn CompiledLayout::source(self : CompiledLayout) -> String {
  self.text
}

///|
/// Format `moment` using this precompiled Go reference-time layout.
pub fn CompiledLayout::format(self : CompiledLayout, moment : Moment) -> String {
  let (d, t, z, _) = decompose(moment)
  let off = match z {
    Some(zone) => zone.minutes()
    None => 0
  }
  let out = StringBuilder()
  for i = 0; i < self.tokens.length(); i = i + 1 {
    out.write_string(render_token(self.tokens[i], d, t, off, z))
  }
  out.to_string()
}

///|
/// Parse `src` using this precompiled Go reference-time layout.
pub fn CompiledLayout::parse(
  self : CompiledLayout,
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
  let mut doy : Int32? = None
  let mut pm : Bool? = None
  let mut off : Int32? = None
  let mut full_year = false
  let mut saw_date = false
  let mut saw_time = false
  let mut j = 0
  for i = 0; i < toks.length(); i = i + 1 {
    let tok = toks[i]
    match tok.kind {
      GLit => j = match_lit(s, j, tok.text)
      GYear4 => {
        let (v, k) = take(s, j, 4)
        year = v
        full_year = true
        j = k
        saw_date = true
      }
      GYear2 => {
        let (v, k) = take(s, j, 2)
        year = if v < 69 { 2000 + v } else { 1900 + v }
        j = k
        saw_date = true
      }
      GMonLong | GMonShort => {
        let (m, k) = read_month(s, j)
        month = m
        j = k
        saw_date = true
      }
      GMon2 | GMon1 => {
        let (v, k) = take(s, j, 2)
        month = v
        j = k
        saw_date = true
      }
      GDay2 | GDay1 => {
        let (v, k) = take(s, j, 2)
        mday = v
        j = k
        saw_date = true
      }
      GDaySpace => {
        if j < s.length() && s[j].to_int() == 0x20 {
          j = j + 1
        }
        let (v, k) = take(s, j, 2)
        mday = v
        j = k
        saw_date = true
      }
      GDayYear3 => {
        let (v, k) = take(s, j, 3)
        doy = Some(v)
        j = k
      }
      GDaySpaceYear3 => {
        while j < s.length() && s[j].to_int() == 0x20 {
          j = j + 1
        }
        let (v, k) = take(s, j, 3)
        doy = Some(v)
        j = k
      }
      GWDShort | GWDLong => j = skip_name(s, j)
      GH24 | GH12z | GH12 => {
        let (v, k) = take(s, j, 2)
        hour = v
        j = k
        saw_time = true
      }
      GMin2 | GMin1 => {
        let (v, k) = take(s, j, 2)
        minute = v
        j = k
        saw_time = true
      }
      GSec2 | GSec1 => {
        let (v, k) = take(s, j, 2)
        sec = v
        j = k
        saw_time = true
      }
      GFrac => {
        let sep = tok.text[0].to_int()
        let required = tok.text[1].to_int() == 0x30
        if j < s.length() && s[j].to_int() == sep {
          j = j + 1
          let p = tok.text.length() - 1
          let start = j
          let mut v = 0
          while j < s.length() && is_digit(s[j].to_int()) && j - start < p {
            v = v * 10 + (s[j].to_int() - 48)
            j = j + 1
          }
          if j == start {
            raise Malformed("expected digits for the fraction at \{start}")
          }
          for _ in (j - start)..<9 {
            v = v * 10
          }
          nano = v
        } else if required {
          raise Malformed("expected a dot before the fraction at \{j}")
        }
      }
      GTZAbbr => j = skip_name(s, j)
      GTZColon | GTZSign => {
        let (o, k) = read_offset(s, j)
        off = Some(o)
        j = k
      }
      GMeridiem => {
        if j + 2 > s.length() {
          raise Truncated("expected AM, PM, am or pm")
        }
        let word = s[j:j + 2].to_owned().to_upper()
        pm = match word {
          "AM" => Some(false)
          "PM" => Some(true)
          _ => raise Malformed("expected AM/PM at \{j}")
        }
        j = j + 2
      }
    }
  }
  match pm {
    Some(true) => if hour < 12 { hour = hour + 12 }
    Some(false) => if hour == 12 { hour = 0 }
    None => ()
  }
  match (doy, full_year) {
    (Some(v), true) => {
      let base = { year, month: 1, day: 1, }
      let dd = base.plus_days(v - 1)
      year = dd.year
      month = dd.month
      mday = dd.day
      saw_date = true
    }
    _ => ()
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
/// A moment written by a Go reference-time layout.
///
/// `Moment::layout(RFC3339)` is `2006-01-02T15:04:05Z07:00` with the fields
/// filled in, which is the same text Go's `time.Format` would write for the same
/// instant. A moment with no zone writes its offset forms as if it sat at UTC, and
/// a bare time or date is padded with 1 January 1900 as `strftime` does.
pub fn Moment::layout(self : Moment, layout : StringView) -> String {
  CompiledLayout::compile(layout).format(self)
}

///|
/// A moment read by a Go reference-time layout.
///
/// The layout is the pattern the text must follow: each field token pulls its
/// value out, and literal characters — including a layout space, which swallows any
/// run of whitespace — must match. A layout that names an offset yields a `Zoned`
/// moment; one that does not yields `Plain`, `Day` or `Clock`, as [`parse`] does.
pub fn parse_layout(
  src : StringView,
  layout : StringView,
) -> Moment raise Refused {
  CompiledLayout::compile(layout).parse(src)
}

///|
fn render_token(
  tok : GToken,
  d : Date,
  t : Time,
  off : Int32,
  z : Zone?,
) -> String {
  match tok.kind {
    GLit => tok.text
    GYear4 => year_field(d.year, 4)
    GYear2 => pad((d.year % 100 + 100) % 100, 2)
    GMonLong => long_months[d.month - 1]
    GMonShort => months[d.month - 1]
    GMon2 => pad(d.month, 2)
    GMon1 => d.month.to_string()
    GDay2 => pad(d.day, 2)
    GDay1 => d.day.to_string()
    GDaySpace =>
      if d.day < 10 {
        " " + d.day.to_string()
      } else {
        d.day.to_string()
      }
    GDayYear3 => pad(d.yearday(), 3)
    GDaySpaceYear3 => pad_space(d.yearday(), 3)
    GWDShort => weekdays[d.weekday()]
    GWDLong => long_days[d.weekday()]
    GH24 => pad(t.hour, 2)
    GH12z => pad(hour12(t), 2)
    GH12 => hour12(t).to_string()
    GMin2 => pad(t.minute, 2)
    GMin1 => t.minute.to_string()
    GSec2 => pad(t.second, 2)
    GSec1 => t.second.to_string()
    GFrac => frac_text(t.nano, tok.text)
    GTZAbbr =>
      match z {
        Some(Named(zone)) => zone.abbrev
        _ =>
          if off == 0 {
            "UTC"
          } else {
            let sign = if off < 0 { "-" } else { "+" }
            let a = if off < 0 { -off } else { off }
            sign + pad(a / 60, 2) + ":" + pad(a % 60, 2)
          }
      }
    GTZColon => if off == 0 { "Z" } else { offset_pattern(off, tok.text) }
    GTZSign => offset_pattern(off, tok.text)
    GMeridiem => {
      let upper = tok.text[0].to_int() == 0x50 || tok.text[0].to_int() == 0x41
      if t.hour >= 12 {
        if upper {
          "PM"
        } else {
          "pm"
        }
      } else if upper {
        "AM"
      } else {
        "am"
      }
    }
  }
}
