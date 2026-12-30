// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// JSCalendar -> iCalendar conversion and shared value mapping helpers.

///|
fn js_dt_to_ical_prop(
  name : String,
  dt : String,
  tz : String?,
) -> @ical.Property {
  let clean = dt.trim()
  let buf = StringBuilder()
  for ch in clean {
    if ch != '-' && ch != ':' {
      buf.write_char(ch)
    }
  }
  let compact = buf.to_string()
  let params : Array[@ical.Param] = []
  match tz {
    Some(z) =>
      if !compact.has_suffix("Z") && !compact.has_suffix("z") {
        params.push(@ical.Param::single("TZID", z))
      }
    None => ()
  }
  @ical.Property::new(name, compact, params~)
}

///|
fn status_to_ical(s : Status) -> String {
  match s {
    Tentative => "TENTATIVE"
    Confirmed => "CONFIRMED"
    Cancelled => "CANCELLED"
    NeedsAction => "NEEDS-ACTION"
    InProcess => "IN-PROCESS"
    Completed => "COMPLETED"
    Failed => "FAILED"
    Custom(c) => c.to_upper()
  }
}

///|
fn privacy_to_ical(p : Privacy) -> String {
  match p {
    Public => "PUBLIC"
    Private => "PRIVATE"
    Secret => "CONFIDENTIAL"
    Custom(c) => c.to_upper()
  }
}

///|
fn fb_to_ical(f : FreeBusyStatus) -> String {
  match f {
    Free => "TRANSPARENT"
    Busy => "OPAQUE"
    Custom(c) => c.to_upper()
  }
}

///|
fn part_to_attendee(p : Participant) -> @ical.Property {
  let params : Array[@ical.Param] = []
  match p.name {
    Some(n) => params.push(@ical.Param::single("CN", n))
    None => ()
  }
  if p.roles.length() > 0 {
    params.push(@ical.Param::new("ROLE", p.roles))
  }
  match p.participation_status {
    Some(ps) => params.push(@ical.Param::single("PARTSTAT", ps.to_upper()))
    None => ()
  }
  match p.rsvp {
    Some(b) =>
      params.push(@ical.Param::single("RSVP", if b { "TRUE" } else { "FALSE" }))
    None => ()
  }
  let addr = match p.email {
    Some(e) => if e.has_prefix("mailto:") { e } else { "mailto:" + e }
    None => "mailto:unknown"
  }
  @ical.Property::new("ATTENDEE", addr, params~)
}

///|
fn alert_to_alarm(a : Alert) -> @ical.Alarm {
  @ical.Alarm::new(
    action=a.action.to_upper(),
    trigger=a.trigger,
    description?=a.description,
  )
}

///|
fn extra_to_props(extra : Map[String, @json.Json]) -> Array[@ical.Property] {
  let props : Array[@ical.Property] = []
  extra.each(fn(k, v) {
    props.push(@ical.Property::new("X-JSCAL-" + k.to_upper(), encode_json(v)))
  })
  props
}

///|
fn first_loc_name(locs : Map[String, Location]) -> String? {
  let mut found : String? = None
  locs.each(fn(_, l) {
    if found is None {
      match l.name {
        Some(n) => found = Some(n)
        None => ()
      }
    }
  })
  found
}

///|
fn event_to_ical(e : JsEvent) -> @ical.Event raise Refused {
  if e.uid.length() == 0 {
    raise BadValue("Event missing uid")
  }
  let dtstart = match e.start {
    Some(s) => Some(js_dt_to_ical_prop("DTSTART", s, e.time_zone))
    None => None
  }
  let attendees : Array[@ical.Property] = []
  e.participants.each(fn(_, p) { attendees.push(part_to_attendee(p)) })
  let alarms : Array[@ical.Alarm] = []
  e.alerts.each(fn(_, a) { alarms.push(alert_to_alarm(a)) })
  let status = match e.status {
    Some(s) => Some(status_to_ical(s))
    None => None
  }
  let class_ = match e.privacy {
    Some(p) => Some(privacy_to_ical(p))
    None => None
  }
  let transp = match e.free_busy_status {
    Some(f) => Some(fb_to_ical(f))
    None => None
  }
  @ical.Event::new(
    e.uid,
    dtstart?,
    duration?=e.duration,
    summary?=e.title,
    description?=e.description,
    location?=first_loc_name(e.locations),
    status?,
    transp?,
    class_?,
    priority?=e.priority,
    categories=e.categories,
    attendees~,
    rrules=e.recurrence_rules,
    exrules=e.excluded_recurrence_rules,
    alarms~,
    props=extra_to_props(e.extra),
  )
}

///|
fn task_to_ical(t : JsTask) -> @ical.Todo raise Refused {
  if t.uid.length() == 0 {
    raise BadValue("Task missing uid")
  }
  let dtstart = match t.start {
    Some(s) => Some(js_dt_to_ical_prop("DTSTART", s, t.time_zone))
    None => None
  }
  let due = match t.due {
    Some(d) => Some(js_dt_to_ical_prop("DUE", d, t.time_zone))
    None => None
  }
  let attendees : Array[@ical.Property] = []
  t.participants.each(fn(_, p) { attendees.push(part_to_attendee(p)) })
  let alarms : Array[@ical.Alarm] = []
  t.alerts.each(fn(_, a) { alarms.push(alert_to_alarm(a)) })
  let status = match t.status {
    Some(s) => Some(status_to_ical(s))
    None => None
  }
  let class_ = match t.privacy {
    Some(p) => Some(privacy_to_ical(p))
    None => None
  }
  @ical.Todo::new(
    t.uid,
    dtstart?,
    due?,
    duration?=t.duration,
    summary?=t.title,
    description?=t.description,
    location?=first_loc_name(t.locations),
    status?,
    class_?,
    priority?=t.priority,
    percent_complete?=t.percent_complete,
    categories=t.categories,
    attendees~,
    rrules=t.recurrence_rules,
    exrules=t.excluded_recurrence_rules,
    alarms~,
    props=extra_to_props(t.extra),
  )
}

///|
fn push_obj(
  comps : Array[@ical.Component],
  obj : JsObject,
) -> Unit raise Refused {
  match obj {
    Event(e) => comps.push(@ical.Component::Event(event_to_ical(e)))
    Task(t) => comps.push(@ical.Component::Todo(task_to_ical(t)))
    Group(g) =>
      for entry in g.entries {
        push_obj(comps, entry)
      }
  }
}

///|
/// Convert an array of JSCalendar objects into an iCalendar `Calendar`.
pub fn to_ical(
  objs : Array[JsObject],
  prodid~ : String = "-//MoonBit//moondate//EN",
) -> @ical.Calendar raise Refused {
  let components : Array[@ical.Component] = []
  for obj in objs {
    push_obj(components, obj)
  }
  @ical.Calendar::new(prodid~, version="2.0", components~)
}
