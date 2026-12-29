// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 8984 top-level Event, Task, Group, and JsObject types.

///|
/// RFC 8984 `Event` object.
#derive(Eq, Debug)
pub(all) struct JsEvent {
  uid : String
  title : String?
  description : String?
  start : String?
  duration : String?
  time_zone : String?
  status : Status?
  privacy : Privacy?
  free_busy_status : FreeBusyStatus?
  priority : Int32?
  categories : Array[String]
  color : String?
  recurrence_rules : Array[String]
  excluded_recurrence_rules : Array[String]
  recurrence_overrides : Map[String, PatchObject]
  locations : Map[String, Location]
  virtual_locations : Map[String, VirtualLocation]
  participants : Map[String, Participant]
  alerts : Map[String, Alert]
  links : Map[String, Link]
  extra : Map[String, @json.Json]
}

///|
pub extend JsEvent with Debug::{to_repr}

///|
pub extend JsEvent with Eq::{not_equal, equal}

///|
/// Creates a new RFC 8984 `JSCalendar` `Event` object identified by `uid`.
pub fn JsEvent::new(
  uid : String,
  title? : String,
  description? : String,
  start? : String,
  duration? : String,
  time_zone? : String,
  status? : Status,
  privacy? : Privacy,
  free_busy_status? : FreeBusyStatus,
  priority? : Int32,
  categories~ : Array[String] = [],
  color? : String,
  recurrence_rules~ : Array[String] = [],
  excluded_recurrence_rules~ : Array[String] = [],
  recurrence_overrides~ : Map[String, PatchObject] = Map([]),
  locations~ : Map[String, Location] = Map([]),
  virtual_locations~ : Map[String, VirtualLocation] = Map([]),
  participants~ : Map[String, Participant] = Map([]),
  alerts~ : Map[String, Alert] = Map([]),
  links~ : Map[String, Link] = Map([]),
  extra~ : Map[String, @json.Json] = Map([]),
) -> JsEvent {
  {
    uid,
    title,
    description,
    start,
    duration,
    time_zone,
    status,
    privacy,
    free_busy_status,
    priority,
    categories,
    color,
    recurrence_rules,
    excluded_recurrence_rules,
    recurrence_overrides,
    locations,
    virtual_locations,
    participants,
    alerts,
    links,
    extra,
  }
}

///|
/// RFC 8984 `Task` object.
#derive(Eq, Debug)
pub(all) struct JsTask {
  uid : String
  title : String?
  description : String?
  start : String?
  due : String?
  duration : String?
  estimated_duration : String?
  time_zone : String?
  status : Status?
  privacy : Privacy?
  free_busy_status : FreeBusyStatus?
  priority : Int32?
  percent_complete : Int32?
  progress : String?
  categories : Array[String]
  color : String?
  recurrence_rules : Array[String]
  excluded_recurrence_rules : Array[String]
  recurrence_overrides : Map[String, PatchObject]
  locations : Map[String, Location]
  virtual_locations : Map[String, VirtualLocation]
  participants : Map[String, Participant]
  alerts : Map[String, Alert]
  links : Map[String, Link]
  extra : Map[String, @json.Json]
}

///|
pub extend JsTask with Debug::{to_repr}

///|
pub extend JsTask with Eq::{not_equal, equal}

///|
/// Creates a new RFC 8984 `JSCalendar` `Task` object identified by `uid`.
pub fn JsTask::new(
  uid : String,
  title? : String,
  description? : String,
  start? : String,
  due? : String,
  duration? : String,
  estimated_duration? : String,
  time_zone? : String,
  status? : Status,
  privacy? : Privacy,
  free_busy_status? : FreeBusyStatus,
  priority? : Int32,
  percent_complete? : Int32,
  progress? : String,
  categories~ : Array[String] = [],
  color? : String,
  recurrence_rules~ : Array[String] = [],
  excluded_recurrence_rules~ : Array[String] = [],
  recurrence_overrides~ : Map[String, PatchObject] = Map([]),
  locations~ : Map[String, Location] = Map([]),
  virtual_locations~ : Map[String, VirtualLocation] = Map([]),
  participants~ : Map[String, Participant] = Map([]),
  alerts~ : Map[String, Alert] = Map([]),
  links~ : Map[String, Link] = Map([]),
  extra~ : Map[String, @json.Json] = Map([]),
) -> JsTask {
  let pc = match percent_complete {
    Some(p) => Some(clamp_percent(p))
    None => None
  }
  {
    uid,
    title,
    description,
    start,
    due,
    duration,
    estimated_duration,
    time_zone,
    status,
    privacy,
    free_busy_status,
    priority,
    percent_complete: pc,
    progress,
    categories,
    color,
    recurrence_rules,
    excluded_recurrence_rules,
    recurrence_overrides,
    locations,
    virtual_locations,
    participants,
    alerts,
    links,
    extra,
  }
}

///|
/// RFC 8984 `Group` object containing nested events or tasks.
#derive(Eq, Debug)
pub(all) struct JsGroup {
  uid : String
  title : String?
  description : String?
  entries : Array[JsObject]
  source : String?
  extra : Map[String, @json.Json]
}

///|
pub extend JsGroup with Debug::{to_repr}

///|
pub extend JsGroup with Eq::{not_equal, equal}

///|
/// Top-level RFC 8984 JSCalendar object.
#derive(Eq, Debug)
pub(all) enum JsObject {
  Event(JsEvent)
  Task(JsTask)
  Group(JsGroup)
}

///|
pub extend JsObject with Debug::{to_repr}

///|
pub extend JsObject with Eq::{not_equal, equal}
