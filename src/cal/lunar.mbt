// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Chinese (UTC+8, Purple Mountain Observatory / ICU) and Korean Dangi (UTC+9)
// lunisolar calendars over 1899–2100.
//
// Each packed Int32 encodes one lunisolar year:
//   bits  0..5  : Chinese New Year day offset from Gregorian Jan 1 of that year
//   bits  6..9  : leap month number (0 = no leap month, 1..12 = leap after M)
//   bits 10..22 : month length mask (bit 10+i = 1 => 30 days, 0 => 29 days)

///|
let lunar_min_year : Int32 = 1899

///|
let lunar_max_year : Int32 = 2100

///|
let chinese_table : Array[Int32] = [
  2839592, 5982750, 1919025, 3839014, 5843292, 1649710, 2780194, 5593368, 1419307,
  2974752, 6113429, 1919016, 7116189, 2921520, 2698276, 5418329, 701484, 1420321,
  2991318, 3580969, 7752159, 3819570, 3445798, 6895003, 2709550, 710691, 5690647,
  1789995, 3843104, 8013974, 3819560, 3447197, 1354799, 2710564, 4905305, 2975788,
  1789986, 3876055, 1909801, 5918174, 2772017, 1354790, 2715034, 2798637, 1419299,
  7165208, 3051563, 2958368, 6966421, 2774056, 5551580, 1366063, 2798628, 5679450,
  3590188, 3575842, 7677143, 3483690, 2774558, 2776112, 1398822, 2807195, 2839597,
  1787939, 3839256, 3839019, 1648672, 3300564, 2780199, 5597661, 1419311, 2991140,
  6113626, 2967597, 2921505, 5844246, 2698281, 5418526, 701488, 1422373, 2991515,
  3580974, 3557411, 7640344, 3445803, 6895264, 2709554, 710695, 1496540, 1791023,
  3843108, 8014170, 3819565, 3446818, 2709718, 2710568, 5462558, 878641, 1791013,
  3876187, 1909806, 1723427, 5549335, 1354794, 2714655, 5597333, 1419303, 7165404,
  3051568, 2958373, 6966617, 2774060, 1356833, 2733334, 2806824, 5679710, 1525809,
  3576870, 7678363, 3745838, 3298339, 5552408, 1398826, 2806815, 5687445, 1787944,
  3839388, 3970095, 1648677, 3300697, 1223723, 1403936, 2840790, 2991145, 6114014,
  2967601, 2921510, 6892955, 2698285, 1223714, 1404247, 1487914, 2992159, 7162005,
  3557416, 7640541, 3445807, 2708516, 5420377, 1234988, 1496096, 3582166, 3875881,
  8014367, 3819569, 3446822, 2709915, 2710573, 1267746, 1791255, 1922090, 1909792,
  3820756, 1723431, 5549532, 1354799, 2714659, 5597529, 1419308, 2987041, 6105366,
  2958377, 6968862, 2774065, 1356837, 2799002, 2806829, 1484835, 3052823, 3576874,
  3483680, 7492821, 3299367, 6633948, 1398831, 2806820, 5687641, 1787948, 3839009,
  3746071, 1715240, 3300893, 1223728, 1403941, 2840986, 2992173, 1919011, 6067480,
  2954282, 2763807, 5401748, 1223719,
]

///|
let dangi_overrides : Array[(Int32, Int32)] = [
  (1914, 4877657),
  (1915, 2798636),
  (1916, 1419298),
  (1917, 2991254),
  (1918, 3056681),
  (1919, 7162335),
  (1920, 3557426),
  (1922, 6894939),
  (1923, 2447406),
  (1924, 709667),
  (1925, 5682455),
  (1927, 3580960),
  (1928, 7751830),
  (1931, 1350703),
  (1934, 2844716),
  (1936, 3843287),
  (1942, 2470957),
  (1943, 2992163),
  (1944, 7164185),
  (1949, 5549532),
  (1950, 1356847),
  (1952, 5613914),
  (1957, 6968862),
  (1958, 2775089),
  (1965, 3745824),
  (1966, 3299541),
  (1968, 5593565),
  (1970, 2974756),
  (1972, 1919021),
  (1973, 1872929),
  (1976, 4894238),
  (1978, 1420325),
  (1982, 7116056),
  (1987, 5682588),
  (1988, 1790000),
  (1989, 3580964),
  (1990, 7752026),
  (1995, 4905502),
  (1996, 2975793),
  (1997, 1789990),
  (2001, 5545239),
  (2005, 895015),
  (2012, 2716886),
  (2013, 2798632),
  (2017, 7677275),
  (2018, 3483694),
  (2019, 2774051),
  (2020, 5551384),
  (2023, 5679253),
  (2026, 3839023),
  (2027, 3745829),
  (2028, 3299674),
  (2029, 3304491),
  (2030, 1402913),
  (2031, 2839766),
  (2034, 1919025),
  (2036, 5844379),
  (2040, 1422378),
  (2041, 2991135),
  (2046, 2700324),
  (2048, 710700),
  (2050, 3581142),
  (2051, 3613737),
  (2052, 7752223),
  (2058, 1758487),
  (2059, 1791018),
  (2060, 3875872),
  (2061, 3819733),
  (2068, 2970657),
  (2069, 6104342),
  (2071, 6966814),
  (2080, 6968533),
  (2081, 3298343),
  (2082, 5552604),
  (2088, 7940375),
  (2089, 1648681),
  (2091, 3320880),
  (2092, 1402918),
  (2093, 2839962),
  (2094, 2991149),
  (2096, 3839256),
  (2097, 2921514),
  (2098, 1649695),
  (2099, 5397716),
]

///|
fn lunar_packed(year : Int32, is_dangi : Bool) -> Int32? {
  if year < lunar_min_year || year > lunar_max_year {
    return None
  }
  if is_dangi {
    for entry in dangi_overrides {
      if entry.0 == year {
        return Some(entry.1)
      }
    }
  }
  Some(chinese_table[year - lunar_min_year])
}

///|
fn lunar_new_year_days(year : Int32, is_dangi : Bool) -> Int32 {
  let jan1 = ({ year, month: 1, day: 1, } : @moondate.Date).days()
  match lunar_packed(year, is_dangi) {
    Some(p) => jan1 + (p & 63)
    None => {
      // Mean Metonic approximation outside 1899..2100.
      let cycle = ((year - 1900) % 19 + 19) % 19
      let approx = (cycle * 11 + 30) % 30 + 21
      jan1 + approx
    }
  }
}

///|
fn lunar_leap_month(year : Int32, is_dangi : Bool) -> Int32 {
  match lunar_packed(year, is_dangi) {
    Some(p) => (p >> 6) & 15
    None => 0
  }
}

///|
fn lunar_month_count(year : Int32, is_dangi : Bool) -> Int32 {
  if lunar_leap_month(year, is_dangi) > 0 {
    13
  } else {
    12
  }
}

///|
fn lunar_month_length(
  year : Int32,
  ordinal_month : Int32,
  is_dangi : Bool,
) -> Int32 {
  match lunar_packed(year, is_dangi) {
    Some(p) => if ((p >> (10 + ordinal_month - 1)) & 1) == 1 { 30 } else { 29 }
    None => if ordinal_month % 2 == 1 { 30 } else { 29 }
  }
}

///|
fn lunar_month_code(
  year : Int32,
  ordinal_month : Int32,
  is_dangi : Bool,
) -> String {
  let leap = lunar_leap_month(year, is_dangi)
  if leap > 0 {
    if ordinal_month == leap + 1 {
      return "M" + pad2(leap) + "L"
    }
    if ordinal_month > leap + 1 {
      return "M" + pad2(ordinal_month - 1)
    }
  }
  "M" + pad2(ordinal_month)
}

///|
fn lunar_ordinal_from_code(
  year : Int32,
  code : String,
  is_dangi : Bool,
) -> Int32 raise @moondate.Refused {
  let is_leap = code.has_suffix("L")
  let base = if is_leap { code[:code.length() - 1].to_owned() } else { code }
  let m = parse_plain_month_code(base)
  if m < 1 || m > 12 {
    raise @moondate.Range(field="month", got=m, low=1, high=12)
  }
  let leap = lunar_leap_month(year, is_dangi)
  if is_leap {
    if leap != m {
      raise @moondate.Malformed("year \{year} does not have leap month \{code}")
    }
    m + 1
  } else if leap > 0 && m > leap {
    m + 1
  } else {
    m
  }
}

///|
fn lunar_from_iso(date : @moondate.Date, is_dangi : Bool) -> CalDate {
  let d = date.days()
  let mut yr = date.year
  let mut ny = lunar_new_year_days(yr, is_dangi)
  if d < ny {
    yr = yr - 1
    ny = lunar_new_year_days(yr, is_dangi)
  }
  let mut rem = d - ny
  let count = lunar_month_count(yr, is_dangi)
  let mut m = 1
  while m < count {
    let mlen = lunar_month_length(yr, m, is_dangi)
    if rem < mlen {
      break
    }
    rem = rem - mlen
    m = m + 1
  }
  if is_dangi {
    {
      calendar: Dangi,
      era: "dangi",
      era_year: yr + 2333,
      month: m,
      day: rem + 1,
    }
  } else {
    { calendar: Chinese, era: "chinese", era_year: yr, month: m, day: rem + 1, }
  }
}

///|
fn lunar_to_iso(
  cal_date : CalDate,
  is_dangi : Bool,
) -> @moondate.Date raise @moondate.Refused {
  let era = cal_date.era.to_lower()
  let expected = if is_dangi { "dangi" } else { "chinese" }
  if era != expected && era != "" {
    raise @moondate.Malformed("invalid \{expected} era: " + cal_date.era)
  }
  let yr = if is_dangi { cal_date.era_year - 2333 } else { cal_date.era_year }
  let count = lunar_month_count(yr, is_dangi)
  if cal_date.month < 1 || cal_date.month > count {
    raise @moondate.Range(field="month", got=cal_date.month, low=1, high=count)
  }
  let mlen = lunar_month_length(yr, cal_date.month, is_dangi)
  if cal_date.day < 1 || cal_date.day > mlen {
    raise @moondate.Range(field="day", got=cal_date.day, low=1, high=mlen)
  }
  let mut total = lunar_new_year_days(yr, is_dangi)
  for m = 1; m < cal_date.month; m = m + 1 {
    total = total + lunar_month_length(yr, m, is_dangi)
  }
  @moondate.Date::of_days(total + cal_date.day - 1)
}
