// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 5545 VEVENT, VTODO, VJOURNAL, and VFREEBUSY component structs.

///|
/// `VEVENT` component.
#derive(Eq, Debug)
pub(all) struct Event {
  uid : String
  dtstamp : String?
  dtstart : Property?
  dtend : Property?
  duration : String?
  summary : String?
  description : String?
  location : String?
  status : String?
  transp : String?
  class_ : String?
  priority : Int32?
  categories : Array[String]
  organizer : Property?
  attendees : Array[Property]
  rrules : Array[String]
  exrules : Array[String]
  rdates : Array[Property]
  exdates : Array[Property]
  recurrence_id : Property?
  alarms : Array[Alarm]
  props : Array[Property]
}

///|
pub extend Event with Debug::{to_repr}

///|
pub extend Event with Eq::{not_equal, equal}

///|
/// Creates a new `VEVENT` component identified by `uid`.
pub fn Event::new(
  uid : String,
  dtstamp? : String,
  dtstart? : Property,
  dtend? : Property,
  duration? : String,
  summary? : String,
  description? : String,
  location? : String,
  status? : String,
  transp? : String,
  class_? : String,
  priority? : Int32,
  categories~ : Array[String] = [],
  organizer? : Property,
  attendees~ : Array[Property] = [],
  rrules~ : Array[String] = [],
  exrules~ : Array[String] = [],
  rdates~ : Array[Property] = [],
  exdates~ : Array[Property] = [],
  recurrence_id? : Property,
  alarms~ : Array[Alarm] = [],
  props~ : Array[Property] = [],
) -> Event {
  {
    uid,
    dtstamp,
    dtstart,
    dtend,
    duration,
    summary,
    description,
    location,
    status,
    transp,
    class_,
    priority,
    categories,
    organizer,
    attendees,
    rrules,
    exrules,
    rdates,
    exdates,
    recurrence_id,
    alarms,
    props,
  }
}

///|
/// `VTODO` component.
#derive(Eq, Debug)
pub(all) struct Todo {
  uid : String
  dtstamp : String?
  dtstart : Property?
  due : Property?
  completed : String?
  duration : String?
  summary : String?
  description : String?
  location : String?
  status : String?
  class_ : String?
  priority : Int32?
  percent_complete : Int32?
  categories : Array[String]
  organizer : Property?
  attendees : Array[Property]
  rrules : Array[String]
  exrules : Array[String]
  rdates : Array[Property]
  exdates : Array[Property]
  recurrence_id : Property?
  alarms : Array[Alarm]
  props : Array[Property]
}

///|
pub extend Todo with Debug::{to_repr}

///|
pub extend Todo with Eq::{not_equal, equal}

///|
/// Creates a new `VTODO` component identified by `uid`.
pub fn Todo::new(
  uid : String,
  dtstamp? : String,
  dtstart? : Property,
  due? : Property,
  completed? : String,
  duration? : String,
  summary? : String,
  description? : String,
  location? : String,
  status? : String,
  class_? : String,
  priority? : Int32,
  percent_complete? : Int32,
  categories~ : Array[String] = [],
  organizer? : Property,
  attendees~ : Array[Property] = [],
  rrules~ : Array[String] = [],
  exrules~ : Array[String] = [],
  rdates~ : Array[Property] = [],
  exdates~ : Array[Property] = [],
  recurrence_id? : Property,
  alarms~ : Array[Alarm] = [],
  props~ : Array[Property] = [],
) -> Todo {
  {
    uid,
    dtstamp,
    dtstart,
    due,
    completed,
    duration,
    summary,
    description,
    location,
    status,
    class_,
    priority,
    percent_complete,
    categories,
    organizer,
    attendees,
    rrules,
    exrules,
    rdates,
    exdates,
    recurrence_id,
    alarms,
    props,
  }
}

///|
/// `VJOURNAL` component.
#derive(Eq, Debug)
pub(all) struct Journal {
  uid : String
  dtstamp : String?
  dtstart : Property?
  summary : String?
  description : String?
  status : String?
  class_ : String?
  categories : Array[String]
  organizer : Property?
  attendees : Array[Property]
  rrules : Array[String]
  rdates : Array[Property]
  exdates : Array[Property]
  recurrence_id : Property?
  props : Array[Property]
}

///|
pub extend Journal with Debug::{to_repr}

///|
pub extend Journal with Eq::{not_equal, equal}

///|
/// Creates a new `VJOURNAL` component identified by `uid`.
pub fn Journal::new(
  uid : String,
  dtstamp? : String,
  dtstart? : Property,
  summary? : String,
  description? : String,
  status? : String,
  class_? : String,
  categories~ : Array[String] = [],
  organizer? : Property,
  attendees~ : Array[Property] = [],
  rrules~ : Array[String] = [],
  rdates~ : Array[Property] = [],
  exdates~ : Array[Property] = [],
  recurrence_id? : Property,
  props~ : Array[Property] = [],
) -> Journal {
  {
    uid,
    dtstamp,
    dtstart,
    summary,
    description,
    status,
    class_,
    categories,
    organizer,
    attendees,
    rrules,
    rdates,
    exdates,
    recurrence_id,
    props,
  }
}

///|
/// `VFREEBUSY` component.
#derive(Eq, Debug)
pub(all) struct FreeBusy {
  uid : String
  dtstamp : String?
  dtstart : Property?
  dtend : Property?
  organizer : Property?
  attendees : Array[Property]
  freebusy : Array[Property]
  props : Array[Property]
}

///|
pub extend FreeBusy with Debug::{to_repr}

///|
pub extend FreeBusy with Eq::{not_equal, equal}

///|
/// Creates a new `VFREEBUSY` component identified by `uid`.
pub fn FreeBusy::new(
  uid : String,
  dtstamp? : String,
  dtstart? : Property,
  dtend? : Property,
  organizer? : Property,
  attendees~ : Array[Property] = [],
  freebusy~ : Array[Property] = [],
  props~ : Array[Property] = [],
) -> FreeBusy {
  { uid, dtstamp, dtstart, dtend, organizer, attendees, freebusy, props, }
}
