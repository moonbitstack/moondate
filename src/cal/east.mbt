// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn date_ge(d : @moondate.Date, y : Int32, m : Int32, day : Int32) -> Bool {
  if d.year != y {
    d.year > y
  } else if d.month != m {
    d.month > m
  } else {
    d.day >= day
  }
}

///|
/// Japanese regnal era and era-year for `date` using official transition days:
/// Meiji (1868-10-23), Taisho (1912-07-30), Showa (1926-12-25),
/// Heisei (1989-01-08), Reiwa (2019-05-01), and `ce`/`bce` prior to Meiji.
pub fn japanese_era(date : @moondate.Date) -> (String, Int32) {
  if date_ge(date, 2019, 5, 1) {
    ("reiwa", date.year - 2018)
  } else if date_ge(date, 1989, 1, 8) {
    ("heisei", date.year - 1988)
  } else if date_ge(date, 1926, 12, 25) {
    ("showa", date.year - 1925)
  } else if date_ge(date, 1912, 7, 30) {
    ("taisho", date.year - 1911)
  } else if date_ge(date, 1868, 10, 23) {
    ("meiji", date.year - 1867)
  } else if date.year >= 1 {
    ("ce", date.year)
  } else {
    ("bce", 1 - date.year)
  }
}

///|
fn east_from_iso(date : @moondate.Date, calendar : Calendar) -> CalDate {
  let (era, era_year) = match calendar {
    Iso8601 => ("iso", date.year)
    Gregory =>
      if date.year >= 1 {
        ("ce", date.year)
      } else {
        ("bce", 1 - date.year)
      }
    Japanese => japanese_era(date)
    Buddhist => ("be", date.year + 543)
    Roc =>
      if date.year >= 1912 {
        ("roc", date.year - 1911)
      } else {
        ("broc", 1912 - date.year)
      }
    _ => ("iso", date.year)
  }
  { calendar, era, era_year, month: date.month, day: date.day, }
}

///|
fn east_to_iso(cal_date : CalDate) -> @moondate.Date raise @moondate.Refused {
  let era = cal_date.era.to_lower()
  let iso_year = match cal_date.calendar {
    Iso8601 =>
      if era == "iso" || era == "" {
        cal_date.era_year
      } else {
        raise @moondate.Malformed("invalid iso8601 era: " + cal_date.era)
      }
    Gregory => {
      if cal_date.era_year < 1 {
        raise @moondate.Range(
          field="era_year",
          got=cal_date.era_year,
          low=1,
          high=9999,
        )
      }
      match era {
        "ce" | "ad" => cal_date.era_year
        "bce" | "bc" => 1 - cal_date.era_year
        _ => raise @moondate.Malformed("invalid gregory era: " + cal_date.era)
      }
    }
    Buddhist =>
      if era == "be" {
        cal_date.era_year - 543
      } else {
        raise @moondate.Malformed("invalid buddhist era: " + cal_date.era)
      }
    Roc => {
      if cal_date.era_year < 1 {
        raise @moondate.Range(
          field="era_year",
          got=cal_date.era_year,
          low=1,
          high=9999,
        )
      }
      match era {
        "roc" | "minguo" => cal_date.era_year + 1911
        "broc" | "before-roc" => 1912 - cal_date.era_year
        _ => raise @moondate.Malformed("invalid roc era: " + cal_date.era)
      }
    }
    Japanese => {
      if cal_date.era_year < 1 {
        raise @moondate.Range(
          field="era_year",
          got=cal_date.era_year,
          low=1,
          high=9999,
        )
      }
      let y = match era {
        "reiwa" => cal_date.era_year + 2018
        "heisei" => cal_date.era_year + 1988
        "showa" => cal_date.era_year + 1925
        "taisho" => cal_date.era_year + 1911
        "meiji" => cal_date.era_year + 1867
        "ce" => cal_date.era_year
        "bce" => 1 - cal_date.era_year
        _ => raise @moondate.Malformed("invalid japanese era: " + cal_date.era)
      }
      let candidate = @moondate.Date::new(y, cal_date.month, cal_date.day)
      let (actual_era, _) = japanese_era(candidate)
      if actual_era != era {
        raise @moondate.Malformed(
          "date does not fall within japanese era " + cal_date.era,
        )
      }
      return candidate
    }
    _ => raise @moondate.Malformed("unexpected calendar")
  }
  @moondate.Date::new(iso_year, cal_date.month, cal_date.day)
}
