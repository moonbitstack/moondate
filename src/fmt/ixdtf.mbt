// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 9557 Internet Extended Date/Time Format (IXDTF) parser & serializer wired
// end-to-end to `@cal.Calendar` validation and date conversion.

///|
/// A single RFC 9557 suffix annotation (`[key=value]` or `[!key=value]`).
#derive(Eq, Hash, Debug, ToJson, FromJson)
pub(all) struct Annotation {
  key : String
  value : String
  critical : Bool
}

///|
pub extend Annotation with Debug::{to_repr}

///|
pub extend Annotation with Eq::{not_equal, equal}

///|
pub extend Annotation with Hash::{hash, hash_combine}

///|
pub extend Annotation with ToJson::{to_json}

///|
pub extend Annotation with FromJson::{from_json}

///|
/// A parsed RFC 9557 IXDTF value carrying the core ISO `@moondate.Moment`,
/// optional bracketed time zone, resolved `@cal.Calendar` and `@cal.CalDate`
/// when `[u-ca=...]` is present, and any preserved non-critical annotations.
#derive(Eq, Debug)
pub(all) struct Ixdtf {
  moment : @moondate.Moment
  zone_name : String?
  zone_critical : Bool
  calendar : @cal.Calendar?
  calendar_critical : Bool
  cal_date : @cal.CalDate?
  annotations : Array[Annotation]
}

///|
pub extend Ixdtf with Debug::{to_repr}

///|
pub extend Ixdtf with Eq::{not_equal, equal}

///|
pub impl Show for Ixdtf with fn output(self, logger) {
  logger.write_string(format_ixdtf(self))
}

///|
pub extend Ixdtf with Show::{to_string, output}

///|
fn ixdtf_at(s : String, i : Int32) -> Char {
  if i >= 0 && i < s.length() {
    s[i].unsafe_to_char()
  } else {
    ' '
  }
}

///|
fn valid_key(key : String) -> Bool {
  if key.length() == 0 {
    return false
  }
  let c0 = ixdtf_at(key, 0)
  if !(c0 >= 'a' && c0 <= 'z') && c0 != '_' {
    return false
  }
  for i = 0; i < key.length(); i = i + 1 {
    let c = ixdtf_at(key, i)
    if !(c >= 'a' && c <= 'z') &&
      !(c >= '0' && c <= '9') &&
      c != '-' &&
      c != '_' {
      return false
    }
  }
  true
}

///|
fn valid_value(value : String) -> Bool {
  if value.length() == 0 {
    return false
  }
  for i = 0; i < value.length(); i = i + 1 {
    let c = ixdtf_at(value, i)
    if !(c >= 'a' && c <= 'z') &&
      !(c >= 'A' && c <= 'Z') &&
      !(c >= '0' && c <= '9') &&
      c != '-' &&
      c != '_' {
      return false
    }
  }
  true
}

///|
/// Parse an RFC 9557 IXDTF string such as
/// `2026-12-26T14:00:00+09:00[Asia/Tokyo][u-ca=japanese]` or
/// `2025-07-26[!u-ca=chinese]`.
///
/// Validates `[u-ca=...]` and `[!u-ca=...]` against `@cal.Calendar::parse` and
/// converts any date component into `cal_date` via `@cal.from_iso`. Strictly
/// rejects unknown critical `[!key=value]` annotations per RFC 9557 §4.1 while
/// preserving and ignoring unknown non-critical `[key=value]` annotations.
pub fn parse_ixdtf(src : StringView) -> Ixdtf raise @moondate.Refused {
  let s = src.to_owned()
  let mut bracket = s.length()
  for i = 0; i < s.length(); i = i + 1 {
    if ixdtf_at(s, i) == '[' {
      bracket = i
      break
    }
  }
  let head = s[:bracket].to_owned()
  let mut zone_name : String? = None
  let mut zone_critical = false
  let mut calendar : @cal.Calendar? = None
  let mut calendar_critical = false
  let annotations : Array[Annotation] = []
  let mut seen_any_kv = false
  if bracket < s.length() {
    if ixdtf_at(s, s.length() - 1) != ']' {
      raise @moondate.Malformed("an RFC 9557 annotation must end with ]")
    }
    let mut i = bracket
    while i < s.length() {
      if ixdtf_at(s, i) != '[' {
        raise @moondate.Malformed("expected [ to open RFC 9557 suffix")
      }
      let mut end = i + 1
      while end < s.length() && ixdtf_at(s, end) != ']' {
        end = end + 1
      }
      if end >= s.length() {
        raise @moondate.Malformed("unclosed RFC 9557 bracket suffix")
      }
      let note = s[i + 1:end].to_owned()
      if note.length() == 0 {
        raise @moondate.Malformed("empty RFC 9557 bracket suffix")
      }
      let mut eq = -1
      for k = 0; k < note.length(); k = k + 1 {
        if ixdtf_at(note, k) == '=' {
          eq = k
          break
        }
      }
      if eq >= 0 {
        seen_any_kv = true
        let critical = ixdtf_at(note, 0) == '!'
        let start = if critical { 1 } else { 0 }
        let key = note[start:eq].to_owned()
        let value = note[eq + 1:].to_owned()
        if !valid_key(key) {
          raise @moondate.Malformed("invalid RFC 9557 annotation key: " + key)
        }
        if !valid_value(value) {
          raise @moondate.Malformed(
            "invalid RFC 9557 annotation value: " + value,
          )
        }
        if key == "u-ca" {
          if calendar is Some(_) {
            raise @moondate.Malformed(
              "duplicate u-ca calendar annotation in RFC 9557 string",
            )
          }
          let parsed_cal : @cal.Calendar? = Some(@cal.Calendar::parse(value)) catch {
            e => if critical { raise e } else { None }
          }
          match parsed_cal {
            Some(c) => {
              calendar = Some(c)
              calendar_critical = critical
            }
            None => annotations.push({ key, value, critical: false, })
          }
        } else if critical {
          raise @moondate.Malformed(
            "unsupported critical RFC 9557 annotation: !" + key + "=" + value,
          )
        } else {
          annotations.push({ key, value, critical: false, })
        }
      } else {
        if zone_name is Some(_) {
          raise @moondate.Malformed("duplicate time zone bracket in RFC 9557")
        }
        if seen_any_kv {
          raise @moondate.Malformed(
            "time zone bracket must precede key=value annotations",
          )
        }
        let critical = ixdtf_at(note, 0) == '!'
        let raw_zone = if critical { note[1:].to_owned() } else { note }
        if raw_zone.length() == 0 {
          raise @moondate.Malformed("empty time zone bracket")
        }
        zone_name = Some(raw_zone)
        zone_critical = critical
      }
      i = end + 1
    }
  }
  let base_moment = match zone_name {
    Some(zn) => {
      // If head carries an offset (or zn is itself an offset/UTC), attach zone name.
      let probe = Some(
        @moondate.parse(
          head + (if zone_critical { "[!" } else { "[" }) + zn + "]",
        ),
      ) catch {
        _ => None
      }
      match probe {
        Some(m) => m
        None => @moondate.parse(head)
      }
    }
    None => @moondate.parse(head)
  }
  let cal_date = match (base_moment.date(), calendar) {
    (Some(d), Some(c)) => Some(@cal.from_iso(d, c))
    _ => None
  }
  {
    moment: base_moment,
    zone_name,
    zone_critical,
    calendar,
    calendar_critical,
    cal_date,
    annotations,
  }
}

///|
/// Serialize an [`Ixdtf`] back to RFC 9557 text.
pub fn format_ixdtf(value : Ixdtf) -> String {
  let out = StringBuilder()
  out.write_string(value.moment.isoformat(offset=true, zone_name=false))
  match value.zone_name {
    Some(zn) => {
      out.write_string(if value.zone_critical { "[!" } else { "[" })
      out.write_string(zn)
      out.write_char(']')
    }
    None => ()
  }
  match value.calendar {
    Some(cal) => {
      out.write_string(
        if value.calendar_critical {
          "[!u-ca="
        } else {
          "[u-ca="
        },
      )
      out.write_string(cal.id())
      out.write_char(']')
    }
    None => ()
  }
  for ann in value.annotations {
    out.write_string(if ann.critical { "[!" } else { "[" })
    out.write_string(ann.key)
    out.write_char('=')
    out.write_string(ann.value)
    out.write_char(']')
  }
  out.to_string()
}

///|
/// Format `moment` with an explicit RFC 9557 `[u-ca=<id>]` calendar annotation.
pub fn format_calendar(
  moment : @moondate.Moment,
  calendar : @cal.Calendar,
  critical~ : Bool = false,
  zone_name~ : Bool = true,
) -> String {
  let base = moment.isoformat(offset=true, zone_name~)
  let tag = if critical { "[!u-ca=" } else { "[u-ca=" }
  base + tag + calendar.id() + "]"
}
