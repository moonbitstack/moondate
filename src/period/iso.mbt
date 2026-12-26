// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Parse an ISO 8601 / TC39 Temporal duration string (`P1Y2M3DT4H5M6.007S`).
pub fn parse(text : StringView) -> Period raise @moondate.Refused {
  @moondate.Period::parse(text)
}

///|
/// Format a `Period` as an ISO 8601 duration string.
pub fn format(period : Period) -> String {
  period.to_string()
}
