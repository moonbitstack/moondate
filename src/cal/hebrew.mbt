// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Hebrew (Molad + dechiyot), Indian National (Saka), Coptic, and Ethiopic
// calendars, all exact against ICU / Reingold & Dershowitz.

///|
let hebrew_epoch_rd : Int32 = -1373427

///|
fn hebrew_leap(year : Int32) -> Bool {
  ((7 * year + 1) % 19 + 19) % 19 < 7
}

///|
fn hebrew_months_in_year(year : Int32) -> Int32 {
  if hebrew_leap(year) {
    13
  } else {
    12
  }
}

///|
fn hebrew_elapsed_days(year : Int32) -> Int32 {
  let y = year.to_int64()
  let months = (235L * y - 234L) / 19L
  let parts = 12084L + 13753L * months
  let mut day = months * 29L + parts / 25920L
  if 3L * (day + 1L) % 7L < 3L {
    day = day + 1L
  }
  day.to_int()
}

///|
fn hebrew_new_year_delay(year : Int32) -> Int32 {
  let ny0 = hebrew_elapsed_days(year - 1)
  let ny1 = hebrew_elapsed_days(year)
  let ny2 = hebrew_elapsed_days(year + 1)
  if ny2 - ny1 == 356 {
    2
  } else if ny1 - ny0 == 382 {
    1
  } else {
    0
  }
}

///|
fn hebrew_new_year_rd(year : Int32) -> Int32 {
  hebrew_epoch_rd + hebrew_elapsed_days(year) + hebrew_new_year_delay(year)
}

///|
fn hebrew_year_days(year : Int32) -> Int32 {
  hebrew_new_year_rd(year + 1) - hebrew_new_year_rd(year)
}

///|
fn hebrew_month_len(year : Int32, ordinal_month : Int32) -> Int32 {
  let ylen = hebrew_year_days(year)
  let long_heshvan = ylen % 10 == 5
  let short_kislev = ylen % 10 == 3
  if hebrew_leap(year) {
    match ordinal_month {
      1 => 30 // Tishrei
      2 => if long_heshvan { 30 } else { 29 } // Heshvan
      3 => if short_kislev { 29 } else { 30 } // Kislev
      4 => 29 // Tevet
      5 => 30 // Shevat
      6 => 30 // Adar I (M05L)
      7 => 29 // Adar II (M06)
      8 => 30 // Nisan (M07)
      9 => 29 // Iyar
      10 => 30 // Sivan
      11 => 29 // Tammuz
      12 => 30 // Av
      13 => 29 // Elul
      _ => 0
    }
  } else {
    match ordinal_month {
      1 => 30 // Tishrei
      2 => if long_heshvan { 30 } else { 29 } // Heshvan
      3 => if short_kislev { 29 } else { 30 } // Kislev
      4 => 29 // Tevet
      5 => 30 // Shevat
      6 => 29 // Adar (M06)
      7 => 30 // Nisan (M07)
      8 => 29 // Iyar
      9 => 30 // Sivan
      10 => 29 // Tammuz
      11 => 30 // Av
      12 => 29 // Elul
      _ => 0
    }
  }
}

///|
fn hebrew_month_code(year : Int32, ordinal_month : Int32) -> String {
  if hebrew_leap(year) {
    if ordinal_month == 6 {
      return "M05L"
    }
    if ordinal_month > 6 {
      return "M" + pad2(ordinal_month - 1)
    }
  }
  "M" + pad2(ordinal_month)
}

///|
fn hebrew_ordinal_from_code(
  year : Int32,
  code : String,
) -> Int32 raise @moondate.Refused {
  if code == "M05L" {
    if !hebrew_leap(year) {
      raise @moondate.Malformed("Hebrew year \{year} is not a leap year")
    }
    return 6
  }
  let m = parse_plain_month_code(code)
  if m < 1 || m > 12 {
    raise @moondate.Range(field="month", got=m, low=1, high=12)
  }
  if hebrew_leap(year) && m >= 6 {
    m + 1
  } else {
    m
  }
}

///|
fn hebrew_from_iso(date : @moondate.Date) -> CalDate {
  let rd = date.ordinal()
  let mut year = ((rd - hebrew_epoch_rd).to_int64() * 98496L / 35975351L).to_int() +
    1
  while hebrew_new_year_rd(year + 1) <= rd {
    year = year + 1
  }
  while hebrew_new_year_rd(year) > rd {
    year = year - 1
  }
  let mut rem = rd - hebrew_new_year_rd(year)
  let count = hebrew_months_in_year(year)
  let mut m = 1
  while m < count {
    let mlen = hebrew_month_len(year, m)
    if rem < mlen {
      break
    }
    rem = rem - mlen
    m = m + 1
  }
  { calendar: Hebrew, era: "am", era_year: year, month: m, day: rem + 1, }
}

///|
fn hebrew_to_iso(cal_date : CalDate) -> @moondate.Date raise @moondate.Refused {
  let era = cal_date.era.to_lower()
  if era != "am" && era != "" {
    raise @moondate.Malformed("invalid hebrew era: " + cal_date.era)
  }
  if cal_date.era_year < 1 {
    raise @moondate.Range(
      field="era_year",
      got=cal_date.era_year,
      low=1,
      high=9999,
    )
  }
  let count = hebrew_months_in_year(cal_date.era_year)
  if cal_date.month < 1 || cal_date.month > count {
    raise @moondate.Range(field="month", got=cal_date.month, low=1, high=count)
  }
  let mlen = hebrew_month_len(cal_date.era_year, cal_date.month)
  if cal_date.day < 1 || cal_date.day > mlen {
    raise @moondate.Range(field="day", got=cal_date.day, low=1, high=mlen)
  }
  let mut rd = hebrew_new_year_rd(cal_date.era_year)
  for m = 1; m < cal_date.month; m = m + 1 {
    rd = rd + hebrew_month_len(cal_date.era_year, m)
  }
  @moondate.Date::of_ordinal(rd + cal_date.day - 1)
}

///|
fn indian_from_iso(date : @moondate.Date) -> CalDate {
  let mut g_year = date.year
  let mut start : @moondate.Date = {
    year: g_year,
    month: 3,
    day: if @moondate.leap(g_year) {
      21
    } else {
      22
    },
  }
  if date.days() < start.days() {
    g_year = g_year - 1
    start = {
      year: g_year,
      month: 3,
      day: if @moondate.leap(g_year) {
        21
      } else {
        22
      },
    }
  }
  let saka_year = g_year - 78
  let chaitra_len = if @moondate.leap(g_year) { 31 } else { 30 }
  let doy = date.days() - start.days()
  let (month, day) = if doy < chaitra_len {
    (1, doy + 1)
  } else {
    let after_c = doy - chaitra_len
    if after_c < 155 {
      (after_c / 31 + 2, after_c % 31 + 1)
    } else {
      let after_6 = after_c - 155
      (after_6 / 30 + 7, after_6 % 30 + 1)
    }
  }
  { calendar: Indian, era: "saka", era_year: saka_year, month, day, }
}

///|
fn indian_to_iso(cal_date : CalDate) -> @moondate.Date raise @moondate.Refused {
  let era = cal_date.era.to_lower()
  if era != "saka" && era != "shaka" && era != "" {
    raise @moondate.Malformed("invalid indian era: " + cal_date.era)
  }
  let g_year = cal_date.era_year + 78
  let is_leap = @moondate.leap(g_year)
  if cal_date.month < 1 || cal_date.month > 12 {
    raise @moondate.Range(field="month", got=cal_date.month, low=1, high=12)
  }
  let mlen = if cal_date.month == 1 {
    if is_leap {
      31
    } else {
      30
    }
  } else if cal_date.month <= 6 {
    31
  } else {
    30
  }
  if cal_date.day < 1 || cal_date.day > mlen {
    raise @moondate.Range(field="day", got=cal_date.day, low=1, high=mlen)
  }
  let start : @moondate.Date = {
    year: g_year,
    month: 3,
    day: if is_leap {
      21
    } else {
      22
    },
  }
  let chaitra_len = if is_leap { 31 } else { 30 }
  let offset = if cal_date.month == 1 {
    cal_date.day - 1
  } else if cal_date.month <= 6 {
    chaitra_len + (cal_date.month - 2) * 31 + (cal_date.day - 1)
  } else {
    chaitra_len + 155 + (cal_date.month - 7) * 30 + (cal_date.day - 1)
  }
  start.plus_days(offset)
}

///|
let coptic_epoch_rd : Int32 = 103605

///|
let ethiopic_epoch_rd : Int32 = 2796

///|
fn alexandrian_to_rd(
  epoch : Int32,
  year : Int32,
  month : Int32,
  day : Int32,
) -> Int32 {
  epoch + 365 * (year - 1) + floor_div32(year, 4) + 30 * (month - 1) + (day - 1)
}

///|
fn alexandrian_from_rd(epoch : Int32, rd : Int32) -> (Int32, Int32, Int32) {
  let diff = rd - epoch
  let year = floor_div32(4 * diff + 1463, 1461)
  let doy = rd - alexandrian_to_rd(epoch, year, 1, 1)
  (year, doy / 30 + 1, doy % 30 + 1)
}

///|
fn alexandrian_month_len(year : Int32, month : Int32) -> Int32 {
  if month <= 12 {
    30
  } else if (year % 4 + 4) % 4 == 3 {
    6
  } else {
    5
  }
}

///|
fn coptic_from_iso(date : @moondate.Date) -> CalDate {
  let (year, month, day) = alexandrian_from_rd(coptic_epoch_rd, date.ordinal())
  let (era, era_year) = if year >= 1 { ("am", year) } else { ("bam", 1 - year) }
  { calendar: Coptic, era, era_year, month, day, }
}

///|
fn coptic_to_iso(cal_date : CalDate) -> @moondate.Date raise @moondate.Refused {
  let era = cal_date.era.to_lower()
  if cal_date.era_year < 1 {
    raise @moondate.Range(
      field="era_year",
      got=cal_date.era_year,
      low=1,
      high=9999,
    )
  }
  let year = match era {
    "am" | "era1" => cal_date.era_year
    "bam" | "era0" => 1 - cal_date.era_year
    _ => raise @moondate.Malformed("invalid coptic era: " + cal_date.era)
  }
  if cal_date.month < 1 || cal_date.month > 13 {
    raise @moondate.Range(field="month", got=cal_date.month, low=1, high=13)
  }
  let mlen = alexandrian_month_len(year, cal_date.month)
  if cal_date.day < 1 || cal_date.day > mlen {
    raise @moondate.Range(field="day", got=cal_date.day, low=1, high=mlen)
  }
  @moondate.Date::of_ordinal(
    alexandrian_to_rd(coptic_epoch_rd, year, cal_date.month, cal_date.day),
  )
}

///|
fn ethiopic_from_iso(date : @moondate.Date, amete_alem : Bool) -> CalDate {
  let (year, month, day) = alexandrian_from_rd(
    ethiopic_epoch_rd,
    date.ordinal(),
  )
  if amete_alem {
    { calendar: Ethioaa, era: "aa", era_year: year + 5500, month, day, }
  } else if year >= 1 {
    { calendar: Ethiopic, era: "am", era_year: year, month, day, }
  } else {
    { calendar: Ethiopic, era: "aa", era_year: year + 5500, month, day, }
  }
}

///|
fn ethiopic_to_iso(
  cal_date : CalDate,
  amete_alem : Bool,
) -> @moondate.Date raise @moondate.Refused {
  let era = cal_date.era.to_lower()
  let year = if amete_alem {
    if era != "aa" && era != "mundi" && era != "era0" {
      raise @moondate.Malformed("invalid ethioaa era: " + cal_date.era)
    }
    cal_date.era_year - 5500
  } else {
    match era {
      "am" | "incarnation" | "era1" => cal_date.era_year
      "aa" | "mundi" | "era0" => cal_date.era_year - 5500
      _ => raise @moondate.Malformed("invalid ethiopic era: " + cal_date.era)
    }
  }
  if cal_date.month < 1 || cal_date.month > 13 {
    raise @moondate.Range(field="month", got=cal_date.month, low=1, high=13)
  }
  let mlen = alexandrian_month_len(year, cal_date.month)
  if cal_date.day < 1 || cal_date.day > mlen {
    raise @moondate.Range(field="day", got=cal_date.day, low=1, high=mlen)
  }
  @moondate.Date::of_ordinal(
    alexandrian_to_rd(ethiopic_epoch_rd, year, cal_date.month, cal_date.day),
  )
}
