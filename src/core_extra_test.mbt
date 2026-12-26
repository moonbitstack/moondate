// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "instant arithmetic, diff, round, and iso" {
  let i0 = @moondate.Instant::from_unix(1700000000L, nanos=250_000_000)
  assert_eq(i0.epoch(), 1700000000L)
  assert_eq(i0.subsec_nanos(), 250_000_000)
  assert_eq(i0.to_unix_nanos(), Some(1700000000_250_000_000L))
  let i1 = @moondate.Instant::from_unix_nanos(1700000000_250_000_000L)
  assert_eq(i0, i1)
  let step = @moondate.Span::new(seconds=90L, nanos=750_000_000L)
  let later = i0.plus(step)
  assert_eq(later.epoch(), 1700000091L)
  assert_eq(later.subsec_nanos(), 0)
  assert_eq(later.minus(step), i0)
  assert_eq(i0.until(later), step)
  assert_eq(later.since(i0), step)
  let rounded = i0.round(
    smallest_unit=@moondate.Seconds,
    rounding=@moondate.HalfExpand,
  )
  assert_eq(rounded.epoch(), 1700000000L)
  assert_eq(rounded.subsec_nanos(), 0)
  assert_eq(
    @moondate.Instant::from_unix(0L).to_iso_string(),
    "1970-01-01T00:00:00Z",
  )
  let m = i0.to_moment()
  assert_eq(@moondate.Instant::from_moment(m), Some(i0))
}

///|
test "date overflow constrain vs reject" {
  let jan31 = @moondate.Date::new(2024, 1, 31)
  let p1m = @moondate.Period::parse("P1M")
  assert_eq(
    jan31.add(p1m, overflow=@moondate.Overflow::Constrain).to_string(),
    "2024-02-29",
  )
  let rejected = try {
    let _ = jan31.add(p1m, overflow=@moondate.Overflow::Reject)
    false
  } catch {
    @moondate.Range(field="day", got=31, low=1, high=29) => true
    _ => false
  }
  assert_true(rejected)
  let ok_mar = jan31.add(
    @moondate.Period::parse("P2M"),
    overflow=@moondate.Overflow::Reject,
  )
  assert_eq(ok_mar.to_string(), "2024-03-31")
}

///|
test "span and period operators and json/hash derives" {
  let a = @moondate.Span::new(seconds=10L, nanos=500_000_000L)
  let b = @moondate.Span::new(seconds=2L, nanos=700_000_000L)
  let sum = a + b
  assert_eq(sum, @moondate.Span::new(seconds=13L, nanos=200_000_000L))
  assert_eq(sum - b, a)
  assert_eq(-a, a.neg())
  let p1 = @moondate.Period::parse("P1Y2M")
  let p2 = @moondate.Period::parse("P3M4D")
  assert_eq((p1 + p2).to_string(), "P1Y5M4D")
  assert_eq((p1 - p1).is_zero(), true)
  assert_eq((-p1).to_string(), "-P1Y2M")
  // JSON round-trips on core value types
  let d = @moondate.Date::new(2026, 12, 26)
  let d_back : @moondate.Date = @json.from_json(d.to_json())
  assert_eq(d_back, d)
  let t = @moondate.Time::new(14, 30, second=5, nano=123)
  let t_back : @moondate.Time = @json.from_json(t.to_json())
  assert_eq(t_back, t)
  let inst = @moondate.Instant::from_unix(1798293600L, nanos=999)
  let inst_back : @moondate.Instant = @json.from_json(inst.to_json())
  assert_eq(inst_back, inst)
  let s_back : @moondate.Span = @json.from_json(sum.to_json())
  assert_eq(s_back, sum)
  let p_back : @moondate.Period = @json.from_json(p1.to_json())
  assert_eq(p_back, p1)
  // Hash stability
  assert_eq(d.hash(), d_back.hash())
  assert_eq(inst.hash(), inst_back.hash())
}

///|
test "date config moonknob merge precedence" {
  let preset = @moondate.date_config
  assert_eq(preset.fold, @moondate.Fold::Compatible)
  assert_eq(preset.overflow, @moondate.Overflow::Constrain)
  assert_eq(preset.rrule_max_steps, 10000)
  let custom : @moondate.DateConfig = {
    ..preset,
    fold: @moondate.Fold::Later,
    overflow: @moondate.Overflow::Reject,
    rrule_max_steps: 250,
  }
  let resolved = @moondate.DateConfig::resolve(
    config=custom,
    fold=@moondate.Fold::Earlier,
    rrule_max_steps=500,
  )
  // Flat wins over Config; unset Flat keeps Config
  assert_eq(resolved.fold, @moondate.Fold::Earlier)
  assert_eq(resolved.overflow, @moondate.Overflow::Reject)
  assert_eq(resolved.rrule_max_steps, 500)
  // Wins::Base keeps Config over Flat
  let base_wins = @moondate.DateConfig::resolve(
    config=custom,
    fold=@moondate.Fold::Earlier,
    wins=@moonknob.Base,
  )
  assert_eq(base_wins.fold, @moondate.Fold::Later)
}

///|
test "locale names strftime/strptime and compiled layout/pattern" {
  let fr : @moondate.LocaleNames = {
    months_short: [
      "janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.",
      "oct.", "nov.", "déc.",
    ],
    months_long: [
      "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août",
      "septembre", "octobre", "novembre", "décembre",
    ],
    weekdays_short: ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."],
    weekdays_long: [
      "dimanche", "lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi",
    ],
    am: "AM",
    pm: "PM",
  }
  let m = @moondate.parse("2026-12-26T14:05:09Z")
  let formatted = m.strftime("%A %d %B %Y", names=fr)
  assert_eq(formatted, "samedi 26 décembre 2026")
  let parsed = @moondate.strptime(formatted, "%A %d %B %Y", names=fr)
  assert_eq(parsed.date(), Some(@moondate.Date::new(2026, 12, 26)))
  // CompiledLayout & CompiledPattern match one-shot equivalents byte-for-byte
  let cl = @moondate.CompiledLayout::compile(@moondate.RFC3339Nano)
  assert_eq(cl.format(m), m.layout(@moondate.RFC3339Nano))
  assert_eq(
    cl.parse(cl.format(m)),
    @moondate.parse_layout(cl.format(m), @moondate.RFC3339Nano),
  )
  let cp = @moondate.CompiledPattern::compile("yyyy-MM-dd HH:mm:ss XXX")
  assert_eq(cp.format(m), m.pattern("yyyy-MM-dd HH:mm:ss XXX"))
  assert_eq(
    cp.parse(cp.format(m)),
    @moondate.parse_pattern(cp.format(m), "yyyy-MM-dd HH:mm:ss XXX"),
  )
}
