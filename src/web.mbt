// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
let weekdays : Array[String] = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

///|
let months : Array[String] = [
  "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
]

///|
/// A moment as an HTTP date (RFC 9110 §5.6.7): `Sun, 06 Nov 1994 08:49:37 GMT`.
///
/// This is the one form a `Date` header may take. The two obsolete forms are read
/// by [`http`] and never written, which is what §5.6.7 asks for.
pub fn Moment::http_text(self : Moment) -> String raise Refused {
  let (d, t) = match self {
    Zoned(date~, time~, zone~) => {
      let shift = zone.minutes()
      match
        Zoned(date~, time~, zone=Utc).plus(Span::of(minute, -shift.to_int64())) {
        Zoned(date~, time~, ..) => (date, time)
        _ => (date, time)
      }
    }
    Plain(date~, time~) => (date, time)
    Day(date~) => (date, { hour: 0, minute: 0, second: 0, nano: 0, })
    Clock(_) => raise Malformed("a time with no date is not an HTTP date")
  }
  weekdays[d.weekday()] +
  ", " +
  pad(d.day, 2) +
  " " +
  months[d.month - 1] +
  " " +
  http_year(d.year) +
  " " +
  pad(t.hour, 2) +
  ":" +
  pad(t.minute, 2) +
  ":" +
  pad(t.second, 2) +
  " GMT"
}

///|
fn http_year(year : Int32) -> String {
  if year < 0 {
    "-" + pad(-year, 4)
  } else {
    pad(year, 4)
  }
}

///|
/// An HTTP date read (RFC 9110 §5.6.7).
///
/// The preferred IMF-fixdate, and the two obsolete forms a recipient must still
/// accept: RFC 850's `Sunday, 06-Nov-94 08:49:37 GMT` and asctime's
/// `Sun Nov  6 08:49:37 1994`. A two-digit year is read as RFC 6265 §5.1.1 says:
/// 69 and under are 2000s, 70 and over are 1900s.
pub fn http(src : StringView) -> Moment raise Refused {
  let s = src.to_owned()
  let comma = find(s, ',')
  if comma < 0 {
    return asctime(s)
  }
  let rest = trim(s[comma + 1:].to_owned())
  if rest.length() >= 11 && at(rest, 2) == '-' {
    let year = digits(rest, 7, 2)
    return Zoned(
      date=Date::new(
        if year <= 69 {
          2000 + year
        } else {
          1900 + year
        },
        month_of(rest[3:6].to_owned()),
        digits(rest, 0, 2),
      ),
      time=time_of(rest, 10, 18),
      zone=Utc,
    )
  }
  if rest.length() < 20 {
    raise Truncated("an HTTP date")
  }
  Zoned(
    date=Date::new(
      digits(rest, 7, 4),
      month_of(rest[3:6].to_owned()),
      digits(rest, 0, 2),
    ),
    time=time_of(rest, 12, 20),
    zone=Utc,
  )
}

///|
fn asctime(s : String) -> Moment raise Refused {
  let t = trim(s)
  if t.length() < 24 {
    raise Truncated("an asctime date")
  }
  let day = if at(t, 8) == ' ' { digits(t, 9, 1) } else { digits(t, 8, 2) }
  Zoned(
    date=Date::new(digits(t, 20, 4), month_of(t[4:7].to_owned()), day),
    time=time_of(t, 11, 19),
    zone=Utc,
  )
}

///|
fn month_of(name : String) -> Int32 raise Refused {
  for i = 0; i < 12; i = i + 1 {
    if months[i] == name {
      return i + 1
    }
  }
  raise Malformed("not a month name: " + name)
}

///|
fn find(s : String, c : Char) -> Int32 {
  for i = 0; i < s.length(); i = i + 1 {
    if s[i].to_int() == c.to_int() {
      return i
    }
  }
  -1
}

///|
fn trim(s : String) -> String {
  let mut a = 0
  let mut b = s.length()
  while a < b && (s[a].to_int() == 0x20 || s[a].to_int() == 0x09) {
    a = a + 1
  }
  while b > a && (s[b - 1].to_int() == 0x20 || s[b - 1].to_int() == 0x09) {
    b = b - 1
  }
  s[a:b].to_owned()
}

///|
/// An ASN.1 UTCTime or GeneralizedTime (ITU-T X.680 §47), as DER writes them.
///
/// This is how a certificate spells its validity. DER requires the `Z` and whole
/// seconds; UTCTime's two-digit year is read as RFC 5280 §4.1.2.5.1 says — 49 and
/// under are 2000s, 50 and over are 1900s, which is not the same rule HTTP uses.
pub fn asn1(src : StringView) -> Moment raise Refused {
  let s = src.to_owned()
  let (year, from) = if s.length() == 13 {
    let y = digits(s, 0, 2)
    (if y < 50 { 2000 + y } else { 1900 + y }, 2)
  } else if s.length() == 15 {
    (digits(s, 0, 4), 4)
  } else {
    raise Malformed("an ASN.1 time is 13 or 15 characters")
  }
  if at(s, s.length() - 1) != 'Z' {
    raise Malformed("DER requires the Z")
  }
  Zoned(
    date=Date::new(year, digits(s, from, 2), digits(s, from + 2, 2)),
    time=Time::new(
      digits(s, from + 4, 2),
      digits(s, from + 6, 2),
      second=digits(s, from + 8, 2),
    ),
    zone=Utc,
  )
}

///|
/// A moment as an ASN.1 GeneralizedTime, which is the form DER uses from 2050 on
/// and the one that needs no windowing rule to read back.
pub fn Moment::asn1_text(self : Moment) -> String raise Refused {
  match self {
    Zoned(date~, time~, ..) | Plain(date~, time~) =>
      pad(date.year, 4) +
      pad(date.month, 2) +
      pad(date.day, 2) +
      pad(time.hour, 2) +
      pad(time.minute, 2) +
      pad(time.second, 2) +
      "Z"
    _ => raise Malformed("an ASN.1 time needs both a date and a time")
  }
}
