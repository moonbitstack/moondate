// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 5545 §3.1 content line folding and unfolding (UTF-8 codepoint-safe).

///|
/// Maximum line length in UTF-8 octets per RFC 5545 §3.1.
pub let max_line_octets : Int32 = 75

///|
/// Return the UTF-8 byte length (1..4) of a Unicode scalar value.
pub fn utf8_len(ch : Char) -> Int32 {
  let cp = ch.to_int()
  if cp <= 0x7F {
    1
  } else if cp <= 0x7FF {
    2
  } else if cp <= 0xFFFF {
    3
  } else {
    4
  }
}

///|
/// Fold a single logical content line so no physical line exceeds `limit`
/// UTF-8 octets. Splits happen strictly on Unicode codepoint boundaries and
/// use CRLF followed by a single ASCII space (`\r\n `).
pub fn fold(line : StringView, limit~ : Int32 = max_line_octets) -> String {
  let max_w = if limit < 5 { 5 } else { limit }
  let buf = StringBuilder()
  let mut col = 0
  for ch in line {
    let w = utf8_len(ch)
    if col > 0 && col + w > max_w {
      buf.write_string("\r\n ")
      col = 1
    }
    buf.write_char(ch)
    col = col + w
  }
  buf.to_string()
}

///|
/// Fold a sequence of logical content lines and terminate every physical line
/// with CRLF (`\r\n`).
pub fn fold_lines(
  lines : Array[String],
  limit~ : Int32 = max_line_octets,
) -> String {
  let buf = StringBuilder()
  for line in lines {
    buf.write_string(fold(line, limit~))
    buf.write_string("\r\n")
  }
  buf.to_string()
}

///|
/// Unfold RFC 5545 content lines (normalizing both CRLF and LF endings) and
/// join continuation lines beginning with a single SP or HTAB.
pub fn unfold(input : StringView) -> Array[String] {
  let out : Array[String] = []
  let raw_lines : Array[String] = []
  let cur = StringBuilder()
  let mut prev_cr = false
  for ch in input {
    if ch == '\r' {
      raw_lines.push(cur.to_string())
      cur.reset()
      prev_cr = true
    } else if ch == '\n' {
      if prev_cr {
        prev_cr = false
      } else {
        raw_lines.push(cur.to_string())
        cur.reset()
      }
    } else {
      prev_cr = false
      cur.write_char(ch)
    }
  }
  let tail = cur.to_string()
  if tail.length() > 0 {
    raw_lines.push(tail)
  }
  let joined = StringBuilder()
  let mut has_cur = false
  for line in raw_lines {
    if line.length() > 0 && (line[0] == ' ' || line[0] == '\t') {
      if has_cur {
        joined.write_view(line[1:])
      } else {
        joined.write_view(line[1:])
        has_cur = true
      }
    } else {
      if has_cur {
        let s = joined.to_string()
        if s.length() > 0 {
          out.push(s)
        }
        joined.reset()
      }
      if line.length() > 0 {
        joined.write_string(line)
        has_cur = true
      } else {
        has_cur = false
      }
    }
  }
  if has_cur {
    let s = joined.to_string()
    if s.length() > 0 {
      out.push(s)
    }
  }
  out
}

///|
/// Unfold RFC 5545 text back into a single `\r\n`-joined string.
pub fn unfold_text(input : StringView) -> String {
  let lines = unfold(input)
  let buf = StringBuilder()
  for i = 0; i < lines.length(); i = i + 1 {
    if i > 0 {
      buf.write_string("\r\n")
    }
    buf.write_string(lines[i])
  }
  buf.to_string()
}
