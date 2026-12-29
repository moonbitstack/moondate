// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// iCalendar -> JSCalendar conversion.

///|
fn ical_prop_to_js_dt(prop : @ical.Property) -> (String, String?) {
  let raw = prop.value.trim()
  let tz = prop.param("TZID")
  if raw.length() == 8 {
    let iso = raw[:4].to_owned() +
      "-" +
      raw[4:6].to_owned() +
      "-" +
      raw[6:8].to_owned()
    return (iso, tz)
  }
  if raw.length() >= 15 && (raw[8] == 'T' || raw[8] == 't') {
    let base = raw[:4].to_owned() +
      "-" +
      raw[4:6].to_owned() +
      "-" +
      raw[6:8].to_owned() +
      "T" +
      raw[9:11].to_owned() +
      ":" +
      raw[11:13].to_owned() +
      ":" +
      raw[13:15].to_owned()
    let iso = if raw.length() > 15 { base + raw[15:].to_owned() } else { base }
    return (iso, tz)
  }
  (raw.to_owned(), tz)
}

///|
fn ical_to_status(s : String) -> Status {
  match s.to_upper() {
    "TENTATIVE" => Tentative
    "CONFIRMED" => Confirmed
    "CANCELLED" | "CANCELED" => Cancelled
    "NEEDS-ACTION" => NeedsAction
    "IN-PROCESS" => InProcess
    "COMPLETED" => Completed
    "FAILED" => Failed
    _ => Custom(s)
  }
}

///|
fn ical_to_privacy(s : String) -> Privacy {
  match s.to_upper() {
    "PUBLIC" => Public
    "PRIVATE" => Private
    "CONFIDENTIAL" | "SECRET" => Secret
    _ => Custom(s)
  }
}

///|
fn ical_to_fb(s : String) -> FreeBusyStatus {
  match s.to_upper() {
    "TRANSPARENT" | "FREE" => Free
    "OPAQUE" | "BUSY" => Busy
    _ => Custom(s)
  }
}

///|
fn attendee_to_part(prop : @ical.Property) -> Participant {
  let email = if prop.value.to_lower().has_prefix("mailto:") {
    Some(prop.value[7:].to_owned())
  } else if prop.value.length() > 0 {
    Some(prop.value)
  } else {
    None
  }
  let roles = match @ical.find_param(prop.params, "ROLE") {
    Some(p) => p.values
    None => []
  }
  let rsvp = match prop.param("RSVP") {
    Some(s) =>
      if s.to_upper() == "TRUE" {
        Some(true)
      } else if s.to_upper() == "FALSE" {
        Some(false)
      } else {
        None
      }
    None => None
  }
  {
    name: prop.param("CN"),
    email,
    kind: None,
    roles,
    participation_status: prop.param("PARTSTAT"),
    rsvp,
  }
}

///|
fn alarm_to_alert(a : @ical.Alarm) -> Alert {
  {
    trigger: a.trigger,
    action: a.action.to_lower(),
    description: a.description,
    related_to: Map([]),
  }
}

///|
fn props_to_extra(props : Array[@ical.Property]) -> Map[String, @json.Json] {
  let extra : Map[String, @json.Json] = Map([])
  for p in props {
    if p.name.has_prefix("X-JSCAL-") {
      let key = p.name[8:].to_owned().to_lower()
      let val = @json.parse(p.value) catch { _ => Json::string(p.value) }
      extra[key] = val
    }
  }
  extra
}

///|
fn ical_event_to_js(e : @ical.Event) -> JsEvent raise Refused {
  if e.uid.length() == 0 {
    raise BadValue("VEVENT missing UID")
  }
  let (start, time_zone) = match e.dtstart {
    Some(p) => {
      let (iso, tz) = ical_prop_to_js_dt(p)
      (Some(iso), tz)
    }
    None => (None, None)
  }
  let locations : Map[String, Location] = Map([])
  match e.location {
    Some(n) => locations["loc-1"] = Location::new(name=n)
    None => ()
  }
  let participants : Map[String, Participant] = Map([])
  for i = 0; i < e.attendees.length(); i = i + 1 {
    participants["p-\{i + 1}"] = attendee_to_part(e.attendees[i])
  }
  let alerts : Map[String, Alert] = Map([])
  for i = 0; i < e.alarms.length(); i = i + 1 {
    alerts["a-\{i + 1}"] = alarm_to_alert(e.alarms[i])
  }
  let status = match e.status {
    Some(s) => Some(ical_to_status(s))
    None => None
  }
  let privacy = match e.class_ {
    Some(c) => Some(ical_to_privacy(c))
    None => None
  }
  let free_busy_status = match e.transp {
    Some(tr) => Some(ical_to_fb(tr))
    None => None
  }
  JsEvent::new(
    e.uid,
    title?=e.summary,
    description?=e.description,
    start?,
    duration?=e.duration,
    time_zone?,
    status?,
    privacy?,
    free_busy_status?,
    priority?=e.priority,
    categories=e.categories,
    recurrence_rules=e.rrules,
    excluded_recurrence_rules=e.exrules,
    locations~,
    participants~,
    alerts~,
    extra=props_to_extra(e.props),
  )
}

///|
fn ical_todo_to_js(t : @ical.Todo) -> JsTask raise Refused {
  if t.uid.length() == 0 {
    raise BadValue("VTODO missing UID")
  }
  let (start, tz1) = match t.dtstart {
    Some(p) => {
      let (iso, tz) = ical_prop_to_js_dt(p)
      (Some(iso), tz)
    }
    None => (None, None)
  }
  let (due, tz2) = match t.due {
    Some(p) => {
      let (iso, tz) = ical_prop_to_js_dt(p)
      (Some(iso), tz)
    }
    None => (None, None)
  }
  let time_zone = match tz1 {
    Some(_) => tz1
    None => tz2
  }
  let locations : Map[String, Location] = Map([])
  match t.location {
    Some(n) => locations["loc-1"] = Location::new(name=n)
    None => ()
  }
  let participants : Map[String, Participant] = Map([])
  for i = 0; i < t.attendees.length(); i = i + 1 {
    participants["p-\{i + 1}"] = attendee_to_part(t.attendees[i])
  }
  let alerts : Map[String, Alert] = Map([])
  for i = 0; i < t.alarms.length(); i = i + 1 {
    alerts["a-\{i + 1}"] = alarm_to_alert(t.alarms[i])
  }
  let status = match t.status {
    Some(s) => Some(ical_to_status(s))
    None => None
  }
  let privacy = match t.class_ {
    Some(c) => Some(ical_to_privacy(c))
    None => None
  }
  JsTask::new(
    t.uid,
    title?=t.summary,
    description?=t.description,
    start?,
    due?,
    duration?=t.duration,
    time_zone?,
    status?,
    privacy?,
    priority?=t.priority,
    percent_complete?=t.percent_complete,
    categories=t.categories,
    recurrence_rules=t.rrules,
    excluded_recurrence_rules=t.exrules,
    locations~,
    participants~,
    alerts~,
    extra=props_to_extra(t.props),
  )
}

///|
/// Convert an iCalendar `Calendar` into an array of JSCalendar objects.
pub fn from_ical(cal : @ical.Calendar) -> Array[JsObject] raise Refused {
  let out : Array[JsObject] = []
  for comp in cal.components {
    match comp {
      Event(e) => out.push(Event(ical_event_to_js(e)))
      Todo(t) => out.push(Task(ical_todo_to_js(t)))
      _ => ()
    }
  }
  out
}
