// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Which side of a fold a wall clock lands on.
///
/// Most zones move their clocks twice a year, so one hour of the year happens
/// twice and another never happens at all. Asking a zone for an instant from a
/// wall clock therefore has three defensible answers and one that refuses.
///
/// `Compatible` is what Python's `fold=0` and Temporal's `disambiguation:
/// "compatible"` both do: the first of two repeated hours, the second of two
/// skipped ones. `Earlier` and `Later` pick by instant. Python's `fold=1` is
/// `Later` for a repeated clock and `Earlier` for a skipped one.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum Fold {
  Compatible
  Earlier
  Later
  Reject
}

///|
pub extend Fold with Debug::{to_repr}

///|
pub extend Fold with Eq::{not_equal, equal}

///|
pub extend Fold with Compare::{compare, lt, le, ge, gt}

///|
pub extend Fold with Hash::{hash, hash_combine}

///|
pub extend Fold with ToJson::{to_json}

///|
pub extend Fold with FromJson::{from_json}

///|
pub impl Show for Fold with fn output(self, logger) {
  match self {
    Compatible => logger.write_string("Compatible")
    Earlier => logger.write_string("Earlier")
    Later => logger.write_string("Later")
    Reject => logger.write_string("Reject")
  }
}

///|
pub extend Fold with Show::{to_string, output}

///|
/// How a field edit keeps the offset that was in force before the edit.
///
/// `Prefer` is the default: the instant the old offset named is kept when that
/// offset is still the one the zone has at the new reading, and when it is not,
/// [`Fold`] decides. `Ignore` goes straight to the zone's rules. `Use` keeps the
/// old offset whatever the zone says, so a change that fell in between moves the
/// reading — the instant does not move, but the date and time and the offset in
/// force do. `Reject` is the offset that refuses: a reading the old offset no
/// longer covers is an error, even when the zone would have answered it, which is
/// the one case the disambiguation is not the one to decide.
#derive(Eq, Compare, Hash, Debug, ToJson, FromJson)
pub(all) enum OffsetPolicy {
  Prefer
  Ignore
  Use
  Reject
}

///|
pub extend OffsetPolicy with Debug::{to_repr}

///|
pub extend OffsetPolicy with Eq::{not_equal, equal}

///|
pub extend OffsetPolicy with Compare::{compare, lt, le, ge, gt}

///|
pub extend OffsetPolicy with Hash::{hash, hash_combine}

///|
pub extend OffsetPolicy with ToJson::{to_json}

///|
pub extend OffsetPolicy with FromJson::{from_json}

///|
pub impl Show for OffsetPolicy with fn output(self, logger) {
  match self {
    Prefer => logger.write_string("Prefer")
    Ignore => logger.write_string("Ignore")
    Use => logger.write_string("Use")
    Reject => logger.write_string("Reject")
  }
}

///|
pub extend OffsetPolicy with Show::{to_string, output}

///|
/// Cross-cutting policy knobs for calendar arithmetic, time-zone disambiguation,
/// rounding, and recurrence step budgets, resolved via `@moonknob.Merge`
/// (`Preset < Config < Flat`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct DateConfig {
  fold : Fold
  offset_policy : OffsetPolicy
  overflow : Overflow
  rounding : Rounding
  rrule_max_steps : Int32
}

///|
pub extend DateConfig with Debug::{to_repr}

///|
pub extend DateConfig with Eq::{not_equal, equal}

///|
pub extend DateConfig with ToJson::{to_json}

///|
pub extend DateConfig with FromJson::{from_json}

///|
/// Library preset for `DateConfig`: `Compatible` DST disambiguation, `Prefer`
/// offset policy, `Constrain` month-end overflow, `HalfExpand` rounding, and a
/// 10,000-step recurrence search guard.
pub let date_config : DateConfig = {
  fold: Compatible,
  offset_policy: Prefer,
  overflow: Constrain,
  rounding: HalfExpand,
  rrule_max_steps: 10000,
}

///|
/// Resolve a base `DateConfig` against flat parameter overrides through
/// `@moonknob.Merge` (`Preset < Config < Flat`).
#callsite(autofill(loc))
pub fn DateConfig::resolve(
  config~ : DateConfig = date_config,
  fold? : Fold,
  offset_policy? : OffsetPolicy,
  overflow? : Overflow,
  rounding? : Rounding,
  rrule_max_steps? : Int32,
  wins~ : @moonknob.Wins = Extra,
  clash~ : @moonknob.OnClash[DateConfig] = Ignore,
  loc~ : SourceLoc,
) -> DateConfig {
  let m = @moonknob.Merge::new(wins)
  let merged : DateConfig = {
    fold: m.pick("fold", config.fold, fold),
    offset_policy: m.pick("offset_policy", config.offset_policy, offset_policy),
    overflow: m.pick("overflow", config.overflow, overflow),
    rounding: m.pick("rounding", config.rounding, rounding),
    rrule_max_steps: m.pick(
      "rrule_max_steps",
      config.rrule_max_steps,
      rrule_max_steps,
    ),
  }
  m.settle(clash, config, merged, "moondate: date_config and arguments", loc~)
}
