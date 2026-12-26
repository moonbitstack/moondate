// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A POSIX TZ string: the standard offset, and either no daylight saving or the
/// two changes that bracket it.
///
/// RFC 8536 §3.3 puts one of these in every TZif footer, which is how a file that
/// stops in 2037 still answers for 2100. The grammar is POSIX's `TZ`, extended
/// there to allow a quoted name like `<+0545>` and seconds in the offsets.
#derive(Eq, Hash, Debug, ToJson, FromJson)
pub(all) struct Rule {
  std_offset : Int32
  std_abbrev : String
  /// `None` when the zone has no daylight saving at all.
  dst_offset : Int32?
  dst_abbrev : String
  dst_start : ClockRule?
  dst_end : ClockRule?
}

///|
pub extend Rule with Debug::{to_repr}

///|
pub extend Rule with Eq::{not_equal, equal}

///|
pub extend Rule with Hash::{hash, hash_combine}

///|
pub extend Rule with ToJson::{to_json}

///|
pub extend Rule with FromJson::{from_json}

///|
/// A POSIX TZ string read.
///
/// `EST5EDT,M3.2.0,M11.1.0` is New York; `UTC0` is UTC; `<+0545>-5:45` is a fixed
/// offset with a name that needs the angle brackets because of the sign. The
/// offset in the string is what to *add* to local time to get UTC, so its sign is
/// the opposite of the one a timestamp writes, which is the one trap in the whole
/// format.
pub fn Rule::parse(text : StringView) -> Rule raise Refused {
  let s = text.to_owned()
  let (std_abbrev, start) = name_of(s, 0)
  let (std_west, from) = offset_of(s, start, "standard offset")
  let mut i = from
  let std_offset = -std_west
  if i >= s.length() {
    return {
      std_offset,
      std_abbrev,
      dst_offset: None,
      dst_abbrev: "",
      dst_start: None,
      dst_end: None,
    }
  }
  let mut dst_abbrev = std_abbrev
  if at(s, i) != ',' {
    let (name, next) = name_of(s, i)
    dst_abbrev = name
    i = next
  }
  let mut dst_offset = std_offset + 3600
  if i < s.length() && at(s, i) != ',' {
    let (west, next) = offset_of(s, i, "daylight-saving offset")
    dst_offset = -west
    i = next
  }
  if i >= s.length() {
    return {
      std_offset,
      std_abbrev,
      dst_offset: Some(dst_offset),
      dst_abbrev,
      dst_start: Some({
        onset: MonthWeekDay(month=3, week=2, weekday=0),
        seconds: 7200,
      }),
      dst_end: Some({
        onset: MonthWeekDay(month=11, week=1, weekday=0),
        seconds: 7200,
      }),
    }
  }
  if at(s, i) != ',' {
    raise Malformed(kind="a POSIX TZ string: a comma before the rules", at=i)
  }
  let (start, next) = clock_rule_of(s, i + 1)
  i = next
  if at(s, i) != ',' {
    raise Malformed(kind="a POSIX TZ string: a comma between the rules", at=i)
  }
  let (end, next) = clock_rule_of(s, i + 1)
  i = next
  if i != s.length() {
    raise Malformed(kind="a POSIX TZ string: trailing text", at=i)
  }
  {
    std_offset,
    std_abbrev,
    dst_offset: Some(dst_offset),
    dst_abbrev,
    dst_start: Some(start),
    dst_end: Some(end),
  }
}

///|
/// The string a rule is written as, in the form [`Rule::parse`] reads.
pub fn Rule::text(self : Rule) -> String {
  let out = StringBuilder()
  out.write_string(posix_name(self.std_abbrev))
  out.write_string(posix_offset(self.std_offset))
  match (self.dst_offset, self.dst_start, self.dst_end) {
    (Some(dst), Some(start), Some(end)) => {
      out.write_string(posix_name(self.dst_abbrev))
      if dst != self.std_offset + 3600 {
        out.write_string(posix_offset(dst))
      }
      out.write_string(",")
      out.write_string(posix_clock_rule(start))
      out.write_string(",")
      out.write_string(posix_clock_rule(end))
    }
    _ => ()
  }
  out.to_string()
}

///|
/// What the rule reads at an instant.
///
/// The two changes are placed year by year rather than tabulated: a rule is a
/// pattern, and asking it about a date a century out costs a handful of date
/// computations, which is how a TZif footer answers past the end of its table.
pub fn Rule::at(self : Rule, epoch : Int64) -> Reading {
  match (self.dst_offset, self.dst_start, self.dst_end) {
    (Some(dst_offset), Some(start), Some(end)) => {
      let year = year_of(epoch)
      let mut begun = -9223372036854775808L
      let mut daylight = false
      for y in [year - 1, year, year + 1] {
        let opens = instant_of(start, y, self.std_offset)
        let closes = instant_of(end, y, dst_offset)
        if opens <= epoch && opens > begun {
          begun = opens
          daylight = true
        }
        if closes <= epoch && closes > begun {
          begun = closes
          daylight = false
        }
      }
      if daylight {
        {
          epoch: begun,
          offset: dst_offset,
          is_dst: true,
          abbrev: self.dst_abbrev,
        }
      } else {
        {
          epoch: begun,
          offset: self.std_offset,
          is_dst: false,
          abbrev: self.std_abbrev,
        }
      }
    }
    _ =>
      {
        epoch,
        offset: self.std_offset,
        is_dst: false,
        abbrev: self.std_abbrev,
      }
  }
}

///|
fn name_of(s : String, from : Int32) -> (String, Int32) raise Refused {
  if at(s, from) == '<' {
    let mut i = from + 1
    while i < s.length() && at(s, i) != '>' {
      i = i + 1
    }
    if i >= s.length() {
      raise Malformed(kind="a POSIX TZ name: a closing angle bracket", at=from)
    }
    if i == from + 1 {
      raise Malformed(
        kind="a POSIX TZ name: something inside the brackets",
        at=from,
      )
    }
    return (s[from + 1:i].to_owned(), i + 1)
  }
  let mut i = from
  while i < s.length() && is_letter(at(s, i)) {
    i = i + 1
  }
  if i - from < 3 {
    raise Malformed(kind="a POSIX TZ name: at least three letters", at=from)
  }
  (s[from:i].to_owned(), i)
}

///|
fn posix_name(name : String) -> String {
  let mut plain = name.length() >= 3
  for i = 0; i < name.length(); i = i + 1 {
    if !is_letter(at(name, i)) {
      plain = false
    }
  }
  if plain {
    name
  } else {
    "<" + name + ">"
  }
}
