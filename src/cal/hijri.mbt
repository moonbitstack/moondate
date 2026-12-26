// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Islamic Civil (Tabular), Islamic Umm al-Qura (1318–1500 AH, ICU exact),
// and Persian Solar Hijri (33-year cycle, ICU exact) calendars.

///|
let islamic_epoch_rd : Int32 = 227015

///|
let persian_epoch_rd : Int32 = 226895

///|
fn floor_div32(n : Int32, d : Int32) -> Int32 {
  let q = n / d
  if n % d < 0 {
    q - 1
  } else {
    q
  }
}

///|
fn islamic_civil_leap(year : Int32) -> Bool {
  ((11 * year + 14) % 30 + 30) % 30 < 11
}

///|
fn islamic_civil_month_len(year : Int32, month : Int32) -> Int32 {
  if month % 2 == 1 || (month == 12 && islamic_civil_leap(year)) {
    30
  } else {
    29
  }
}

///|
fn islamic_civil_to_rd(year : Int32, month : Int32, day : Int32) -> Int32 {
  let y = year.to_int64()
  let days = (y - 1L) * 354L +
    (3L + 11L * y) / 30L +
    (29 * (month - 1) + month / 2).to_int64() +
    day.to_int64() -
    1L +
    islamic_epoch_rd.to_int64()
  days.to_int()
}

///|
fn islamic_civil_from_iso(date : @moondate.Date) -> CalDate {
  let rd = date.ordinal()
  let mut year = ((30L * (rd - islamic_epoch_rd).to_int64() + 10646L) / 10631L).to_int()
  while islamic_civil_to_rd(year + 1, 1, 1) <= rd {
    year = year + 1
  }
  while islamic_civil_to_rd(year, 1, 1) > rd {
    year = year - 1
  }
  let prior = rd - islamic_civil_to_rd(year, 1, 1)
  let mut month = 1
  let mut rem = prior
  while month < 12 {
    let mlen = islamic_civil_month_len(year, month)
    if rem < mlen {
      break
    }
    rem = rem - mlen
    month = month + 1
  }
  let (era, era_year) = if year >= 1 { ("ah", year) } else { ("bh", 1 - year) }
  { calendar: IslamicCivil, era, era_year, month, day: rem + 1, }
}

///|
fn islamic_civil_to_iso(
  cal_date : CalDate,
) -> @moondate.Date raise @moondate.Refused {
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
    "ah" => cal_date.era_year
    "bh" => 1 - cal_date.era_year
    _ => raise @moondate.Malformed("invalid islamic-civil era: " + cal_date.era)
  }
  if cal_date.month < 1 || cal_date.month > 12 {
    raise @moondate.Range(field="month", got=cal_date.month, low=1, high=12)
  }
  let mlen = islamic_civil_month_len(year, cal_date.month)
  if cal_date.day < 1 || cal_date.day > mlen {
    raise @moondate.Range(field="day", got=cal_date.day, low=1, high=mlen)
  }
  @moondate.Date::of_ordinal(
    islamic_civil_to_rd(year, cal_date.month, cal_date.day),
  )
}

///|
let uq_min_year : Int32 = 1318

///|
let uq_max_year : Int32 = 1500

///|
let uq_start_days : Int32 = -25448

///|
let uq_masks : Array[Int32] = [
  1389, 2906, 1874, 3877, 3722, 3350, 2646, 2741, 1716, 3497, 2962, 2853, 1611, 2715,
  858, 1753, 1492, 3493, 3402, 2709, 1334, 2421, 756, 1769, 1748, 1705, 1333, 605,
  1213, 2490, 948, 2921, 2858, 2645, 1197, 2653, 730, 1753, 3754, 3732, 3370, 3158,
  1198, 2669, 1386, 3413, 3402, 2707, 1323, 2651, 1338, 1717, 3753, 3410, 3369, 2645,
  1197, 1389, 2794, 1764, 3793, 3490, 2730, 2394, 730, 1465, 2994, 1892, 1737, 1365,
  683, 1243, 2746, 1460, 3497, 3410, 2725, 2349, 621, 2285, 730, 2773, 2725, 2635,
  1175, 2359, 694, 2421, 3433, 3410, 3221, 2347, 603, 1243, 2517, 1490, 3493, 3402,
  2709, 1357, 2733, 938, 3026, 3012, 2953, 2709, 1325, 1453, 2922, 1748, 3529, 3474,
  2726, 2390, 686, 1389, 874, 2901, 2730, 2381, 1181, 2397, 698, 1461, 1450, 3413,
  2714, 2350, 622, 1373, 2778, 1748, 1701, 2855, 2637, 1197, 1389, 2906, 1876, 3913,
  3730, 3366, 2646, 854, 1717, 2986, 2962, 2853, 1675, 2715, 1370, 2778, 1460, 3497,
  2898, 2714, 1334, 630, 1397, 2802, 1748, 1705, 1365, 685, 1213, 2490, 1396, 2921,
  2898, 2709, 1325, 2653, 1242, 2777, 1714, 3733, 3626, 3222, 2350, 2733, 1386, 3429,
  3402,
]

///|
fn uq_year_len(year : Int32) -> Int32 {
  let mask = uq_masks[year - uq_min_year]
  let mut total = 0
  for m = 0; m < 12; m = m + 1 {
    total = total + (if ((mask >> m) & 1) == 1 { 30 } else { 29 })
  }
  total
}

///|
fn uq_month_len(year : Int32, month : Int32) -> Int32 {
  let mask = uq_masks[year - uq_min_year]
  if ((mask >> (month - 1)) & 1) == 1 {
    30
  } else {
    29
  }
}

///|
fn ummalqura_from_iso(date : @moondate.Date) -> CalDate {
  let d = date.days()
  if d < uq_start_days {
    let c = islamic_civil_from_iso(date)
    return { ..c, calendar: IslamicUmmAlQura, }
  }
  let mut cursor = uq_start_days
  for y = uq_min_year; y <= uq_max_year; y = y + 1 {
    let ylen = uq_year_len(y)
    if d < cursor + ylen {
      let mut rem = d - cursor
      let mut m = 1
      while m < 12 {
        let mlen = uq_month_len(y, m)
        if rem < mlen {
          break
        }
        rem = rem - mlen
        m = m + 1
      }
      return {
        calendar: IslamicUmmAlQura,
        era: "ah",
        era_year: y,
        month: m,
        day: rem + 1,
      }
    }
    cursor = cursor + ylen
  }
  let c = islamic_civil_from_iso(date)
  { ..c, calendar: IslamicUmmAlQura, }
}

///|
fn ummalqura_to_iso(
  cal_date : CalDate,
) -> @moondate.Date raise @moondate.Refused {
  let era = cal_date.era.to_lower()
  if era != "ah" && era != "bh" {
    raise @moondate.Malformed("invalid islamic-umalqura era: " + cal_date.era)
  }
  if cal_date.era_year < 1 {
    raise @moondate.Range(
      field="era_year",
      got=cal_date.era_year,
      low=1,
      high=9999,
    )
  }
  let year = if era == "ah" { cal_date.era_year } else { 1 - cal_date.era_year }
  if year < uq_min_year || year > uq_max_year {
    return islamic_civil_to_iso({ ..cal_date, calendar: IslamicCivil, })
  }
  if cal_date.month < 1 || cal_date.month > 12 {
    raise @moondate.Range(field="month", got=cal_date.month, low=1, high=12)
  }
  let mlen = uq_month_len(year, cal_date.month)
  if cal_date.day < 1 || cal_date.day > mlen {
    raise @moondate.Range(field="day", got=cal_date.day, low=1, high=mlen)
  }
  let mut cursor = uq_start_days
  for y = uq_min_year; y < year; y = y + 1 {
    cursor = cursor + uq_year_len(y)
  }
  for m = 1; m < cal_date.month; m = m + 1 {
    cursor = cursor + uq_month_len(year, m)
  }
  @moondate.Date::of_days(cursor + cal_date.day - 1)
}

///|
fn persian_leap(year : Int32) -> Bool {
  match (year % 33 + 33) % 33 {
    1 | 5 | 9 | 13 | 17 | 22 | 26 | 30 => true
    _ => false
  }
}

///|
fn persian_leaps_before(year : Int32) -> Int32 {
  // Count of Persian leap years in [1, year - 1] (or negative before year 1).
  let n = year - 1
  let cycles = floor_div32(n, 33)
  let rem = n - cycles * 33
  let mut extra = 0
  for r in [1, 5, 9, 13, 17, 22, 26, 30] {
    if r <= rem {
      extra = extra + 1
    }
  }
  cycles * 8 + extra
}

///|
fn persian_month_len(year : Int32, month : Int32) -> Int32 {
  if month <= 6 {
    31
  } else if month <= 11 {
    30
  } else if persian_leap(year) {
    30
  } else {
    29
  }
}

///|
fn persian_to_rd(year : Int32, month : Int32, day : Int32) -> Int32 {
  let y_days = (year - 1) * 365 + persian_leaps_before(year)
  let m_days = if month <= 7 {
    (month - 1) * 31
  } else {
    186 + (month - 7) * 30
  }
  persian_epoch_rd + y_days + m_days + (day - 1)
}

///|
fn persian_from_iso(date : @moondate.Date) -> CalDate {
  let rd = date.ordinal()
  let mut year = floor_div32(rd - persian_epoch_rd, 365) + 1
  while persian_to_rd(year + 1, 1, 1) <= rd {
    year = year + 1
  }
  while persian_to_rd(year, 1, 1) > rd {
    year = year - 1
  }
  let doy = rd - persian_to_rd(year, 1, 1)
  let (month, day) = if doy < 186 {
    (doy / 31 + 1, doy % 31 + 1)
  } else {
    ((doy - 186) / 30 + 7, (doy - 186) % 30 + 1)
  }
  { calendar: Persian, era: "ap", era_year: year, month, day, }
}

///|
fn persian_to_iso(cal_date : CalDate) -> @moondate.Date raise @moondate.Refused {
  let era = cal_date.era.to_lower()
  if era != "ap" && era != "sh" && era != "" {
    raise @moondate.Malformed("invalid persian era: " + cal_date.era)
  }
  if cal_date.month < 1 || cal_date.month > 12 {
    raise @moondate.Range(field="month", got=cal_date.month, low=1, high=12)
  }
  let mlen = persian_month_len(cal_date.era_year, cal_date.month)
  if cal_date.day < 1 || cal_date.day > mlen {
    raise @moondate.Range(field="day", got=cal_date.day, low=1, high=mlen)
  }
  @moondate.Date::of_ordinal(
    persian_to_rd(cal_date.era_year, cal_date.month, cal_date.day),
  )
}
