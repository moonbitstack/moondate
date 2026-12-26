// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Parse `src` using `%` directives, optionally matching localized month,
/// weekday, and meridiem `names`.
pub fn strptime(
  src : StringView,
  format : StringView,
  names~ : LocaleNames = english_names,
) -> @moondate.Moment raise @moondate.Refused {
  @moondate.strptime(src, format, names~)
}
