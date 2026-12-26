// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A point in time, in one of the four shapes a format names.
///
/// TOML 1.0.0 has exactly these four and gives them these meanings; RFC 3339
/// defines only `Zoned`. The distinction is not decoration: `Plain` is a wall
/// clock, which is what an alarm or an opening time is, and turning it into an
/// instant needs a zone nobody has supplied.
#derive(Eq, Hash, Debug, ToJson, FromJson)
pub(all) enum Moment {
  Zoned(date~ : Date, time~ : Time, zone~ : Zone)
  Plain(date~ : Date, time~ : Time)
  Day(date~ : Date)
  Clock(time~ : Time)
}

///|
pub extend Moment with Debug::{to_repr}

///|
pub extend Moment with Eq::{not_equal, equal}

///|
pub extend Moment with Hash::{hash, hash_combine}

///|
pub extend Moment with ToJson::{to_json}

///|
pub extend Moment with FromJson::{from_json}

///|
/// A date and a time as one wall-clock moment.
///
/// `zone` makes it an instant instead; leaving it off keeps it a wall clock, which
/// is what an opening time or an alarm is.
pub fn Moment::combine(date : Date, time : Time, zone? : Zone) -> Moment {
  match zone {
    Some(z) => Zoned(date~, time~, zone=z)
    None => Plain(date~, time~)
  }
}

///|
/// The moment `seconds` after 1970-01-01T00:00:00Z, the inverse of
/// [`Moment::timestamp`].
///
/// Reading the clock is not this package's job — it has no I/O — so a caller that
/// wants "now" passes what its own clock said.
pub fn Moment::of_epoch(
  seconds : Int64,
  nano~ : Int32 = 0,
  zone~ : Zone = Utc,
) -> Moment {
  let offset = zone.seconds().to_int64()
  let wall = seconds + offset
  let mut days = wall / 86400L
  let mut rest = wall % 86400L
  if rest < 0L {
    rest = rest + 86400L
    days = days - 1L
  }
  Zoned(
    date=Date::of_days(days.to_int()),
    time={
      hour: (rest / 3600L).to_int(),
      minute: (rest / 60L % 60L).to_int(),
      second: (rest % 60L).to_int(),
      nano,
    },
    zone~,
  )
}

///|
/// Seconds since 1970-01-01T00:00:00Z, for a moment that names one.
///
/// `None` for the three shapes that do not: a wall clock, a bare date and a bare
/// time are not instants until someone supplies the zone they are read in.
pub fn Moment::epoch(self : Moment) -> Int64? {
  match self.instant() {
    Some((seconds, _)) => Some(seconds)
    None => None
  }
}

///|
/// The instant, as whole seconds past 1970 and the nanoseconds after them.
///
/// The two are apart because a count of nanoseconds runs out in 2262, and because
/// a zone whose offset is not a whole second puts the nanoseconds of the instant at
/// odds with the nanoseconds on the clock: `15:23:30.123456789-00:00:00.000000100`
/// is 100 nanoseconds earlier than its clock says.
pub fn Moment::instant(self : Moment) -> (Int64, Int32)? {
  match self {
    Zoned(date~, time~, zone~) => {
      let offset = zone.nanos()
      let mut offset_seconds = offset / 1_000_000_000L
      if offset % 1_000_000_000L < 0L {
        offset_seconds = offset_seconds - 1L
      }
      let offset_rest = offset - offset_seconds * 1_000_000_000L
      let mut seconds = date.days().to_int64() * 86400L +
        time.nanos() / 1_000_000_000L -
        offset_seconds
      let mut nano = time.nanos() % 1_000_000_000L - offset_rest
      if nano < 0L {
        seconds = seconds - 1L
        nano = nano + 1_000_000_000L
      }
      Some((seconds, nano.to_int()))
    }
    _ => None
  }
}

///|
/// Seconds since the epoch as a `Double`, fraction included.
pub fn Moment::timestamp(self : Moment) -> Double? {
  self.epoch().map(s => s.to_double() + self.time().nano.to_double() / 1.0e9)
}

///|
/// The moment `span` later.
///
/// A bare date moves by whole days and a bare time wraps within the day, because
/// that is all each of them can mean.
pub fn Moment::plus(self : Moment, span : Span) -> Moment {
  match self {
    Zoned(date~, time~, zone~) => {
      let (d, t) = shift(date, time, span)
      Zoned(date=d, time=t, zone~)
    }
    Plain(date~, time~) => {
      let (d, t) = shift(date, time, span)
      Plain(date=d, time=t)
    }
    Day(date~) => Day(date=date.plus_days((span.nanos / day.nanos).to_int()))
    Clock(time~) => {
      let total = (time.nanos() + span.nanos) % day.nanos
      Clock(time=clock_of(if total < 0 { total + day.nanos } else { total }))
    }
  }
}

///|
fn shift(date : Date, time : Time, span : Span) -> (Date, Time) {
  let total = time.nanos() + span.nanos
  let mut days = total / day.nanos
  let mut rest = total % day.nanos
  if rest < 0 {
    rest = rest + day.nanos
    days = days - 1L
  }
  (date.plus_days(days.to_int()), clock_of(rest))
}

///|
fn clock_of(nanos : Int64) -> Time {
  let s = nanos / 1_000_000_000L
  {
    hour: (s / 3600L).to_int(),
    minute: (s / 60L % 60L).to_int(),
    second: (s % 60L).to_int(),
    nano: (nanos % 1_000_000_000L).to_int(),
  }
}

///|
/// One moment less another, for the two shapes that can be subtracted.
///
/// `None` when they are not comparable: an instant and a wall clock differ by an
/// amount that depends on a zone nobody supplied, and a bare time and a bare date
/// are not the same kind of thing.
pub fn Moment::diff(self : Moment, other : Moment) -> Span? {
  match (self.epoch(), other.epoch()) {
    (Some(a), Some(b)) => Some(Span::of(second, a - b))
    _ =>
      match (self, other) {
        (Plain(date~, time~), Plain(date=d2, time=t2)) =>
          Some({
            nanos: (date.days() - d2.days()).to_int64() * day.nanos +
            time.nanos() -
            t2.nanos(),
          })
        (Day(date~), Day(date=d2)) => Some(date.diff(d2))
        (Clock(time~), Clock(time=t2)) =>
          Some({ nanos: time.nanos() - t2.nanos(), })
        _ => None
      }
  }
}

///|
/// The date out of a moment.
///
/// `None` for a bare time, which has no date to give.
pub fn Moment::date(self : Moment) -> Date? {
  match self {
    Zoned(date~, ..) | Plain(date~, ..) | Day(date~) => Some(date)
    Clock(_) => None
  }
}

///|
/// The time out of a moment.
///
/// Midnight for a bare date, which is the time it names.
pub fn Moment::time(self : Moment) -> Time {
  match self {
    Zoned(time~, ..) | Plain(time~, ..) | Clock(time~) => time
    Day(_) => midnight
  }
}

///|
/// The zone a moment carries, or `None` when it carries none.
pub fn Moment::zone(self : Moment) -> Zone? {
  match self {
    Zoned(zone~, ..) => Some(zone)
    _ => None
  }
}

///|
/// How far the moment's clock is from UTC.
pub fn Moment::utcoffset(self : Moment) -> Span? {
  match self.zone() {
    Some(zone) => Some(Span::of(second, zone.seconds().to_int64()))
    None => None
  }
}

///|
/// The same instant read in another zone.
///
/// `None` for the three shapes that are not instants: moving a wall clock to
/// another zone would be inventing the zone it was written in.
pub fn Moment::astimezone(self : Moment, zone : Zone) -> Moment? {
  match self.epoch() {
    Some(secs) => Some(Moment::of_epoch(secs, nano=self.time().nano, zone~))
    None => None
  }
}

///|
/// The same moment with some parts replaced.
pub fn Moment::replace(
  self : Moment,
  year? : Int32,
  month? : Int32,
  day? : Int32,
  hour? : Int32,
  minute? : Int32,
  second? : Int32,
  nano? : Int32,
  zone? : Zone,
) -> Moment raise Refused {
  let d = match self.date() {
    Some(d) => Some(d.replace(year?, month?, day?))
    None => None
  }
  let t = self.time().replace(hour?, minute?, second?, nano?)
  match (d, zone, self) {
    (Some(date), Some(z), _) => Zoned(date~, time=t, zone=z)
    (Some(date), None, Zoned(zone~, ..)) => Zoned(date~, time=t, zone~)
    (Some(date), None, Day(_)) => Day(date~)
    (Some(date), None, _) => Plain(date~, time=t)
    (None, _, _) => Clock(time=t)
  }
}

///|
/// The day of the week of the moment's date, Sunday being 0.
pub fn Moment::weekday(self : Moment) -> Int32? {
  self.date().map(d => d.weekday())
}

///|
/// The ISO week date of the moment's date.
pub fn Moment::isocalendar(self : Moment) -> (Int32, Int32, Int32)? {
  self.date().map(d => d.isocalendar())
}

///|
/// Days since 0001-01-01 of the moment's date.
pub fn Moment::ordinal(self : Moment) -> Int32? {
  self.date().map(d => d.ordinal())
}
