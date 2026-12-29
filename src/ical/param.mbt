// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 5545 property parameters and RFC 6868 caret escaping.

///|
/// An iCalendar property parameter (`NAME=val1,val2`).
#derive(Eq, Debug)
pub(all) struct Param {
  name : String
  values : Array[String]
}

///|
pub extend Param with Debug::{to_repr}

///|
pub extend Param with Eq::{not_equal, equal}

///|
/// Construct a parameter with one or more values (name uppercased).
pub fn Param::new(name : String, values : Array[String]) -> Param {
  { name: name.to_upper(), values, }
}

///|
/// Construct a single-valued parameter.
pub fn Param::single(name : String, value : String) -> Param {
  { name: name.to_upper(), values: [value], }
}

///|
/// First parameter value, if present.
pub fn Param::first(self : Param) -> String? {
  if self.values.length() > 0 {
    Some(self.values[0])
  } else {
    None
  }
}

///|
/// Escape a parameter value according to RFC 6868 (`^`, `\n`, `"`).
pub fn escape_param(value : StringView) -> String {
  let buf = StringBuilder()
  let mut prev_cr = false
  for ch in value {
    if ch == '\r' {
      prev_cr = true
      continue
    }
    if ch == '\n' {
      buf.write_string("^n")
      prev_cr = false
    } else if ch == '^' {
      if prev_cr {
        buf.write_string("^n")
        prev_cr = false
      }
      buf.write_string("^^")
    } else if ch == '"' {
      if prev_cr {
        buf.write_string("^n")
        prev_cr = false
      }
      buf.write_string("^'")
    } else {
      if prev_cr {
        buf.write_string("^n")
        prev_cr = false
      }
      buf.write_char(ch)
    }
  }
  if prev_cr {
    buf.write_string("^n")
  }
  buf.to_string()
}

///|
/// Unescape an RFC 6868 parameter value (`^^` -> `^`, `^n` -> `\n`, `^'` -> `"`).
pub fn unescape_param(value : StringView) -> String {
  let buf = StringBuilder()
  let chars : Array[Char] = []
  for ch in value {
    chars.push(ch)
  }
  let mut i = 0
  while i < chars.length() {
    let ch = chars[i]
    if ch == '^' && i + 1 < chars.length() {
      let next = chars[i + 1]
      if next == '^' {
        buf.write_char('^')
        i = i + 2
      } else if next == 'n' || next == 'N' {
        buf.write_char('\n')
        i = i + 2
      } else if next == '\'' {
        buf.write_char('"')
        i = i + 2
      } else {
        buf.write_char(ch)
        i = i + 1
      }
    } else {
      buf.write_char(ch)
      i = i + 1
    }
  }
  buf.to_string()
}

///|
fn needs_param_quote(s : String) -> Bool {
  for ch in s {
    if ch == ':' || ch == ';' || ch == ',' || ch == '"' || ch == '\n' {
      return true
    }
  }
  false
}

///|
/// Format a single parameter value using RFC 6868 escaping and quoting when required.
pub fn format_param_value(value : StringView) -> String {
  let esc = escape_param(value)
  if needs_param_quote(esc) {
    let buf = StringBuilder()
    buf.write_char('"')
    buf.write_string(esc)
    buf.write_char('"')
    buf.to_string()
  } else {
    esc
  }
}

///|
/// Format a parameter as `NAME=v1,v2`.
pub fn Param::format(self : Param) -> String {
  let buf = StringBuilder()
  buf.write_string(self.name)
  buf.write_char('=')
  for i = 0; i < self.values.length(); i = i + 1 {
    if i > 0 {
      buf.write_char(',')
    }
    buf.write_string(format_param_value(self.values[i]))
  }
  buf.to_string()
}

///|
/// Parse a parameter section (everything between property name and first
/// unquoted `:`), such as `;TZID=UTC;CN="Doe, Jane"`.
pub fn parse_params(raw : StringView) -> Array[Param] raise Refused {
  let chars : Array[Char] = []
  for ch in raw {
    chars.push(ch)
  }
  let out : Array[Param] = []
  let mut i = 0
  let n = chars.length()
  while i < n {
    if chars[i] != ';' {
      raise Malformed("expected ';' before parameter")
    }
    i = i + 1
    let name_buf = StringBuilder()
    while i < n && chars[i] != '=' && chars[i] != ';' {
      name_buf.write_char(chars[i])
      i = i + 1
    }
    let pname = name_buf.to_string().trim().to_owned().to_upper()
    if pname.length() == 0 {
      raise Malformed("empty parameter name")
    }
    if i >= n || chars[i] != '=' {
      raise Malformed("missing '=' for parameter " + pname)
    }
    i = i + 1
    let values : Array[String] = []
    while true {
      let val_buf = StringBuilder()
      if i < n && chars[i] == '"' {
        i = i + 1
        let mut closed = false
        while i < n {
          if chars[i] == '"' {
            closed = true
            i = i + 1
            break
          }
          val_buf.write_char(chars[i])
          i = i + 1
        }
        if !closed {
          raise Malformed("unterminated quoted parameter " + pname)
        }
      } else {
        while i < n && chars[i] != ',' && chars[i] != ';' {
          val_buf.write_char(chars[i])
          i = i + 1
        }
      }
      values.push(unescape_param(val_buf.to_string()))
      if i < n && chars[i] == ',' {
        i = i + 1
      } else {
        break
      }
    }
    out.push({ name: pname, values, })
  }
  out
}

///|
/// Case-insensitive lookup of a parameter by name.
pub fn find_param(params : Array[Param], name : StringView) -> Param? {
  let key = name.to_owned().to_upper()
  for p in params {
    if p.name == key {
      return Some(p)
    }
  }
  None
}

///|
/// First value of a named parameter (case-insensitive).
pub fn param_value(params : Array[Param], name : StringView) -> String? {
  match find_param(params, name) {
    Some(p) => p.first()
    None => None
  }
}
