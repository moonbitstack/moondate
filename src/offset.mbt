// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A zone named by a database, read at one instant.
///
/// The offset and the abbreviation are the ones in force at the instant the moment
/// carries, which is what makes a `Zoned` a value: it can be compared, written and
/// moved to another zone with no database in reach. Crossing a transition is a
/// question for the rules, so a moment that has to survive one goes back through
/// [`@zone.Tz::moment`](moonbitstack/moondate/zone).
///
/// The offset is in seconds east of UTC, because a zone's local mean time before
/// standard time was adopted is not a whole number of minutes: New York ran
/// 4:56:02 behind Greenwich. Offsets in whole minutes are what [`Zone::Offset`]
/// carries, and [`Zone::seconds`] puts both on the same footing.
#derive(Eq, Hash, Debug, ToJson, FromJson)
pub(all) struct ZoneName {
  name : String
  offset : Int32
  abbrev : String
}

///|
pub extend ZoneName with Debug::{to_repr}

///|
pub extend ZoneName with Eq::{not_equal, equal}

///|
pub extend ZoneName with Hash::{hash, hash_combine}

///|
pub extend ZoneName with ToJson::{to_json}

///|
pub extend ZoneName with FromJson::{from_json}

///|
/// How far the clock is from UTC.
///
/// `Utc` and `Offset(0)` are both midnight-at-Greenwich, but they are not the same
/// thing to write down: RFC 3339 §4.3 gives `-00:00` to a timestamp whose offset is
/// unknown, and `Z` to one that is genuinely UTC.
///
/// `Offset` counts minutes; `Named` counts seconds and carries the name the zone is
/// filed under, so `VV` and a Go layout's `MST` have something to write.
#derive(Eq, Hash, Debug, ToJson, FromJson)
pub(all) enum Zone {
  Utc
  Offset(Int32)
  Named(ZoneName)
  /// A fixed offset that is not a whole second east of UTC, in nanoseconds.
  ///
  /// A text can write one — `+00:19:32.37`, and 1880s local mean time was not a
  /// whole number of seconds — and `Offset` counts minutes, so this is the case
  /// that keeps it rather than rounding it away.
  Precise(Int64)
}

///|
pub extend Zone with Debug::{to_repr}

///|
pub extend Zone with Eq::{not_equal, equal}

///|
pub extend Zone with Hash::{hash, hash_combine}

///|
pub extend Zone with ToJson::{to_json}

///|
pub extend Zone with FromJson::{from_json}

///|
/// How far east of UTC the zone is, in nanoseconds.
///
/// The finest of the three readers, and the one the others are built on: an
/// instant is a count of nanoseconds, so this is what `epoch` subtracts.
pub fn Zone::nanos(self : Zone) -> Int64 {
  match self {
    Utc => 0L
    Offset(minutes) => minutes.to_int64() * 60_000_000_000L
    Named(zone) => zone.offset.to_int64() * 1_000_000_000L
    Precise(nanos) => nanos
  }
}

///|
/// How far east of UTC the zone is, in seconds, rounded towards zero.
pub fn Zone::seconds(self : Zone) -> Int32 {
  (self.nanos() / 1_000_000_000L).to_int()
}

///|
/// How far east of UTC the zone is, in minutes, rounded towards zero.
///
/// A named zone whose local mean time is not a whole number of minutes loses the
/// remainder here, which is what the `%z` forms write and what every other
/// implementation writes for those years.
pub fn Zone::minutes(self : Zone) -> Int32 {
  self.seconds() / 60
}

///|
/// The name the zone is filed under: `EST5EDT` for a POSIX rule, the path in the
/// database for a named zone.
///
/// A fixed offset has no name of its own, so it is spelled the way a POSIX rule
/// spells one — `UTC`, `UTC-05:00` — which is what `VV` writes for it.
pub fn Zone::name(self : Zone) -> String {
  match self {
    Utc => "Etc/UTC"
    Offset(minutes) => where_text(minutes * 60, true)
    Named(zone) =>
      if zone.name == "" {
        where_text(zone.offset, true)
      } else {
        zone.name
      }
    Precise(_) => where_nanos_text(self.nanos(), true)
  }
}

///|
/// The abbreviation written for the zone: `EST`, `GMT`, `+0530`.
///
/// A named zone read from text that carried no abbreviation falls back to the
/// numeric spelling, which is what a fixed offset writes anyway.
pub fn Zone::abbrev(self : Zone) -> String {
  match self {
    Utc => "UTC"
    Offset(minutes) => where_text(minutes * 60, true)
    Named(zone) =>
      if zone.abbrev == "" {
        where_text(zone.offset, true)
      } else {
        zone.abbrev
      }
    Precise(_) => where_nanos_text(self.nanos(), true)
  }
}

///|
fn where_nanos_text(nanos : Int64, named : Bool) -> String {
  let sign = if nanos < 0 { "-" } else { "+" }
  let a = if nanos < 0 { -nanos } else { nanos }
  let hours = (a / 3_600_000_000_000L).to_int()
  let minutes = (a % 3_600_000_000_000L / 60_000_000_000L).to_int()
  let seconds = (a % 60_000_000_000L / 1_000_000_000L).to_int()
  let rest = a % 1_000_000_000L
  let head = if named { "UTC" } else { "" }
  if a == 0L {
    return "UTC"
  }
  let body = head +
    sign +
    pad(hours, 2) +
    ":" +
    pad(minutes, 2) +
    ":" +
    pad(seconds, 2)
  if rest == 0L {
    body
  } else {
    let mut digits = pad(rest.to_int(), 9)
    while digits.length() > 0 &&
          digits[digits.length() - 1].unsafe_to_char() == '0' {
      digits = digits[:digits.length() - 1].to_owned()
    }
    body + "." + digits
  }
}

///|
fn where_text(seconds : Int32, named : Bool) -> String {
  let sign = if seconds < 0 { "-" } else { "+" }
  let a = if seconds < 0 { -seconds } else { seconds }
  let hh = a / 3600
  let mm = a % 3600 / 60
  if named {
    if a == 0 {
      "UTC"
    } else {
      "UTC" + sign + pad(hh, 2) + ":" + pad(mm, 2)
    }
  } else if a == 0 {
    "UTC"
  } else if mm == 0 {
    sign + pad(hh, 2)
  } else {
    sign + pad(hh, 2) + pad(mm, 2)
  }
}
