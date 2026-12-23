// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "calendar weekday laws" {
  assert_true(@laws.law_weekday_period_seven(0))
  assert_true(@laws.law_weekday_period_seven(365))
  assert_true(@laws.law_weekday_bounds(6))
  assert_true(@laws.law_weekday_bounds(42))
}
