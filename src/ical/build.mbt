// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Typed iCalendar component builders from parsed RawComp trees.

///|
fn build_alarm(raw : RawComp) -> Alarm raise Refused {
  let mut action = ""
  let mut trigger = ""
  let mut description : String? = None
  let mut summary : String? = None
  let mut duration : String? = None
  let mut repeat : Int32? = None
  let props : Array[Property] = []
  for p in raw.props {
    match p.name {
      "ACTION" => action = p.value
      "TRIGGER" => trigger = p.value
      "DESCRIPTION" => description = Some(unescape_text(p.value))
      "SUMMARY" => summary = Some(unescape_text(p.value))
      "DURATION" => duration = Some(p.value)
      "REPEAT" => repeat = Some(parse_int(p.value))
      _ => props.push(p)
    }
  }
  { action, trigger, description, summary, duration, repeat, props, }
}

///|
fn build_tzrule(raw : RawComp) -> TzRule {
  let mut dtstart = ""
  let mut tzoffsetfrom = ""
  let mut tzoffsetto = ""
  let tzname : Array[String] = []
  let rrules : Array[String] = []
  let rdates : Array[String] = []
  let props : Array[Property] = []
  for p in raw.props {
    match p.name {
      "DTSTART" => dtstart = p.value
      "TZOFFSETFROM" => tzoffsetfrom = p.value
      "TZOFFSETTO" => tzoffsetto = p.value
      "TZNAME" => tzname.push(p.value)
      "RRULE" => rrules.push(p.value)
      "RDATE" => rdates.push(p.value)
      _ => props.push(p)
    }
  }
  {
    kind: raw.name,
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
fn build_timezone(raw : RawComp) -> Timezone {
  let mut tzid = ""
  let mut last_modified : String? = None
  let mut tzurl : String? = None
  let rules : Array[TzRule] = []
  let props : Array[Property] = []
  for p in raw.props {
    match p.name {
      "TZID" => tzid = p.value
      "LAST-MODIFIED" => last_modified = Some(p.value)
      "TZURL" => tzurl = Some(p.value)
      _ => props.push(p)
    }
  }
  for sub in raw.sub {
    if sub.name == "STANDARD" || sub.name == "DAYLIGHT" {
      rules.push(build_tzrule(sub))
    }
  }
  { tzid, last_modified, tzurl, rules, props, }
}

///|
fn build_event(raw : RawComp) -> Event raise Refused {
  let mut uid = ""
  let mut dtstamp : String? = None
  let mut dtstart : Property? = None
  let mut dtend : Property? = None
  let mut duration : String? = None
  let mut summary : String? = None
  let mut description : String? = None
  let mut location : String? = None
  let mut status : String? = None
  let mut transp : String? = None
  let mut class_ : String? = None
  let mut priority : Int32? = None
  let categories : Array[String] = []
  let mut organizer : Property? = None
  let attendees : Array[Property] = []
  let rrules : Array[String] = []
  let exrules : Array[String] = []
  let rdates : Array[Property] = []
  let exdates : Array[Property] = []
  let mut recurrence_id : Property? = None
  let alarms : Array[Alarm] = []
  let props : Array[Property] = []
  for p in raw.props {
    match p.name {
      "UID" => uid = p.value
      "DTSTAMP" => dtstamp = Some(p.value)
      "DTSTART" => dtstart = Some(p)
      "DTEND" => dtend = Some(p)
      "DURATION" => duration = Some(p.value)
      "SUMMARY" => summary = Some(unescape_text(p.value))
      "DESCRIPTION" => description = Some(unescape_text(p.value))
      "LOCATION" => location = Some(unescape_text(p.value))
      "STATUS" => status = Some(p.value)
      "TRANSP" => transp = Some(p.value)
      "CLASS" => class_ = Some(p.value)
      "PRIORITY" => priority = Some(parse_int(p.value))
      "CATEGORIES" =>
        for item in split_list(p.value) {
          categories.push(item)
        }
      "ORGANIZER" => organizer = Some(p)
      "ATTENDEE" => attendees.push(p)
      "RRULE" => rrules.push(p.value)
      "EXRULE" => exrules.push(p.value)
      "RDATE" => rdates.push(p)
      "EXDATE" => exdates.push(p)
      "RECURRENCE-ID" => recurrence_id = Some(p)
      _ => props.push(p)
    }
  }
  for sub in raw.sub {
    if sub.name == "VALARM" {
      alarms.push(build_alarm(sub))
    }
  }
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
fn build_todo(raw : RawComp) -> Todo raise Refused {
  let mut uid = ""
  let mut dtstamp : String? = None
  let mut dtstart : Property? = None
  let mut due : Property? = None
  let mut completed : String? = None
  let mut duration : String? = None
  let mut summary : String? = None
  let mut description : String? = None
  let mut location : String? = None
  let mut status : String? = None
  let mut class_ : String? = None
  let mut priority : Int32? = None
  let mut percent_complete : Int32? = None
  let categories : Array[String] = []
  let mut organizer : Property? = None
  let attendees : Array[Property] = []
  let rrules : Array[String] = []
  let exrules : Array[String] = []
  let rdates : Array[Property] = []
  let exdates : Array[Property] = []
  let mut recurrence_id : Property? = None
  let alarms : Array[Alarm] = []
  let props : Array[Property] = []
  for p in raw.props {
    match p.name {
      "UID" => uid = p.value
      "DTSTAMP" => dtstamp = Some(p.value)
      "DTSTART" => dtstart = Some(p)
      "DUE" => due = Some(p)
      "COMPLETED" => completed = Some(p.value)
      "DURATION" => duration = Some(p.value)
      "SUMMARY" => summary = Some(unescape_text(p.value))
      "DESCRIPTION" => description = Some(unescape_text(p.value))
      "LOCATION" => location = Some(unescape_text(p.value))
      "STATUS" => status = Some(p.value)
      "CLASS" => class_ = Some(p.value)
      "PRIORITY" => priority = Some(parse_int(p.value))
      "PERCENT-COMPLETE" => percent_complete = Some(parse_int(p.value))
      "CATEGORIES" =>
        for item in split_list(p.value) {
          categories.push(item)
        }
      "ORGANIZER" => organizer = Some(p)
      "ATTENDEE" => attendees.push(p)
      "RRULE" => rrules.push(p.value)
      "EXRULE" => exrules.push(p.value)
      "RDATE" => rdates.push(p)
      "EXDATE" => exdates.push(p)
      "RECURRENCE-ID" => recurrence_id = Some(p)
      _ => props.push(p)
    }
  }
  for sub in raw.sub {
    if sub.name == "VALARM" {
      alarms.push(build_alarm(sub))
    }
  }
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
fn build_journal(raw : RawComp) -> Journal {
  let mut uid = ""
  let mut dtstamp : String? = None
  let mut dtstart : Property? = None
  let mut summary : String? = None
  let mut description : String? = None
  let mut status : String? = None
  let mut class_ : String? = None
  let categories : Array[String] = []
  let mut organizer : Property? = None
  let attendees : Array[Property] = []
  let rrules : Array[String] = []
  let rdates : Array[Property] = []
  let exdates : Array[Property] = []
  let mut recurrence_id : Property? = None
  let props : Array[Property] = []
  for p in raw.props {
    match p.name {
      "UID" => uid = p.value
      "DTSTAMP" => dtstamp = Some(p.value)
      "DTSTART" => dtstart = Some(p)
      "SUMMARY" => summary = Some(unescape_text(p.value))
      "DESCRIPTION" => description = Some(unescape_text(p.value))
      "STATUS" => status = Some(p.value)
      "CLASS" => class_ = Some(p.value)
      "CATEGORIES" =>
        for item in split_list(p.value) {
          categories.push(item)
        }
      "ORGANIZER" => organizer = Some(p)
      "ATTENDEE" => attendees.push(p)
      "RRULE" => rrules.push(p.value)
      "RDATE" => rdates.push(p)
      "EXDATE" => exdates.push(p)
      "RECURRENCE-ID" => recurrence_id = Some(p)
      _ => props.push(p)
    }
  }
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
fn build_freebusy(raw : RawComp) -> FreeBusy {
  let mut uid = ""
  let mut dtstamp : String? = None
  let mut dtstart : Property? = None
  let mut dtend : Property? = None
  let mut organizer : Property? = None
  let attendees : Array[Property] = []
  let freebusy : Array[Property] = []
  let props : Array[Property] = []
  for p in raw.props {
    match p.name {
      "UID" => uid = p.value
      "DTSTAMP" => dtstamp = Some(p.value)
      "DTSTART" => dtstart = Some(p)
      "DTEND" => dtend = Some(p)
      "ORGANIZER" => organizer = Some(p)
      "ATTENDEE" => attendees.push(p)
      "FREEBUSY" => freebusy.push(p)
      _ => props.push(p)
    }
  }
  { uid, dtstamp, dtstart, dtend, organizer, attendees, freebusy, props, }
}

///|
fn build_calendar(cal_raw : RawComp) -> Calendar raise Refused {
  let mut prodid = ""
  let mut version = ""
  let mut calscale : String? = None
  let mut method_ : String? = None
  let mut name : String? = None
  let mut description : String? = None
  let mut refresh_interval : String? = None
  let mut color : String? = None
  let mut uid : String? = None
  let props : Array[Property] = []
  for p in cal_raw.props {
    match p.name {
      "PRODID" => prodid = p.value
      "VERSION" => version = p.value
      "CALSCALE" => calscale = Some(p.value)
      "METHOD" => method_ = Some(p.value)
      "NAME" => name = Some(unescape_text(p.value))
      "DESCRIPTION" => description = Some(unescape_text(p.value))
      "REFRESH-INTERVAL" => refresh_interval = Some(p.value)
      "COLOR" => color = Some(p.value)
      "UID" => uid = Some(p.value)
      _ => props.push(p)
    }
  }
  let components : Array[Component] = []
  for sub in cal_raw.sub {
    match sub.name {
      "VEVENT" => components.push(Event(build_event(sub)))
      "VTODO" => components.push(Todo(build_todo(sub)))
      "VJOURNAL" => components.push(Journal(build_journal(sub)))
      "VFREEBUSY" => components.push(FreeBusy(build_freebusy(sub)))
      "VTIMEZONE" => components.push(Timezone(build_timezone(sub)))
      "VALARM" => components.push(Alarm(build_alarm(sub)))
      _ => components.push(Raw(sub))
    }
  }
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
