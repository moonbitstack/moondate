// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
let beginning : Int64 = -9223372036854775808L

///|
let horizon : Int32 = 3000

///|
fn settle(readings : Array[@zone.Reading]) -> Array[@zone.Reading] {
  let out : Array[@zone.Reading] = []
  for reading in readings {
    if out.length() >= 2 {
      let last = out[out.length() - 1]
      let before = out[out.length() - 2]
      if reading.epoch + last.offset.to_int64() <=
        last.epoch + before.offset.to_int64() {
        out[out.length() - 1] = {
          ..last,
          offset: reading.offset,
          abbrev: reading.abbrev,
          is_dst: reading.is_dst,
        }
        continue
      }
    }
    out.push(reading)
  }
  out
}

///|
priv struct Change {
  wall : Int64
  clock : Clock
  save : Int32
  letter : String
  is_dst : Bool
}

///|
priv struct Reading0 {
  std : Int32
  save : Int32
}

///|
fn brew(
  name : String,
  stretches : Array[Stretch],
  rules : Map[String, Array[Line]],
) -> @zone.Tz raise @zone.Refused {
  let readings : Array[@zone.Reading] = []
  let mut start = beginning
  let mut save = 0
  let mut letter = ""
  let mut daylight = false
  let mut before_state : Reading0 = { std: 0, save: 0, }
  for i = 0; i < stretches.length(); i = i + 1 {
    let stretch = stretches[i]
    let emit = fn(
      epoch : Int64,
      saving : Int32,
      letters : String,
      is_dst : Bool,
    ) {
      readings.push({
        epoch,
        offset: stretch.offset + saving,
        is_dst,
        abbrev: abbrev_of(
          stretch.format,
          letters,
          stretch.offset + saving,
          is_dst,
        ),
      })
    }
    before_state = { std: stretch.offset, save: 0, }
    let opens = if readings.length() == 0 { beginning } else { start }
    match stretch.saving {
      None_ => {
        save = 0
        letter = ""
        daylight = false
        emit(opens, save, letter, daylight)
        before_state = { std: stretch.offset, save, }
      }
      Fixed(amount) => {
        save = amount
        letter = ""
        daylight = amount != 0
        emit(opens, save, letter, daylight)
        before_state = { std: stretch.offset, save, }
      }
      Named(set) =>
        match rules.get(set) {
          Some(lines) => {
            let first = earliest(lines)
            let last = match edge_of(stretch, save) {
              Some(instant) => year_at(instant) + 1
              None => horizon
            }
            save = 0
            letter = ""
            daylight = false
            let mut before = false
            let mut ahead : String? = None
            let mut lead = before_state
            let mut walk = first
            while walk <= last {
              for change in changes_in(lines, walk) {
                let instant = placed_at(change, lead, stretch.offset)
                if instant <= start {
                  before = true
                  lead = { std: stretch.offset, save: change.save, }
                } else if !before && ahead is None && change.save == 0 {
                  ahead = Some(change.letter)
                }
              }
              walk = walk + 1
            }
            let mut year = first
            let mut opened = false
            let mut done = false
            while year <= last && !done {
              for change in changes_in(lines, year) {
                let instant = placed_at(change, before_state, stretch.offset)
                if instant <= start {
                  if !opened {
                    save = change.save
                    letter = change.letter
                    daylight = change.is_dst
                    before_state = { std: stretch.offset, save, }
                  }
                  continue
                }
                match edge_of(stretch, save) {
                  Some(end) =>
                    if instant >= end {
                      done = true
                      break
                    }
                  None => ()
                }
                if !opened {
                  if letter == "" {
                    match ahead {
                      Some(found) => letter = found
                      None => ()
                    }
                  }
                  emit(opens, save, letter, save != 0)
                  before_state = { std: stretch.offset, save, }
                  opened = true
                }
                save = change.save
                letter = change.letter
                daylight = change.is_dst
                emit(instant, save, letter, daylight)
                before_state = { std: stretch.offset, save, }
              }
              year = year + 1
            }
            if !opened {
              emit(opens, save, letter, save != 0)
              before_state = { std: stretch.offset, save, }
            }
          }
          None =>
            raise @zone.Malformed(
              kind="a zone line naming a rule set the release does not have",
              at=0,
            )
        }
    }
    match edge_of(stretch, save) {
      Some(instant) => start = instant
      None => ()
    }
  }
  @zone.Tz::of(name~, readings=settle(readings))
}

///|
fn changes_in(lines : Array[Line], year : Int32) -> Array[Change] {
  let out : Array[Change] = []
  for line in lines {
    if year < line.from || year > line.to {
      continue
    }
    let date = day_at(line.day, year, line.month)
    out.push({
      wall: date.days().to_int64() * 86400L + line.at.to_int64(),
      clock: line.clock,
      save: line.save,
      letter: line.letter,
      is_dst: line.is_dst,
    })
  }
  out.sort_by(earlier)
  out
}

///|
fn earlier(a : Change, b : Change) -> Int32 {
  if a.wall < b.wall {
    -1
  } else if a.wall > b.wall {
    1
  } else {
    0
  }
}

///|
fn instant_of(change : Change, offset : Int32, save : Int32) -> Int64 {
  let wall = change.wall
  match change.clock {
    Wall => wall - (offset + save).to_int64()
    Std => wall - offset.to_int64()
    Utc => wall
  }
}

///|
fn placed_at(change : Change, before : Reading0, own_std : Int32) -> Int64 {
  match change.clock {
    Wall => instant_of(change, before.std, before.save)
    Std => instant_of(change, own_std, 0)
    Utc => change.wall
  }
}

///|
fn earliest(lines : Array[Line]) -> Int32 {
  let mut out = 9999
  for line in lines {
    if line.from < out {
      out = line.from
    }
  }
  out
}
