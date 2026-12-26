// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Which way along the line of changes a zone is asked about.
#derive(Eq, Debug)
pub(all) enum Direction {
  Next
  Previous
}

///|
pub extend Direction with Debug::{to_repr}

///|
pub extend Direction with Eq::{not_equal, equal}

///|
fn wall_of(value : ZonedDateTime) -> (@moondate.Date, @moondate.Time) {
  parts_at(value.epoch, value.nano, value.tz)
}

///|
fn instant_at(
  value : ZonedDateTime,
  date : @moondate.Date,
  time : @moondate.Time,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
) -> Int64 raise Refused {
  place(date, time, value.tz, Some(value.offset()), offset~, fold~)
}

///|
fn instant_compatible(
  tz : Tz,
  date : @moondate.Date,
  time : @moondate.Time,
) -> Int64 {
  match tz.read(date, time) {
    Exact(instant~) => instant
    Ambiguous(earlier~, ..) => earlier
    Skipped(later~, ..) => later
  }
}

///|
fn place(
  date : @moondate.Date,
  time : @moondate.Time,
  tz : Tz,
  old_offset : Int32?,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
) -> Int64 raise Refused {
  let wall = date.days().to_int64() * 86400L + time.nanos() / 1_000_000_000L
  match (offset, old_offset) {
    (Use, Some(old)) => wall - old.to_int64()
    (Ignore, _) => tz.epoch(date, time, fold~)
    (Prefer | Reject, Some(old)) => {
      let candidate = wall - old.to_int64()
      if tz.offset(candidate) == old {
        candidate
      } else if offset == Reject {
        raise Missing(text="the offset is no longer in force at this reading")
      } else {
        tz.epoch(date, time, fold~)
      }
    }
    _ => tz.epoch(date, time, fold~)
  }
}

///|
/// The instant with the year changed, the rest of the reading kept.
pub fn ZonedDateTime::with_year(
  self : ZonedDateTime,
  year : Int32,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
) -> ZonedDateTime raise Refused {
  let d = self.date()
  let date = @moondate.Date::new(year, d.month, d.day) catch {
    e => raise BadDate(e)
  }
  let epoch = place(
    date,
    self.time(),
    self.tz,
    Some(self.offset()),
    offset~,
    fold~,
  )
  { epoch, nano: self.nano, tz: self.tz, }
}

///|
/// The instant with the month changed, the rest of the reading kept. A month that
/// leaves no such day — the thirty-first into February — is refused as
/// [`Refused::BadDate`].
pub fn ZonedDateTime::with_month(
  self : ZonedDateTime,
  month : Int32,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
) -> ZonedDateTime raise Refused {
  let d = self.date()
  let date = @moondate.Date::new(d.year, month, d.day) catch {
    e => raise BadDate(e)
  }
  let epoch = place(
    date,
    self.time(),
    self.tz,
    Some(self.offset()),
    offset~,
    fold~,
  )
  { epoch, nano: self.nano, tz: self.tz, }
}

///|
/// The instant with the day changed, the rest of the reading kept. A day the
/// month does not have is refused as [`Refused::BadDate`].
pub fn ZonedDateTime::with_day(
  self : ZonedDateTime,
  day : Int32,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
) -> ZonedDateTime raise Refused {
  let d = self.date()
  let date = @moondate.Date::new(d.year, d.month, day) catch {
    e => raise BadDate(e)
  }
  let epoch = place(
    date,
    self.time(),
    self.tz,
    Some(self.offset()),
    offset~,
    fold~,
  )
  { epoch, nano: self.nano, tz: self.tz, }
}

///|
/// The instant with the hour changed, the rest of the reading kept.
pub fn ZonedDateTime::with_hour(
  self : ZonedDateTime,
  hour : Int32,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
) -> ZonedDateTime raise Refused {
  let (d, t) = parts_at(self.epoch, self.nano, self.tz)
  let time = t.replace(hour~) catch { e => raise BadDate(e) }
  let epoch = place(d, time, self.tz, Some(self.offset()), offset~, fold~)
  { epoch, nano: self.nano, tz: self.tz, }
}

///|
/// The instant with the minute changed, the rest of the reading kept.
pub fn ZonedDateTime::with_minute(
  self : ZonedDateTime,
  minute : Int32,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
) -> ZonedDateTime raise Refused {
  let (d, t) = parts_at(self.epoch, self.nano, self.tz)
  let time = t.replace(minute~) catch { e => raise BadDate(e) }
  let epoch = place(d, time, self.tz, Some(self.offset()), offset~, fold~)
  { epoch, nano: self.nano, tz: self.tz, }
}

///|
/// The instant with the second changed, the rest of the reading kept.
pub fn ZonedDateTime::with_second(
  self : ZonedDateTime,
  second : Int32,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
) -> ZonedDateTime raise Refused {
  let (d, t) = parts_at(self.epoch, self.nano, self.tz)
  let time = t.replace(second~) catch { e => raise BadDate(e) }
  let epoch = place(d, time, self.tz, Some(self.offset()), offset~, fold~)
  { epoch, nano: self.nano, tz: self.tz, }
}

///|
/// The instant with the nanoseconds changed, the rest of the reading kept.
///
/// The offset is in seconds, so the seconds the instant names are not moved: only
/// the fraction is replaced, and the reading is read back from the zone.
pub fn ZonedDateTime::with_nanos(
  self : ZonedDateTime,
  nanos : Int32,
) -> ZonedDateTime {
  { epoch: self.epoch, nano: nanos, tz: self.tz, }
}

///|
/// The value with some of its fields replaced, the rest of the reading kept.
///
/// The fields are the ones a wall clock has: a field left out keeps the reading
/// it had. A day the month does not have is clamped to the last one it has,
/// unless `strict` is set, which refuses it instead — the calendar's own choice
/// for a field edit is to fit the value into the month rather than to lose it.
///
/// Whether the new reading names one instant, two or none is decided by
/// [`OffsetPolicy`]: the offset in force is kept when the zone still has it at
/// the new reading, and the zone's rules answer when it does not.
pub fn ZonedDateTime::with_fields(
  self : ZonedDateTime,
  year? : Int32,
  month? : Int32,
  day? : Int32,
  hour? : Int32,
  minute? : Int32,
  second? : Int32,
  nano? : Int32,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
  strict~ : Bool = false,
) -> ZonedDateTime raise Refused {
  let (was_date, was_time) = wall_of(self)
  let year = year.unwrap_or(was_date.year)
  let month = if strict {
    month.unwrap_or(was_date.month)
  } else {
    clamp_month(month.unwrap_or(was_date.month))
  }
  let day = day.unwrap_or(was_date.day)
  let date = @moondate.Date::new(
    year,
    month,
    if strict {
      day
    } else {
      clamp_day(year, month, day)
    },
  ) catch {
    e => raise BadDate(e)
  }
  let hour = hour.unwrap_or(was_time.hour)
  let minute = minute.unwrap_or(was_time.minute)
  let second = second.unwrap_or(was_time.second)
  let nano = nano.unwrap_or(was_time.nano)
  let (date, time) = if strict {
    let time = @moondate.Time::new(hour, minute, second~, nano~) catch {
      e => raise BadDate(e)
    }
    (date, time)
  } else {
    let time = @moondate.Time::new(
      clamp(hour, 0, 23),
      clamp(minute, 0, 59),
      second=clamp(second, 0, 59),
      nano=clamp(nano, 0, 999_999_999),
    ) catch {
      e => raise BadDate(e)
    }
    (date, time)
  }
  let epoch = instant_at(self, date, time, offset~, fold~)
  { epoch, nano: time.nano, tz: self.tz, }
}

///|
fn clamp_day(year : Int32, month : Int32, day : Int32) -> Int32 {
  let last = @moondate.length(year, month)
  if day > last {
    last
  } else if day < 1 {
    1
  } else {
    day
  }
}

///|
fn clamp(n : Int32, low : Int32, high : Int32) -> Int32 {
  if n < low {
    low
  } else if n > high {
    high
  } else {
    n
  }
}

///|
fn clamp_month(month : Int32) -> Int32 {
  if month < 1 {
    1
  } else if month > 12 {
    12
  } else {
    month
  }
}

///|
/// The value with its time of day replaced, the date kept.
///
/// A new reading can fall in an hour the clocks skip or repeat, and [`Fold`] is
/// what decides which instant it names.
pub fn ZonedDateTime::with_plain_time(
  self : ZonedDateTime,
  time : @moondate.Time,
  offset~ : OffsetPolicy = Prefer,
  fold~ : Fold = Compatible,
) -> ZonedDateTime raise Refused {
  let (date, _) = wall_of(self)
  let epoch = instant_at(self, date, time, offset~, fold~)
  { epoch, nano: time.nano, tz: self.tz, }
}

///|
/// The same instant in the same zone: two values are equal when they name one
/// instant and are filed under one name.
///
/// A fixed offset and a named zone that happens to have that offset at that
/// instant are not equal, because the values are not interchangeable: one can
/// answer for tomorrow and the other cannot.
pub fn ZonedDateTime::equals(
  self : ZonedDateTime,
  other : ZonedDateTime,
) -> Bool {
  self.epoch == other.epoch &&
  self.nano == other.nano &&
  self.zone_name() == other.zone_name()
}

///|
/// The instants ordered: negative when this one is earlier.
pub fn ZonedDateTime::compare(
  self : ZonedDateTime,
  other : ZonedDateTime,
) -> Int32 {
  if self.epoch != other.epoch {
    return if self.epoch < other.epoch { -1 } else { 1 }
  }
  if self.nano != other.nano {
    return if self.nano < other.nano { -1 } else { 1 }
  }
  0
}

///|
/// The first instant of the day the clocks read at this one: midnight, or the
/// moment the clocks jumped to midnight when they skipped it.
pub fn ZonedDateTime::start_of_day(self : ZonedDateTime) -> ZonedDateTime {
  let (date, _) = wall_of(self)
  {
    epoch: instant_compatible(self.tz, date, @moondate.midnight),
    nano: 0,
    tz: self.tz,
  }
}

///|
/// How many hours the day the clocks read at this instant holds.
///
/// Twenty-four, except on the two days a year the clocks change: the day they go
/// forward is short and the day they go back is long, by the size of the change.
pub fn ZonedDateTime::hours_in_day(self : ZonedDateTime) -> Int32 {
  let (date, _) = wall_of(self)
  let start = instant_compatible(self.tz, date, @moondate.midnight)
  let end = instant_compatible(self.tz, date.plus_days(1), @moondate.midnight)
  ((end - start) / 3600L).to_int()
}

///|
/// The next or the previous moment the zone's offset changed, as a value in the
/// same zone, or `None` when the zone has no such change left.
///
/// The search runs past the end of the file's table into the rule that carries
/// on after it, so a zone whose table stops in 2037 still answers for a century
/// after that.
pub fn ZonedDateTime::get_time_zone_transition(
  self : ZonedDateTime,
  direction~ : Direction,
) -> ZonedDateTime? {
  match self.tz.transition(self.epoch, direction~) {
    Some(epoch) => Some({ epoch, nano: 0, tz: self.tz, })
    None => None
  }
}
