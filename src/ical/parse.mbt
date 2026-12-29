// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Strict Sans-I/O RFC 5545 / 5546 / 7986 iCalendar parser.

///|
/// Safety limits enforced during parsing.
#derive(Eq, Debug)
pub(all) struct ParseLimits {
  max_depth : Int32
  max_line_octets : Int32
  max_props : Int32
}

///|
pub extend ParseLimits with Debug::{to_repr}

///|
pub extend ParseLimits with Eq::{not_equal, equal}

///|
/// Sensible default parser limits.
pub fn ParseLimits::default() -> ParseLimits {
  { max_depth: 16, max_line_octets: 1048576, max_props: 100000, }
}

///|
fn utf8_octet_count(s : String) -> Int32 {
  let mut total = 0
  for ch in s {
    total = total + utf8_len(ch)
  }
  total
}

///|
fn parse_line(line : String) -> Property raise Refused {
  let chars : Array[Char] = []
  for ch in line {
    chars.push(ch)
  }
  let mut in_quote = false
  let mut colon = -1
  let mut first_semi = -1
  for i = 0; i < chars.length(); i = i + 1 {
    let ch = chars[i]
    if ch == '"' {
      in_quote = !in_quote
    } else if !in_quote {
      if ch == ';' && first_semi < 0 {
        first_semi = i
      } else if ch == ':' {
        colon = i
        break
      }
    }
  }
  if colon < 0 {
    raise Malformed("content line missing ':': " + line)
  }
  let name_end = if first_semi >= 0 && first_semi < colon {
    first_semi
  } else {
    colon
  }
  let name = line[:name_end].to_owned().trim().to_owned().to_upper()
  if name.length() == 0 {
    raise Malformed("empty property name: " + line)
  }
  let params = if first_semi >= 0 && first_semi < colon {
    parse_params(line[first_semi:colon])
  } else {
    []
  }
  let value = line[colon + 1:].to_owned()
  { name, params, value, }
}

///|
/// Parse an RFC 5545 / 5546 / 7986 iCalendar document into a `Calendar`.
pub fn parse(
  input : StringView,
  limits~ : ParseLimits = ParseLimits::default(),
) -> Calendar raise Refused {
  let lines = unfold(input)
  if lines.length() == 0 {
    raise Malformed("empty iCalendar input")
  }
  let stack : Array[RawComp] = []
  let mut root : RawComp? = None
  let mut prop_count = 0
  for line in lines {
    let octets = utf8_octet_count(line)
    if octets > limits.max_line_octets {
      raise Limit(kind="line", got=octets, max=limits.max_line_octets)
    }
    let prop = parse_line(line)
    prop_count = prop_count + 1
    if prop_count > limits.max_props {
      raise Limit(kind="property", got=prop_count, max=limits.max_props)
    }
    if prop.name == "BEGIN" {
      if stack.length() >= limits.max_depth {
        raise Limit(kind="depth", got=stack.length() + 1, max=limits.max_depth)
      }
      stack.push({ name: prop.value.to_upper(), props: [], sub: [], })
    } else if prop.name == "END" {
      let target = prop.value.to_upper()
      if stack.length() == 0 {
        raise Malformed("unexpected END:" + target)
      }
      let top = stack.pop().unwrap()
      if top.name != target {
        raise Malformed("mismatched END:" + target + " for BEGIN:" + top.name)
      }
      if stack.length() == 0 {
        root = Some(top)
      } else {
        stack[stack.length() - 1].sub.push(top)
      }
    } else {
      if stack.length() == 0 {
        raise Malformed("property outside BEGIN/END: " + prop.name)
      }
      stack[stack.length() - 1].props.push(prop)
    }
  }
  if stack.length() > 0 {
    raise Malformed("unclosed component: " + stack[stack.length() - 1].name)
  }
  let cal_raw = match root {
    Some(r) =>
      if r.name == "VCALENDAR" {
        r
      } else {
        raise Malformed("root component must be VCALENDAR, got " + r.name)
      }
    None => raise Malformed("missing VCALENDAR component")
  }
  build_calendar(cal_raw)
}
