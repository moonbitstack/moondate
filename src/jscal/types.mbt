// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 8984 JSCalendar scalar enums, error type, and nested value objects.

///|
/// Error raised when decoding, patching, or converting JSCalendar data.
#derive(Eq, Debug)
pub(all) suberror Refused {
  Malformed(String)
  BadPatch(String)
  BadType(String)
  BadValue(String)
  Convert(@ical.Refused)
}

///|
pub impl Show for Refused with fn output(self, logger) {
  match self {
    Malformed(m) => logger.write_string("malformed jscal: " + m)
    BadPatch(m) => logger.write_string("invalid jscal patch: " + m)
    BadType(m) => logger.write_string("invalid jscal @type: " + m)
    BadValue(m) => logger.write_string("invalid jscal value: " + m)
    Convert(e) => logger.write_string("jscal/ical conversion: " + e.to_string())
  }
}

///|
pub extend Refused with Debug::{to_repr}

///|
pub extend Refused with Show::{to_string, output}

///|
pub extend Refused with Eq::{not_equal, equal}

///|
/// Clamp a JSCalendar `percentComplete` / progress value into `[0, 100]`.
pub fn clamp_percent(p : Int32) -> Int32 {
  if p < 0 {
    0
  } else if p > 100 {
    100
  } else {
    p
  }
}

///|
/// Scheduling status (`status` in RFC 8984).
#derive(Eq, Debug)
pub(all) enum Status {
  Tentative
  Confirmed
  Cancelled
  NeedsAction
  InProcess
  Completed
  Failed
  Custom(String)
}

///|
pub extend Status with Debug::{to_repr}

///|
pub extend Status with Eq::{not_equal, equal}

///|
/// Privacy classification (`privacy` in RFC 8984).
#derive(Eq, Debug)
pub(all) enum Privacy {
  Public
  Private
  Secret
  Custom(String)
}

///|
pub extend Privacy with Debug::{to_repr}

///|
pub extend Privacy with Eq::{not_equal, equal}

///|
/// Free/busy transparency (`freeBusyStatus` in RFC 8984).
#derive(Eq, Debug)
pub(all) enum FreeBusyStatus {
  Free
  Busy
  Custom(String)
}

///|
pub extend FreeBusyStatus with Debug::{to_repr}

///|
pub extend FreeBusyStatus with Eq::{not_equal, equal}

///|
/// Relationship type (`relation` in RFC 8984).
#derive(Eq, Debug)
pub(all) enum Relation {
  First
  Next
  Child
  Parent
  Custom(String)
}

///|
pub extend Relation with Debug::{to_repr}

///|
pub extend Relation with Eq::{not_equal, equal}

///|
/// Physical location object (`Location`).
#derive(Eq, Debug)
pub(all) struct Location {
  name : String?
  description : String?
  coordinates : String?
  time_zone : String?
}

///|
pub extend Location with Debug::{to_repr}

///|
pub extend Location with Eq::{not_equal, equal}

///|
/// Creates a new RFC 8984 `Location` descriptor.
pub fn Location::new(
  name? : String,
  description? : String,
  coordinates? : String,
  time_zone? : String,
) -> Location {
  { name, description, coordinates, time_zone, }
}

///|
/// Online/virtual location object (`VirtualLocation`).
#derive(Eq, Debug)
pub(all) struct VirtualLocation {
  name : String?
  description : String?
  uri : String
  features : Array[String]
}

///|
pub extend VirtualLocation with Debug::{to_repr}

///|
pub extend VirtualLocation with Eq::{not_equal, equal}

///|
/// Meeting or task participant (`Participant`).
#derive(Eq, Debug)
pub(all) struct Participant {
  name : String?
  email : String?
  kind : String?
  roles : Array[String]
  participation_status : String?
  rsvp : Bool?
}

///|
pub extend Participant with Debug::{to_repr}

///|
pub extend Participant with Eq::{not_equal, equal}

///|
/// Reminder/alert object (`Alert`).
#derive(Eq, Debug)
pub(all) struct Alert {
  trigger : String
  action : String
  description : String?
  related_to : Map[String, Relation]
}

///|
pub extend Alert with Debug::{to_repr}

///|
pub extend Alert with Eq::{not_equal, equal}

///|
/// External link object (`Link`).
#derive(Eq, Debug)
pub(all) struct Link {
  href : String
  content_type : String?
  title : String?
  rel : String?
}

///|
pub extend Link with Debug::{to_repr}

///|
pub extend Link with Eq::{not_equal, equal}

///|
/// Time zone recurrence rule object (`TimeZoneRule`).
#derive(Eq, Debug)
pub(all) struct TimeZoneRule {
  start : String
  offset_from : String
  offset_to : String
  recurrence_rules : Array[String]
  names : Array[String]
}

///|
pub extend TimeZoneRule with Debug::{to_repr}

///|
pub extend TimeZoneRule with Eq::{not_equal, equal}

///|
/// RFC 8984 JSON-Pointer patch object for `recurrenceOverrides`.
#derive(Eq, Debug)
pub(all) struct PatchObject {
  patches : Map[String, @json.Json]
}

///|
pub extend PatchObject with Debug::{to_repr}

///|
pub extend PatchObject with Eq::{not_equal, equal}
