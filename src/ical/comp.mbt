// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Core RFC 5545 / 5546 / 7986 iCalendar error, property, alarm, timezone, and calendar types.

///|
/// Error raised when parsing, validating, or converting iCalendar data.
#derive(Eq, Debug)
pub(all) suberror Refused {
  Malformed(String)
  Unknown(String)
  Limit(kind~ : String, got~ : Int32, max~ : Int32)
  BadValue(String)
}

///|
pub impl Show for Refused with fn output(self, logger) {
  match self {
    Malformed(m) => logger.write_string("malformed ical: " + m)
    Unknown(u) => logger.write_string("unknown ical item: " + u)
    Limit(kind~, got~, max~) =>
      logger.write_string("ical \{kind} limit exceeded: \{got} > \{max}")
    BadValue(v) => logger.write_string("invalid ical value: " + v)
  }
}

///|
pub extend Refused with Debug::{to_repr}

///|
pub extend Refused with Show::{to_string, output}

///|
pub extend Refused with Eq::{not_equal, equal}

///|
/// Generic iCalendar property preserving name, parameters, and raw value.
#derive(Eq, Debug)
pub(all) struct Property {
  name : String
  params : Array[Param]
  value : String
}

///|
pub extend Property with Debug::{to_repr}

///|
pub extend Property with Eq::{not_equal, equal}

///|
/// Construct a property (name uppercased).
pub fn Property::new(
  name : String,
  value : String,
  params~ : Array[Param] = [],
) -> Property {
  { name: name.to_upper(), params, value, }
}

///|
/// Fetch the first value of a named parameter on this property.
pub fn Property::param(self : Property, name : StringView) -> String? {
  param_value(self.params, name)
}

///|
/// Preserved unknown or extension component (`X-*` or future IANA components).
#derive(Eq, Debug)
pub(all) struct RawComp {
  name : String
  props : Array[Property]
  sub : Array[RawComp]
}

///|
pub extend RawComp with Debug::{to_repr}

///|
pub extend RawComp with Eq::{not_equal, equal}

///|
/// `VALARM` component.
#derive(Eq, Debug)
pub(all) struct Alarm {
  action : String
  trigger : String
  description : String?
  summary : String?
  duration : String?
  repeat : Int32?
  props : Array[Property]
}

///|
pub extend Alarm with Debug::{to_repr}

///|
pub extend Alarm with Eq::{not_equal, equal}

///|
/// Creates a new `VALARM` component with the given action and optional trigger.
pub fn Alarm::new(
  action~ : String = "DISPLAY",
  trigger~ : String = "-PT15M",
  description? : String,
  summary? : String,
  duration? : String,
  repeat? : Int32,
  props~ : Array[Property] = [],
) -> Alarm {
  { action, trigger, description, summary, duration, repeat, props, }
}

///|
/// `STANDARD` or `DAYLIGHT` sub-component of `VTIMEZONE`.
#derive(Eq, Debug)
pub(all) struct TzRule {
  kind : String
  dtstart : String
  tzoffsetfrom : String
  tzoffsetto : String
  tzname : Array[String]
  rrules : Array[String]
  rdates : Array[String]
  props : Array[Property]
}

///|
pub extend TzRule with Debug::{to_repr}

///|
pub extend TzRule with Eq::{not_equal, equal}

///|
/// Creates a new `VTIMEZONE` `STANDARD` or `DAYLIGHT` observability rule.
pub fn TzRule::new(
  kind : String,
  dtstart : String,
  tzoffsetfrom : String,
  tzoffsetto : String,
  tzname~ : Array[String] = [],
  rrules~ : Array[String] = [],
  rdates~ : Array[String] = [],
  props~ : Array[Property] = [],
) -> TzRule {
  {
    kind: kind.to_upper(),
    dtstart,
    tzoffsetfrom,
    tzoffsetto,
    tzname,
    rrules,
    rdates,
    props,
  }
}

///|
/// `VTIMEZONE` component.
#derive(Eq, Debug)
pub(all) struct Timezone {
  tzid : String
  last_modified : String?
  tzurl : String?
  rules : Array[TzRule]
  props : Array[Property]
}

///|
pub extend Timezone with Debug::{to_repr}

///|
pub extend Timezone with Eq::{not_equal, equal}

///|
/// Creates a new `VTIMEZONE` component identified by `tzid`.
pub fn Timezone::new(
  tzid : String,
  last_modified? : String,
  tzurl? : String,
  rules~ : Array[TzRule] = [],
  props~ : Array[Property] = [],
) -> Timezone {
  { tzid, last_modified, tzurl, rules, props, }
}

///|
/// Union of all top-level iCalendar components.
#derive(Eq, Debug)
pub(all) enum Component {
  Event(Event)
  Todo(Todo)
  Journal(Journal)
  FreeBusy(FreeBusy)
  Timezone(Timezone)
  Alarm(Alarm)
  Raw(RawComp)
}

///|
pub extend Component with Debug::{to_repr}

///|
pub extend Component with Eq::{not_equal, equal}

///|
/// Root `VCALENDAR` object (RFC 5545 + RFC 5546 + RFC 7986 metadata).
#derive(Eq, Debug)
pub(all) struct Calendar {
  prodid : String
  version : String
  calscale : String?
  method_ : String?
  name : String?
  description : String?
  refresh_interval : String?
  color : String?
  uid : String?
  props : Array[Property]
  components : Array[Component]
}

///|
pub extend Calendar with Debug::{to_repr}

///|
pub extend Calendar with Eq::{not_equal, equal}

///|
/// Creates a new `VCALENDAR` container with `prodid`, version, and optional metadata.
pub fn Calendar::new(
  prodid~ : String = "-//MoonBit//moondate//EN",
  version~ : String = "2.0",
  calscale? : String,
  method_? : String,
  name? : String,
  description? : String,
  refresh_interval? : String,
  color? : String,
  uid? : String,
  props~ : Array[Property] = [],
  components~ : Array[Component] = [],
) -> Calendar {
  {
    prodid,
    version,
    calscale,
    method_,
    name,
    description,
    refresh_interval,
    color,
    uid,
    props,
    components,
  }
}
