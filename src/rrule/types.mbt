// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Why an RFC 5545 / RFC 7529 recurrence rule was refused or halted.
#derive(Eq, Debug)
pub(all) suberror Refused {
  Malformed(String)
  Range(field~ : String, got~ : Int32, low~ : Int32, high~ : Int32)
  Exceeded(steps~ : Int32)
}

///|
pub impl Show for Refused with fn output(self, logger) {
  match self {
    Malformed(m) => logger.write_string("malformed rrule: " + m)
    Range(field~, got~, low~, high~) =>
      logger.write_string("\{field} is \{got}, outside \{low}..\{high}")
    Exceeded(steps~) =>
      logger.write_string("rrule step budget exceeded after \{steps} steps")
  }
}

///|
pub extend Refused with Debug::{to_repr}

///|
pub extend Refused with Show::{to_string, output}

///|
pub extend Refused with Eq::{not_equal, equal}

///|
/// Recurrence frequency (`FREQ` in RFC 5545 §3.3.10).
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Freq {
  Yearly
  Monthly
  Weekly
  Daily
  Hourly
  Minutely
  Secondly
}

///|
pub extend Freq with Debug::{to_repr}

///|
pub extend Freq with Eq::{not_equal, equal}

///|
pub extend Freq with Compare::{compare, lt, le, ge, gt}

///|
pub extend Freq with Hash::{hash, hash_combine}

///|
pub extend Freq with ToJson::{to_json}

///|
pub extend Freq with FromJson::{from_json}

///|
pub impl Show for Freq with fn output(self, logger) {
  logger.write_string(
    match self {
      Yearly => "YEARLY"
      Monthly => "MONTHLY"
      Weekly => "WEEKLY"
      Daily => "DAILY"
      Hourly => "HOURLY"
      Minutely => "MINUTELY"
      Secondly => "SECONDLY"
    },
  )
}

///|
pub extend Freq with Show::{to_string, output}

///|
/// Day of week (`MO`..`SU`) used by `BYDAY` and `WKST`.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Weekday {
  Mon
  Tue
  Wed
  Thu
  Fri
  Sat
  Sun
}

///|
pub extend Weekday with Debug::{to_repr}

///|
pub extend Weekday with Eq::{not_equal, equal}

///|
pub extend Weekday with Compare::{compare, lt, le, ge, gt}

///|
pub extend Weekday with Hash::{hash, hash_combine}

///|
pub extend Weekday with ToJson::{to_json}

///|
pub extend Weekday with FromJson::{from_json}

///|
/// Two-letter RFC 5545 weekday code (`"MO"`..`"SU"`).
pub fn Weekday::to_code(self : Weekday) -> String {
  match self {
    Mon => "MO"
    Tue => "TU"
    Wed => "WE"
    Thu => "TH"
    Fri => "FR"
    Sat => "SA"
    Sun => "SU"
  }
}

///|
/// Parse a two-letter RFC 5545 weekday code (`"MO"`..`"SU"`, case-insensitive).
pub fn Weekday::from_code(s : StringView) -> Weekday raise Refused {
  match s.to_owned().to_upper() {
    "MO" => Mon
    "TU" => Tue
    "WE" => Wed
    "TH" => Thu
    "FR" => Fri
    "SA" => Sat
    "SU" => Sun
    other => raise Malformed("unknown weekday: " + other)
  }
}

///|
/// Convert to Sunday = 0 .. Saturday = 6 matching `@moondate.Date::weekday`.
pub fn Weekday::to_sunday0(self : Weekday) -> Int32 {
  match self {
    Sun => 0
    Mon => 1
    Tue => 2
    Wed => 3
    Thu => 4
    Fri => 5
    Sat => 6
  }
}

///|
/// Convert from Sunday = 0 .. Saturday = 6 matching `@moondate.Date::weekday`.
pub fn Weekday::from_sunday0(w : Int32) -> Weekday {
  match (w % 7 + 7) % 7 {
    0 => Sun
    1 => Mon
    2 => Tue
    3 => Wed
    4 => Thu
    5 => Fri
    _ => Sat
  }
}

///|
pub impl Show for Weekday with fn output(self, logger) {
  logger.write_string(self.to_code())
}

///|
pub extend Weekday with Show::{to_string, output}

///|
/// A `BYDAY` entry with an optional signed ordinal (`+2MO`, `-1FR`, `TU`).
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct NWeekday {
  nth : Int32?
  weekday : Weekday
}

///|
pub extend NWeekday with Debug::{to_repr}

///|
pub extend NWeekday with Eq::{not_equal, equal}

///|
pub extend NWeekday with Compare::{compare, lt, le, ge, gt}

///|
pub extend NWeekday with Hash::{hash, hash_combine}

///|
pub extend NWeekday with ToJson::{to_json}

///|
pub extend NWeekday with FromJson::{from_json}

///|
pub impl Show for NWeekday with fn output(self, logger) {
  match self.nth {
    Some(n) => logger.write_string("\{n}\{self.weekday.to_code()}")
    None => logger.write_string(self.weekday.to_code())
  }
}

///|
pub extend NWeekday with Show::{to_string, output}

///|
/// A `BYMONTH` entry supporting RFC 7529 leap months (`5L`).
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) struct MonthSpec {
  month : Int32
  leap : Bool
}

///|
pub extend MonthSpec with Debug::{to_repr}

///|
pub extend MonthSpec with Eq::{not_equal, equal}

///|
pub extend MonthSpec with Compare::{compare, lt, le, ge, gt}

///|
pub extend MonthSpec with Hash::{hash, hash_combine}

///|
pub extend MonthSpec with ToJson::{to_json}

///|
pub extend MonthSpec with FromJson::{from_json}

///|
pub impl Show for MonthSpec with fn output(self, logger) {
  logger.write_string(
    if self.leap {
      "\{self.month}L"
    } else {
      self.month.to_string()
    },
  )
}

///|
pub extend MonthSpec with Show::{to_string, output}

///|
/// RFC 7529 `SKIP` policy when a calendar date or leap month does not exist in
/// a recurrence period.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Skip {
  Omit
  Backward
  Forward
}

///|
pub extend Skip with Debug::{to_repr}

///|
pub extend Skip with Eq::{not_equal, equal}

///|
pub extend Skip with Compare::{compare, lt, le, ge, gt}

///|
pub extend Skip with Hash::{hash, hash_combine}

///|
pub extend Skip with ToJson::{to_json}

///|
pub extend Skip with FromJson::{from_json}

///|
pub impl Show for Skip with fn output(self, logger) {
  logger.write_string(
    match self {
      Omit => "OMIT"
      Backward => "BACKWARD"
      Forward => "FORWARD"
    },
  )
}

///|
pub extend Skip with Show::{to_string, output}

///|
/// Inclusive `UNTIL` boundary in UTC, floating wall time, or date-only form.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Until {
  Utc(@moondate.Instant)
  Local(@moondate.Date, @moondate.Time)
  DateOnly(@moondate.Date)
}

///|
pub extend Until with Debug::{to_repr}

///|
pub extend Until with Eq::{not_equal, equal}

///|
pub extend Until with Compare::{compare, lt, le, ge, gt}

///|
pub extend Until with Hash::{hash, hash_combine}

///|
pub extend Until with ToJson::{to_json}

///|
pub extend Until with FromJson::{from_json}
