// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "RFC 8984 Event, Task, Group JSON round-trip" {
  let ev = @jscal.JsObject::Event(
    @jscal.JsEvent::new(
      "ev-100",
      title="Architecture Sync 架构评审",
      description="Review RFC 8984 & RFC 5545 bridge",
      start="2026-12-29T14:00:00",
      duration="PT1H",
      time_zone="Asia/Shanghai",
      status=@jscal.Status::Confirmed,
      privacy=@jscal.Privacy::Private,
      free_busy_status=@jscal.FreeBusyStatus::Busy,
      priority=3,
      categories=["engineering", "design"],
      recurrence_rules=["FREQ=WEEKLY;BYDAY=TU"],
      locations={ "l1": @jscal.Location::new(name="Room 402") },
      participants={
        "p1": @jscal.Participant::{
          name: Some("Alice"),
          email: Some("alice@example.com"),
          kind: Some("individual"),
          roles: ["attendee"],
          participation_status: Some("accepted"),
          rsvp: Some(true),
        },
      },
      alerts={
        "a1": @jscal.Alert::{
          trigger: "-PT15M",
          action: "display",
          description: Some("Starts soon"),
          related_to: Map([]),
        },
      },
    ),
  )
  let s = ev.to_json_string()
  let parsed = @jscal.parse(s)
  assert_eq(parsed, ev)

  let task = @jscal.JsObject::Task(
    @jscal.JsTask::new(
      "td-200",
      title="Finalize docs",
      due="2026-12-30T18:00:00",
      percent_complete=120,
      progress="in-process",
    ),
  )
  match task {
    Task(t) => assert_eq(t.percent_complete, Some(100))
    _ => fail("expected Task")
  }
  assert_eq(@jscal.parse(task.to_json_string()), task)

  let grp = @jscal.JsObject::Group({
    uid: "grp-1",
    title: Some("Sprint 12"),
    description: None,
    entries: [ev, task],
    source: Some("https://example.com/cal"),
    extra: Map([]),
  })
  assert_eq(@jscal.parse(grp.to_json_string()), grp)
}

///|
test "RFC 8984 PatchObject JSON-Pointer escaping, merge, and null deletion" {
  assert_eq(@jscal.unescape_pointer("a~1b~0c~01"), "a/b~c~1")
  assert_eq(@jscal.escape_pointer("a/b~c"), "a~1b~0c")

  let base = "{\"@type\":\"Event\",\"uid\":\"ev-1\",\"title\":\"Old\",\"locations\":{\"room/1\":{\"name\":\"A\",\"note\":\"keep\"}},\"drop\":\"bye\"}"
  let doc = @json.parse(base)
  let patch = @jscal.PatchObject::new(patches={
    "title": Json::string("New Title"),
    "locations/room~11/name": Json::string("B"),
    "drop": Json::null(),
  })
  let patched = @jscal.apply_patch(doc, patch)
  match patched {
    Object(m) => {
      assert_eq(m.get("title"), Some(Json::string("New Title")))
      assert_eq(m.get("drop"), None)
      match m.get("locations") {
        Some(Object(locs)) =>
          match locs.get("room/1") {
            Some(Object(rm)) => {
              assert_eq(rm.get("name"), Some(Json::string("B")))
              assert_eq(rm.get("note"), Some(Json::string("keep")))
            }
            _ => fail("missing room/1")
          }
        _ => fail("missing locations")
      }
    }
    _ => fail("expected object")
  }
}

///|
test "bidirectional ical <-> jscal round-trip fidelity" {
  let raw = "BEGIN:VCALENDAR\r\n" +
    "VERSION:2.0\r\n" +
    "PRODID:-//MoonBit//Test//EN\r\n" +
    "BEGIN:VEVENT\r\n" +
    "UID:ev-rt-1\r\n" +
    "DTSTART;TZID=Asia/Shanghai:20261229T093000\r\n" +
    "DURATION:PT45M\r\n" +
    "SUMMARY:中文会议🚀\r\n" +
    "DESCRIPTION:Line 1\\nLine 2\r\n" +
    "LOCATION:Room 301\r\n" +
    "STATUS:CONFIRMED\r\n" +
    "CLASS:PRIVATE\r\n" +
    "TRANSP:TRANSPARENT\r\n" +
    "PRIORITY:2\r\n" +
    "CATEGORIES:work,urgent\r\n" +
    "RRULE:FREQ=DAILY;COUNT=5\r\n" +
    "X-JSCAL-CUSTOM:\"hello\"\r\n" +
    "BEGIN:VALARM\r\n" +
    "ACTION:DISPLAY\r\n" +
    "TRIGGER:-PT10M\r\n" +
    "DESCRIPTION:Ping\r\n" +
    "END:VALARM\r\n" +
    "END:VEVENT\r\n" +
    "BEGIN:VTODO\r\n" +
    "UID:td-rt-1\r\n" +
    "SUMMARY:Write tests\r\n" +
    "DUE:20261230T170000Z\r\n" +
    "PERCENT-COMPLETE:80\r\n" +
    "END:VTODO\r\n" +
    "END:VCALENDAR\r\n"

  let cal1 = @ical.parse(raw)
  let objs = @jscal.from_ical(cal1)
  assert_eq(objs.length(), 2)
  match objs[0] {
    Event(e) => {
      assert_eq(e.uid, "ev-rt-1")
      assert_eq(e.time_zone, Some("Asia/Shanghai"))
      assert_eq(e.start, Some("2026-12-29T09:30:00"))
      assert_eq(e.title, Some("中文会议🚀"))
      assert_eq(e.free_busy_status, Some(@jscal.FreeBusyStatus::Free))
      assert_eq(e.categories, ["work", "urgent"])
      assert_eq(e.extra.get("custom"), Some(Json::string("hello")))
    }
    _ => fail("expected Event")
  }
  match objs[1] {
    Task(t) => {
      assert_eq(t.uid, "td-rt-1")
      assert_eq(t.percent_complete, Some(80))
      assert_eq(t.due, Some("2026-12-30T17:00:00Z"))
    }
    _ => fail("expected Task")
  }

  let cal2 = @jscal.to_ical(objs)
  let emitted = cal2.to_ical()
  let cal3 = @ical.parse(emitted)
  let objs2 = @jscal.from_ical(cal3)
  assert_eq(objs2.length(), 2)
  assert_eq(objs2, objs)
}

///|
test "malformed jscal refusals" {
  assert_true((Ok(@jscal.parse("[]")) catch { e => Err(e) }) is Err(_))
  assert_true(
    (Ok(@jscal.parse("{\"@type\":\"Unknown\",\"uid\":\"x\"}")) catch {
      e => Err(e)
    })
    is Err(_),
  )
  assert_true(
    (Ok(@jscal.parse("{\"@type\":\"Event\"}")) catch { e => Err(e) }) is Err(_),
  )
}
