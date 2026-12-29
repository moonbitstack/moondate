// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Typed bridges between iCalendar text values and moondate core/period/rrule/zone types.

///|
/// An iCalendar `DATE` or `DATE-TIME` value.
#derive(Eq, Debug)
pub(all) enum ICalDateTime {
  DateOnly(@moondate.Date)
  Floating(@moondate.Date, @moondate.Time)
  Utc(@moondate.Instant)
  Zoned(date~ : @moondate.Date, time~ : @moondate.Time, tzid~ : String)
}

///|
pub extend ICalDateTime with Debug::{to_repr}

///|
pub extend ICalDateTime with Eq::{not_equal, equal}

///|
/// End part of an iCalendar `PERIOD` value.
#derive(Eq, Debug)
pub(all) enum ICalPeriodEnd {
  End(ICalDateTime)
  Span(@moondate.Period)
}

///|
pub extend ICalPeriodEnd with Debug::{to_repr}

///|
pub extend ICalPeriodEnd with Eq::{not_equal, equal}

///|
fn parse_digits(
  s : StringView,
  start : Int32,
  len : Int32,
) -> Int32 raise Refused {
  let raw = s.to_owned()
  if start < 0 || start + len > raw.length() {
    raise BadValue("truncated digit field")
  }
  let mut acc = 0
  for i = start; i < start + len; i = i + 1 {
    let ch = raw[i]
    if ch < '0' || ch > '9' {
      raise BadValue("expected ASCII digit")
    }
    acc = acc * 10 + (ch.to_int() - 48)
  }
  acc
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
  if s.length() == 1 {
    "000" + s
  } else if s.length() == 2 {
    "00" + s
  } else if s.length() == 3 {
    "0" + s
  } else {
    s
  }
}

///|
/// Parse an iCalendar `DATE` (`YYYYMMDD`).
pub fn parse_date(s : StringView) -> @moondate.Date raise Refused {
  let raw = s.to_owned()
  if raw.length() != 8 {
    raise BadValue("DATE must be 8 digits YYYYMMDD: " + raw)
  }
  let y = parse_digits(raw, 0, 4)
  let m = parse_digits(raw, 4, 2)
  let d = parse_digits(raw, 6, 2)
  @moondate.Date::new(y, m, d) catch {
    e => raise BadValue(e.to_string())
  }
}

///|
/// Format a `Date` as iCalendar `YYYYMMDD`.
pub fn format_date(d : @moondate.Date) -> String {
  pad4(d.year) + pad2(d.month) + pad2(d.day)
}

///|
/// Parse an iCalendar `TIME` (`HHMMSS[Z]`). Returns `(time, is_utc)`.
pub fn parse_time(s : StringView) -> (@moondate.Time, Bool) raise Refused {
  let raw = s.to_owned()
  let utc = raw.has_suffix("Z") || raw.has_suffix("z")
  let core = if utc { raw[:raw.length() - 1].to_owned() } else { raw }
  if core.length() != 6 {
    raise BadValue("TIME must be HHMMSS[Z]: " + raw)
  }
  let h = parse_digits(core, 0, 2)
  let m = parse_digits(core, 2, 2)
  let sec = parse_digits(core, 4, 2)
  let t = @moondate.Time::new(h, m, second=sec) catch {
    e => raise BadValue(e.to_string())
  }
  (t, utc)
}

///|
/// Format a `Time` as iCalendar `HHMMSS[Z]`.
pub fn format_time(t : @moondate.Time, utc~ : Bool = false) -> String {
  let base = pad2(t.hour) + pad2(t.minute) + pad2(t.second)
  if utc {
    base + "Z"
  } else {
    base
  }
}

///|
/// Parse an iCalendar `DATE` or `DATE-TIME` (`YYYYMMDD`, `YYYYMMDDTHHMMSS[Z]`).
pub fn parse_datetime(
  s : StringView,
  tzid? : String,
) -> ICalDateTime raise Refused {
  let raw = s.to_owned()
  if raw.length() == 8 {
    return DateOnly(parse_date(raw))
  }
  if raw.length() < 15 || (raw[8] != 'T' && raw[8] != 't') {
    raise BadValue("invalid DATE-TIME: " + raw)
  }
  let d = parse_date(raw[:8])
  let (t, utc) = parse_time(raw[9:])
  if utc {
    let m = @moondate.Moment::combine(d, t, zone=@moondate.Zone::Utc)
    match @moondate.Instant::from_moment(m) {
      Some(inst) => Utc(inst)
      None => raise BadValue("cannot convert UTC datetime to instant")
    }
  } else {
    match tzid {
      Some(z) => Zoned(date=d, time=t, tzid=z)
      None => Floating(d, t)
    }
  }
}

///|
/// Format an `ICalDateTime` into `(value, optional tzid)`.
pub fn format_datetime(dt : ICalDateTime) -> (String, String?) {
  match dt {
    DateOnly(d) => (format_date(d), None)
    Floating(d, t) => (format_date(d) + "T" + format_time(t), None)
    Utc(inst) => {
      let m = inst.to_moment()
      match m.date() {
        Some(d) =>
          (format_date(d) + "T" + format_time(m.time(), utc=true), None)
        None => ("19700101T000000Z", None)
      }
    }
    Zoned(date=d, time=t, tzid=z) =>
      (format_date(d) + "T" + format_time(t), Some(z))
  }
}

///|
/// Convert an `ICalDateTime` to `@moondate.Moment`.
pub fn datetime_to_moment(
  dt : ICalDateTime,
  tz? : @zone.Tz,
) -> @moondate.Moment raise Refused {
  match dt {
    DateOnly(d) => @moondate.Moment::Day(date=d)
    Floating(d, t) => @moondate.Moment::Plain(date=d, time=t)
    Utc(inst) => inst.to_moment()
    Zoned(date=d, time=t, tzid=_) =>
      match tz {
        Some(z) => {
          let m = @moondate.Moment::Plain(date=d, time=t)
          z.zoned(m) catch {
            e => raise BadValue(e.to_string())
          }
        }
        None => @moondate.Moment::Plain(date=d, time=t)
      }
  }
}

///|
/// Build a zoned `ICalDateTime` from a `@zone.ZonedDateTime`.
pub fn datetime_from_zoned(zdt : @zone.ZonedDateTime) -> ICalDateTime {
  Zoned(date=zdt.date(), time=zdt.time(), tzid=zdt.zone_name())
}

///|
/// Parse an iCalendar `DURATION` via `@period.parse`.
pub fn parse_duration(s : StringView) -> @moondate.Period raise Refused {
  @period.parse(s) catch {
    e => raise BadValue(e.to_string())
  }
}

///|
/// Format a `@moondate.Period` as an iCalendar `DURATION`.
pub fn format_duration(p : @moondate.Period) -> String {
  @period.format(p)
}

///|
/// Parse an iCalendar `RRULE` via `@rrule.RRule::parse`.
pub fn parse_rrule(s : StringView) -> @rrule.RRule raise Refused {
  @rrule.RRule::parse(s) catch {
    e => raise BadValue(e.to_string())
  }
}

///|
/// Format an `@rrule.RRule` as an iCalendar `RRULE` value.
pub fn format_rrule(r : @rrule.RRule) -> String {
  r.to_string()
}

///|
/// Parse an iCalendar `PERIOD` (`start/end` or `start/duration`).
pub fn parse_period(
  s : StringView,
) -> (ICalDateTime, ICalPeriodEnd) raise Refused {
  let raw = s.to_owned()
  match raw.find("/") {
    None => raise BadValue("PERIOD missing '/': " + raw)
    Some(idx) => {
      let lhs = parse_datetime(raw[:idx])
      let rhs_s = raw[idx + 1:].to_owned()
      let rhs = if rhs_s.has_prefix("P") ||
        rhs_s.has_prefix("+P") ||
        rhs_s.has_prefix("-P") {
        Span(parse_duration(rhs_s))
      } else {
        End(parse_datetime(rhs_s))
      }
      (lhs, rhs)
    }
  }
}

///|
/// Format an iCalendar `PERIOD`.
pub fn format_period(start : ICalDateTime, end : ICalPeriodEnd) -> String {
  let (s, _) = format_datetime(start)
  let e = match end {
    End(dt) => {
      let (t, _) = format_datetime(dt)
      t
    }
    Span(p) => format_duration(p)
  }
  s + "/" + e
}
