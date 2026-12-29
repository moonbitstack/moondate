// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 8984 JSCalendar JSON decoders.

///|
fn loc_from_json(v : @json.Json) -> Location {
  match v {
    Object(m) =>
      {
        name: get_str(m, "name"),
        description: get_str(m, "description"),
        coordinates: get_str(m, "coordinates"),
        time_zone: get_str(m, "timeZone"),
      }
    _ => { name: None, description: None, coordinates: None, time_zone: None, }
  }
}

///|
fn vloc_from_json(v : @json.Json) -> VirtualLocation {
  match v {
    Object(m) =>
      {
        name: get_str(m, "name"),
        description: get_str(m, "description"),
        uri: get_str(m, "uri").unwrap_or(""),
        features: get_str_arr(m, "features"),
      }
    _ => { name: None, description: None, uri: "", features: [], }
  }
}

///|
fn part_from_json(v : @json.Json) -> Participant {
  match v {
    Object(m) => {
      let rsvp = match m.get("expectReply") {
        Some(True) => Some(true)
        Some(False) => Some(false)
        _ => None
      }
      {
        name: get_str(m, "name"),
        email: get_str(m, "email"),
        kind: get_str(m, "kind"),
        roles: get_str_arr(m, "roles"),
        participation_status: get_str(m, "participationStatus"),
        rsvp,
      }
    }
    _ =>
      {
        name: None,
        email: None,
        kind: None,
        roles: [],
        participation_status: None,
        rsvp: None,
      }
  }
}

///|
fn alert_from_json(v : @json.Json) -> Alert {
  match v {
    Object(m) => {
      let trigger = match m.get("trigger") {
        Some(Object(tm)) => get_str(tm, "offset").unwrap_or("-PT15M")
        Some(String(s)) => s
        _ => "-PT15M"
      }
      let related_to : Map[String, Relation] = Map([])
      match m.get("relatedTo") {
        Some(Object(rm)) =>
          rm.each(fn(k, rv) {
            match rv {
              String(s) => related_to[k] = str_to_rel(s)
              _ => ()
            }
          })
        _ => ()
      }
      {
        trigger,
        action: get_str(m, "action").unwrap_or("display"),
        description: get_str(m, "description"),
        related_to,
      }
    }
    _ =>
      {
        trigger: "-PT15M",
        action: "display",
        description: None,
        related_to: Map([]),
      }
  }
}

///|
fn link_from_json(v : @json.Json) -> Link {
  match v {
    Object(m) =>
      {
        href: get_str(m, "href").unwrap_or(""),
        content_type: get_str(m, "contentType"),
        title: get_str(m, "title"),
        rel: get_str(m, "rel"),
      }
    _ => { href: "", content_type: None, title: None, rel: None, }
  }
}

///|
fn is_known_key(k : String) -> Bool {
  match k {
    "@type"
    | "uid"
    | "title"
    | "description"
    | "start"
    | "due"
    | "duration"
    | "estimatedDuration"
    | "timeZone"
    | "status"
    | "privacy"
    | "freeBusyStatus"
    | "priority"
    | "percentComplete"
    | "progress"
    | "keywords"
    | "color"
    | "recurrenceRules"
    | "excludedRecurrenceRules"
    | "recurrenceOverrides"
    | "locations"
    | "virtualLocations"
    | "participants"
    | "alerts"
    | "links" => true
    _ => false
  }
}

///|
fn decode_overrides(m : Map[String, @json.Json]) -> Map[String, PatchObject] {
  let out : Map[String, PatchObject] = Map([])
  match m.get("recurrenceOverrides") {
    Some(Object(om)) =>
      om.each(fn(k, v) {
        match v {
          Object(pm) => out[k] = { patches: pm, }
          _ => ()
        }
      })
    _ => ()
  }
  out
}

///|
/// Decode a `@json.Json` value into a `JsObject`.
pub fn JsObject::from_json_value(v : @json.Json) -> JsObject raise Refused {
  let m = match v {
    Object(obj) => obj
    _ => raise Malformed("JSCalendar root must be a JSON object")
  }
  let kind = get_str(m, "@type").unwrap_or("")
  let uid = get_str(m, "uid").unwrap_or("")
  if uid.length() == 0 {
    raise BadValue("missing required uid")
  }
  if kind == "Group" {
    let entries : Array[JsObject] = []
    match m.get("entries") {
      Some(Array(arr)) =>
        for item in arr {
          entries.push(JsObject::from_json_value(item))
        }
      _ => ()
    }
    let extra : Map[String, @json.Json] = Map([])
    m.each(fn(k, val) {
      if k != "@type" &&
        k != "uid" &&
        k != "title" &&
        k != "description" &&
        k != "source" &&
        k != "entries" {
        extra[k] = val
      }
    })
    return Group({
      uid,
      title: get_str(m, "title"),
      description: get_str(m, "description"),
      entries,
      source: get_str(m, "source"),
      extra,
    })
  }
  if kind != "Event" && kind != "Task" {
    raise BadType("expected Event, Task, or Group, got: " + kind)
  }
  let locations : Map[String, Location] = Map([])
  match m.get("locations") {
    Some(Object(lm)) =>
      lm.each(fn(k, val) { locations[k] = loc_from_json(val) })
    _ => ()
  }
  let virtual_locations : Map[String, VirtualLocation] = Map([])
  match m.get("virtualLocations") {
    Some(Object(vm)) =>
      vm.each(fn(k, val) { virtual_locations[k] = vloc_from_json(val) })
    _ => ()
  }
  let participants : Map[String, Participant] = Map([])
  match m.get("participants") {
    Some(Object(pm)) =>
      pm.each(fn(k, val) { participants[k] = part_from_json(val) })
    _ => ()
  }
  let alerts : Map[String, Alert] = Map([])
  match m.get("alerts") {
    Some(Object(am)) => am.each(fn(k, val) { alerts[k] = alert_from_json(val) })
    _ => ()
  }
  let links : Map[String, Link] = Map([])
  match m.get("links") {
    Some(Object(lm)) => lm.each(fn(k, val) { links[k] = link_from_json(val) })
    _ => ()
  }
  let extra : Map[String, @json.Json] = Map([])
  m.each(fn(k, val) { if !is_known_key(k) { extra[k] = val } })
  let status = match get_str(m, "status") {
    Some(s) => Some(str_to_status(s))
    None => None
  }
  let privacy = match get_str(m, "privacy") {
    Some(s) => Some(str_to_privacy(s))
    None => None
  }
  let free_busy_status = match get_str(m, "freeBusyStatus") {
    Some(s) => Some(str_to_fb(s))
    None => None
  }
  if kind == "Event" {
    Event({
      uid,
      title: get_str(m, "title"),
      description: get_str(m, "description"),
      start: get_str(m, "start"),
      duration: get_str(m, "duration"),
      time_zone: get_str(m, "timeZone"),
      status,
      privacy,
      free_busy_status,
      priority: get_int(m, "priority"),
      categories: get_str_arr(m, "keywords"),
      color: get_str(m, "color"),
      recurrence_rules: get_str_arr(m, "recurrenceRules"),
      excluded_recurrence_rules: get_str_arr(m, "excludedRecurrenceRules"),
      recurrence_overrides: decode_overrides(m),
      locations,
      virtual_locations,
      participants,
      alerts,
      links,
      extra,
    })
  } else {
    let pc = match get_int(m, "percentComplete") {
      Some(p) => Some(clamp_percent(p))
      None => None
    }
    Task({
      uid,
      title: get_str(m, "title"),
      description: get_str(m, "description"),
      start: get_str(m, "start"),
      due: get_str(m, "due"),
      duration: get_str(m, "duration"),
      estimated_duration: get_str(m, "estimatedDuration"),
      time_zone: get_str(m, "timeZone"),
      status,
      privacy,
      free_busy_status,
      priority: get_int(m, "priority"),
      percent_complete: pc,
      progress: get_str(m, "progress"),
      categories: get_str_arr(m, "keywords"),
      color: get_str(m, "color"),
      recurrence_rules: get_str_arr(m, "recurrenceRules"),
      excluded_recurrence_rules: get_str_arr(m, "excludedRecurrenceRules"),
      recurrence_overrides: decode_overrides(m),
      locations,
      virtual_locations,
      participants,
      alerts,
      links,
      extra,
    })
  }
}
