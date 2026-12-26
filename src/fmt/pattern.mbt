// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub using @moondate {parse_pattern}

///|
/// Format `moment` using a Unicode UTS #35 LDML date `pattern`.
pub fn pattern(moment : @moondate.Moment, pattern : StringView) -> String {
  moment.pattern(pattern)
}
