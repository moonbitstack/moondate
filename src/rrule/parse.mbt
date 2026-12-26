// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// `RRule` record, constructor, RFC 5545/7529 parser, and canonical formatter.

///|
/// A parsed RFC 5545 / RFC 7529 recurrence rule (`RRULE`).
#derive(Eq, Debug)
pub(all) struct RRule {
  freq : Freq
  interval : Int32
  count : Int32?
  until : Until?
  wkst : Weekday
  bymonth : Array[MonthSpec]
  bymonthday : Array[Int32]
  byyearday : Array[Int32]
  byweekno : Array[Int32]
  byday : Array[NWeekday]
  byhour : Array[Int32]
  byminute : Array[Int32]
  bysecond : Array[Int32]
  bysetpos : Array[Int32]
  rscale : @cal.Calendar?
  skip : Skip
}

///|
pub extend RRule with Debug::{to_repr}

///|
pub extend RRule with Eq::{not_equal, equal}

///|
/// Construct an `RRule` directly with sensible RFC 5545 defaults.
pub fn RRule::new(
  freq : Freq,
  interval~ : Int32 = 1,
  count? : Int32,
  until? : Until,
  wkst~ : Weekday = Mon,
  bymonth~ : Array[MonthSpec] = [],
  bymonthday~ : Array[Int32] = [],
  byyearday~ : Array[Int32] = [],
  byweekno~ : Array[Int32] = [],
  byday~ : Array[NWeekday] = [],
  byhour~ : Array[Int32] = [],
  byminute~ : Array[Int32] = [],
  bysecond~ : Array[Int32] = [],
  bysetpos~ : Array[Int32] = [],
  rscale? : @cal.Calendar,
  skip~ : Skip = Omit,
) -> RRule raise Refused {
  if interval < 1 {
    raise Range(field="INTERVAL", got=interval, low=1, high=2147483647)
  }
  if count is Some(_) && until is Some(_) {
    raise Malformed("COUNT and UNTIL cannot both be set")
  }
  if count is Some(c) && c < 0 {
    raise Range(field="COUNT", got=c, low=0, high=2147483647)
  }
  {
    freq,
    interval,
    count,
    until,
    wkst,
    bymonth,
    bymonthday,
    byyearday,
    byweekno,
    byday,
    byhour,
    byminute,
    bysecond,
    bysetpos,
    rscale,
    skip,
  }
}

///|
/// Parse an RFC 5545 / RFC 7529 `RRULE` string (with or without leading
/// `"RRULE:"` prefix).
pub fn RRule::parse(input : StringView) -> RRule raise Refused {
  let raw = trim_ascii(input.to_owned())
  let body = if raw.to_upper().has_prefix("RRULE:") {
    raw[6:].to_owned()
  } else {
    raw
  }
  if body.length() == 0 {
    raise Malformed("empty RRULE")
  }
  let mut freq : Freq? = None
  let mut interval = 1
  let mut count : Int32? = None
  let mut until : Until? = None
  let mut wkst : Weekday = Mon
  let mut bymonth : Array[MonthSpec] = []
  let mut bymonthday : Array[Int32] = []
  let mut byyearday : Array[Int32] = []
  let mut byweekno : Array[Int32] = []
  let mut byday : Array[NWeekday] = []
  let mut byhour : Array[Int32] = []
  let mut byminute : Array[Int32] = []
  let mut bysecond : Array[Int32] = []
  let mut bysetpos : Array[Int32] = []
  let mut rscale : @cal.Calendar? = None
  let mut skip : Skip = Omit
  let mut saw_skip = false
  for part in split_char(body, ';') {
    if part.length() == 0 {
      continue
    }
    let eq = find_char(part, '=')
    if eq <= 0 || eq + 1 >= part.length() {
      raise Malformed("expected KEY=VALUE in: " + part)
    }
    let k = part[:eq].to_owned().to_upper()
    let v = part[eq + 1:].to_owned()
    match k {
      "FREQ" => freq = Some(parse_freq(v))
      "INTERVAL" => interval = parse_int_range(v, 1, 2147483647, "INTERVAL")
      "COUNT" => count = Some(parse_int_range(v, 0, 2147483647, "COUNT"))
      "UNTIL" => until = Some(parse_until(v))
      "WKST" => wkst = Weekday::from_code(v)
      "BYMONTH" => bymonth = parse_month_list(v)
      "BYMONTHDAY" => bymonthday = parse_nonzero_list(v, -31, 31, "BYMONTHDAY")
      "BYYEARDAY" => byyearday = parse_nonzero_list(v, -366, 366, "BYYEARDAY")
      "BYWEEKNO" => byweekno = parse_nonzero_list(v, -53, 53, "BYWEEKNO")
      "BYDAY" => byday = parse_byday_list(v)
      "BYHOUR" => byhour = parse_int_list(v, 0, 23, "BYHOUR")
      "BYMINUTE" => byminute = parse_int_list(v, 0, 59, "BYMINUTE")
      "BYSECOND" => bysecond = parse_int_list(v, 0, 59, "BYSECOND")
      "BYSETPOS" => bysetpos = parse_nonzero_list(v, -366, 366, "BYSETPOS")
      "RSCALE" =>
        rscale = Some(
          @cal.Calendar::parse(v) catch {
            e => raise Malformed(e.to_string())
          },
        )
      "SKIP" => {
        saw_skip = true
        skip = match v.to_upper() {
          "OMIT" => Omit
          "BACKWARD" => Backward
          "FORWARD" => Forward
          _ => raise Malformed("unknown SKIP value: " + v)
        }
      }
      _ => raise Malformed("unknown RRULE parameter: " + k)
    }
  }
  let resolved_freq = match freq {
    Some(f) => f
    None => raise Malformed("FREQ is required")
  }
  if count is Some(_) && until is Some(_) {
    raise Malformed("COUNT and UNTIL cannot both be set")
  }
  if saw_skip && rscale is None {
    raise Malformed("SKIP requires RSCALE (RFC 7529)")
  }
  for ms in bymonth {
    if ms.leap && rscale is None {
      raise Malformed("leap month \{ms} requires RSCALE (RFC 7529)")
    }
  }
  {
    freq: resolved_freq,
    interval,
    count,
    until,
    wkst,
    bymonth,
    bymonthday,
    byyearday,
    byweekno,
    byday,
    byhour,
    byminute,
    bysecond,
    bysetpos,
    rscale,
    skip,
  }
}

///|
pub impl Show for RRule with fn output(self, logger) {
  let parts : Array[String] = []
  match self.rscale {
    Some(c) => parts.push("RSCALE=" + c.id().to_upper())
    None => ()
  }
  parts.push("FREQ=" + self.freq.to_string())
  if self.interval != 1 {
    parts.push("INTERVAL=" + self.interval.to_string())
  }
  match self.count {
    Some(c) => parts.push("COUNT=" + c.to_string())
    None => ()
  }
  match self.until {
    Some(u) => parts.push("UNTIL=" + format_until(u))
    None => ()
  }
  if self.bymonth.length() > 0 {
    parts.push("BYMONTH=" + join_months(self.bymonth))
  }
  if self.byweekno.length() > 0 {
    parts.push("BYWEEKNO=" + join_ints(self.byweekno))
  }
  if self.byyearday.length() > 0 {
    parts.push("BYYEARDAY=" + join_ints(self.byyearday))
  }
  if self.bymonthday.length() > 0 {
    parts.push("BYMONTHDAY=" + join_ints(self.bymonthday))
  }
  if self.byday.length() > 0 {
    parts.push("BYDAY=" + join_days(self.byday))
  }
  if self.byhour.length() > 0 {
    parts.push("BYHOUR=" + join_ints(self.byhour))
  }
  if self.byminute.length() > 0 {
    parts.push("BYMINUTE=" + join_ints(self.byminute))
  }
  if self.bysecond.length() > 0 {
    parts.push("BYSECOND=" + join_ints(self.bysecond))
  }
  if self.bysetpos.length() > 0 {
    parts.push("BYSETPOS=" + join_ints(self.bysetpos))
  }
  if self.wkst != Mon {
    parts.push("WKST=" + self.wkst.to_code())
  }
  if self.rscale is Some(_) && self.skip != Omit {
    parts.push("SKIP=" + self.skip.to_string())
  }
  for i = 0; i < parts.length(); i = i + 1 {
    if i > 0 {
      logger.write_char(';')
    }
    logger.write_string(parts[i])
  }
}

///|
pub extend RRule with Show::{to_string, output}
