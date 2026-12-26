// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "chinese and dangi full 1900-2100 roundtrip and leap month codes" {
  // Exact ICU-verified spot checks including leap months M06L, M04L, M05L
  let leap2025 = @cal.from_iso(@moondate.Date::new(2025, 7, 25), Chinese)
  assert_eq(leap2025.era_year, 2025)
  assert_eq(leap2025.month_code(), "M06L")
  assert_true(leap2025.is_leap_month())
  assert_eq(leap2025.day, 1)
  assert_eq(leap2025.to_iso(), @moondate.Date::new(2025, 7, 25))
  let from_code = @cal.CalDate::from_month_code(
    Chinese,
    "chinese",
    2025,
    "M06L",
    1,
  )
  assert_eq(from_code, leap2025)
  let leap1990 = @cal.from_iso(@moondate.Date::new(1990, 6, 23), Chinese)
  assert_eq(leap1990.month_code(), "M05L")
  assert_eq(leap1990.day, 1)
  assert_eq(leap1990.to_iso(), @moondate.Date::new(1990, 6, 23))
  // Full Gregorian <-> Chinese & Dangi round-trip sweep across 1900-2100
  // (1st and 15th of every Gregorian month = 4,824 dates x 2 calendars!)
  for y = 1900; y <= 2100; y = y + 1 {
    for m = 1; m <= 12; m = m + 1 {
      for d in [1, 15] {
        let iso = @moondate.Date::new(y, m, d)
        let cn = @cal.from_iso(iso, Chinese)
        assert_eq(cn.to_iso(), iso)
        let cn_code = @cal.CalDate::from_month_code(
          Chinese,
          cn.era,
          cn.era_year,
          cn.month_code(),
          cn.day,
        )
        assert_eq(cn_code, cn)
        let kr = @cal.from_iso(iso, Dangi)
        assert_eq(kr.to_iso(), iso)
      }
    }
  }
}

///|
test "islamic, hebrew, persian, indian, coptic, ethiopic icu vectors and roundtrip" {
  let d2024_02_10 = @moondate.Date::new(2024, 2, 10)
  let d2026_12_26 = @moondate.Date::new(2026, 12, 26)
  // IslamicCivil vs IslamicUmmAlQura (ICU verified)
  let ic1 = @cal.from_iso(d2024_02_10, IslamicCivil)
  assert_eq((ic1.era_year, ic1.month, ic1.day), (1445, 7, 30))
  assert_eq(ic1.to_iso(), d2024_02_10)
  let uq1 = @cal.from_iso(d2024_02_10, IslamicUmmAlQura)
  assert_eq((uq1.era_year, uq1.month, uq1.day), (1445, 7, 29))
  assert_eq(uq1.to_iso(), d2024_02_10)
  let uq2 = @cal.from_iso(d2026_12_26, IslamicUmmAlQura)
  assert_eq((uq2.era_year, uq2.month, uq2.day), (1448, 7, 17))
  assert_eq(uq2.to_iso(), d2026_12_26)
  // Hebrew leap year 5784 Adar I (M05L) 1
  let hb = @cal.from_iso(d2024_02_10, Hebrew)
  assert_eq(hb.era_year, 5784)
  assert_eq(hb.month_code(), "M05L")
  assert_eq(hb.day, 1)
  assert_eq(hb.to_iso(), d2024_02_10)
  // Persian (ICU verified)
  let fa = @cal.from_iso(d2024_02_10, Persian)
  assert_eq((fa.era_year, fa.month, fa.day), (1402, 11, 21))
  assert_eq(fa.to_iso(), d2024_02_10)
  let fa2 = @cal.from_iso(d2026_12_26, Persian)
  assert_eq((fa2.era_year, fa2.month, fa2.day), (1405, 10, 5))
  assert_eq(fa2.to_iso(), d2026_12_26)
  // Indian Saka (ICU verified)
  let ind = @cal.from_iso(@moondate.Date::new(2023, 3, 22), Indian)
  assert_eq((ind.era_year, ind.month, ind.day), (1945, 1, 1))
  assert_eq(ind.to_iso(), @moondate.Date::new(2023, 3, 22))
  // Coptic, Ethiopic, Ethioaa (ICU verified)
  let cop = @cal.from_iso(d2024_02_10, Coptic)
  assert_eq((cop.era_year, cop.month, cop.day), (1740, 6, 2))
  assert_eq(cop.to_iso(), d2024_02_10)
  let eth = @cal.from_iso(d2024_02_10, Ethiopic)
  assert_eq((eth.era_year, eth.month, eth.day), (2016, 6, 2))
  assert_eq(eth.to_iso(), d2024_02_10)
  let eaa = @cal.from_iso(d2024_02_10, Ethioaa)
  assert_eq((eaa.era_year, eaa.month, eaa.day), (7516, 6, 2))
  assert_eq(eaa.to_iso(), d2024_02_10)
}

///|
struct FiscalCalendar {
  offset_months : Int32
}

///|
impl @cal.CalendarSystem for FiscalCalendar with fn calendar_id(_self) {
  "fiscal-fy"
}

///|
impl @cal.CalendarSystem for FiscalCalendar with fn from_iso_date(self, date) {
  let fy = if date.month >= self.offset_months {
    date.year + 1
  } else {
    date.year
  }
  let fm = (date.month - self.offset_months + 12) % 12 + 1
  { calendar: Iso8601, era: "fy", era_year: fy, month: fm, day: date.day, }
}

///|
impl @cal.CalendarSystem for FiscalCalendar with fn to_iso_date(self, cd) {
  let m0 = (cd.month - 1 + self.offset_months - 1) % 12 + 1
  let y = if m0 >= self.offset_months { cd.era_year - 1 } else { cd.era_year }
  @moondate.Date::new(y, m0, cd.day)
}

///|
test "open CalendarSystem trait custom fiscal calendar" {
  let fy : &@cal.CalendarSystem = FiscalCalendar::{ offset_months: 4, }
  assert_eq(fy.calendar_id(), "fiscal-fy")
  let iso = @moondate.Date::new(2026, 4, 1)
  let fd = fy.from_iso_date(iso)
  assert_eq((fd.era, fd.era_year, fd.month, fd.day), ("fy", 2027, 1, 1))
  assert_eq(fy.to_iso_date(fd), iso)
}
