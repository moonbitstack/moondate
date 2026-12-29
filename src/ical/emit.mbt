// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Deterministic canonical CRLF iCalendar emitter with 75-octet UTF-8 folding.

///|
fn format_prop_line(p : Property) -> String {
  let buf = StringBuilder()
  buf.write_string(p.name)
  for param in p.params {
    buf.write_char(';')
    buf.write_string(param.format())
  }
  buf.write_char(':')
  buf.write_string(p.value)
  buf.to_string()
}

///|
/// Render a single property as a folded iCalendar line (without trailing CRLF).
pub fn Property::to_ical(
  self : Property,
  limit~ : Int32 = max_line_octets,
) -> String {
  fold(format_prop_line(self), limit~)
}

///|
fn push_kv(lines : Array[String], name : String, value : String) -> Unit {
  lines.push(name + ":" + value)
}

///|
fn push_opt(lines : Array[String], name : String, value : String?) -> Unit {
  match value {
    Some(v) => push_kv(lines, name, v)
    None => ()
  }
}

///|
fn push_opt_text(lines : Array[String], name : String, value : String?) -> Unit {
  match value {
    Some(v) => push_kv(lines, name, escape_text(v))
    None => ()
  }
}

///|
fn push_prop(lines : Array[String], p : Property) -> Unit {
  lines.push(format_prop_line(p))
}

///|
fn push_opt_prop(lines : Array[String], p : Property?) -> Unit {
  match p {
    Some(prop) => push_prop(lines, prop)
    None => ()
  }
}

///|
fn emit_alarm(lines : Array[String], a : Alarm) -> Unit {
  lines.push("BEGIN:VALARM")
  push_kv(lines, "ACTION", a.action)
  push_kv(lines, "TRIGGER", a.trigger)
  push_opt_text(lines, "DESCRIPTION", a.description)
  push_opt_text(lines, "SUMMARY", a.summary)
  push_opt(lines, "DURATION", a.duration)
  match a.repeat {
    Some(r) => push_kv(lines, "REPEAT", r.to_string())
    None => ()
  }
  for p in a.props {
    push_prop(lines, p)
  }
  lines.push("END:VALARM")
}

///|
fn emit_tzrule(lines : Array[String], r : TzRule) -> Unit {
  lines.push("BEGIN:" + r.kind)
  push_kv(lines, "DTSTART", r.dtstart)
  push_kv(lines, "TZOFFSETFROM", r.tzoffsetfrom)
  push_kv(lines, "TZOFFSETTO", r.tzoffsetto)
  for n in r.tzname {
    push_kv(lines, "TZNAME", n)
  }
  for rr in r.rrules {
    push_kv(lines, "RRULE", rr)
  }
  for rd in r.rdates {
    push_kv(lines, "RDATE", rd)
  }
  for p in r.props {
    push_prop(lines, p)
  }
  lines.push("END:" + r.kind)
}

///|
fn emit_timezone(lines : Array[String], tz : Timezone) -> Unit {
  lines.push("BEGIN:VTIMEZONE")
  push_kv(lines, "TZID", tz.tzid)
  push_opt(lines, "LAST-MODIFIED", tz.last_modified)
  push_opt(lines, "TZURL", tz.tzurl)
  for r in tz.rules {
    emit_tzrule(lines, r)
  }
  for p in tz.props {
    push_prop(lines, p)
  }
  lines.push("END:VTIMEZONE")
}

///|
fn emit_event(lines : Array[String], e : Event) -> Unit {
  lines.push("BEGIN:VEVENT")
  push_kv(lines, "UID", e.uid)
  push_opt(lines, "DTSTAMP", e.dtstamp)
  push_opt_prop(lines, e.dtstart)
  push_opt_prop(lines, e.dtend)
  push_opt(lines, "DURATION", e.duration)
  push_opt_text(lines, "SUMMARY", e.summary)
  push_opt_text(lines, "DESCRIPTION", e.description)
  push_opt_text(lines, "LOCATION", e.location)
  push_opt(lines, "STATUS", e.status)
  push_opt(lines, "TRANSP", e.transp)
  push_opt(lines, "CLASS", e.class_)
  match e.priority {
    Some(pr) => push_kv(lines, "PRIORITY", pr.to_string())
    None => ()
  }
  if e.categories.length() > 0 {
    push_kv(lines, "CATEGORIES", join_list(e.categories))
  }
  push_opt_prop(lines, e.organizer)
  for att in e.attendees {
    push_prop(lines, att)
  }
  for rr in e.rrules {
    push_kv(lines, "RRULE", rr)
  }
  for er in e.exrules {
    push_kv(lines, "EXRULE", er)
  }
  for rd in e.rdates {
    push_prop(lines, rd)
  }
  for ed in e.exdates {
    push_prop(lines, ed)
  }
  push_opt_prop(lines, e.recurrence_id)
  for p in e.props {
    push_prop(lines, p)
  }
  for a in e.alarms {
    emit_alarm(lines, a)
  }
  lines.push("END:VEVENT")
}

///|
fn emit_todo(lines : Array[String], t : Todo) -> Unit {
  lines.push("BEGIN:VTODO")
  push_kv(lines, "UID", t.uid)
  push_opt(lines, "DTSTAMP", t.dtstamp)
  push_opt_prop(lines, t.dtstart)
  push_opt_prop(lines, t.due)
  push_opt(lines, "COMPLETED", t.completed)
  push_opt(lines, "DURATION", t.duration)
  push_opt_text(lines, "SUMMARY", t.summary)
  push_opt_text(lines, "DESCRIPTION", t.description)
  push_opt_text(lines, "LOCATION", t.location)
  push_opt(lines, "STATUS", t.status)
  push_opt(lines, "CLASS", t.class_)
  match t.priority {
    Some(pr) => push_kv(lines, "PRIORITY", pr.to_string())
    None => ()
  }
  match t.percent_complete {
    Some(pc) => push_kv(lines, "PERCENT-COMPLETE", pc.to_string())
    None => ()
  }
  if t.categories.length() > 0 {
    push_kv(lines, "CATEGORIES", join_list(t.categories))
  }
  push_opt_prop(lines, t.organizer)
  for att in t.attendees {
    push_prop(lines, att)
  }
  for rr in t.rrules {
    push_kv(lines, "RRULE", rr)
  }
  for er in t.exrules {
    push_kv(lines, "EXRULE", er)
  }
  for rd in t.rdates {
    push_prop(lines, rd)
  }
  for ed in t.exdates {
    push_prop(lines, ed)
  }
  push_opt_prop(lines, t.recurrence_id)
  for p in t.props {
    push_prop(lines, p)
  }
  for a in t.alarms {
    emit_alarm(lines, a)
  }
  lines.push("END:VTODO")
}

///|
fn emit_journal(lines : Array[String], j : Journal) -> Unit {
  lines.push("BEGIN:VJOURNAL")
  push_kv(lines, "UID", j.uid)
  push_opt(lines, "DTSTAMP", j.dtstamp)
  push_opt_prop(lines, j.dtstart)
  push_opt_text(lines, "SUMMARY", j.summary)
  push_opt_text(lines, "DESCRIPTION", j.description)
  push_opt(lines, "STATUS", j.status)
  push_opt(lines, "CLASS", j.class_)
  if j.categories.length() > 0 {
    push_kv(lines, "CATEGORIES", join_list(j.categories))
  }
  push_opt_prop(lines, j.organizer)
  for att in j.attendees {
    push_prop(lines, att)
  }
  for rr in j.rrules {
    push_kv(lines, "RRULE", rr)
  }
  for rd in j.rdates {
    push_prop(lines, rd)
  }
  for ed in j.exdates {
    push_prop(lines, ed)
  }
  push_opt_prop(lines, j.recurrence_id)
  for p in j.props {
    push_prop(lines, p)
  }
  lines.push("END:VJOURNAL")
}

///|
fn emit_freebusy(lines : Array[String], fb : FreeBusy) -> Unit {
  lines.push("BEGIN:VFREEBUSY")
  push_kv(lines, "UID", fb.uid)
  push_opt(lines, "DTSTAMP", fb.dtstamp)
  push_opt_prop(lines, fb.dtstart)
  push_opt_prop(lines, fb.dtend)
  push_opt_prop(lines, fb.organizer)
  for att in fb.attendees {
    push_prop(lines, att)
  }
  for item in fb.freebusy {
    push_prop(lines, item)
  }
  for p in fb.props {
    push_prop(lines, p)
  }
  lines.push("END:VFREEBUSY")
}

///|
fn emit_raw(lines : Array[String], r : RawComp) -> Unit {
  lines.push("BEGIN:" + r.name)
  for p in r.props {
    push_prop(lines, p)
  }
  for sub in r.sub {
    emit_raw(lines, sub)
  }
  lines.push("END:" + r.name)
}

///|
/// Emit a `Calendar` as canonical RFC 5545 CRLF text with UTF-8-safe folding.
pub fn Calendar::to_ical(
  self : Calendar,
  limit~ : Int32 = max_line_octets,
) -> String {
  let lines : Array[String] = []
  lines.push("BEGIN:VCALENDAR")
  push_kv(lines, "VERSION", self.version)
  push_kv(lines, "PRODID", self.prodid)
  push_opt(lines, "CALSCALE", self.calscale)
  push_opt(lines, "METHOD", self.method_)
  push_opt_text(lines, "NAME", self.name)
  push_opt_text(lines, "DESCRIPTION", self.description)
  push_opt(lines, "REFRESH-INTERVAL", self.refresh_interval)
  push_opt(lines, "COLOR", self.color)
  push_opt(lines, "UID", self.uid)
  for p in self.props {
    push_prop(lines, p)
  }
  for comp in self.components {
    match comp {
      Event(e) => emit_event(lines, e)
      Todo(t) => emit_todo(lines, t)
      Journal(j) => emit_journal(lines, j)
      FreeBusy(fb) => emit_freebusy(lines, fb)
      Timezone(tz) => emit_timezone(lines, tz)
      Alarm(a) => emit_alarm(lines, a)
      Raw(r) => emit_raw(lines, r)
    }
  }
  lines.push("END:VCALENDAR")
  fold_lines(lines, limit~)
}
