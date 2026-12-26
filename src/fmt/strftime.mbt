// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub using @moondate {english_names, type LocaleNames}

///|
/// Format `moment` with `%` directives from the union of C23, POSIX, glibc,
/// Python, Rust `chrono`, and C++20, using optional locale `names`.
pub fn strftime(
  moment : @moondate.Moment,
  format : StringView,
  names~ : LocaleNames = english_names,
) -> String {
  moment.strftime(format, names~)
}
