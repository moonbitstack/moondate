// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Non-ISO calendar systems with deterministic era conversion against ISO 8601
/// proleptic Gregorian dates.
#derive(Eq, Debug)
pub(all) enum Calendar {
  Iso8601
  Gregory
  Japanese
  Buddhist
  Roc
}

///|
pub extend Calendar with Eq::{equal, not_equal}

///|
pub extend Calendar with Debug::{to_repr}

///|
/// Canonical BCP 47 / Unicode CLDR calendar identifier.
pub fn Calendar::id(self : Calendar) -> String {
  match self {
    Iso8601 => "iso8601"
    Gregory => "gregory"
    Japanese => "japanese"
    Buddhist => "buddhist"
    Roc => "roc"
  }
}

///|
pub impl Show for Calendar with fn output(self, logger) {
  logger.write_string(self.id())
}

///|
pub extend Calendar with Show::{to_string, output}

///|
/// Parse a CLDR/Temporal calendar identifier (case-insensitive).
pub fn Calendar::parse(name : StringView) -> Calendar raise @moondate.Refused {
  match name.to_owned().to_lower() {
    "iso8601" | "iso" => Iso8601
    "gregory" | "gregorian" => Gregory
    "japanese" => Japanese
    "buddhist" => Buddhist
    "roc" | "minguo" => Roc
    other => raise @moondate.Malformed("unknown calendar: " + other)
  }
}

///|
/// A date represented inside a specific `Calendar` with its era identifier and
/// era-local year.
#derive(Eq, Debug)
pub(all) struct CalDate {
  calendar : Calendar
  era : String
  era_year : Int32
  month : Int32
  day : Int32
}

///|
pub extend CalDate with Eq::{equal, not_equal}

///|
pub extend CalDate with Debug::{to_repr}

///|
pub impl Show for CalDate with fn output(self, logger) {
  logger.write_string(self.format())
}

///|
pub extend CalDate with Show::{to_string, output}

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
/// Convert an ISO 8601 proleptic Gregorian `date` into `calendar`.
pub fn from_iso(date : @moondate.Date, calendar : Calendar) -> CalDate {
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
  }
  { calendar, era, era_year, month: date.month, day: date.day, }
}

///|
/// Alias for `from_iso` for pipeline clarity.
pub fn convert(date : @moondate.Date, calendar : Calendar) -> CalDate {
  from_iso(date, calendar)
}

///|
/// Convert a `CalDate` back to its ISO 8601 proleptic Gregorian `@moondate.Date`,
/// rejecting unknown eras, non-positive era years, or dates outside the named
/// Japanese regnal era boundary.
pub fn CalDate::to_iso(
  self : CalDate,
) -> @moondate.Date raise @moondate.Refused {
  let era = self.era.to_lower()
  let iso_year = match self.calendar {
    Iso8601 =>
      if era == "iso" || era == "" {
        self.era_year
      } else {
        raise @moondate.Malformed("invalid iso8601 era: " + self.era)
      }
    Gregory => {
      if self.era_year < 1 {
        raise @moondate.Range(
          field="era_year",
          got=self.era_year,
          low=1,
          high=9999,
        )
      }
      match era {
        "ce" | "ad" => self.era_year
        "bce" | "bc" => 1 - self.era_year
        _ => raise @moondate.Malformed("invalid gregory era: " + self.era)
      }
    }
    Buddhist =>
      if era == "be" {
        self.era_year - 543
      } else {
        raise @moondate.Malformed("invalid buddhist era: " + self.era)
      }
    Roc => {
      if self.era_year < 1 {
        raise @moondate.Range(
          field="era_year",
          got=self.era_year,
          low=1,
          high=9999,
        )
      }
      match era {
        "roc" | "minguo" => self.era_year + 1911
        "broc" | "before-roc" => 1912 - self.era_year
        _ => raise @moondate.Malformed("invalid roc era: " + self.era)
      }
    }
    Japanese => {
      if self.era_year < 1 {
        raise @moondate.Range(
          field="era_year",
          got=self.era_year,
          low=1,
          high=9999,
        )
      }
      let y = match era {
        "reiwa" => self.era_year + 2018
        "heisei" => self.era_year + 1988
        "showa" => self.era_year + 1925
        "taisho" => self.era_year + 1911
        "meiji" => self.era_year + 1867
        "ce" => self.era_year
        "bce" => 1 - self.era_year
        _ => raise @moondate.Malformed("invalid japanese era: " + self.era)
      }
      let candidate = @moondate.Date::new(y, self.month, self.day)
      let (actual_era, _) = japanese_era(candidate)
      if actual_era != era {
        raise @moondate.Malformed(
          "date does not fall within japanese era " + self.era,
        )
      }
      return candidate
    }
  }
  @moondate.Date::new(iso_year, self.month, self.day)
}

///|
/// Convert a `CalDate` back to its ISO 8601 date.
pub fn to_iso(cal_date : CalDate) -> @moondate.Date raise @moondate.Refused {
  cal_date.to_iso()
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0" + n.to_string()
  } else {
    n.to_string()
  }
}

///|
/// Format `self` in RFC 9557 / Temporal calendar annotation form
/// (`<era>-<era_year>-<MM>-<DD>[u-ca=<id>]`).
pub fn CalDate::format(self : CalDate) -> String {
  "\{self.era}-\{self.era_year}-\{pad2(self.month)}-\{pad2(self.day)}[u-ca=\{self.calendar.id()}]"
}
