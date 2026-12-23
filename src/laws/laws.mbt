// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Advancing a non-negative day count by a full week preserves the weekday.
pub fn law_weekday_period_seven(
  day : Int32,
) -> Bool where {
  proof_require: day >= 0 && day < 1000000,
  proof_ensure: res => res == true,
} {
  day % 7 == (day + 7) % 7
}

///|
/// Normalized weekday index stays in `[0, 6]`.
pub fn law_weekday_bounds(
  day : Int32,
) -> Bool where {
  proof_require: day >= 0 && day < 1000000,
  proof_ensure: res => res == true,
} {
  let w = day % 7
  w >= 0 && w < 7
}
