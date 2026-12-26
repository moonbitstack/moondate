// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 5545 `RRuleSet`: sorted deduplicated union of `RRULE` + `RDATE` minus
// `EXRULE` + `EXDATE`.

///|
/// A composite recurrence schedule combining positive rules (`rrules`),
/// explicit extra dates (`rdates`), exclusion rules (`exrules`), and explicit
/// excluded dates (`exdates`).
#derive(Eq, Debug)
pub(all) struct RRuleSet {
  dtstart : @zone.ZonedDateTime
  rrules : Array[RRule]
  exrules : Array[RRule]
  rdates : Array[@zone.ZonedDateTime]
  exdates : Array[@zone.ZonedDateTime]
}

///|
pub extend RRuleSet with Debug::{to_repr}

///|
pub extend RRuleSet with Eq::{not_equal, equal}

///|
/// Create an empty `RRuleSet` anchored at `dtstart`.
pub fn RRuleSet::new(dtstart : @zone.ZonedDateTime) -> RRuleSet {
  { dtstart, rrules: [], exrules: [], rdates: [], exdates: [], }
}

///|
/// Return a copy with `rule` appended to `rrules`.
pub fn RRuleSet::with_rrule(self : RRuleSet, rule : RRule) -> RRuleSet {
  let xs = self.rrules.copy()
  xs.push(rule)
  { ..self, rrules: xs, }
}

///|
/// Return a copy with `rule` appended to `exrules`.
pub fn RRuleSet::with_exrule(self : RRuleSet, rule : RRule) -> RRuleSet {
  let xs = self.exrules.copy()
  xs.push(rule)
  { ..self, exrules: xs, }
}

///|
/// Return a copy with `dt` appended to `rdates`.
pub fn RRuleSet::with_rdate(
  self : RRuleSet,
  dt : @zone.ZonedDateTime,
) -> RRuleSet {
  let xs = self.rdates.copy()
  xs.push(dt)
  { ..self, rdates: xs, }
}

///|
/// Return a copy with `dt` appended to `exdates`.
pub fn RRuleSet::with_exdate(
  self : RRuleSet,
  dt : @zone.ZonedDateTime,
) -> RRuleSet {
  let xs = self.exdates.copy()
  xs.push(dt)
  { ..self, exdates: xs, }
}

///|
priv struct StreamHead {
  cur : Cursor
  mut head : @zone.ZonedDateTime?
}

///|
fn open_stream(
  rule : RRule,
  start : @zone.ZonedDateTime,
  fold : @zone.Fold,
  max_steps : Int32,
) -> StreamHead {
  let cur = make_cursor(rule, start, fold, max_steps)
  let head = cur.next_item()
  { cur, head, }
}

///|
priv struct SetCursor {
  pos_streams : Array[StreamHead]
  ex_streams : Array[StreamHead]
  rdates : Array[@zone.ZonedDateTime]
  mut rdate_idx : Int32
  exdates : Array[@zone.ZonedDateTime]
  mut exdate_idx : Int32
  mut last_emitted : @zone.ZonedDateTime?
}

///|
fn make_set_cursor(
  set : RRuleSet,
  fold : @zone.Fold,
  budget : Int32,
) -> SetCursor {
  let pos_streams : Array[StreamHead] = []
  for r in set.rrules {
    pos_streams.push(open_stream(r, set.dtstart, fold, budget))
  }
  let ex_streams : Array[StreamHead] = []
  for r in set.exrules {
    ex_streams.push(open_stream(r, set.dtstart, fold, budget))
  }
  let rdates = set.rdates.copy()
  rdates.sort()
  let exdates = set.exdates.copy()
  exdates.sort()
  {
    pos_streams,
    ex_streams,
    rdates,
    rdate_idx: 0,
    exdates,
    exdate_idx: 0,
    last_emitted: None,
  }
}

///|
fn SetCursor::any_exceeded(self : SetCursor) -> Bool {
  for s in self.pos_streams {
    if s.cur.exceeded {
      return true
    }
  }
  for s in self.ex_streams {
    if s.cur.exceeded {
      return true
    }
  }
  false
}

///|
fn SetCursor::is_excluded(self : SetCursor, cand : @zone.ZonedDateTime) -> Bool {
  while self.exdate_idx < self.exdates.length() &&
        self.exdates[self.exdate_idx] < cand {
    self.exdate_idx = self.exdate_idx + 1
  }
  if self.exdate_idx < self.exdates.length() &&
    self.exdates[self.exdate_idx] == cand {
    return true
  }
  for s in self.ex_streams {
    while s.head is Some(h) && h < cand {
      s.head = s.cur.next_item()
    }
    if s.head is Some(h) && h == cand {
      return true
    }
  }
  false
}

///|
fn SetCursor::next_item(self : SetCursor) -> @zone.ZonedDateTime? {
  while true {
    let mut best : @zone.ZonedDateTime? = None
    let mut best_kind = -1
    if self.rdate_idx < self.rdates.length() {
      best = Some(self.rdates[self.rdate_idx])
      best_kind = -2
    }
    for i = 0; i < self.pos_streams.length(); i = i + 1 {
      match self.pos_streams[i].head {
        Some(h) =>
          match best {
            None => {
              best = Some(h)
              best_kind = i
            }
            Some(b) =>
              if h < b {
                best = Some(h)
                best_kind = i
              }
          }
        None => ()
      }
    }
    let cand = match best {
      Some(c) => c
      None => return None
    }
    if best_kind == -2 {
      self.rdate_idx = self.rdate_idx + 1
    } else {
      self.pos_streams[best_kind].head = self.pos_streams[best_kind].cur.next_item()
    }
    match self.last_emitted {
      Some(prev) => if prev == cand { continue }
      None => ()
    }
    if self.is_excluded(cand) {
      continue
    }
    self.last_emitted = Some(cand)
    return Some(cand)
  }
  None
}

///|
/// Lazily iterate all occurrences of `self` in ascending instant order,
/// deduplicating identical instants and removing all `exdates` / `exrules`.
pub fn RRuleSet::iter(
  self : RRuleSet,
  fold? : @zone.Fold,
  config? : @moondate.DateConfig,
  max_steps? : Int32,
) -> Iter[@zone.ZonedDateTime] {
  let (f, budget) = resolve_opts(fold, config, max_steps)
  let cur = make_set_cursor(self, f, budget)
  Iter(fn() { cur.next_item() })
}

///|
/// Materialize all occurrences of `self`, raising `Refused::Exceeded` if any
/// member rule exhausts its step budget.
pub fn RRuleSet::all(
  self : RRuleSet,
  fold? : @zone.Fold,
  config? : @moondate.DateConfig,
  max_steps? : Int32,
) -> Array[@zone.ZonedDateTime] raise Refused {
  let (f, budget) = resolve_opts(fold, config, max_steps)
  let cur = make_set_cursor(self, f, budget)
  let out : Array[@zone.ZonedDateTime] = []
  while true {
    match cur.next_item() {
      Some(zdt) => out.push(zdt)
      None => break
    }
  }
  if cur.any_exceeded() {
    raise Exceeded(steps=budget)
  }
  out
}

///|
/// Return all occurrences in `self` between `after` and `before`.
pub fn RRuleSet::between(
  self : RRuleSet,
  after~ : @zone.ZonedDateTime,
  before~ : @zone.ZonedDateTime,
  inclusive~ : Bool = false,
  fold? : @zone.Fold,
  config? : @moondate.DateConfig,
  max_steps? : Int32,
) -> Array[@zone.ZonedDateTime] raise Refused {
  let (f, budget) = resolve_opts(fold, config, max_steps)
  let cur = make_set_cursor(self, f, budget)
  let out : Array[@zone.ZonedDateTime] = []
  while true {
    match cur.next_item() {
      None => break
      Some(zdt) =>
        if inclusive {
          if zdt > before {
            break
          }
          if zdt >= after {
            out.push(zdt)
          }
        } else {
          if zdt >= before {
            break
          }
          if zdt > after {
            out.push(zdt)
          }
        }
    }
  }
  if cur.any_exceeded() {
    raise Exceeded(steps=budget)
  }
  out
}
