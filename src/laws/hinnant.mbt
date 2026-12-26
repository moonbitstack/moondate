// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Modular Z3-verified lemmas composing Howard Hinnant's full civil/days
// bijection across `[-999999, 999999]`.

///|
/// Lemma 1: March-based `(mp, day) -> doy -> (mp1, d1)` is an exact bijection.
pub fn law_hinnant_month_bijection(
  mp0 : Int32,
  day : Int32,
) -> Bool where {
  proof_require: mp0 >= 0 && mp0 <= 11 && day >= 1 && day <= 31,
  proof_ensure: res => res == true,
} {
  let max_d = if mp0 == 11 {
    29
  } else if mp0 == 1 || mp0 == 3 || mp0 == 6 || mp0 == 8 {
    30
  } else {
    31
  }
  if day > max_d {
    true
  } else {
    let doy = (153 * mp0 + 2) / 5 + day - 1
    let mp1 = (5 * doy + 2) / 153
    let d1 = doy - (153 * mp1 + 2) / 5 + 1
    mp1 == mp0 && d1 == day && doy >= 0 && doy <= 365
  }
}

///|
/// Lemma 2: 400-year era `(yoe, doy) -> doe -> (yoe1, doy1)` is an exact
/// bijection across all 146,097 days of a Gregorian 400-year era.
pub fn law_hinnant_yoe_bijection(
  yoe0 : Int32,
  doy0 : Int32,
) -> Bool where {
  proof_require: yoe0 >= 0 && yoe0 <= 399 && doy0 >= 0 && doy0 <= 365,
  proof_ensure: res => res == true,
} {
  let leap_yoe = yoe0 % 4 == 3 && (yoe0 % 100 != 99 || yoe0 == 399)
  if doy0 == 365 && !leap_yoe {
    true
  } else {
    let doe = yoe0 * 365 + yoe0 / 4 - yoe0 / 100 + doy0
    let yoe1 = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
    let doy1 = doe - (365 * yoe1 + yoe1 / 4 - yoe1 / 100)
    yoe1 == yoe0 && doy1 == doy0 && doe >= 0 && doe <= 146096
  }
}

///|
/// Lemma 3: signed 400-year era `(era, doe) -> z1 -> (era1, doe1)` is exact.
pub fn law_hinnant_era_bijection(
  era0 : Int32,
  doe0 : Int32,
) -> Bool where {
  proof_require: era0 >= -2501 && era0 <= 2501 && doe0 >= 0 && doe0 <= 146096,
  proof_ensure: res => res == true,
} {
  let z1 = era0 * 146097 + doe0
  let era1 = if z1 >= 0 { z1 / 146097 } else { (z1 - 146096) / 146097 }
  let doe1 = z1 - era1 * 146097
  era1 == era0 && doe1 == doe0
}
