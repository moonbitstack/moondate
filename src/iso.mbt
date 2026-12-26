// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A moment read from RFC 3339 text, in whichever of the four shapes it is written.
///
/// `2026-09-22T14:30:00Z` and `…+08:00` are `Zoned`; without an offset it is
/// `Plain`; a bare `2026-09-22` is `Day` and a bare `14:30:00` is `Clock`. TOML
/// 1.0.0 names these four and allows a space in place of the `T`, which is what a
/// person writes; RFC 3339 §5.6 allows it too, under NOTE.
///
/// A year outside 0000 to 9999 keeps the expanded form Temporal writes for it —
/// `+012026-01-02T03:04:05Z`, `-000001-01-02` — so what [`Moment::isoformat`]
/// writes reads back.
///
/// A name in brackets is read when the name is an offset — `[UTC]`, `[+09:00]`,
/// `[-0430]` — because then it says when the moment was by itself. A name that
/// is a place, `[America/New_York]`, is kept when the text carries the offset
/// beside it, and refused when it does not: the place alone does not say which
/// side of a transition the clock was on.
pub fn parse(src : StringView) -> Moment raise Refused {
  let s = spaced(src.to_owned())
  if s.length() >= 5 && at(s, 2) == ':' {
    return Clock(time=time_of(s, 0, s.length()))
  }
  let mut rest = 5
  let mut year : Int32? = None
  if s.length() >= 8 && (at(s, 0) == '+' || at(s, 0) == '-') && at(s, 7) == '-' {
    let y = digits(s, 1, 6)
    year = Some(if at(s, 0) == '-' { -y } else { y })
    rest = 8
  }
  if s.length() < rest + 5 {
    raise Truncated("a date needs ten characters")
  }
  if at(s, rest + 2) != '-' {
    raise Malformed("a date is YYYY-MM-DD")
  }
  let date = match year {
    Some(y) => Date::new(y, digits(s, rest, 2), digits(s, rest + 3, 2))
    None => date_of(s, 0)
  }
  let mut bracket = s.length()
  for i = rest + 5; i < s.length(); i = i + 1 {
    if at(s, i) == '[' {
      bracket = i
      break
    }
  }
  let notes = if bracket < s.length() {
    notes_of(s, bracket)
  } else {
    no_notes()
  }
  if bracket == rest + 5 {
    if notes.zone == "" {
      return Day(date~)
    }
    match offset_of_name(notes.zone) {
      Some(minutes) =>
        return Zoned(
          date~,
          time=Time::new(0, 0),
          zone=named(notes.zone, minutes),
        )
      None => raise Malformed("a bracketed zone needs an offset to go with it")
    }
  }
  let sep = at(s, rest + 5)
  if sep != 'T' && sep != 't' && sep != ' ' {
    raise Malformed("a date and a time are joined by T or a space")
  }
  let name = notes.zone
  let mut cut = bracket
  for i = rest + 6; i < bracket; i = i + 1 {
    let c = at(s, i)
    if c == 'Z' || c == 'z' || c == '+' || c == '-' {
      cut = i
      break
    }
  }
  let time = time_of(s, rest + 6, cut)
  if cut == bracket {
    if name == "" {
      return Plain(date~, time~)
    }
    match offset_of_name(name) {
      Some(minutes) => return Zoned(date~, time~, zone=named(name, minutes))
      None => raise Malformed("a bracketed zone needs an offset to go with it")
    }
  }
  Zoned(date~, time~, zone=with_name(zone_of(s, cut, bracket), name))
}

///|
/// A moment read from ISO 8601 text, which is what [`parse`] does.
pub fn of_isoformat(src : StringView) -> Moment raise Refused {
  parse(src)
}

///|
/// A moment as RFC 3339 text, in the shape it is.
///
/// This is the inverse of [`parse`] and the form TOML writes, so a document read
/// and written again carries the same timestamps.
pub impl Show for Moment with fn output(self, logger) {
  logger.write_string(
    match self {
      Zoned(date~, time~, zone~) =>
        text_of(date) + "T" + text_of_time(time) + text_of_zone(zone)
      Plain(date~, time~) => text_of(date) + "T" + text_of_time(time)
      Day(date~) => text_of(date)
      Clock(time~) => text_of_time(time)
    },
  )
}

///|
pub extend Moment with Show::{to_string, output}

///|
/// The moment as ISO 8601 text, which is what [`Show`] writes.
///
/// `sep` is the character between the date and the time, `T` by default; any
/// character works, and a space is what a log line wants.
///
/// `fraction` is the number of fractional-second digits, 0 to 9, truncated. Left out, it writes as
/// many as the value needs and none for a whole second, which is Temporal's `auto`.
///
/// `offset` writes the zone the moment carries, `Z` for UTC and `±HH:MM` for an
/// offset; `false` leaves the zone off, which is Temporal's `offset: "never"`.
///
/// `zone_name` follows the offset with the name the zone is filed under, in
/// brackets: `2026-11-01T01:30:00-04:00[America/New_York]`, which is Temporal's
/// `timeZoneName: "critical"` and the only way the text keeps the name as well as
/// the instant.
pub fn Moment::isoformat(
  self : Moment,
  sep~ : Char = 'T',
  fraction? : Int32,
  offset~ : Bool = true,
  zone_name~ : Bool = false,
  smallest_unit? : TimeUnit,
  critical~ : Bool = false,
) -> String {
  match self {
    Zoned(date~, time~, zone~) =>
      iso_date(date) +
      sep.to_string() +
      iso_time(time, fraction, smallest_unit) +
      iso_zone(Some(zone), offset) +
      bracket(zone, zone_name, critical)
    Plain(date~, time~) =>
      iso_date(date) + sep.to_string() + iso_time(time, fraction, smallest_unit)
    Day(date~) => iso_date(date)
    Clock(time~) => iso_time(time, fraction, smallest_unit)
  }
}

///|
/// The `Date.prototype.toISOString` shape: always the UTC instant, always three
/// fractional digits, always a trailing `Z`.
///
/// A moment with no zone has no instant of its own, so its wall clock is taken as
/// UTC — the same convention [`Moment::strftime`] uses for a bare time.
pub fn Moment::to_iso_string(self : Moment) -> String {
  let (d0, t0, z) = match self {
    Zoned(date~, time~, zone~) => (date, time, Some(zone))
    Plain(date~, time~) => (date, time, None)
    Day(date~) => (date, midnight, None)
    Clock(time~) => ({ year: 1900, month: 1, day: 1, }, time, None)
  }
  let (date, time) = match z {
    Some(_) =>
      match self.epoch() {
        Some(secs) =>
          match Moment::of_epoch(secs, nano=self.time().nano, zone=Utc) {
            Zoned(date~, time~, ..) => (date, time)
            _ => (d0, t0)
          }
        None => (d0, t0)
      }
    None => (d0, t0)
  }
  iso_date(date) +
  "T" +
  pad(time.hour, 2) +
  ":" +
  pad(time.minute, 2) +
  ":" +
  pad(time.second, 2) +
  "." +
  pad(time.nano / 1_000_000, 3) +
  "Z"
}

///|
/// The `Date.prototype.toUTCString` shape: `Tue, 22 Sep 2026 05:30:05 GMT`.
///
/// This is the HTTP date form [`Moment::http_text`] already writes, on the UTC
/// instant, which is exactly what ECMAScript's `toUTCString` produces.
pub fn Moment::to_utc_string(self : Moment) -> String raise Refused {
  self.http_text()
}

///|
fn iso_date(d : Date) -> String {
  let head = if d.year >= 0 && d.year <= 9999 {
    pad(d.year, 4)
  } else if d.year < 0 {
    "-" + pad(-d.year, 6)
  } else {
    "+" + pad(d.year, 6)
  }
  head + "-" + pad(d.month, 2) + "-" + pad(d.day, 2)
}

///|
fn iso_time(t : Time, fraction : Int32?, smallest : TimeUnit?) -> String {
  let head = match smallest {
    Some(Hours) => pad(t.hour, 2)
    Some(Minutes) => pad(t.hour, 2) + ":" + pad(t.minute, 2)
    _ => pad(t.hour, 2) + ":" + pad(t.minute, 2) + ":" + pad(t.second, 2)
  }
  if smallest is Some(Hours) || smallest is Some(Minutes) {
    return head
  }
  match fraction {
    Some(n) if n <= 0 => head
    Some(n) => {
      let n = if n > 9 { 9 } else { n }
      head + "." + pad(t.nano / power10(9 - n), n)
    }
    None => {
      if t.nano == 0 {
        return head
      }
      let mut frac = pad(t.nano, 9)
      while frac.length() > 1 && frac[frac.length() - 1].to_int() == 48 {
        frac = frac[0:frac.length() - 1].to_owned()
      }
      head + "." + frac
    }
  }
}

///|
fn iso_zone(z : Zone?, show : Bool) -> String {
  if !show {
    return ""
  }
  match z {
    None => ""
    Some(Utc) => "Z"
    Some(Precise(nanos)) => hhmmss_nanos(nanos)
    Some(zone) => hhmmss(zone.seconds())
  }
}

///|
fn hhmmss_nanos(nanos : Int64) -> String {
  let sign = if nanos < 0 { "-" } else { "+" }
  let a = if nanos < 0 { -nanos } else { nanos }
  let hh = (a / 3_600_000_000_000L).to_int()
  let mm = (a % 3_600_000_000_000L / 60_000_000_000L).to_int()
  let ss = (a % 60_000_000_000L / 1_000_000_000L).to_int()
  let rest = a % 1_000_000_000L
  let mut out = sign +
    (if hh < 10 { "0" } else { "" }) +
    hh.to_string() +
    ":" +
    (if mm < 10 { "0" } else { "" }) +
    mm.to_string() +
    ":" +
    (if ss < 10 { "0" } else { "" }) +
    ss.to_string()
  if rest != 0L {
    let mut digits = (if rest < 100_000_000L { "0" } else { "" }) +
      rest.to_string()
    let want = 9 - digits.length()
    for _ in 0..<want {
      digits = "0" + digits
    }
    while digits.length() > 0 &&
          digits[digits.length() - 1].unsafe_to_char() == '0' {
      digits = digits[:digits.length() - 1].to_owned()
    }
    out = out + "." + digits
  }
  out
}

///|
fn bracket(zone : Zone, wanted : Bool, critical : Bool) -> String {
  match zone {
    Named(name) =>
      if wanted && name.name != "" {
        (if critical { "[!" } else { "[" }) + name.name + "]"
      } else {
        ""
      }
    _ => ""
  }
}

///|
fn text_of(d : Date) -> String {
  let sign = if d.year < 0 { "-" } else { "" }
  let y = if d.year < 0 { -d.year } else { d.year }
  sign + pad(y, 4) + "-" + pad(d.month, 2) + "-" + pad(d.day, 2)
}

///|
fn text_of_time(t : Time) -> String {
  let head = pad(t.hour, 2) + ":" + pad(t.minute, 2) + ":" + pad(t.second, 2)
  if t.nano == 0 {
    return head
  }
  let mut frac = pad(t.nano, 9)
  while frac.length() > 1 && frac[frac.length() - 1].to_int() == 48 {
    frac = frac[0:frac.length() - 1].to_owned()
  }
  head + "." + frac
}

///|
fn text_of_zone(z : Zone) -> String {
  match z {
    Utc => "Z"
    Precise(nanos) => hhmmss_nanos(nanos)
    _ => hhmm(z.minutes())
  }
}

///|
fn hhmm(minutes : Int32) -> String {
  let sign = if minutes < 0 { "-" } else { "+" }
  let a = if minutes < 0 { -minutes } else { minutes }
  sign + pad(a / 60, 2) + ":" + pad(a % 60, 2)
}

///|
fn hhmmss(seconds : Int32) -> String {
  let a = if seconds < 0 { -seconds } else { seconds }
  let head = hhmm(seconds / 60)
  if a % 60 == 0 {
    head
  } else {
    head + ":" + pad(a % 60, 2)
  }
}

///|
fn pad(n : Int32, width : Int32) -> String {
  let s = n.to_string()
  if s.length() >= width {
    return s
  }
  let out = StringBuilder()
  for _ in s.length()..<width {
    out.write_char('0')
  }
  out.write_string(s)
  out.to_string()
}
