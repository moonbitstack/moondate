// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Open seam for plugging custom calendar systems (such as 4-4-5 retail fiscal
/// calendars or domain-specific calendars) into `moondate/cal`.
pub(open) trait CalendarSystem {
  fn calendar_id(Self) -> String
  fn from_iso_date(Self, @moondate.Date) -> CalDate
  fn to_iso_date(Self, CalDate) -> @moondate.Date raise @moondate.Refused
}

///|
/// Non-ISO calendar systems with deterministic era conversion against ISO 8601
/// proleptic Gregorian dates.
///
/// Covers ISO 8601, Gregorian, Japanese, Buddhist, ROC, Chinese, Dangi, Islamic
/// (Civil and Umm al-Qura), Hebrew, Persian, Indian, Coptic, and Ethiopic.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Calendar {
  Iso8601
  Gregory
  Japanese
  Buddhist
  Roc
  Chinese
  Dangi
  IslamicCivil
  IslamicUmmAlQura
  Hebrew
  Persian
  Indian
  Coptic
  Ethiopic
  Ethioaa
}

///|
pub extend Calendar with Eq::{equal, not_equal}

///|
pub extend Calendar with Compare::{compare, lt, le, ge, gt}

///|
pub extend Calendar with Hash::{hash, hash_combine}

///|
pub extend Calendar with Debug::{to_repr}

///|
pub extend Calendar with ToJson::{to_json}

///|
pub extend Calendar with FromJson::{from_json}

///|
/// Canonical BCP 47 / Unicode CLDR calendar identifier.
pub fn Calendar::id(self : Calendar) -> String {
  match self {
    Iso8601 => "iso8601"
    Gregory => "gregory"
    Japanese => "japanese"
    Buddhist => "buddhist"
    Roc => "roc"
    Chinese => "chinese"
    Dangi => "dangi"
    IslamicCivil => "islamic-civil"
    IslamicUmmAlQura => "islamic-umalqura"
    Hebrew => "hebrew"
    Persian => "persian"
    Indian => "indian"
    Coptic => "coptic"
    Ethiopic => "ethiopic"
    Ethioaa => "ethioaa"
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
    "chinese" => Chinese
    "dangi" | "korean" => Dangi
    "islamic-civil" | "islamicc" | "islamic" | "islamic-tbla" => IslamicCivil
    "islamic-umalqura" | "umalqura" => IslamicUmmAlQura
    "hebrew" => Hebrew
    "persian" | "jalali" => Persian
    "indian" | "saka" => Indian
    "coptic" => Coptic
    "ethiopic" => Ethiopic
    "ethioaa" | "ethiopic-amete-alem" => Ethioaa
    other => raise @moondate.Malformed("unknown calendar: " + other)
  }
}

///|
pub impl CalendarSystem for Calendar with fn calendar_id(self) {
  self.id()
}

///|
pub impl CalendarSystem for Calendar with fn from_iso_date(self, date) {
  from_iso(date, self)
}

///|
pub impl CalendarSystem for Calendar with fn to_iso_date(_self, cal_date) {
  cal_date.to_iso()
}

///|
pub extend Calendar with CalendarSystem::{
  calendar_id,
  from_iso_date,
  to_iso_date,
}

///|
/// A date represented inside a specific `Calendar` with its era identifier and
/// era-local year.
///
/// For lunisolar calendars (`Chinese`, `Dangi`, `Hebrew`), `month` is the
/// 1-based ordinal month within the year (`1..12` in common years, `1..13` in
/// leap years), matching TC39 Temporal; call [`CalDate::month_code`] to obtain
/// the leap-aware month code such as `"M05L"`.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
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
pub extend CalDate with Compare::{compare, lt, le, ge, gt}

///|
pub extend CalDate with Hash::{hash, hash_combine}

///|
pub extend CalDate with Debug::{to_repr}

///|
pub extend CalDate with ToJson::{to_json}

///|
pub extend CalDate with FromJson::{from_json}

///|
pub impl Show for CalDate with fn output(self, logger) {
  logger.write_string(self.format())
}

///|
pub extend CalDate with Show::{to_string, output}

///|
/// Convert an ISO 8601 proleptic Gregorian `date` into `calendar`.
pub fn from_iso(date : @moondate.Date, calendar : Calendar) -> CalDate {
  match calendar {
    Iso8601 | Gregory | Japanese | Buddhist | Roc =>
      east_from_iso(date, calendar)
    Chinese => lunar_from_iso(date, false)
    Dangi => lunar_from_iso(date, true)
    IslamicCivil => islamic_civil_from_iso(date)
    IslamicUmmAlQura => ummalqura_from_iso(date)
    Persian => persian_from_iso(date)
    Hebrew => hebrew_from_iso(date)
    Indian => indian_from_iso(date)
    Coptic => coptic_from_iso(date)
    Ethiopic => ethiopic_from_iso(date, false)
    Ethioaa => ethiopic_from_iso(date, true)
  }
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
///
/// Also validates per-calendar month and day bounds across all supported calendars.
pub fn CalDate::to_iso(
  self : CalDate,
) -> @moondate.Date raise @moondate.Refused {
  match self.calendar {
    Iso8601 | Gregory | Japanese | Buddhist | Roc => east_to_iso(self)
    Chinese => lunar_to_iso(self, false)
    Dangi => lunar_to_iso(self, true)
    IslamicCivil => islamic_civil_to_iso(self)
    IslamicUmmAlQura => ummalqura_to_iso(self)
    Persian => persian_to_iso(self)
    Hebrew => hebrew_to_iso(self)
    Indian => indian_to_iso(self)
    Coptic => coptic_to_iso(self)
    Ethiopic => ethiopic_to_iso(self, false)
    Ethioaa => ethiopic_to_iso(self, true)
  }
}

///|
/// Convert a `CalDate` back to its ISO 8601 date.
pub fn to_iso(cal_date : CalDate) -> @moondate.Date raise @moondate.Refused {
  cal_date.to_iso()
}

///|
/// Return the TC39 Temporal month code for `self` (e.g., `"M01"`..`"M12"`,
/// `"M13"` for Coptic/Ethiopic epagomenal days, or `"M05L"` for leap months in
/// `Chinese`, `Dangi`, and `Hebrew`).
pub fn CalDate::month_code(self : CalDate) -> String {
  match self.calendar {
    Chinese => lunar_month_code(self.era_year, self.month, false)
    Dangi => lunar_month_code(self.era_year - 2333, self.month, true)
    Hebrew => hebrew_month_code(self.era_year, self.month)
    _ => "M" + pad2(self.month)
  }
}

///|
/// Whether `self` falls in an intercalary leap month (such as Chinese `"M05L"`
/// or Hebrew Adar I `"M05L"`).
pub fn CalDate::is_leap_month(self : CalDate) -> Bool {
  self.month_code().has_suffix("L")
}

///|
/// Construct a `CalDate` from a Temporal `month_code` such as `"M05"` or `"M05L"`.
pub fn CalDate::from_month_code(
  calendar : Calendar,
  era : String,
  era_year : Int32,
  month_code : StringView,
  day : Int32,
) -> CalDate raise @moondate.Refused {
  let code = month_code.to_owned().to_upper()
  let month = match calendar {
    Chinese => lunar_ordinal_from_code(era_year, code, false)
    Dangi => lunar_ordinal_from_code(era_year - 2333, code, true)
    Hebrew => hebrew_ordinal_from_code(era_year, code)
    _ => parse_plain_month_code(code)
  }
  let candidate : CalDate = { calendar, era, era_year, month, day, }
  let _ = candidate.to_iso()
  candidate
}

///|
fn parse_plain_month_code(code : String) -> Int32 raise @moondate.Refused {
  if code.length() != 3 || code[0].unsafe_to_char() != 'M' {
    raise @moondate.Malformed("invalid month code: " + code)
  }
  let d1 = code[1].to_int() - 48
  let d2 = code[2].to_int() - 48
  if d1 < 0 || d1 > 9 || d2 < 0 || d2 > 9 {
    raise @moondate.Malformed("invalid month code: " + code)
  }
  d1 * 10 + d2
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

///|
/// Format `self` using its leap-aware month code (`<era>-<era_year>-<MxxL?>-<DD>[u-ca=<id>]`).
pub fn CalDate::format_month_code(self : CalDate) -> String {
  "\{self.era}-\{self.era_year}-\{self.month_code()}-\{pad2(self.day)}[u-ca=\{self.calendar.id()}]"
}
