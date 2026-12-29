// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn max_line_bytes(s : String) -> Int32 {
  let mut best = 0
  let mut cur = 0
  for ch in s {
    if ch == '\r' || ch == '\n' {
      if cur > best {
        best = cur
      }
      cur = 0
    } else {
      cur = cur + @ical.utf8_len(ch)
    }
  }
  if cur > best {
    best = cur
  }
  best
}

///|
test "fold and unfold preserve multi-byte CJK and emoji at 75-octet boundary" {
  let cjk = "SUMMARY:" + "中文日程标题测试🎉".repeat(8)
  let folded = @ical.fold(cjk)
  assert_true(max_line_bytes(folded) <= 75)
  assert_eq(@ical.unfold(folded), [cjk])

  // Test boundaries 73..76 specifically with ASCII prefix + 4-byte emoji
  for pad = 70; pad <= 76; pad = pad + 1 {
    let line = "X:" + "a".repeat(pad - 2) + "🚀é中"
    let f = @ical.fold(line)
    assert_true(max_line_bytes(f) <= 75)
    assert_eq(@ical.unfold(f), [line])
  }
}

///|
test "unfold supports CRLF, LF, SP, and HTAB continuations" {
  let raw = "SUMMARY:Hello\r\n  World\n\t!\r\nUID:abc\n"
  let lines = @ical.unfold(raw)
  assert_eq(lines, ["SUMMARY:Hello World!", "UID:abc"])
}

///|
test "RFC 6868 parameter escaping and multi-value param parsing" {
  let orig = "Line1\nLine2 \"quoted\" ^caret^"
  let esc = @ical.escape_param(orig)
  assert_eq(esc, "Line1^nLine2 ^'quoted^' ^^caret^^")
  assert_eq(@ical.unescape_param(esc), orig)

  let params = @ical.parse_params(
    ";TZID=Asia/Shanghai;CN=\"Doe, Jane\";ROLE=REQ-PARTICIPANT,OPT-PARTICIPANT",
  )
  assert_eq(@ical.param_value(params, "tzid"), Some("Asia/Shanghai"))
  assert_eq(@ical.param_value(params, "CN"), Some("Doe, Jane"))
  match @ical.find_param(params, "ROLE") {
    Some(p) => assert_eq(p.values, ["REQ-PARTICIPANT", "OPT-PARTICIPANT"])
    None => fail("missing ROLE param")
  }
}

///|
test "value escaping and typed bridges" {
  let text = "a\\b;c,d\ne"
  assert_eq(@ical.unescape_text(@ical.escape_text(text)), text)

  let d = @ical.parse_date("20261229")
  assert_eq(@ical.format_date(d), "20261229")

  let dt_utc = @ical.parse_datetime("20261229T093000Z")
  let (s, tz) = @ical.format_datetime(dt_utc)
  assert_eq(s, "20261229T093000Z")
  assert_eq(tz, None)

  let dt_z = @ical.parse_datetime("20261229T093000", tzid="Asia/Shanghai")
  let (sz, tzz) = @ical.format_datetime(dt_z)
  assert_eq(sz, "20261229T093000")
  assert_eq(tzz, Some("Asia/Shanghai"))

  let dur = @ical.parse_duration("PT1H30M")
  assert_eq(@ical.format_duration(dur), "PT1H30M")

  let rr = @ical.parse_rrule("FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE")
  assert_true(@ical.format_rrule(rr).contains("FREQ=WEEKLY"))

  let (ps, pe) = @ical.parse_period("20261229T090000Z/PT45M")
  assert_eq(@ical.format_period(ps, pe), "20261229T090000Z/PT45M")

  assert_eq(@ical.parse_bool("TRUE"), true)
  assert_eq(@ical.parse_bool("false"), false)
  assert_eq(@ical.format_int(@ical.parse_int("-42")), "-42")
}

///|
test "full round-trip across all 7 component types, VTIMEZONE, RRULE, EXDATE, RDATE, X-" {
  let raw = "BEGIN:VCALENDAR\r\n" +
    "VERSION:2.0\r\n" +
    "PRODID:-//MoonBit//Test//EN\r\n" +
    "CALSCALE:GREGORIAN\r\n" +
    "METHOD:PUBLISH\r\n" +
    "NAME:Team Schedule\r\n" +
    "COLOR:blue\r\n" +
    "X-CUSTOM-CAL:42\r\n" +
    "BEGIN:VTIMEZONE\r\n" +
    "TZID:America/New_York\r\n" +
    "BEGIN:STANDARD\r\n" +
    "DTSTART:19701101T020000\r\n" +
    "TZOFFSETFROM:-0400\r\n" +
    "TZOFFSETTO:-0500\r\n" +
    "TZNAME:EST\r\n" +
    "END:STANDARD\r\n" +
    "BEGIN:DAYLIGHT\r\n" +
    "DTSTART:19700308T020000\r\n" +
    "TZOFFSETFROM:-0500\r\n" +
    "TZOFFSETTO:-0400\r\n" +
    "TZNAME:EDT\r\n" +
    "END:DAYLIGHT\r\n" +
    "END:VTIMEZONE\r\n" +
    "BEGIN:VEVENT\r\n" +
    "UID:ev-1\r\n" +
    "DTSTART;TZID=America/New_York:20261229T100000\r\n" +
    "DURATION:PT1H\r\n" +
    "SUMMARY:Review\\, Planning & Demo\r\n" +
    "RRULE:FREQ=WEEKLY;COUNT=4\r\n" +
    "RDATE:20270105T100000\r\n" +
    "EXDATE:20270112T100000\r\n" +
    "X-ROOM:A-101\r\n" +
    "BEGIN:VALARM\r\n" +
    "ACTION:DISPLAY\r\n" +
    "TRIGGER:-PT15M\r\n" +
    "DESCRIPTION:Reminder\r\n" +
    "END:VALARM\r\n" +
    "END:VEVENT\r\n" +
    "BEGIN:VTODO\r\n" +
    "UID:td-1\r\n" +
    "SUMMARY:Ship v0.6\r\n" +
    "PERCENT-COMPLETE:75\r\n" +
    "END:VTODO\r\n" +
    "BEGIN:VJOURNAL\r\n" +
    "UID:jr-1\r\n" +
    "SUMMARY:Daily Note\r\n" +
    "END:VJOURNAL\r\n" +
    "BEGIN:VFREEBUSY\r\n" +
    "UID:fb-1\r\n" +
    "FREEBUSY:20261229T090000Z/20261229T100000Z\r\n" +
    "END:VFREEBUSY\r\n" +
    "BEGIN:X-CUSTOM-COMP\r\n" +
    "X-FOO:bar\r\n" +
    "END:X-CUSTOM-COMP\r\n" +
    "END:VCALENDAR\r\n"

  let cal1 = @ical.parse(raw)
  assert_eq(cal1.components.length(), 6)
  assert_eq(cal1.name, Some("Team Schedule"))
  assert_eq(cal1.color, Some("blue"))
  assert_eq(cal1.props.length(), 1)

  let emitted = cal1.to_ical()
  let cal2 = @ical.parse(emitted)
  assert_eq(cal1, cal2)
  assert_eq(emitted, cal2.to_ical())
}

///|
test "malformed input and limit refusals" {
  let bad1 = Ok(@ical.parse("")) catch { e => Err(e) }
  assert_true(bad1 is Err(_))
  let bad2 = Ok(
    @ical.parse("BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nEND:VCALENDAR\r\n"),
  ) catch {
    e => Err(e)
  }
  assert_true(bad2 is Err(_))
  let bad3 = Ok(@ical.parse("BEGIN:VEVENT\r\nUID:1\r\nEND:VEVENT\r\n")) catch {
    e => Err(e)
  }
  assert_true(bad3 is Err(_))
  let bad4 = Ok(
    @ical.parse("BEGIN:VCALENDAR\r\nNO_COLON_HERE\r\nEND:VCALENDAR\r\n"),
  ) catch {
    e => Err(e)
  }
  assert_true(bad4 is Err(_))
  let lim = @ical.ParseLimits::{
    max_depth: 1,
    max_line_octets: 1000,
    max_props: 100,
  }
  let bad5 = Ok(
    @ical.parse(
      "BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:1\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n",
      limits=lim,
    ),
  ) catch {
    e => Err(e)
  }
  assert_true(bad5 is Err(@ical.Limit(..)))
}
