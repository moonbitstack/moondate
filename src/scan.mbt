// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn date_of(s : String, from : Int32) -> Date raise Refused {
  if at(s, from + 4) != '-' || at(s, from + 7) != '-' {
    raise Malformed("a date is YYYY-MM-DD")
  }
  Date::new(digits(s, from, 4), digits(s, from + 5, 2), digits(s, from + 8, 2))
}

///|
fn time_of(s : String, from : Int32, end : Int32) -> Time raise Refused {
  if end - from == 2 {
    return Time::new(digits(s, from, 2), 0)
  }
  if end - from < 5 || at(s, from + 2) != ':' {
    raise Malformed("a time is HH:MM[:SS[.fff]]")
  }
  let hour = digits(s, from, 2)
  let minute = digits(s, from + 3, 2)
  if end - from == 5 {
    return Time::new(hour, minute)
  }
  if at(s, from + 5) != ':' {
    raise Malformed("a time is HH:MM[:SS[.fff]]")
  }
  let second = digits(s, from + 6, 2)
  if end - from == 8 {
    return Time::new(hour, minute, second~)
  }
  if at(s, from + 8) != '.' {
    raise Malformed("a fraction of a second begins with a dot")
  }
  let mut nano = 0
  let mut seen = 0
  for i = from + 9; i < end; i = i + 1 {
    let d = digit(s, i)
    if seen < 9 {
      nano = nano * 10 + d
      seen = seen + 1
    }
  }
  if seen == 0 {
    raise Malformed("a dot with no digits after it")
  }
  for _ in seen..<9 {
    nano = nano * 10
  }
  Time::new(hour, minute, second~, nano~)
}

///|
fn zone_of(s : String, from : Int32, end : Int32) -> Zone raise Refused {
  let c = at(s, from)
  if c == 'Z' || c == 'z' {
    if end != from + 1 {
      raise Malformed("trailing characters after Z")
    }
    return Utc
  }
  let width = end - from
  if width < 6 || at(s, from + 3) != ':' {
    raise Malformed("an offset is ±HH:MM[:SS[:fff]]")
  }
  let hours = digits(s, from + 1, 2)
  let minutes = digits(s, from + 4, 2)
  if hours > 23 {
    raise Range(field="offset hour", got=hours, low=0, high=23)
  }
  if minutes > 59 {
    raise Range(field="offset minute", got=minutes, low=0, high=59)
  }
  let mut seconds = 0
  let mut fraction = 0L
  let mut k = from + 6
  if k < end {
    if at(s, k) != ':' {
      raise Malformed("an offset is ±HH:MM[:SS[:fff]]")
    }
    if end - k < 3 {
      raise Truncated("an offset second is two digits")
    }
    seconds = digits(s, k + 1, 2)
    if seconds > 59 {
      raise Range(field="offset second", got=seconds, low=0, high=59)
    }
    k = k + 3
    if k < end {
      let mark = at(s, k)
      if mark != '.' && mark != ',' {
        raise Malformed("an offset is ±HH:MM[:SS[:fff]]")
      }
      k = k + 1
      if k == end {
        raise Malformed("a dot with no digits after it")
      }
      if end - k > 9 {
        raise Malformed("a fraction of a second is nine digits at most")
      }
      let mut seen = 0
      while k < end {
        if seen < 9 {
          fraction = fraction * 10L + digit(s, k).to_int64()
          seen = seen + 1
        }
        k = k + 1
      }
      for _ in seen..<9 {
        fraction = fraction * 10L
      }
    }
  }
  let mut nanos = (hours * 3600 + minutes * 60 + seconds).to_int64() *
    1_000_000_000L +
    fraction
  if c == '-' {
    nanos = -nanos
  }
  if nanos % 60_000_000_000L == 0L {
    Offset((nanos / 60_000_000_000L).to_int())
  } else {
    Precise(nanos)
  }
}

///|
fn at(s : String, i : Int32) -> Char {
  if i >= 0 && i < s.length() {
    s[i].unsafe_to_char()
  } else {
    ' '
  }
}

///|
fn digit(s : String, i : Int32) -> Int32 raise Refused {
  let c = at(s, i)
  if c < '0' || c > '9' {
    raise Malformed("expected a digit at \{i}")
  }
  c.to_int() - 48
}

///|
fn digits(s : String, from : Int32, n : Int32) -> Int32 raise Refused {
  let mut out = 0
  for i = 0; i < n; i = i + 1 {
    out = out * 10 + digit(s, from + i)
  }
  out
}
