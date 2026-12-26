// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Round `period` to `smallest_unit` (in multiples of `increment`) using any of
/// the nine `Rounding` modes, anchored at `start` when calendar units appear.
pub fn round(
  period : Period,
  smallest_unit~ : TimeUnit,
  increment~ : Int64 = 1L,
  rounding~ : Rounding = HalfExpand,
  start? : @moondate.Date,
) -> Period raise @moondate.Refused {
  period.round(smallest_unit~, increment~, rounding~, start?)
}
