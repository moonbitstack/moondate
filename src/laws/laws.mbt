// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// Z3-verified formal specifications for core calendar, timezone, rounding,
// physical timescale, and interval-algebra invariants.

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

///|
/// Howard Hinnant's O(1) `days_from_civil` and `civil_from_days` formulas form
/// an exact bijection for every valid Gregorian calendar date in
/// `[-999999, 999999]`.
pub fn law_hinnant_civil_days_bijection(
  year : Int32,
  month : Int32,
  day : Int32,
) -> Bool where {
  proof_require: year >= -999999 &&
  year <= 999999 &&
  month >= 1 &&
  month <= 12 &&
  day >= 1 &&
  day <= 31,
  proof_ensure: res => res == true,
} {
  let is_leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
  let max_d = if month == 2 {
    if is_leap {
      29
    } else {
      28
    }
  } else if month == 4 || month == 6 || month == 9 || month == 11 {
    30
  } else {
    31
  }
  if day > max_d {
    true
  } else {
    let y0 = if month <= 2 { year - 1 } else { year }
    let era0 = if y0 >= 0 { y0 / 400 } else { (y0 - 399) / 400 }
    let yoe0 = y0 - era0 * 400
    let mp0 = if month > 2 { month - 3 } else { month + 9 }
    let doy0 = (153 * mp0 + 2) / 5 + day - 1
    let doe0 = yoe0 * 365 + yoe0 / 4 - yoe0 / 100 + doy0
    let ok1 = law_hinnant_month_bijection(mp0, day)
    let ok2 = law_hinnant_yoe_bijection(yoe0, doy0)
    let ok3 = law_hinnant_era_bijection(era0, doe0)
    let m1 = if mp0 < 10 { mp0 + 3 } else { mp0 - 9 }
    let y1 = yoe0 + era0 * 400
    let out_y = if m1 <= 2 { y1 + 1 } else { y1 }
    ok1 && ok2 && ok3 && out_y == year && m1 == month
  }
}

///|
/// Across any DST transition `(prev_off -> next_off)` at UTC `trans`, every
/// wall-clock reading `local_sec` lands in exactly one of `{Exact, Ambiguous,
/// Skipped}`, ambiguity occurs only on negative (fall-back) shifts, and gaps
/// occur only on positive (spring-forward) shifts.
pub fn law_local_time_trichotomy(
  local_sec : Int64,
  prev_off : Int64,
  next_off : Int64,
  trans : Int64,
) -> Bool where {
  proof_require: local_sec >= -100000000000L &&
  local_sec <= 100000000000L &&
  prev_off >= -86400L &&
  prev_off <= 86400L &&
  next_off >= -86400L &&
  next_off <= 86400L &&
  trans >= -100000000000L &&
  trans <= 100000000000L,
  proof_ensure: res => res == true,
} {
  let pre_valid = local_sec - prev_off < trans
  let post_valid = local_sec - next_off >= trans
  let is_exact = (pre_valid && !post_valid) || (!pre_valid && post_valid)
  let is_ambiguous = pre_valid && post_valid
  let is_skipped = !pre_valid && !post_valid
  let count = (if is_exact { 1 } else { 0 }) +
    (if is_ambiguous { 1 } else { 0 }) +
    (if is_skipped { 1 } else { 0 })
  let amb_dir = !is_ambiguous || next_off < prev_off
  let skip_dir = !is_skipped || next_off > prev_off
  count == 1 && amb_dir && skip_dir
}

///|
/// Floor, Ceil, HalfExpand, and HalfEven rounding onto a 60-unit grid are
/// idempotent (`round(round(x)) == round(x)`), produce exact grid multiples,
/// and preserve ordering (`x <= y => round(x) <= round(y)`).
pub fn law_round_increment_idempotent_monotonic(
  x : Int64,
  y : Int64,
) -> Bool where {
  proof_require: x >= -1000000000L &&
  x <= 1000000000L &&
  y >= -1000000000L &&
  y <= 1000000000L &&
  x <= y,
  proof_ensure: res => res == true,
} {
  let inc = 60L
  // Floor
  let fl_x = {
    let q = x / inc
    let r = x % inc
    (if r < 0L { q - 1L } else { q }) * inc
  }
  let fl_y = {
    let q = y / inc
    let r = y % inc
    (if r < 0L { q - 1L } else { q }) * inc
  }
  let fl_fx = {
    let q = fl_x / inc
    let r = fl_x % inc
    (if r < 0L { q - 1L } else { q }) * inc
  }
  // Ceil
  let cl_x = {
    let q = x / inc
    let r = x % inc
    (if r > 0L { q + 1L } else { q }) * inc
  }
  let cl_y = {
    let q = y / inc
    let r = y % inc
    (if r > 0L { q + 1L } else { q }) * inc
  }
  let cl_cx = {
    let q = cl_x / inc
    let r = cl_x % inc
    (if r > 0L { q + 1L } else { q }) * inc
  }
  // HalfCeil (symmetric half-up toward +inf)
  let hc_x = {
    let q = x / inc
    let r = x % inc
    let f = if r < 0L { q - 1L } else { q }
    let rem = x - f * inc
    (if rem * 2L >= inc { f + 1L } else { f }) * inc
  }
  let hc_y = {
    let q = y / inc
    let r = y % inc
    let f = if r < 0L { q - 1L } else { q }
    let rem = y - f * inc
    (if rem * 2L >= inc { f + 1L } else { f }) * inc
  }
  let hc_hx = {
    let q = hc_x / inc
    let r = hc_x % inc
    let f = if r < 0L { q - 1L } else { q }
    let rem = hc_x - f * inc
    (if rem * 2L >= inc { f + 1L } else { f }) * inc
  }
  // HalfEven
  let he_x = {
    let q = x / inc
    let r = x % inc
    let f = if r < 0L { q - 1L } else { q }
    let rem = x - f * inc
    let up = rem * 2L > inc || (rem * 2L == inc && f % 2L != 0L)
    (if up { f + 1L } else { f }) * inc
  }
  let he_y = {
    let q = y / inc
    let r = y % inc
    let f = if r < 0L { q - 1L } else { q }
    let rem = y - f * inc
    let up = rem * 2L > inc || (rem * 2L == inc && f % 2L != 0L)
    (if up { f + 1L } else { f }) * inc
  }
  let he_hx = {
    let q = he_x / inc
    let r = he_x % inc
    let f = if r < 0L { q - 1L } else { q }
    let rem = he_x - f * inc
    let up = rem * 2L > inc || (rem * 2L == inc && f % 2L != 0L)
    (if up { f + 1L } else { f }) * inc
  }
  fl_x <= fl_y &&
  fl_fx == fl_x &&
  fl_x % inc == 0L &&
  cl_x <= cl_y &&
  cl_cx == cl_x &&
  cl_x % inc == 0L &&
  hc_x <= hc_y &&
  hc_hx == hc_x &&
  hc_x % inc == 0L &&
  he_x <= he_y &&
  he_hx == he_x &&
  he_x % inc == 0L
}

///|
/// A non-decreasing IERS leap-second offset schedule guarantees that TAI-UTC
/// offsets are monotonic and that UTC-to-TAI conversion is strictly order-
/// preserving (`t1 < t2 => tai(t1) < tai(t2)`).
pub fn law_tai_leap_offset_monotonic(
  t1 : Int64,
  t2 : Int64,
) -> Bool where {
  proof_require: t1 >= 0L && t1 <= 4000000000L && t2 >= t1 && t2 <= 4000000000L,
  proof_ensure: res => res == true,
} {
  let off1 = if t1 >= 1483228800L {
    37L
  } else if t1 >= 1435708800L {
    36L
  } else if t1 >= 1341100800L {
    35L
  } else if t1 >= 1230768000L {
    34L
  } else if t1 >= 1136073600L {
    33L
  } else {
    32L
  }
  let off2 = if t2 >= 1483228800L {
    37L
  } else if t2 >= 1435708800L {
    36L
  } else if t2 >= 1341100800L {
    35L
  } else if t2 >= 1230768000L {
    34L
  } else if t2 >= 1136073600L {
    33L
  } else {
    32L
  }
  let tai1 = t1 + off1
  let tai2 = t2 + off2
  off1 <= off2 && (t1 == t2 || tai1 < tai2)
}

///|
/// Allen's 13 interval relations form a total classification whose converse is
/// an exact involution: `allen(a, b) == converse(allen(b, a))`.
pub fn law_allen_converse_involution(
  a0 : Int64,
  a1 : Int64,
  b0 : Int64,
  b1 : Int64,
) -> Bool where {
  proof_require: a0 < a1 &&
  b0 < b1 &&
  a0 >= -1000000000L &&
  a1 <= 1000000000L &&
  b0 >= -1000000000L &&
  b1 <= 1000000000L,
  proof_ensure: res => res == true,
} {
  let ab = if a1 < b0 {
    0
  } else if a1 == b0 {
    1
  } else if a0 > b1 {
    12
  } else if a0 == b1 {
    11
  } else if a0 == b0 && a1 == b1 {
    6
  } else if a0 == b0 {
    if a1 < b1 {
      5
    } else {
      7
    }
  } else if a1 == b1 {
    if a0 < b0 {
      3
    } else {
      9
    }
  } else if a0 < b0 {
    if a1 < b1 {
      2
    } else {
      4
    }
  } else if a1 < b1 {
    8
  } else {
    10
  }
  let ba = if b1 < a0 {
    0
  } else if b1 == a0 {
    1
  } else if b0 > a1 {
    12
  } else if b0 == a1 {
    11
  } else if b0 == a0 && b1 == a1 {
    6
  } else if b0 == a0 {
    if b1 < a1 {
      5
    } else {
      7
    }
  } else if b1 == a1 {
    if b0 < a0 {
      3
    } else {
      9
    }
  } else if b0 < a0 {
    if b1 < a1 {
      2
    } else {
      4
    }
  } else if b1 < a1 {
    8
  } else {
    10
  }
  ab >= 0 && ab <= 12 && ab == 12 - ba
}

///|
/// RFC 5545 §3.1 UTF-8 codepoint-safe folding keeps every emitted line within
/// 75 octets without splitting a multi-byte character (`w ∈ {1, 2, 3, 4}`).
pub fn law_ical_fold_utf8_octet_bound(
  cur : Int32,
  w : Int32,
) -> Bool where {
  proof_require: cur >= 0 && cur <= 75 && (w == 1 || w == 2 || w == 3 || w == 4),
  proof_ensure: res => res == true,
} {
  let limit = 75
  let wrapped = cur > 0 && cur + w > limit
  let next_col = if wrapped { 1 + w } else { cur + w }
  next_col >= w && next_col <= limit
}

///|
/// Clamping JSCalendar `percentComplete` always yields a value in `[0, 100]`
/// and is idempotent on every integer.
pub fn law_jscal_percent_progress_bounds(
  p : Int32,
) -> Bool where {
  proof_require: p >= -1000000 && p <= 1000000,
  proof_ensure: res => res == true,
} {
  let c1 = if p < 0 { 0 } else if p > 100 { 100 } else { p }
  let c2 = if c1 < 0 { 0 } else if c1 > 100 { 100 } else { c1 }
  c1 >= 0 && c1 <= 100 && c1 == c2 && ((p < 0 || p > 100) || c1 == p)
}
