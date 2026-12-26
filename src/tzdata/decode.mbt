// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn edge_of(stretch : Stretch, saving : Int32) -> Int64? raise @zone.Refused {
  match stretch.until {
    Some(fields) => Some(until_instant(fields, stretch.offset, saving))
    None => None
  }
}

///|
fn until_instant(
  fields : Array[String],
  offset : Int32,
  save : Int32,
) -> Int64 raise @zone.Refused {
  let year = year_of(fields[0], false)
  let month = if fields.length() > 1 { month_of(fields[1]) } else { 1 }
  let date = if fields.length() > 2 {
    day_at(day_of(fields[2]), year, month)
  } else {
    ({ year, month, day: 1, } : @moondate.Date)
  }
  let (at, clock) = if fields.length() > 3 {
    time_of(fields[3])
  } else {
    (0, Wall)
  }
  let wall = date.days().to_int64() * 86400L + at.to_int64()
  match clock {
    Wall => wall - (offset + save).to_int64()
    Std => wall - offset.to_int64()
    Utc => wall
  }
}

///|
fn day_at(day : Day, year : Int32, month : Int32) -> @moondate.Date {
  let last = @moondate.length(year, month)
  match day {
    Dom(n) =>
      { year, month, day: if n < 1 { 1 } else if n > last { last } else { n }, }
    Last(weekday) => {
      let end : @moondate.Date = { year, month, day: last, }
      let back = (end.weekday() - weekday + 7) % 7
      { year, month, day: last - back, }
    }
    From(weekday, n) => {
      let begin : @moondate.Date = {
        year,
        month,
        day: if n < 1 {
          1
        } else {
          n
        },
      }
      begin.plus_days((weekday - begin.weekday() + 7) % 7)
    }
    To(weekday, n) => {
      let edge = if n > last { last } else if n < 1 { 1 } else { n }
      let end : @moondate.Date = { year, month, day: edge, }
      end.plus_days(-((end.weekday() - weekday + 7) % 7))
    }
  }
}

///|
fn year_at(instant : Int64) -> Int32 {
  @moondate.Date::of_days((instant / 86400L).to_int()).year
}

///|
fn abbrev_of(
  format : String,
  letter : String,
  offset : Int32,
  is_dst : Bool,
) -> String {
  if format == "%z" {
    return numeric_abbrev(offset)
  }
  let mut slash = -1
  let mut percent = -1
  for k = 0; k < format.length(); k = k + 1 {
    let c = format[k].unsafe_to_char()
    if c == '/' && slash < 0 {
      slash = k
    }
    if c == '%' && percent < 0 {
      percent = k
    }
  }
  if slash >= 0 {
    let head = format[0:slash].to_owned()
    let tail = format[slash + 1:format.length()].to_owned()
    return if is_dst { tail } else { head }
  }
  if percent >= 0 {
    let out = StringBuilder()
    let mut k = 0
    while k < format.length() {
      let c = format[k].unsafe_to_char()
      if c == '%' && k + 1 < format.length() {
        let spec = format[k + 1].unsafe_to_char()
        if spec == 's' {
          if letter != "-" {
            out.write_string(letter)
          }
        } else if spec == 'z' {
          out.write_string(numeric_abbrev(offset))
        }
        k = k + 2
        continue
      }
      out.write_char(c)
      k = k + 1
    }
    return out.to_string()
  }
  format
}

///|
fn numeric_abbrev(offset : Int32) -> String {
  let sign = if offset < 0 { "-" } else { "+" }
  let a = if offset < 0 { -offset } else { offset }
  let hh = a / 3600
  let mm = a % 3600 / 60
  if mm == 0 {
    sign + (if hh < 10 { "0" } else { "" }) + hh.to_string()
  } else {
    sign +
    (if hh < 10 { "0" } else { "" }) +
    hh.to_string() +
    (if mm < 10 { "0" } else { "" }) +
    mm.to_string()
  }
}

///|
fn stretches_of(
  text : String,
  wanted : String,
) -> Array[Stretch] raise @zone.Refused {
  let out : Array[Stretch] = []
  let mut inside = false
  for line in lines_of(text) {
    let tokens = tokens_of(line)
    if tokens.length() == 0 {
      continue
    }
    match tokens[0] {
      "Z" => {
        inside = tokens.length() >= 3 && tokens[1] == wanted
        if inside {
          out.push(stretch_of(tokens, 2))
        }
      }
      "R" | "L" => inside = false
      "#" => ()
      _ => if inside { out.push(stretch_of(tokens, 0)) }
    }
  }
  out
}

///|
fn stretch_of(
  tokens : Array[String],
  from : Int32,
) -> Stretch raise @zone.Refused {
  if tokens.length() < from + 3 {
    raise @zone.Malformed(kind="a zone line", at=0)
  }
  let offset = offset_of(tokens[from])
  let saving = match tokens[from + 1] {
    "-" => None_
    text =>
      if is_saving_letter(text) {
        Fixed(offset_of(text))
      } else {
        Named(text)
      }
  }
  let until = if tokens.length() > from + 3 {
    Some(tokens[from + 3:].to_owned())
  } else {
    None
  }
  ({ offset, saving, format: tokens[from + 2], until, } : Stretch)
}

///|
fn rules_of(text : String, wanted : String) -> Array[Line] raise @zone.Refused {
  let out : Array[Line] = []
  for line in lines_of(text) {
    let tokens = tokens_of(line)
    if tokens.length() < 10 || tokens[0] != "R" || tokens[1] != wanted {
      continue
    }
    let from = year_of(tokens[2], false)
    let to = year_of(tokens[3], true)
    let kind = tokens[4]
    if kind != "-" && !applicable(kind, from) {
      continue
    }
    let (at, clock) = time_of(tokens[7])
    let letter = tokens[9]
    let mut save = offset_of(tokens[8])
    let mut daylight = save != 0
    let last = tokens[8][tokens[8].length() - 1].unsafe_to_char()
    if last == 'd' {
      daylight = true
      save = offset_of(tokens[8][0:tokens[8].length() - 1].to_owned())
    } else if last == 's' {
      daylight = false
      save = offset_of(tokens[8][0:tokens[8].length() - 1].to_owned())
    }
    out.push({
      from,
      to: if to == -9999 {
        from
      } else {
        to
      },
      month: month_of(tokens[5]),
      day: day_of(tokens[6]),
      at,
      clock,
      save,
      letter,
      is_dst: daylight,
    })
  }
  out
}

///|
fn applicable(kind : String, year : Int32) -> Bool {
  match kind {
    "odd" => year % 2 == 1
    "even" => year % 2 == 0
    "uspres" => @moondate.leap(year)
    "nonpres" | "nonuspres" => !@moondate.leap(year)
    _ => true
  }
}

///|
fn lines_of(text : String) -> Array[String] {
  let out : Array[String] = []
  for line in text.split("\n") {
    out.push(line.to_owned())
  }
  if out.length() > 0 && out[out.length() - 1] == "" {
    let _ = out.pop()
  }
  out
}

///|
fn tokens_of(line : String) -> Array[String] {
  let out : Array[String] = []
  let mut from = -1
  for k = 0; k <= line.length(); k = k + 1 {
    let space = k == line.length() ||
      line[k].unsafe_to_char() == ' ' ||
      line[k].unsafe_to_char() == '\t'
    if space {
      if from >= 0 {
        out.push(line[from:k].to_owned())
        from = -1
      }
    } else if from < 0 {
      from = k
    }
  }
  out
}
