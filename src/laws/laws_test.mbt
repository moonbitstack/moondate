// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "calendar weekday laws" {
  assert_true(@laws.law_weekday_period_seven(0))
  assert_true(@laws.law_weekday_period_seven(365))
  assert_true(@laws.law_weekday_bounds(6))
  assert_true(@laws.law_weekday_bounds(42))
}

///|
test "hinnant civil days bijection" {
  assert_true(@laws.law_hinnant_civil_days_bijection(1970, 1, 1))
  assert_true(@laws.law_hinnant_civil_days_bijection(2024, 2, 29))
  assert_true(@laws.law_hinnant_civil_days_bijection(2000, 12, 31))
  assert_true(@laws.law_hinnant_civil_days_bijection(-44, 3, 15))
  assert_true(@laws.law_hinnant_civil_days_bijection(999999, 12, 31))
}

///|
test "local time trichotomy" {
  assert_true(@laws.law_local_time_trichotomy(1000L, -18000L, -14400L, 19000L))
  assert_true(@laws.law_local_time_trichotomy(1000L, -14400L, -18000L, 17000L))
}

///|
test "round increment idempotent monotonic" {
  assert_true(@laws.law_round_increment_idempotent_monotonic(-125L, -30L))
  assert_true(@laws.law_round_increment_idempotent_monotonic(-30L, 30L))
  assert_true(@laws.law_round_increment_idempotent_monotonic(30L, 150L))
}

///|
test "tai leap offset monotonic" {
  assert_true(@laws.law_tai_leap_offset_monotonic(1136073599L, 1483228800L))
  assert_true(@laws.law_tai_leap_offset_monotonic(1483228800L, 1483228800L))
}

///|
test "allen converse involution" {
  assert_true(@laws.law_allen_converse_involution(0L, 10L, 20L, 30L))
  assert_true(@laws.law_allen_converse_involution(0L, 10L, 5L, 15L))
  assert_true(@laws.law_allen_converse_involution(0L, 10L, 0L, 10L))
}
