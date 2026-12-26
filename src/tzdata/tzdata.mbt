// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// `@zone.TzSource` implementation backed by the compiled-in IANA database.
#derive(Default, Eq, Debug)
pub(all) struct EmbeddedTzSource {}

///|
pub extend EmbeddedTzSource with Debug::{to_repr}

///|
pub extend EmbeddedTzSource with Eq::{not_equal, equal}

///|
pub extend EmbeddedTzSource with Default::{default}

///|
/// Singleton [`EmbeddedTzSource`] handle for passing to generic `&@zone.TzSource`
/// consumers.
pub let source : EmbeddedTzSource = EmbeddedTzSource::{ }

///|
pub impl @zone.TzSource for EmbeddedTzSource with fn load_zone(_self, name) {
  load(name)
}

///|
pub impl @zone.TzSource for EmbeddedTzSource with fn find_zone(_self, name) {
  find(name)
}

///|
pub impl @zone.TzSource for EmbeddedTzSource with fn list_zones(_self) {
  zones()
}

///|
pub extend EmbeddedTzSource with @zone.TzSource::{
  load_zone,
  find_zone,
  list_zones,
}

///|
/// Every name the database knows, the aliases included, in order.
pub fn zones() -> Array[String] {
  let out : Array[String] = []
  for line in lines_of(source_text()) {
    let tokens = tokens_of(line)
    if tokens.length() >= 2 {
      if tokens[0] == "Z" {
        out.push(tokens[1])
      } else if tokens[0] == "L" && tokens.length() >= 3 {
        out.push(tokens[2])
      }
    }
  }
  out.sort_by(by_name)
  out
}

///|
fn by_name(a : String, b : String) -> Int32 {
  let shared = if a.length() < b.length() { a.length() } else { b.length() }
  for k = 0; k < shared; k = k + 1 {
    let here = a[k].to_int()
    let there = b[k].to_int()
    if here != there {
      return if here < there { -1 } else { 1 }
    }
  }
  if a.length() < b.length() {
    -1
  } else if a.length() > b.length() {
    1
  } else {
    0
  }
}

///|
/// The aliases the database keeps, each with the zone it names: `(alias, zone)`.
///
/// A link is a name a country used to be filed under, or the name of a city that
/// shares a zone with another: `Asia/Calcutta` is `Asia/Kolkata`, and a caller
/// that stored the old name should go on getting the right answer.
pub fn links() -> Array[(String, String)] {
  let out : Array[(String, String)] = []
  for line in lines_of(source_text()) {
    let tokens = tokens_of(line)
    if tokens.length() >= 3 && tokens[0] == "L" {
      out.push((tokens[2], tokens[1]))
    }
  }
  out.sort_by(by_alias)
  out
}

///|
fn by_alias(a : (String, String), b : (String, String)) -> Int32 {
  by_name(a.0, b.0)
}

///|
fn char_at(s : String, i : Int32) -> Char {
  if i >= 0 && i < s.length() {
    s[i].unsafe_to_char()
  } else {
    ' '
  }
}

///|
/// Why a text could not be read as a moment in a named zone: the text itself, or
/// the zone it names.
pub suberror Refused {
  BadText(@moondate.Refused)
  BadZone(@zone.Refused)
}

///|
pub impl Show for Refused with fn output(self, logger) {
  match self {
    BadText(e) => logger.write_string(e.to_string())
    BadZone(e) => logger.write_string(e.to_string())
  }
}

///|
pub extend Refused with Show::{to_string, output}

///|
/// A moment read from text whose zone is named by a place.
///
/// [`@moondate.parse`] keeps a place name when the offset is written beside it and
/// refuses it when it is not: the place alone does not say which side of a
/// transition the clock was on. This is the entry point that knows — it reads the
/// place from the database and answers with `fold` for the hour that has none.
///
///     let moment = @tzdata.parse("2026-11-01T01:30:00[America/New_York]")
///     moment.strftime("%H:%M %Z")   // 01:30 EDT
///
/// A text that names an offset rather than a place is answered by
/// [`@moondate.parse`] alone, so this costs a database lookup and nothing else.
pub fn parse(
  text : StringView,
  fold~ : @zone.Fold = @zone.Compatible,
) -> @moondate.Moment raise Refused {
  let s = text.to_owned()
  let mut open = -1
  for i = 0; i < s.length(); i = i + 1 {
    if char_at(s, i) == '[' {
      open = i
      break
    }
  }
  if open < 0 {
    return @moondate.parse(text) catch { e => raise BadText(e) }
  }
  let mut close = open + 1
  while close < s.length() && char_at(s, close) != ']' {
    close = close + 1
  }
  if close >= s.length() {
    raise BadText(@moondate.Malformed("an annotation is written [key=value]"))
  }
  let written = s[open + 1:close].to_owned()
  let name = if written.length() > 0 && char_at(written, 0) == '!' {
    written[1:].to_owned()
  } else {
    written
  }
  let tz = match find(name) {
    Some(tz) => tz
    None => return @moondate.parse(text) catch { e => raise BadText(e) }
  }
  let body = s[:open].to_owned() + s[close + 1:].to_owned()
  let moment = @moondate.parse(body) catch { e => raise BadText(e) }
  tz.zoned(moment, fold~) catch {
    e => raise BadZone(e)
  }
}

///|
/// The zone filed under `name`, which may be an alias.
///
/// The zone is compiled from the release's source the first time it is asked for,
/// which is a table of a few hundred readings per zone; a program that needs a
/// dozen zones pays for a dozen.
pub fn load(name : StringView) -> @zone.Tz raise @zone.Refused {
  let wanted = name.to_owned()
  let text = source_text()
  let mut target = canonical(text, wanted)
  let mut stretches = stretches_of(text, target)
  if stretches.length() == 0 {
    match spelled_like(text, target) {
      Some(spelling) => {
        target = spelling
        stretches = stretches_of(text, spelling)
      }
      None => ()
    }
  }
  if stretches.length() == 0 {
    raise @zone.Unknown(name=wanted)
  }
  let rules : Map[String, Array[Line]] = Map([])
  for stretch in stretches {
    match stretch.saving {
      Named(set) =>
        if !rules.contains(set) {
          rules.set(set, rules_of(text, set))
        }
      _ => ()
    }
  }
  brew(target, stretches, rules)
}

///|
/// The zone filed under `name`, or `None` when the database has no such name.
pub fn find(name : StringView) -> @zone.Tz? {
  Some(load(name)) catch {
    @zone.Malformed(_)
    | @zone.Truncated(..)
    | @zone.Unsupported(_)
    | @zone.Unknown(_)
    | @zone.Missing(_)
    | @zone.Range(_)
    | @zone.BadDate(_) => None
  }
}

///|
fn spelled_like(text : String, wanted : String) -> String? {
  for line in lines_of(text) {
    let tokens = tokens_of(line)
    if tokens.length() < 3 {
      continue
    }
    if tokens[0] == "Z" {
      if same_letters(tokens[1], wanted) {
        return Some(tokens[1])
      }
    } else if tokens[0] == "L" {
      if same_letters(tokens[2], wanted) {
        return Some(canonical(text, tokens[2]))
      }
    }
  }
  None
}

///|
fn same_letters(a : String, b : String) -> Bool {
  if a.length() != b.length() {
    return false
  }
  for i in 0..<a.length() {
    if lower_letter(char_at(a, i)) != lower_letter(char_at(b, i)) {
      return false
    }
  }
  true
}

///|
fn lower_letter(c : Char) -> Char {
  if c >= 'A' && c <= 'Z' {
    (c.to_int() + 32).unsafe_to_char()
  } else {
    c
  }
}

///|
fn canonical(text : String, name : String) -> String {
  for line in lines_of(text) {
    let tokens = tokens_of(line)
    if tokens.length() >= 3 && tokens[0] == "L" && tokens[2] == name {
      return tokens[1]
    }
  }
  name
}
