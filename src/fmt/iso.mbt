// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub using @moondate {of_isoformat, parse}

///|
/// Format `moment` in ISO 8601 / Temporal form.
pub fn isoformat(
  moment : @moondate.Moment,
  sep~ : Char = 'T',
  fraction? : Int32,
  offset~ : Bool = true,
  zone_name~ : Bool = false,
  smallest_unit? : @moondate.TimeUnit,
  critical~ : Bool = false,
) -> String {
  moment.isoformat(
    sep~,
    fraction?,
    offset~,
    zone_name~,
    smallest_unit?,
    critical~,
  )
}

///|
/// Format `moment` as an ECMAScript UTC ISO string (`YYYY-MM-DDTHH:mm:ss.sssZ`).
pub fn to_iso_string(moment : @moondate.Moment) -> String {
  moment.to_iso_string()
}

///|
/// Format `moment` as an ECMAScript / HTTP UTC string (`Tue, 22 Sep 2026 05:30:05 GMT`).
pub fn to_utc_string(
  moment : @moondate.Moment,
) -> String raise @moondate.Refused {
  moment.to_utc_string()
}
