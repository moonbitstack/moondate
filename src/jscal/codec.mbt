// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Local RFC 8259 JSON encoder and parser for JSCalendar.

///|
fn write_json_str(buf : StringBuilder, s : String) -> Unit {
  buf.write_char('"')
  for ch in s {
    match ch {
      '"' => buf.write_string("\\\"")
      '\\' => buf.write_string("\\\\")
      '\b' => buf.write_string("\\b")
      '\u{0c}' => buf.write_string("\\f")
      '\n' => buf.write_string("\\n")
      '\r' => buf.write_string("\\r")
      '\t' => buf.write_string("\\t")
      c if c.to_int() < 0x20 => {
        let code = c.to_int()
        let hex = "0123456789abcdef"
        buf.write_string("\\u00")
        buf.write_char(hex[(code >> 4) & 0x0f].to_int().unsafe_to_char())
        buf.write_char(hex[code & 0x0f].to_int().unsafe_to_char())
      }
      c => buf.write_char(c)
    }
  }
  buf.write_char('"')
}

///|
fn write_json(buf : StringBuilder, value : @json.Json) -> Unit {
  match value {
    Null => buf.write_string("null")
    True => buf.write_string("true")
    False => buf.write_string("false")
    Number(n, repr~) =>
      match repr {
        Some(r) => buf.write_string(r)
        None =>
          if n.is_finite() {
            buf.write_string(n.to_string())
          } else {
            buf.write_string("null")
          }
      }
    String(s) => write_json_str(buf, s)
    Array(items) => {
      buf.write_char('[')
      for i, item in items {
        if i > 0 {
          buf.write_char(',')
        }
        write_json(buf, item)
      }
      buf.write_char(']')
    }
    Object(map) => {
      buf.write_char('{')
      let mut first = true
      map.each(fn(k, v) {
        if !first {
          buf.write_char(',')
        }
        first = false
        write_json_str(buf, k)
        buf.write_char(':')
        write_json(buf, v)
      })
      buf.write_char('}')
    }
  }
}

///|
fn encode_json(value : @json.Json) -> String {
  let buf = StringBuilder()
  write_json(buf, value)
  buf.to_string()
}

///|
priv struct JsonReader {
  src : StringView
  mut pos : Int32
}

///|
fn JsonReader::skip_ws(self : JsonReader) -> Unit {
  while self.pos < self.src.length() {
    match self.src[self.pos] {
      ' ' | '\t' | '\n' | '\r' => self.pos += 1
      _ => break
    }
  }
}

///|
fn JsonReader::peek(self : JsonReader) -> UInt16? {
  if self.pos < self.src.length() {
    Some(self.src[self.pos])
  } else {
    None
  }
}

///|
fn JsonReader::expect(self : JsonReader, lit : String) -> Unit raise Refused {
  for i = 0; i < lit.length(); i = i + 1 {
    if self.pos >= self.src.length() || self.src[self.pos] != lit[i] {
      raise Malformed("expected '\{lit}' at offset \{self.pos}")
    }
    self.pos += 1
  }
}

///|
fn hex_digit(u : UInt16) -> Int32 raise Refused {
  if u >= '0' && u <= '9' {
    u.to_int() - '0'.to_int()
  } else if u >= 'a' && u <= 'f' {
    u.to_int() - 'a'.to_int() + 10
  } else if u >= 'A' && u <= 'F' {
    u.to_int() - 'A'.to_int() + 10
  } else {
    raise Malformed("invalid hex digit in unicode escape")
  }
}

///|
fn JsonReader::parse_hex4(self : JsonReader) -> Int32 raise Refused {
  if self.pos + 4 > self.src.length() {
    raise Malformed("truncated unicode escape")
  }
  let mut val = 0
  for _ in 0..<4 {
    val = (val << 4) | hex_digit(self.src[self.pos])
    self.pos += 1
  }
  val
}

///|
fn JsonReader::parse_string(self : JsonReader) -> String raise Refused {
  self.expect("\"")
  let buf = StringBuilder()
  while self.pos < self.src.length() {
    let ch = self.src[self.pos]
    self.pos += 1
    if ch == '"' {
      return buf.to_string()
    }
    if ch < 0x20 {
      raise Malformed("unescaped control character in JSON string")
    }
    if ch == '\\' {
      if self.pos >= self.src.length() {
        raise Malformed("unterminated escape sequence")
      }
      let esc = self.src[self.pos]
      self.pos += 1
      match esc {
        '"' => buf.write_char('"')
        '\\' => buf.write_char('\\')
        '/' => buf.write_char('/')
        'b' => buf.write_char('\b')
        'f' => buf.write_char('\u{0c}')
        'n' => buf.write_char('\n')
        'r' => buf.write_char('\r')
        't' => buf.write_char('\t')
        'u' => {
          let code = self.parse_hex4()
          if code >= 0xd800 && code <= 0xdbff {
            if self.pos + 2 > self.src.length() ||
              self.src[self.pos] != '\\' ||
              self.src[self.pos + 1] != 'u' {
              raise Malformed("unpaired high surrogate in JSON string")
            }
            self.pos += 2
            let low = self.parse_hex4()
            if low < 0xdc00 || low > 0xdfff {
              raise Malformed("invalid low surrogate in JSON string")
            }
            let cp = 0x10000 + ((code - 0xd800) << 10) + (low - 0xdc00)
            buf.write_char(cp.unsafe_to_char())
          } else if code >= 0xdc00 && code <= 0xdfff {
            raise Malformed("unexpected low surrogate in JSON string")
          } else {
            buf.write_char(code.unsafe_to_char())
          }
        }
        _ => raise Malformed("invalid escape sequence in JSON string")
      }
    } else {
      buf.write_char(ch.to_int().unsafe_to_char())
    }
  }
  raise Malformed("unterminated JSON string")
}

///|
fn is_digit(u : UInt16) -> Bool {
  u >= '0' && u <= '9'
}

///|
fn JsonReader::parse_number(self : JsonReader) -> @json.Json raise Refused {
  let start = self.pos
  if self.pos < self.src.length() && self.src[self.pos] == '-' {
    self.pos += 1
  }
  if self.pos >= self.src.length() || !is_digit(self.src[self.pos]) {
    raise Malformed("invalid JSON number at offset \{start}")
  }
  if self.src[self.pos] == '0' {
    self.pos += 1
  } else {
    while self.pos < self.src.length() && is_digit(self.src[self.pos]) {
      self.pos += 1
    }
  }
  if self.pos < self.src.length() && self.src[self.pos] == '.' {
    self.pos += 1
    if self.pos >= self.src.length() || !is_digit(self.src[self.pos]) {
      raise Malformed("invalid fraction in JSON number")
    }
    while self.pos < self.src.length() && is_digit(self.src[self.pos]) {
      self.pos += 1
    }
  }
  if self.pos < self.src.length() &&
    (self.src[self.pos] == 'e' || self.src[self.pos] == 'E') {
    self.pos += 1
    if self.pos < self.src.length() &&
      (self.src[self.pos] == '+' || self.src[self.pos] == '-') {
      self.pos += 1
    }
    if self.pos >= self.src.length() || !is_digit(self.src[self.pos]) {
      raise Malformed("invalid exponent in JSON number")
    }
    while self.pos < self.src.length() && is_digit(self.src[self.pos]) {
      self.pos += 1
    }
  }
  let raw = self.src[start:self.pos].to_owned()
  let num = @string.parse_double(raw) catch {
    _ => raise Malformed("invalid JSON number '\{raw}'")
  }
  Json::number(num, repr=raw)
}

///|
fn JsonReader::parse_value(
  self : JsonReader,
  depth : Int32,
) -> @json.Json raise Refused {
  if depth > 128 {
    raise Malformed("JSON nesting depth exceeded")
  }
  self.skip_ws()
  match self.peek() {
    None => raise Malformed("unexpected end of JSON input")
    Some('n') => {
      self.expect("null")
      Json::null()
    }
    Some('t') => {
      self.expect("true")
      Json::boolean(true)
    }
    Some('f') => {
      self.expect("false")
      Json::boolean(false)
    }
    Some('"') => Json::string(self.parse_string())
    Some('[') => {
      self.pos += 1
      let arr : Array[@json.Json] = []
      self.skip_ws()
      if self.peek() is Some(']') {
        self.pos += 1
        return Json::array(arr)
      }
      while true {
        arr.push(self.parse_value(depth + 1))
        self.skip_ws()
        match self.peek() {
          Some(',') => {
            self.pos += 1
            self.skip_ws()
          }
          Some(']') => {
            self.pos += 1
            return Json::array(arr)
          }
          _ => raise Malformed("expected ',' or ']' in JSON array")
        }
      }
      Json::array(arr)
    }
    Some('{') => {
      self.pos += 1
      let obj : Map[String, @json.Json] = Map([])
      self.skip_ws()
      if self.peek() is Some('}') {
        self.pos += 1
        return Json::object(obj)
      }
      while true {
        self.skip_ws()
        if !(self.peek() is Some('"')) {
          raise Malformed("expected string key in JSON object")
        }
        let key = self.parse_string()
        self.skip_ws()
        self.expect(":")
        let val = self.parse_value(depth + 1)
        obj[key] = val
        self.skip_ws()
        match self.peek() {
          Some(',') => self.pos += 1
          Some('}') => {
            self.pos += 1
            return Json::object(obj)
          }
          _ => raise Malformed("expected ',' or '}' in JSON object")
        }
      }
      Json::object(obj)
    }
    Some(c) if c == '-' || is_digit(c) => self.parse_number()
    Some(_) => raise Malformed("unexpected character at offset \{self.pos}")
  }
}

///|
fn parse_json(input : StringView) -> @json.Json raise Refused {
  let reader : JsonReader = { src: input, pos: 0, }
  let val = reader.parse_value(0)
  reader.skip_ws()
  if reader.pos != reader.src.length() {
    raise Malformed("trailing data in JSON at offset \{reader.pos}")
  }
  val
}
