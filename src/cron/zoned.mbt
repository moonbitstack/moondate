// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// DST-aware zoned cron stepping and lazy iteration.

///|
/// Next DST-aware firing strictly after `start` in `start.zone()`, resolving
/// spring-forward gaps and fall-back folds via `fold`.
pub fn Cron::next_zoned(
  self : Cron,
  start : @zone.ZonedDateTime,
  fold~ : @zone.Fold = @zone.Compatible,
) -> @zone.ZonedDateTime? {
  let tz = start.zone()
  let mut cursor = step_wall_forward(start.date(), { ..start.time(), nano: 0, })
  for _ in 0..<1024 {
    match next_wall_ge(self, cursor.0, cursor.1) {
      None => return None
      Some((d, t)) => {
        cursor = step_wall_forward(d, t)
        let resolved : Int64? = Some(tz.epoch(d, t, fold~)) catch { _ => None }
        match resolved {
          Some(ep) =>
            if ep > start.epoch() || (ep == start.epoch() && 0 > start.nanos()) {
              return Some(@zone.ZonedDateTime::from_unix(ep, nano=0, zone=tz))
            }
          None => ()
        }
      }
    }
  }
  None
}

///|
/// Previous DST-aware firing strictly before `start` in `start.zone()`.
pub fn Cron::prev_zoned(
  self : Cron,
  start : @zone.ZonedDateTime,
  fold~ : @zone.Fold = @zone.Compatible,
) -> @zone.ZonedDateTime? {
  let tz = start.zone()
  let mut cursor = if start.nanos() > 0 {
    (start.date(), { ..start.time(), nano: 0, })
  } else {
    step_wall_backward(start.date(), start.time())
  }
  for _ in 0..<1024 {
    match prev_wall_le(self, cursor.0, cursor.1) {
      None => return None
      Some((d, t)) => {
        cursor = step_wall_backward(d, t)
        let resolved : Int64? = Some(tz.epoch(d, t, fold~)) catch { _ => None }
        match resolved {
          Some(ep) =>
            if ep < start.epoch() || (ep == start.epoch() && 0 < start.nanos()) {
              return Some(@zone.ZonedDateTime::from_unix(ep, nano=0, zone=tz))
            }
          None => ()
        }
      }
    }
  }
  None
}

///|
/// Lazily stream DST-aware firings strictly after `start` in `start.zone()`.
///
/// Across spring-forward gaps and autumn fall-back overlaps, each matching wall
/// clock is resolved once according to `fold` and yielded in strictly increasing
/// instant order.
pub fn Cron::iter_from(
  self : Cron,
  start : @zone.ZonedDateTime,
  fold~ : @zone.Fold = @zone.Compatible,
) -> Iter[@zone.ZonedDateTime] {
  let tz = start.zone()
  let mut cur_instant = start
  let mut cur_wall = step_wall_forward(start.date(), {
    ..start.time(),
    nano: 0,
  })
  Iter(fn() {
    for _ in 0..<1024 {
      match next_wall_ge(self, cur_wall.0, cur_wall.1) {
        None => return None
        Some((d, t)) => {
          cur_wall = step_wall_forward(d, t)
          let resolved : Int64? = Some(tz.epoch(d, t, fold~)) catch {
            _ => None
          }
          match resolved {
            Some(ep) =>
              if ep > cur_instant.epoch() ||
                (ep == cur_instant.epoch() && 0 > cur_instant.nanos()) {
                let next_zdt = @zone.ZonedDateTime::from_unix(
                  ep,
                  nano=0,
                  zone=tz,
                )
                cur_instant = next_zdt
                return Some(next_zdt)
              }
            None => ()
          }
        }
      }
    }
    None
  })
}
