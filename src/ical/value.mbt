// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 5545 value types, text escaping, scalar parsing, and list helpers.

///|
/// RFC 5545 §3.3.11 value types.
#derive(Eq, Debug)
pub(all) enum ValueKind {
  Text
  Date
  DateTime
  Duration
  RRule
  Period
  Integer
  Boolean
  Uri
  CalAddress
  Binary
  Float
  Recur
  UtcOffset
  Other(String)
}

///|
pub extend ValueKind with Debug::{to_repr}

///|
pub extend ValueKind with Eq::{not_equal, equal}

///|
/// Escape an iCalendar `TEXT` value (`\\`, `\;`, `\,`, `\n`).
pub fn escape_text(s : StringView) -> String {
  let buf = StringBuilder()
  let mut prev_cr = false
  for ch in s {
    if ch == '\r' {
      buf.write_string("\\n")
      prev_cr = true
    } else if ch == '\n' {
      if prev_cr {
        prev_cr = false
      } else {
        buf.write_string("\\n")
      }
    } else {
      prev_cr = false
      if ch == '\\' {
        buf.write_string("\\\\")
      } else if ch == ';' {
        buf.write_string("\\;")
      } else if ch == ',' {
        buf.write_string("\\,")
      } else {
        buf.write_char(ch)
      }
    }
  }
  buf.to_string()
}

///|
/// Unescape an iCalendar `TEXT` value.
pub fn unescape_text(s : StringView) -> String {
  let chars : Array[Char] = []
  for ch in s {
    chars.push(ch)
  }
  let buf = StringBuilder()
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '\\' && i + 1 < chars.length() {
      let next = chars[i + 1]
      if next == '\\' {
        buf.write_char('\\')
      } else if next == ';' {
        buf.write_char(';')
      } else if next == ',' {
        buf.write_char(',')
      } else if next == 'n' || next == 'N' {
        buf.write_char('\n')
      } else {
        buf.write_char(next)
      }
      i = i + 2
    } else {
      buf.write_char(chars[i])
      i = i + 1
    }
  }
  buf.to_string()
}

///|
/// Parse an iCalendar `BOOLEAN` (`TRUE` / `FALSE`).
pub fn parse_bool(s : StringView) -> Bool raise Refused {
  let u = s.to_owned().to_upper()
  if u == "TRUE" {
    true
  } else if u == "FALSE" {
    false
  } else {
    raise BadValue("invalid BOOLEAN: " + u)
  }
}

///|
/// Format an iCalendar `BOOLEAN`.
pub fn format_bool(b : Bool) -> String {
  if b {
    "TRUE"
  } else {
    "FALSE"
  }
}

///|
/// Parse an iCalendar `INTEGER`.
pub fn parse_int(s : StringView) -> Int32 raise Refused {
  let raw = s.to_owned().trim().to_owned()
  if raw.length() == 0 {
    raise BadValue("empty INTEGER")
  }
  let mut i = 0
  let mut neg = false
  if raw[0] == '-' {
    neg = true
    i = 1
  } else if raw[0] == '+' {
    i = 1
  }
  if i >= raw.length() {
    raise BadValue("invalid INTEGER: " + raw)
  }
  let mut acc = 0
  while i < raw.length() {
    let ch = raw[i]
    if ch < '0' || ch > '9' {
      raise BadValue("invalid INTEGER: " + raw)
    }
    acc = acc * 10 + (ch.to_int() - 48)
    i = i + 1
  }
  if neg {
    -acc
  } else {
    acc
  }
}

///|
/// Format an iCalendar `INTEGER`.
pub fn format_int(n : Int32) -> String {
  n.to_string()
}

///|
/// Split a comma-separated iCalendar text list respecting backslash escapes.
pub fn split_list(s : StringView) -> Array[String] {
  let out : Array[String] = []
  let chars : Array[Char] = []
  for ch in s {
    chars.push(ch)
  }
  let cur = StringBuilder()
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '\\' && i + 1 < chars.length() {
      cur.write_char(chars[i])
      cur.write_char(chars[i + 1])
      i = i + 2
    } else if chars[i] == ',' {
      out.push(unescape_text(cur.to_string()))
      cur.reset()
      i = i + 1
    } else {
      cur.write_char(chars[i])
      i = i + 1
    }
  }
  let tail = cur.to_string()
  if tail.length() > 0 || out.length() > 0 {
    out.push(unescape_text(tail))
  }
  out
}

///|
/// Join a list of text items with escaped commas.
pub fn join_list(items : Array[String]) -> String {
  let buf = StringBuilder()
  for i = 0; i < items.length(); i = i + 1 {
    if i > 0 {
      buf.write_char(',')
    }
    buf.write_string(escape_text(items[i]))
  }
  buf.to_string()
}
