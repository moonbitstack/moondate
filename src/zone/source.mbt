// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|

///|
/// Which side of a fold a wall clock lands on.
///
/// Most zones move their clocks twice a year, so one hour of the year happens
/// twice and another never happens at all. Asking a zone for an instant from a
/// wall clock therefore has three defensible answers and one that refuses.
///
/// `Compatible` is what Python's `fold=0` and Temporal's `disambiguation:
/// "compatible"` both do: the first of two repeated hours, the second of two
/// skipped ones. `Earlier` and `Later` pick by instant. Python's `fold=1` is
/// `Later` for a repeated clock and `Earlier` for a skipped one.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Fold {
  Compatible
  Earlier
  Later
  Reject
}

///|
pub extend Fold with Debug::{to_repr}

///|
pub extend Fold with Eq::{not_equal, equal}

///|
pub extend Fold with Compare::{compare, lt, le, ge, gt}

///|
pub extend Fold with Hash::{hash, hash_combine}

///|
pub extend Fold with ToJson::{to_json}

///|
pub extend Fold with FromJson::{from_json}

///|
/// Convert a `@moondate.Fold` policy from `DateConfig` into `@zone.Fold`.
pub fn Fold::from_config(fold : @moondate.Fold) -> Fold {
  match fold {
    Compatible => Compatible
    Earlier => Earlier
    Later => Later
    Reject => Reject
  }
}

///|
/// Convert this `@zone.Fold` into a `@moondate.Fold` config policy.
pub fn Fold::to_config(self : Fold) -> @moondate.Fold {
  match self {
    Compatible => Compatible
    Earlier => Earlier
    Later => Later
    Reject => Reject
  }
}

///|
/// How a field edit keeps the offset that was in force before the edit.
///
/// `Prefer` is the default: the instant the old offset named is kept when that
/// offset is still the one the zone has at the new reading, and when it is not,
/// [`Fold`] decides. `Ignore` goes straight to the zone's rules. `Use` keeps the
/// old offset whatever the zone says, so a change that fell in between moves the
/// reading — the instant does not move, but the date and time and the offset in
/// force do. `Reject` is the offset that refuses: a reading the old offset no
/// longer covers is an error, even when the zone would have answered it, which is
/// the one case the disambiguation is not the one to decide.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum OffsetPolicy {
  Prefer
  Ignore
  Use
  Reject
}

///|
pub extend OffsetPolicy with Debug::{to_repr}

///|
pub extend OffsetPolicy with Eq::{not_equal, equal}

///|
pub extend OffsetPolicy with Compare::{compare, lt, le, ge, gt}

///|
pub extend OffsetPolicy with Hash::{hash, hash_combine}

///|
pub extend OffsetPolicy with ToJson::{to_json}

///|
pub extend OffsetPolicy with FromJson::{from_json}

///|
/// Convert a `@moondate.OffsetPolicy` from `DateConfig` into `@zone.OffsetPolicy`.
pub fn OffsetPolicy::from_config(
  policy : @moondate.OffsetPolicy,
) -> OffsetPolicy {
  match policy {
    Prefer => Prefer
    Ignore => Ignore
    Use => Use
    Reject => Reject
  }
}

///|
/// Convert this `@zone.OffsetPolicy` into a `@moondate.OffsetPolicy`.
pub fn OffsetPolicy::to_config(self : OffsetPolicy) -> @moondate.OffsetPolicy {
  match self {
    Prefer => Prefer
    Ignore => Ignore
    Use => Use
    Reject => Reject
  }
}

///|
/// Why a zone, a rule or a wall clock was refused.
///
/// A zone database is a binary format with a version byte, a set of rules whose
/// text is a small language of its own, and a question — which instant does this
/// clock name — that has no answer for one hour a year in most of the world.
/// Each of those fails in its own way, and the message says which.
#derive(Eq, Debug)
pub(all) suberror Refused {
  /// The bytes are not a TZif file, or are one this reader does not know how to
  /// walk. `at` is the byte offset where reading stopped.
  Malformed(kind~ : String, at~ : Int32)
  /// Fewer bytes than the header promised.
  Truncated(want~ : Int32, got~ : Int32)
  /// A TZif version this reader does not implement, `'1'` to `'4'` being the ones
  /// it does.
  Unsupported(version~ : Char)
  /// A zone name no database has.
  Unknown(name~ : String)
  /// A wall clock that names no instant, refused by [`Fold::Reject`].
  Missing(text~ : String)
  /// A value or a length outside the range this library keeps: an instant too
  /// far from the epoch to be counted in nanoseconds, a difference longer than
  /// one, a field the calendar has no room for.
  Range(text~ : String)
  /// A field of a date and time that is out of range, the refusal the calendar
  /// and the clock give: the day the month does not have, the second that is not
  /// a clock reading. It is carried here rather than raised by the package that
  /// does not have a calendar of its own, so a `ZonedDateTime` built from fields
  /// refuses with one type for both what is out of range and what the zone would
  /// not place.
  BadDate(@moondate.Refused)
}

///|
pub impl Show for Refused with fn output(self, logger) {
  match self {
    Malformed(kind~, at~) =>
      logger.write_string("\{kind} is malformed at byte \{at}")
    Truncated(want~, got~) =>
      logger.write_string("wanted \{want} bytes, got \{got}")
    Unsupported(version~) =>
      logger.write_string(
        "TZif version \{version} is not one this reader reads",
      )
    Unknown(name~) => logger.write_string("no such zone: \{name}")
    Missing(text~) => logger.write_string("this clock never happens: \{text}")
    Range(text~) => logger.write_string(text)
    BadDate(e) => logger.write_string(e.to_string())
  }
}

///|
pub extend Refused with Debug::{to_repr}

///|
pub extend Refused with Show::{to_string, output}

///|
pub extend Refused with Eq::{not_equal, equal}

///|
/// Open seam for resolving named time zones from any backing store: embedded
/// IANA tables (`@tzdata`), host OS zoneinfo (`@zoneinfo`), in-memory test
/// fixtures (`MemoryTzSource`), or custom virtual filesystems.
pub(open) trait TzSource {
  fn load_zone(Self, StringView) -> Tz raise Refused
  fn find_zone(Self, StringView) -> Tz?
  fn list_zones(Self) -> Array[String]
}

///|
/// A pure in-memory time-zone registry implementing [`TzSource`].
///
/// Lookup is case-insensitive and supports aliases, making it suitable for
/// hot-reloaded IANA bundles, Wasm sandboxes without a filesystem, and
/// deterministic test doubles.
struct MemoryTzSource {
  zones : Map[String, Tz]
  canonical : Map[String, String]
  aliases : Map[String, String]
}

///|
/// Create an empty `MemoryTzSource`.
pub fn MemoryTzSource::new() -> MemoryTzSource {
  { zones: Map([]), canonical: Map([]), aliases: Map([]), }
}

///|
/// Create a `MemoryTzSource` pre-populated with `zones`.
pub fn MemoryTzSource::of(zones : Array[Tz]) -> MemoryTzSource {
  let src = MemoryTzSource::new()
  for tz in zones {
    src.register(tz)
  }
  src
}

///|
/// Register a compiled `Tz` under its `name` (or optional explicit `name`).
pub fn MemoryTzSource::register(
  self : MemoryTzSource,
  tz : Tz,
  name? : String,
) -> Unit {
  let key = match name {
    Some(n) => n
    None => tz.name()
  }
  let low = key.to_lower()
  self.zones.set(key, tz)
  self.canonical.set(low, key)
}

///|
/// Parse raw RFC 9636 TZif bytes and register the resulting `Tz` under `name`.
pub fn MemoryTzSource::register_tzif(
  self : MemoryTzSource,
  name : String,
  bytes : Bytes,
) -> Unit raise Refused {
  let tz = Tz::parse(bytes, name~)
  self.register(tz, name~)
}

///|
/// Register `alias_name` as pointing to canonical zone name `target`.
pub fn MemoryTzSource::register_alias(
  self : MemoryTzSource,
  alias_name : String,
  target : String,
) -> Unit {
  self.aliases.set(alias_name.to_lower(), target)
}

///|
pub impl TzSource for MemoryTzSource with fn load_zone(self, name) {
  let wanted = name.to_owned()
  match self.find_zone(wanted) {
    Some(tz) => tz
    None => raise Unknown(name=wanted)
  }
}

///|
pub impl TzSource for MemoryTzSource with fn find_zone(self, name) {
  let wanted = name.to_owned()
  match self.zones.get(wanted) {
    Some(tz) => return Some(tz)
    None => ()
  }
  let low = wanted.to_lower()
  match self.canonical.get(low) {
    Some(canon) => return self.zones.get(canon)
    None => ()
  }
  match self.aliases.get(low) {
    Some(target) =>
      match self.zones.get(target) {
        Some(tz) => Some(tz)
        None =>
          match self.canonical.get(target.to_lower()) {
            Some(canon) => self.zones.get(canon)
            None => None
          }
      }
    None => None
  }
}

///|
pub impl TzSource for MemoryTzSource with fn list_zones(self) {
  let out : Array[String] = []
  self.zones.each((k, _) => out.push(k))
  out.sort()
  out
}

///|
pub extend MemoryTzSource with TzSource::{load_zone, find_zone, list_zones}
