// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 8984 JSCalendar JSON encoders.

///|
fn str_set_json(items : Array[String]) -> @json.Json {
  let m : Map[String, @json.Json] = Map([])
  for s in items {
    m[s] = Json::boolean(true)
  }
  Json::object(m)
}

///|
fn loc_to_json(l : Location) -> @json.Json {
  let m : Map[String, @json.Json] = { "@type": jstr("Location") }
  opt_str(m, "name", l.name)
  opt_str(m, "description", l.description)
  opt_str(m, "coordinates", l.coordinates)
  opt_str(m, "timeZone", l.time_zone)
  Json::object(m)
}

///|
fn vloc_to_json(l : VirtualLocation) -> @json.Json {
  let m : Map[String, @json.Json] = {
    "@type": jstr("VirtualLocation"),
    "uri": jstr(l.uri),
  }
  opt_str(m, "name", l.name)
  opt_str(m, "description", l.description)
  if l.features.length() > 0 {
    m["features"] = str_set_json(l.features)
  }
  Json::object(m)
}

///|
fn part_to_json(p : Participant) -> @json.Json {
  let m : Map[String, @json.Json] = { "@type": jstr("Participant") }
  opt_str(m, "name", p.name)
  opt_str(m, "email", p.email)
  opt_str(m, "kind", p.kind)
  if p.roles.length() > 0 {
    m["roles"] = str_set_json(p.roles)
  }
  opt_str(m, "participationStatus", p.participation_status)
  match p.rsvp {
    Some(b) => m["expectReply"] = Json::boolean(b)
    None => ()
  }
  Json::object(m)
}

///|
fn alert_to_json(a : Alert) -> @json.Json {
  let trig : Map[String, @json.Json] = {
    "@type": jstr("OffsetTrigger"),
    "offset": jstr(a.trigger),
  }
  let m : Map[String, @json.Json] = {
    "@type": jstr("Alert"),
    "trigger": Json::object(trig),
    "action": jstr(a.action),
  }
  opt_str(m, "description", a.description)
  if a.related_to.length() > 0 {
    let rm : Map[String, @json.Json] = Map([])
    a.related_to.each(fn(k, rel) { rm[k] = jstr(rel_to_str(rel)) })
    m["relatedTo"] = Json::object(rm)
  }
  Json::object(m)
}

///|
fn link_to_json(l : Link) -> @json.Json {
  let m : Map[String, @json.Json] = {
    "@type": jstr("Link"),
    "href": jstr(l.href),
  }
  opt_str(m, "contentType", l.content_type)
  opt_str(m, "title", l.title)
  opt_str(m, "rel", l.rel)
  Json::object(m)
}

///|
fn rrule_strs_to_json(rules : Array[String]) -> @json.Json {
  let arr : Array[@json.Json] = []
  for r in rules {
    arr.push(jstr(r))
  }
  Json::array(arr)
}

///|
fn encode_common(
  m : Map[String, @json.Json],
  uid : String,
  title : String?,
  description : String?,
  start : String?,
  duration : String?,
  time_zone : String?,
  status : Status?,
  privacy : Privacy?,
  free_busy_status : FreeBusyStatus?,
  priority : Int32?,
  categories : Array[String],
  color : String?,
  recurrence_rules : Array[String],
  excluded_recurrence_rules : Array[String],
  recurrence_overrides : Map[String, PatchObject],
  locations : Map[String, Location],
  virtual_locations : Map[String, VirtualLocation],
  participants : Map[String, Participant],
  alerts : Map[String, Alert],
  links : Map[String, Link],
  extra : Map[String, @json.Json],
) -> Unit {
  m["uid"] = jstr(uid)
  opt_str(m, "title", title)
  opt_str(m, "description", description)
  opt_str(m, "start", start)
  opt_str(m, "duration", duration)
  opt_str(m, "timeZone", time_zone)
  match status {
    Some(s) => m["status"] = jstr(status_to_str(s))
    None => ()
  }
  match privacy {
    Some(p) => m["privacy"] = jstr(privacy_to_str(p))
    None => ()
  }
  match free_busy_status {
    Some(f) => m["freeBusyStatus"] = jstr(fb_to_str(f))
    None => ()
  }
  opt_int(m, "priority", priority)
  if categories.length() > 0 {
    m["keywords"] = str_set_json(categories)
  }
  opt_str(m, "color", color)
  if recurrence_rules.length() > 0 {
    m["recurrenceRules"] = rrule_strs_to_json(recurrence_rules)
  }
  if excluded_recurrence_rules.length() > 0 {
    m["excludedRecurrenceRules"] = rrule_strs_to_json(excluded_recurrence_rules)
  }
  if recurrence_overrides.length() > 0 {
    let om : Map[String, @json.Json] = Map([])
    recurrence_overrides.each(fn(k, p) { om[k] = Json::object(p.patches) })
    m["recurrenceOverrides"] = Json::object(om)
  }
  if locations.length() > 0 {
    let lm : Map[String, @json.Json] = Map([])
    locations.each(fn(k, l) { lm[k] = loc_to_json(l) })
    m["locations"] = Json::object(lm)
  }
  if virtual_locations.length() > 0 {
    let vm : Map[String, @json.Json] = Map([])
    virtual_locations.each(fn(k, l) { vm[k] = vloc_to_json(l) })
    m["virtualLocations"] = Json::object(vm)
  }
  if participants.length() > 0 {
    let pm : Map[String, @json.Json] = Map([])
    participants.each(fn(k, p) { pm[k] = part_to_json(p) })
    m["participants"] = Json::object(pm)
  }
  if alerts.length() > 0 {
    let am : Map[String, @json.Json] = Map([])
    alerts.each(fn(k, a) { am[k] = alert_to_json(a) })
    m["alerts"] = Json::object(am)
  }
  if links.length() > 0 {
    let lm : Map[String, @json.Json] = Map([])
    links.each(fn(k, l) { lm[k] = link_to_json(l) })
    m["links"] = Json::object(lm)
  }
  extra.each(fn(k, v) { m[k] = v })
}

///|
/// Encode a `JsObject` as `@json.Json`.
pub fn JsObject::to_json(self : JsObject) -> @json.Json {
  match self {
    Event(e) => {
      let m : Map[String, @json.Json] = { "@type": jstr("Event") }
      encode_common(
        m,
        e.uid,
        e.title,
        e.description,
        e.start,
        e.duration,
        e.time_zone,
        e.status,
        e.privacy,
        e.free_busy_status,
        e.priority,
        e.categories,
        e.color,
        e.recurrence_rules,
        e.excluded_recurrence_rules,
        e.recurrence_overrides,
        e.locations,
        e.virtual_locations,
        e.participants,
        e.alerts,
        e.links,
        e.extra,
      )
      Json::object(m)
    }
    Task(t) => {
      let m : Map[String, @json.Json] = { "@type": jstr("Task") }
      encode_common(
        m,
        t.uid,
        t.title,
        t.description,
        t.start,
        t.duration,
        t.time_zone,
        t.status,
        t.privacy,
        t.free_busy_status,
        t.priority,
        t.categories,
        t.color,
        t.recurrence_rules,
        t.excluded_recurrence_rules,
        t.recurrence_overrides,
        t.locations,
        t.virtual_locations,
        t.participants,
        t.alerts,
        t.links,
        t.extra,
      )
      opt_str(m, "due", t.due)
      opt_str(m, "estimatedDuration", t.estimated_duration)
      opt_int(m, "percentComplete", t.percent_complete)
      opt_str(m, "progress", t.progress)
      Json::object(m)
    }
    Group(g) => {
      let m : Map[String, @json.Json] = {
        "@type": jstr("Group"),
        "uid": jstr(g.uid),
      }
      opt_str(m, "title", g.title)
      opt_str(m, "description", g.description)
      opt_str(m, "source", g.source)
      let arr : Array[@json.Json] = []
      for item in g.entries {
        arr.push(item.to_json())
      }
      m["entries"] = Json::array(arr)
      g.extra.each(fn(k, v) { m[k] = v })
      Json::object(m)
    }
  }
}
