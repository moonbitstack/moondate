---
name: moondate
description: Dates, times, durations, the five timestamp text forms, and named time zones for MoonBit. Use it to parse or format a timestamp (RFC 3339, HTTP dates, ASN.1, `strftime`, Go layouts, LDML patterns, ECMAScript ISO), to add a duration or a month to a date, to work out when a cron expression fires next, or to turn a wall clock in a named zone into an instant when the clocks change.
---

# moondate

Add the module and import the package you need. The calendar is the root package;
the schedule and the zone database are separate so that a program that formats an
HTTP date does not carry either.

```bash
moon add moonbitstack/moondate
```

| Package | Import | Brings |
|:--|:--|:--|
| calendar and text | `moonbitstack/moondate` | `Date`, `Time`, `Instant`, `Moment`, `Span`, `Period`, `Zone`, `DateConfig`, `parse`, `strftime`, `layout`, `pattern`, `http`, `asn1` |
| periods | `moonbitstack/moondate/period` | `Period`, `Overflow`, `add`, `subtract`, `add_moment`, `until`, `since`, `round`, `total`, `compare` |
| formatting | `moonbitstack/moondate/fmt` | `parse_ixdtf`, `format_ixdtf`, `compile_layout`, `compile_pattern`, `strftime`, `strptime`, `http`, `asn1` |
| calendars | `moonbitstack/moondate/cal` | `CalendarSystem`, `Calendar` (15 calendars), `CalDate`, `from_iso`, `to_iso` |
| physical scales | `moonbitstack/moondate/scale` | `LeapTable`, `TaiInstant`, `GpsTime`, `TerrestrialTime`, `JulianDate`, `ModifiedJulianDate` |
| schedules | `moonbitstack/moondate/cron` | `Cron`, `parse`, `matches`, `next`, `prev`, `next_zoned`, `prev_zoned`, `iter_from` |
| recurrences | `moonbitstack/moondate/rrule` | `RRule`, `RRuleSet`, `parse`, `iter`, `all`, `between`, RFC 5545 & RFC 7529 `RSCALE`/`SKIP` |
| intervals | `moonbitstack/moondate/interval` | `Interval`, `Allen`, `IntervalSet`, `HolidayCalendar`, `BusinessCalendar` |
| zones | `moonbitstack/moondate/zone` | `Tz`, `ZonedDateTime`, `TzSource`, `MemoryTzSource`, `Rule`, `Local`, `Fold`, `OffsetPolicy`, `Reading` |
| the database | `moonbitstack/moondate/tzdata` | `source`, `load`, `find`, `zones`, `links`, `release` |
| the machine's zones | `moonbitstack/moondate/zoneinfo` | `Loader`, `SystemTzSource`, `open`, `named`, `system`, `directory` |
| iCalendar | `moonbitstack/moondate/ical` | `Calendar`, `Event`, `Todo`, `Journal`, `FreeBusy`, `Alarm`, `Timezone`, `parse`, `to_ical`, `fold`, `unfold` (RFC 5545 / 7986) |
| JSCalendar | `moonbitstack/moondate/jscal` | `JsObject`, `JsEvent`, `JsTask`, `JsGroup`, `PatchObject`, `parse`, `to_ical`, `from_ical` (RFC 8984) |
| formal laws | `moonbitstack/moondate/laws` | Z3-verified calendar, DST, rounding, TAI, Allen, iCalendar folding, and JSCalendar invariants |

`ZonedDateTime` is in `zone`: the value that keeps a `Tz` rather than one reading
of it. `Period` is in the root package: a length in calendar units, which the
calendar writes and reads as an ISO 8601 duration.

## Read a timestamp and write it another way

`parse` keeps the shape the text had — an instant, a wall clock, a date, or a
time — and every writer takes a `Moment` and writes it back in its own form.

```moonbit
fn main raise {
  let stamp = @moondate.parse("2026-09-22T06:30:05.123Z")
  println(stamp.strftime("%A %d %B %Y at %H:%M"))
  println(stamp.layout(@moondate.RFC1123))
  println(stamp.pattern("EEEE, MMMM d, yyyy 'at' HH:mm"))
  println(stamp.isoformat(fraction=3))
}
```

`epoch` answers `None` for the three shapes that are not instants. A wall clock
becomes an instant only when someone says which zone it was read in.

## A wall clock in a named zone

`@tzdata.load` gives back a `Tz`; `moment` reads an instant in it, and `epoch`
turns a wall clock into one.

```moonbit
let tz = @tzdata.load("America/New_York")
let moment = tz.moment(1790058605L)
println(moment.strftime("%H:%M %Z %z"))
println(moment.pattern("VV"))
let date = @moondate.Date::new(2026, 11, 1)
let time = @moondate.Time::new(1, 30)
println(tz.epoch(date, time))                    // the first of the two
println(tz.epoch(date, time, fold=@zone.Later))  // the second
```

A zone is named whatever its case: `america/new_york` and `us/eastern` are the
same zone as `America/New_York`, and the value comes back under the release's own
spelling.

Twice a year a wall clock names two instants or none. `tz.read(date, time)`
answers with `Ambiguous`, `Skipped` or `Exact`; `Local::epoch(fold~)` picks:
`Compatible` (the default, first of two and second of none), `Earlier`, `Later`,
or `Reject`, which raises rather than guessing.

## Add a period, or ask how far apart two values are

A `Span` is a number of nanoseconds. A `Period` is a length a calendar has to
place — years, months, weeks, days — plus the clock fields, and adding one needs
the zone the value is in.

```moonbit
let ny = @tzdata.load("America/New_York")
let noon = @zone.ZonedDateTime::of(2024, 3, 9, hour=12, zone=ny)
let tomorrow = noon.add(@moondate.Period::new(days=1))
println(tomorrow.isoformat())                        // 2024-03-10T12:00:00-04:00[America/New_York]
println(noon.add(@moondate.Period::new(hours=24)).isoformat())
println(noon.until(tomorrow, largest_unit=@moondate.TimeUnit::Days).to_string())
println(noon.until(tomorrow, largest_unit=@moondate.TimeUnit::Hours).to_string())
```

The same two instants are a day apart or twenty-three hours apart, depending on the
unit asked for; both answers are right. `since` is the same reading the other way
round.

A length on its own answers the same questions from a date: `round` to a unit,
`total` in one unit, and `compare` against another length. `start` is what says
how long a month is, so a length with one in it refuses without it rather than
assuming thirty days.

```moonbit
let length = @moondate.Period::parse("P1Y11M24D")
let from = @moondate.Date::new(2024, 1, 1)
println(length.round(smallest_unit=@moondate.TimeUnit::Months, rounding=@moondate.Rounding::Expand, start=from))
println(@moondate.Period::parse("PT1H30M").total(unit=@moondate.TimeUnit::Hours))
println(@moondate.Period::parse("P1M").compare(@moondate.Period::parse("P31D"), start=@moondate.Date::new(2024, 2, 1)))
``` A length is not bounded at the 292 years an `Int64` of nanoseconds reaches: it is
placed as the days it spans and the nanoseconds into the day, so a length of a
million years is added, rounded, counted and compared exactly. The bound is the
one a duration holds — 2^32 - 1 for each calendar field, 2^53 seconds for the clock
fields together — and a length past it is refused where it is measured.

```moonbit
let from = @moondate.Date::new(2024, 1, 31)
let far = @moondate.Period::parse("P1000000Y")
println(from.add(far))                                        // 1002024-01-31
println(far.total(unit=@moondate.TimeUnit::Days, start=from))  // 365242500
println(from.subtract(@moondate.Period::parse("P1M")))         // 2023-12-31
```

`Date::add` and `Date::subtract` place a period on the calendar: months first,
clamped to a day the month has, then days, and the clock part as whole days. A
period whose fields run both ways is refused by both.

`round(smallest_unit~, increment~, rounding~)` moves the reading to the
nearest unit — a day is as long as the clocks make it — and `with_fields`,
`with_plain_time`, `start_of_day`, `hours_in_day` and `get_time_zone_transition`
answer the rest of the questions Temporal's `ZonedDateTime` does.

## When a cron expression fires next

```moonbit
let every_quarter = @cron.parse("*/15 9-17 * * MON-FRI")
let now = @moondate.Moment::of_epoch(1790058605L)
match every_quarter.next(now) {
  Some(fire) => println(fire.to_string())
  None => println("this one never fires")
}
```

Five fields as crontab(5) has them, or six with seconds in front. Day of month and
day of week are or-ed when both are restricted, which is Vixie cron's rule.

## Rules that catch people out

- **Nothing reads a clock.** There is no `now()`: reading the time is I/O, and
  these packages have none of it. Pass what your clock said to `Moment::of_epoch`.
  `@zoneinfo` is the one package that opens a file, which is why it is a package of
  its own; a program that needs none of it does not link it.
- **A named zone is a reading, not a rule.** `Zone::Named` carries the offset in
  force at that instant, so adding a span across a transition leaves the offset
  stale. Go back through `Tz::moment` when a change has to be crossed, or keep a
  `ZonedDateTime`, which reads the rules itself.
- **A length with a month in it needs a date.** `Period::round`, `total` and
  `compare` take `start`; without one a length of hours or less still answers and
  one with a calendar in it is refused, because eleven months is 334 or 335 days
  depending on which February it starts after.
- **A `Span` crosses a change by counting time, a `Period` by reading the clock.**
  `plus(day)` is exactly twenty-four hours; `add(Period::new(days=1))` is the same
  reading tomorrow, which is twenty-three or twenty-five hours on the days the
  clocks move.
- **A place name needs `@tzdata.parse`.** `@moondate.parse` has no database, so a
  text like `…[America/New_York]` with no offset beside it is refused there; the
  `tzdata` entry point resolves it and takes `fold` for the hour that has none.
- **Annotations are read, and a `!` binds you.** `[u-ca=iso8601]` and `[foo=bar]`
  are accepted and ignored; `[!foo=bar]` is refused, because the `!` says the
  reader has to understand the key. A key with a capital in it is refused too.
- **A bracketed name is an instant only when it is an offset.** `…[+09:00]` and
  `…[UTC]` parse on their own, and `…-04:00[America/New_York]` parses because the
  offset is there. `…[America/New_York]` alone is refused: a place does not say
  which side of a transition the clock was on.
- **`%Z` on a fixed offset writes `UTC±HH:MM`**, not a name: an offset cannot tell
  you which zone it came from. Load the zone if you want `EST`.
- **RFC 3339 has no seconds in an offset**, so a zone's local mean time keeps its
  minutes there (`-04:56`) while the value keeps the rest; `isoformat` writes the
  seconds, and `parse` reads them back.
- **The database is a release, not a rule of nature.** `@tzdata.release` names the
  version carried; a government can change a zone at any time.
- **A difference is not a count of nanoseconds.** `until` and `since` keep one as
  the seconds it holds and the nanoseconds into the second, so two values three
  centuries apart answer in hours or days; only a difference asked for in
  milliseconds or below runs out at 292 years.
- **There are no eras.** `Date::era` and `Date::era_year` answer `None`, and so do
  their twins on a `ZonedDateTime`: the calendar counts from 1 and signs the years
  before it, so year 0 is 1 BC. A calendar whose years are named twice is a table
  of eras with a start date each, and none is carried here.
- **A `Period` past a duration's range is refused where it is measured.** A period
  built by hand can state any `Int64`, but `round`, `total`, `compare` and
  `Date::add` refuse a calendar field past 2^32 - 1 or a clock part past 2^53
  seconds, which is where the ISO text refuses it too.

## Non-ISO calendars, physical time scales, RRULE, and intervals

```moonbit
let leap = @cal.from_iso(@moondate.Date::new(2025, 7, 25), @cal.Chinese)
assert_eq(leap.month_code(), "M06L")

let ixdtf = @fmt.parse_ixdtf("2026-12-26T14:00:00+09:00[Asia/Tokyo][u-ca=japanese]")
assert_eq(ixdtf.cal_date.unwrap().era, "reiwa")

let tai = @scale.TaiInstant::from_instant(@moondate.Instant::from_unix(1483228800L))
assert_eq(tai.seconds, 1483228837L)

let cal = @interval.BusinessCalendar::new()
assert_eq(cal.networkdays(@moondate.Date::new(2026, 1, 5), @moondate.Date::new(2026, 1, 9)), 5)

let ics = @ical.parse("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Test//EN\r\nBEGIN:VTODO\r\nUID:t-1\r\nSUMMARY:Ship\r\nPERCENT-COMPLETE:80\r\nEND:VTODO\r\nEND:VCALENDAR\r\n")
let js = @jscal.from_ical(ics)
assert_eq(js.length(), 1)
assert_eq(@jscal.to_ical(js).components.length(), 1)
```
