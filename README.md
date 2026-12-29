<div align="center">

# moondate

Dates, times, instants, durations and cron schedules.

<a href="https://moonbitstack.github.io/moondate/">Homepage</a> ·
<a href="https://moonbitstack.github.io/moondate/guide.html">Guide</a> ·
<a href="https://moonbitstack.github.io/moondate/api.html">API</a> ·
<a href="https://moonbitstack.github.io/moondate/showcase.html">Playground</a> ·
<a href="https://mooncakes.io/docs/moonbitstack/moondate">mooncakes</a>

</div>

---

A calendar with the arithmetic that goes with it, the five ways to write a moment
that C, Python, Rust, Go and JavaScript each speak, a second package that answers
when a schedule fires next, and two more that carry the IANA time zone database
for the callers who need it.

```bash
moon add moonbitstack/moondate
```

```moonbit
fn main raise {
  let stamp = @moondate.parse("2026-09-22T14:30:05.123456+08:00")
  println(stamp.strftime("%A %d %B %Y at %H:%M"))
  println(stamp.epoch())
}
```

```
Tuesday 22 September 2026 at 14:30
1790058605
```

## The four shapes

A moment is one of four things, and the difference is not decoration. Each
constructor answers a different question, and each one refuses the questions it
cannot.

| | What it is | Written | `epoch` |
|:--:|:--|:--|:--:|
| `Zoned` | An instant. Sits on the timeline. | `2026-09-22T14:30:00+08:00` | `Some` |
| `Plain` | A wall clock. An alarm, an opening time. | `2026-09-22T14:30:00` | `None` |
| `Day` | A date with no time. | `2026-09-22` | `None` |
| `Clock` | A time with no date. | `14:30:00` | `None` |

Turning a `Plain` into an instant needs a zone nobody supplied, so `epoch` and
`astimezone` answer `None` for it rather than guessing. `parse` keeps whatever
shape the text had; nothing is padded with a hidden midnight.

Two spellings besides the one in the table are read. ISO 8601's basic form drops
the separators — `20260922T143000+0800`, `20260922` — and a bracketed offset
stands in for the one beside it, so `2020-01-01[+09:00]` is midnight nine hours
ahead and `…[UTC]` needs nothing else. A bracketed *name* is a different thing:
`[America/New_York]` says which zone but not which side of a transition the clock
was on, so it is refused unless the offset is written beside it. A zone name also
keeps the minute — `[+01:35]` is a name, `[+01:35:00]` is not.

An offset written finer than a minute — `+00:19:32.37`, which is what a zone read
before standard time needs — is kept as `Zone::Precise`, a count of nanoseconds,
rather than rounded. `Moment::instant` is then the exact instant as two halves,
because one count of nanoseconds runs out in 2262 and this library's years do not:

```moonbit
let m = @moondate.parse("1970-01-01T00:00:00+00:19:32.37")
assert_eq(m.isoformat(), "1970-01-01T00:00:00+00:19:32.37")
assert_eq(m.instant(), Some((-1173, 630000000)))  // 1172.37 s before the epoch
assert_eq(m.epoch(), Some(-1173))                 // the same instant floored
```

Annotations after the moment are Temporal's, and `parse` reads them: `[u-ca=iso8601]`
is the calendar it already has, `[foo=bar]` is somebody else's business and is
ignored, and `[!foo=bar]` says the reader *must* understand the key — which it does
not, so it refuses. Two zones, two calendars, or a key with a capital in it are
refused as well.

The calendar counts years from 1 and signs the ones before it, so year 0 is 1 BC
and year -1 is 2 BC. That is the ISO 8601 reading every format here uses, and it is
the reason `Date::era` and `Date::era_year` answer `None`: a calendar with eras
names a year twice — a Gregorian era beside a Japanese one, a Buddhist year, a
regnal year — and each of those is a table of eras with a start date each, which is
a database and not a rule. A year that is ambiguous without one is a year this
library does not claim to name.

## What it reads and writes

| Form | Where it is used |
|:--|:--|
| RFC 3339 / ISO 8601 | TOML, JSON Schema's `date-time`, most of the wire |
| IMF-fixdate, RFC 850, asctime | HTTP's `Date` header (RFC 9110 §5.6.7): all three read, the first written |
| UTCTime, GeneralizedTime | ASN.1, so X.509 validity (ITU-T X.680 §47) |
| `strftime` / `strptime` | The `%` directives of C23, POSIX, glibc, Python, chrono and C++20 |
| `layout` / `parse_layout` | Go's `time` reference layouts (`RFC3339`, `RFC1123`, …) |
| `pattern` / `parse_pattern` | Unicode LDML patterns, what ICU, `Intl` and Java use |
| `isoformat`, `to_iso_string`, `to_utc_string` | ECMA-262's Date Time String Format and Temporal |

The two-digit-year windows differ between HTTP and X.509: 69/70 against 49/50.
Each is applied where its own specification says, because a certificate read by
HTTP's rule expires a century early.

## Five ways to write a moment

The same instant can be written five ways, and moondate speaks all of them in both
directions: whatever it writes, `strptime`, `parse_layout` or `parse_pattern` reads
back to the same moment.

| Style | Write | Read | Where it is from |
|:--|:--|:--|:--|
| `%` directives | `strftime` | `strptime` | C23, POSIX, glibc, Python, chrono, C++20 |
| Reference-time layout | `layout` | `parse_layout` | Go's `time` package |
| LDML pattern | `pattern` | `parse_pattern` | Unicode UTS #35, ICU, `Intl`, Java |
| ECMAScript ISO | `isoformat`, `to_iso_string`, `to_utc_string` | `parse` | ECMA-262 and Temporal |

```moonbit
let m = @moondate.parse("2026-09-22T14:30:05.123456+08:00")
assert_eq(m.strftime("%A %d %B %Y, %I:%M %p"), "Tuesday 22 September 2026, 02:30 PM")
assert_eq(m.layout(@moondate.RFC1123), "Tue, 22 Sep 2026 14:30:05 +08:00")
assert_eq(m.pattern("EEEE, MMMM d, yyyy 'at' HH:mm"), "Tuesday, September 22, 2026 at 14:30")
assert_eq(m.to_iso_string(), "2026-09-22T06:30:05.123Z")
assert_eq(m.isoformat(fraction=3, offset=false), "2026-09-22T14:30:05.123")
```

The `%` set is the union of the six lineages, with the conflicts settled in the
table: `%f` is Python's six digits (chrono's nine are `%9f` or `%N`), `%Z` writes
`UTC±HH:MM` for a fixed offset, and `%+` is chrono's form. Flags sit between the
sign and the letter — `-` drops the padding, `_` pads with spaces, `0` pads with
zeros, a number sets the width, `^` and `#` change the case of a name — and the
C99 selectors `E` and `O` are kept: `%Ec` is `%c`, `%Ez` is `+08:00` and `%Oz` is
`+0800`. A moment that carries only a fixed offset has no name to write, so the
zone letters in a Go layout and an LDML pattern fall back to the offset
(`GMT±HH:MM` in LDML), which is what ICU and babel do for a zone they only know by
its offset. Give the moment a name — the next section is how — and `%Z`, LDML's
`z` and `V`, and a Go layout's `MST` write the name the database gave it.

```moonbit
assert_eq(m.strftime("%#B %10Y %-d"), "SEPTEMBER 0000002026 22")
assert_eq(m.strftime("%Ez %Oz"), "+08:00 +0800")
assert_eq(m.pattern("Y-'W'ww c B"), "2026-W39 2 in the afternoon")
assert_eq(m.isoformat(), "2026-09-22T14:30:05.123456+08:00")
```

LDML answers in every width UTS #35 names, including the narrow era, quarter and
weekday, the day periods (`b` short, `B` long, with midnight and noon named), the
standalone weekday `c`, and the week year `Y` with its week `w`. A year outside
0000 to 9999 is written in the expanded form Temporal gives it — `+012026-01-02` —
and `parse` reads that form back.

The vectors come from each language's own implementation — CPython for the `%`
directives, a Rust program for chrono's additions, Go for the layout, Babel for
LDML, and Node for the ECMAScript strings — and are committed under `src/`; CI only
replays them. The generators are in `scripts/`.

One corpus is not a comparison but a specification: test262's `Temporal` suites,
pinned by commit, played against a stand-in that records what each test asserts.
A text there answers three questions — the instant, the day, the exact time — and
some tests ask only one property of a reading, which is answered as the property it
is. The cases this library answers for all of them are replayed from
`src/temporal_vectors_wbtest.mbt`; those it does not are counted by reason, and the
transcription is `scripts/temporal_vectors/`.

## Time zones

The calendar above has no database behind it, on purpose: `Zone` is a fixed offset,
which is everything a package with no I/O can honestly carry. The database is three
packages beside it, and they are separate because a caller that formats an HTTP
date should not have to carry a hundred kilobytes of rules it never reads, and a
caller that carries its own rules should not have to ask the filesystem for them.

| Package | What it is |
|:--|:--|
| `moonbitstack/moondate/zone` | A TZif file read (RFC 9636), the POSIX TZ strings a file's footer carries, and the question every wall clock raises in a zone |
| `moonbitstack/moondate/tzdata` | The IANA release itself, compiled from its own source the first time a zone is asked for |
| `moonbitstack/moondate/zoneinfo` | The zones this machine keeps: a file by path, a name from the system's directory, and the zone `TZ` and `/etc/localtime` name |

```moonbit
let tz = @tzdata.load("America/New_York")
let moment = tz.moment(1790058605)
assert_eq(moment.strftime("%H:%M %Z %z"), "02:30 EDT -0400")
assert_eq(moment.pattern("VV"), "America/New_York")
assert_eq(moment.layout(@moondate.RFC1123), "Tue, 22 Sep 2026 02:30:05 EDT")
assert_eq(moment.isoformat(zone_name=true), "2026-09-22T02:30:05-04:00[America/New_York]")
```

A moment that carries a name carries the offset in force at that instant as well,
so it stays a value: it can be compared, written and moved to another zone with no
database in reach. Crossing a transition is the one thing a value cannot do, which
is what `Tz::moment` is for.

A zone is named whatever its case, which is how the standard writes it:
`america/new_york`, `AMERICA/NEW_YORK` and `us/eastern` all name the one zone, and
the value is filed under the release's own spelling.

### The database the machine already has

Carrying the release is one way to have a database; reading the one the system
keeps is the other, and that is the only thing here that opens a file.

```moonbit
let tz = @zoneinfo.system()                          // TZ, then /etc/localtime
let shanghai = @zoneinfo.named("Asia/Shanghai")      // from /usr/share/zoneinfo
let same = @zoneinfo.open("/etc/localtime")          // any TZif file, by path
```

`system` reads `TZ` the way a C library does: empty is UTC, a name is a file in
the directory, a path is that file, and anything else is a POSIX rule — which is
how `TZ=EST5EDT,M3.2.0,M11.1.0` states a zone without carrying one. A machine that
names no zone is an error rather than UTC: guessing UTC is how a program silently
writes timestamps eight hours out. [`directory`](https://moonbitstack.github.io/moondate/api.html)
is `TZDIR` when the environment has one and `/usr/share/zoneinfo` otherwise.

This is the one package of the four that does I/O, and it is a package of its own
so that the other three do not. A wasm module with a zone table compiled into it
links `@zone` and nothing else, and does not carry a filesystem import its host
would have to satisfy.

### The two hours that have no single answer

A place name is the one thing `parse` will not answer, because the answer depends
on a database it does not carry. `@tzdata.parse` is that entry point: it reads the
place from the release and takes `fold` for the hour that has none.

```moonbit
let moment = @tzdata.parse("2026-11-01T01:30:00[America/New_York]")
assert_eq(moment.strftime("%H:%M %Z"), "01:30 EDT")
```

Twice a year a wall clock is a bad question. In most of the world one hour of a
spring morning never happens and one hour of an autumn night happens twice, and a
timestamp written by a program in that zone has to be read as one of the two.

| `fold` | A clock read twice | A clock never read |
|:--|:--|:--|
| `Compatible` (default) | the earlier instant | the later instant |
| `Earlier` / `Later` | by instant | by instant |
| `Reject` | refuses | refuses |

```moonbit
let tz = @tzdata.load("America/New_York")
assert_eq(
  tz.read(@moondate.Date::new(2026, 3, 8), @moondate.Time::new(2, 30)).to_string(),
  "never, between 1772951400 and 1772955000",
)
assert_eq(
  tz.read(@moondate.Date::new(2026, 11, 1), @moondate.Time::new(1, 30)).to_string(),
  "twice, at 1793511000 and 1793514600",
)
```

`Compatible` is what most callers mean and what the other implementations do by
default; `Reject` is there for a program that would rather stop than pick.

### A zoned date and time

A `moment` carries a zone it can write but not cross, because a transition is a
question only the rules can answer. `ZonedDateTime`, in `zone`, keeps the `Tz`
itself, so it can. Move it to another zone and the instant does not move, only
the reading; add a duration and the instant moves by it, whatever a day happens
to be. It is built from a wall clock, with `fold` deciding the two hours a year
that have no single answer, or from an instant it already names.

```moonbit
let ny = @tzdata.load("America/New_York")
let sh = @tzdata.load("Asia/Shanghai")
let now = @zone.ZonedDateTime::from_unix(1790058605, zone=ny)
assert_eq(now.isoformat(), "2026-09-22T02:30:05-04:00[America/New_York]")
assert_eq(now.into(sh).isoformat(), "2026-09-22T14:30:05+08:00[Asia/Shanghai]")
let spring = @zone.ZonedDateTime::of(2026, 3, 8, hour=2, minute=30, zone=ny)
assert_eq(spring.isoformat(), "2026-03-08T03:30:00-04:00[America/New_York]")
```

`spring` is the hour that never happens: `02:30` is not on the line, so the
`Compatible` answer is the instant the clocks actually show, `03:30`. Reading the
wall clock back through the zone is the round trip — `now.moment()` is the
`moment` the zone writes for the instant, the offset in force beside the name, so
the value and the text agree. A field edit takes an `offset` policy: `Prefer`
keeps the instant the old offset named when it still is, `Ignore` goes straight to
the rules, and `Use` keeps the old offset whether or not the zone still has it; a
field out of range is refused as `Refused::BadDate`.

#### Periods, which a calendar adds

A `Span` is a number of nanoseconds, and an hour is sixty minutes in it. A
`Period` is the other kind of length: years, months, weeks, days, hours, minutes,
seconds and the fraction of one, each field kept as it was written. Adding one
needs a zone and a starting point, because a day is not twenty-four hours on the
two days a year the clocks change and a month is not a number of days at all.

```moonbit
let ny = @tzdata.load("America/New_York")
let noon = @zone.ZonedDateTime::of(2024, 3, 9, hour=12, zone=ny)
let tomorrow = noon.add(@moondate.Period::new(days=1))
assert_eq(tomorrow.isoformat(), "2024-03-10T12:00:00-04:00[America/New_York]")
assert_eq(noon.add(@moondate.Period::new(hours=24)).isoformat(), "2024-03-10T13:00:00-04:00[America/New_York]")
assert_eq(noon.until(tomorrow, largest_unit=@moondate.TimeUnit::Days).to_string(), "P1D")
assert_eq(noon.until(tomorrow, largest_unit=@moondate.TimeUnit::Hours).to_string(), "PT23H")
```

The same two instants are a day apart or twenty-three hours apart depending on
the unit they are asked for, and both answers are right. The difference is kept as
the seconds it holds and the nanoseconds into the second, so two values three
centuries apart still answer — in hours, in days, or in any unit down to seconds —
rather than running out of a count of nanoseconds at 292 years. `until` takes the largest
field the answer may use and, with `smallest_unit` and `rounding`, how finely it is
measured; `since` asks from this value's side and turns the answer round, with the
rounding direction mirrored, because a difference in a calendar is not symmetric —
a month on from the thirty-first of January is the twenty-eighth of February, and
the way back is thirty-one days. A period whose fields run both ways is refused,
because a calendar cannot add one.

A length is a text as well: `Period::parse` reads ISO 8601's duration form —
`P1Y2M3DT4H5M6.007S`, `P1W`, `-PT0.5S` — with a fraction allowed on the last field
and only from days down, because half a month is not a number of days that two
calendars agree on.

```moonbit
assert_eq(@moondate.Period::parse("P1Y2M3DT4H5M6.007S").to_string(), "P1Y2M3DT4H5M6.007S")
assert_eq(@moondate.Period::parse("-PT1.5H").to_string(), "-PT1H30M")
assert_eq(@moondate.Period::parse("P1.5D").to_string(), "P1DT12H")
```

The three questions a length answers on its own — `round` to a unit, `total` in
one unit, and `compare` against another length — are counted from a date, because
a month and a day are not lengths until something says where they start. They take
`start`; without one, a length of hours or less still answers, and one with a
calendar in it is refused rather than guessed at.

```moonbit
let from = @moondate.Date::new(2024, 1, 1)
let length = @moondate.Period::new(years=1, months=11, days=24)
assert_eq(length.round(smallest_unit=@moondate.TimeUnit::Months, rounding=@moondate.Rounding::Expand, start=from).to_string(), "P2Y")
assert_eq(length.total(unit=@moondate.TimeUnit::Days, start=from), 724.0)
assert_eq(@moondate.Period::parse("P1M").compare(@moondate.Period::parse("P31D"), start=@moondate.Date::new(2024, 2, 1)), -1)
```

The rounding is the one `until` uses, so the two agree: a step that fills the unit
above is carried into it (`PT1H60M` is written `PT2H`), an exact half is decided by
the direction the mode names, and `half_even` looks at whether the count is even.

A length is not bounded at the 292 years a count of nanoseconds reaches. It is
placed as the days it spans and the nanoseconds into the day, so a length of a
million years is added, rounded, counted and compared exactly; the bound is the one
a duration holds — 2^32 - 1 for each calendar field and 2^53 seconds for the clock
fields together — and a length past it is refused where it is measured, which is
where a reader of the ISO text refuses it too.

```moonbit
let date = @moondate.Date::new(2024, 1, 31)
assert_eq(date.add(@moondate.Period::parse("P1M")).to_string(), "2024-02-29")
let far = @moondate.Period::parse("P1000000Y")
assert_eq(date.add(far).to_string(), "1002024-01-31")
assert_eq(far.total(unit=@moondate.TimeUnit::Days, start=date), 365242500.0)
assert_eq(far.round(smallest_unit=@moondate.TimeUnit::Months, start=date).to_string(), "P1000000Y")
```

`Date::add` and `Date::subtract` place a period on the calendar: the months first,
clamped to a day the month has, then the days, and the clock part as whole days,
because a date has no time of day to keep the remainder in. That is the inverse of
`Date::until`, and a period whose fields run both ways is refused by both.

A value also edits itself with `with_fields` and `with_plain_time`, rounds with
`round` to a unit from a day down (`hours`, `minutes`, the three below a second)
in any of the nine directions, and answers `start_of_day`, `hours_in_day` and
`get_time_zone_transition`. `equals` and `compare` ask whether two values name one
instant in one zone and which of two comes first.

```moonbit
let ny = @tzdata.load("America/New_York")
let dusk = @zone.ZonedDateTime::of(2024, 3, 10, hour=12, minute=31, zone=ny)
assert_eq(dusk.round(smallest_unit=@moondate.TimeUnit::Hours).isoformat(), "2024-03-10T13:00:00-04:00[America/New_York]")
assert_eq(dusk.hours_in_day(), 23)
assert_eq(dusk.get_time_zone_transition(direction=@zone.Direction::Next).unwrap().isoformat(), "2024-11-03T01:00:00-05:00[America/New_York]")
```

`isoformat` takes the offset, the name in brackets, the number of fractional
digits, and a `smallest_unit` to round the reading to before writing it. A number
of digits is a granularity as well: the value is rounded to it first, truncated
unless `rounding` says otherwise.


### Interface

| Type | Built with | Asked |
|:--|:--|:--|
| `Tz` | `@zone.Tz::parse(bytes)`, `@zone.Tz::of`, `@tzdata.load(name)`, `@zoneinfo.open`, `@zoneinfo.named`, `@zoneinfo.system` | `name`, `at`, `offset`, `abbrev`, `is_dst`, `changes`, `read`, `epoch`, `moment`, `zoned`, `readings`, `rule` |
| `ZonedDateTime` | `ZonedDateTime::of(year, month, day, zone~)`, `::from_unix(epoch, zone~)`, `::of_moment(moment, zone~)` | `into(zone)`, `moment`, `epoch`, `nanos`, `offset`, `offset_minutes`, `abbrev`, `is_dst`, `reading`, `plus`, `plus_days`, `plus_months`, `add`, `subtract`, `until`, `since`, `round`, `with_fields`, `with_plain_time`, `with_year` … `with_second`, `start_of_day`, `hours_in_day`, `get_time_zone_transition`, `equals`, `compare`, `isoformat`, `to_string`, `zone_name`, `year` … `second` |
| `Reading` | — | the fields: when it began, the offset in seconds, whether daylight saving was on, the abbreviation |
| `Period` | `Period::new`, `of(unit, n)`, `parse`, `zero` | `years` … `nanos`, `add`, `neg`, `span`, `round`, `total`, `compare`, `sign`, `is_zero`, `has_date`, `has_mixed_sign`, `to_string` |
| `TimeUnit` | `Years` … `Nanos` | `nanos`, `is_exact`, `order` |
| `Rounding` | `Ceil`, `Floor`, `Expand`, `Trunc`, the four halves, `HalfEven` | — |
| `Local` | `Tz::read` | `epoch(fold~)`, `is_exact` |
| `Rule` | `Rule::parse` | `text`, `at` |
| `Tz` from the database | `@tzdata.load`, `@tzdata.find` | the same, plus `@tzdata.zones`, `@tzdata.links`, `@tzdata.release` |
| `Tz` from this machine | `@zoneinfo.open`, `@zoneinfo.named`, `@zoneinfo.system` | the same, plus `@zoneinfo.directory` |

Free functions in `zone`: `Tz::parse`, `Rule::parse`. In the root package:
`round_increment`, which moves a number to the nearest multiple of a step in one
of the nine directions. `Duration`-like lengths are `Span` (a count of
nanoseconds) and `Period` (calendar fields as well). In `tzdata`: `zones`,
`links`, `load`, `find`. In `zoneinfo`: `open`, `named`, `system`, `directory`.
Constants: `@tzdata.release` names the IANA version carried and
`@tzdata.source_digest` is the SHA-256 of the source text, so a release can be
recognised without reading it.

Errors are `zone.Refused`: `Malformed` carries what was expected and the byte it
stopped at, `Truncated` the size it wanted and the size it got, `Unsupported` the
TZif version it cannot read, `Unknown` a zone name no database has, `Missing` a
wall clock that has no answer when the policy is to refuse rather than guess, and
`BadDate` the calendar's or the clock's own refusal, carried over when a
`ZonedDateTime` is built from a field that is out of range. `zoneinfo` has a
second one for the file it could not get to: `Missing` a path that is not there,
`Unreadable` the path and what the filesystem said, `BadZone` the bytes that are
not a zone, and `Unset` a machine that names none.

### Where the data comes from

The package carries `tzdata.zi`, the release's own compendium of the `Rule`,
`Zone` and `Link` lines its editors maintain: 105 kB, a tenth the size of the
compiled tree, and readable in a diff when a release lands. `scripts/gen_tzdata.py`
fetches a release and rewrites `src/tzdata/data.mbt`; a workflow checks twice a
month for a new one and opens a pull request when there is.

Nothing in the database is a stub or a subset: every one of the 598 names the
release has is compiled from the same rules, and the transitions are the ones the
release's own `zic` writes.

## Consistency

The calendar is held to two external corpora, both pinned and both replayed in CI,
so a change that moves the answer is a failing build rather than a quiet drift.

test262's `Temporal` suites, pinned by commit, are transcribed into the repo by
`scripts/temporal_vectors/` and replayed from `src/temporal_vectors_wbtest.mbt` and
`src/temporal_replay_wbtest.mbt`. Of the 535 cases the corpus states about reading a
text into a zoned date and time, a plain date, or an instant, 404 are answered here
and the other 119 need something this package does not carry, counted by reason in
the script's report. The 404 break down as 103 a zoned reading, 131 a plain date,
166 an instant, and 4 one property of a reading; 173 of them are refusals. There is
no case the corpus asserts that this library gets wrong: the ones it does not answer
are the ones it has no way to, and each is named for the reason.

`built-ins/Temporal/ZonedDateTime` is the suite about this library's own
`ZonedDateTime`: 902 cases at that commit, of which 691 run under the reference
implementation — `temporal-polyfill` 1.0.8, pinned like the corpus — and state
9551 operations between them. 3919 of those operations are questions this library
can be asked, and they land as 3919 rows over 267 cases: the readings, the texts,
the arithmetic, the roundings, the eras — which the ISO calendar does not name —
the differences and roundings whose step or units this library refuses, and the
differences of more than 292 years, which are answered in the days they span and
the nanoseconds into the day.

Every one of the 902 is accounted for in
`scripts/temporal_vectors/zoned_exclusions.json`, whose figures are written by the
build: 267 cases contribute rows, 607 are named one by one with the reason their
operations were left out, 64 do both, because part of a case can be answered while
the rest of it cannot, and 92 contribute no row and no reason of their own:
everything they state is about the object — a coercion, a descriptor — and the
file counts that per operation rather than per case. `run_zoned.py --check` in CI
fails when the transcription and the corpus disagree.

The operations left out are counted four ways, because there are four reasons to
leave one out. 5317 are about the JavaScript object and not about a date: a
receiver of the wrong brand, an argument the corpus coerces from a string or a bag,
a getter on an options object read in a certain order, a property descriptor, a
`length` or a `name` that belongs to the function. A MoonBit library has no such
model; the value is what is asked, through the typed API. 272 are about how a
question is spelled rather than about a date — a bag where this library takes a
field at a time, a text where it takes a value, an option where it takes a
parameter — and the computation behind each of them is here. 114 are differences
of answer rather than gaps: the reference's own instants stop at a hundred million
days where this library's do not, it adds in doubles where this library adds
exactly, and it files the UTC zone as `UTC` where this library files it under the
release's `Etc/UTC`. 53 are gaps: 41 a calendar this library does not carry, 7 a
writer that clamps the precision it is given instead of refusing it, and 5 a
refusal a value this library's types allow cannot make.

Thirteen cases are ones where the answer would differ rather than cases this library
cannot be asked, listed under `DIFFERENCES` in the builder with the reason each and
in the report in the same words. None of them is in the tables: the build stops if
one ever is, so no case in the suite is answered and wrong.

The same corpus is read the other way round as a specification of length: the
reference's answers about a length rounded to a unit, counted in one unit and
compared with another are generated by `scripts/temporal_vectors/run_duration.py`
and replayed from `src/period_vectors_test.mbt` — 2835 roundings, 810 totals, 729
comparisons, 14 texts and 11 lengths at the range the reference holds, each asked
from a plain date. Nine of the lengths are longer than the 292 years a count of
nanoseconds reaches and are answered exactly all the same. A length measured in a
named zone is a difference between two instants, which is what `until` and `since`
on a `ZonedDateTime` answer; the table is the calendar a package with no database
can offer.

The zone database is checked two ways at the same time. Against the release: the
transitions a `Tz` reads are the ones `zic` writes for the same source. And against
a second implementation, `moonbitlang/x`'s `time`: `integration/tzif_diff/` reads the same
seven TZif files — UTC, Kathmandu, Kolkata, New York, Sydney, Chatham, Berlin —
through this library's reader and through `Zone::from_tzif`, at 673 instants chosen
across 1800 to 2100, each anchored to Python's `zoneinfo` reading the same bytes.
The two readers agree on every instant, and so does the library; the comparison is
build code, so it runs on every target, and the test replays it.

## Interface

Types are listed with the calls that matter most; the [API reference](https://moonbitstack.github.io/moondate/api.html)
has every method and every parameter.

| Type | Built with | Asked |
|:--|:--|:--|
| `Date` | `Date::new`, `of_days`, `of_ordinal`, `of_isocalendar` | `weekday`, `yearday`, `isocalendar`, `ordinal`, `days`, `diff`, `plus_days`, `plus_months`, `add`, `subtract`, `until`, `replace`, `era`, `era_year` |
| `Time` | `Time::new`, `midnight`, `end_of_day` | `nanos`, `replace` |
| `Moment` | `parse`, `of_isoformat`, `http`, `asn1`, `strftime`, `strptime`, `layout`, `parse_layout`, `pattern`, `parse_pattern`, `combine`, `of_epoch` | `epoch`, `instant`, `timestamp`, `date`, `time`, `zone`, `utcoffset`, `astimezone`, `isoformat`, `to_iso_string`, `to_utc_string`, `strftime`, `layout`, `pattern`, `http_text`, `asn1_text`, `ctime`, `timetuple`, `weekday`, `isocalendar`, `ordinal`, `diff`, `plus`, `replace` |
| `Span` | `Span::new`, `of`, `nanosecond` … `day` | `add`, `sub`, `seconds`, `total_seconds`, `parts`, `neg`, `abs` |
| `Period` | `Period::new`, `of(unit, n)`, `zero` | `years` … `nanos`, `add`, `neg`, `span`, `sign`, `is_zero`, `has_date`, `has_mixed_sign`, `to_string` |
| `TimeUnit` | `Years` … `Nanos` | `nanos`, `is_exact`, `order` |
| `Rounding` | `Ceil`, `Floor`, `Expand`, `Trunc`, `HalfCeil`, `HalfFloor`, `HalfExpand`, `HalfTrunc`, `HalfEven` | — |
| `Zone` | `Utc`, `Offset(minutes)`, `Named(name, offset, abbrev)`, `Precise(nanos)` | `nanos`, `seconds`, `minutes`, `name`, `abbrev` |
| `Cron` | `@cron.parse` | `matches`, `next` |

Free functions: `parse`, `of_isoformat`, `strptime`, `parse_layout`,
`parse_pattern`, `http`, `asn1`, `leap`, `length`. Constants: `min_date`,
`max_date`, `min_year`, `max_year`, `resolution`, `midnight`, `end_of_day`, the Go
layout constants (`RFC3339`, `RFC1123`, `ANSIC`, …), and one span per unit from
`nanosecond` to `day`.

Errors are one type with three reasons: `Range` carries the field, the value it
got and the range it wanted; `Malformed` carries what was expected; `Truncated`
carries the name of the thing that ran out of text.

## Examples

Every file under [`src/examples/`](src/examples) is a complete program with the output it
prints. Run one with `moon run src/examples/hello`.

| | What it shows |
|:--|:--|
| [`hello`](src/examples/hello) | The smallest complete program: read, look inside, write back. |
| [`shapes`](src/examples/shapes) | `Zoned`, `Plain`, `Day` and `Clock` side by side, and what each one can answer. |
| [`calendar`](src/examples/calendar) | Weekdays, ISO week dates, ordinals, month lengths, adding days and months. |
| [`zones`](src/examples/zones) | One instant written three ways, `astimezone`, the epoch both directions, spans. |
| [`wire`](src/examples/wire) | HTTP dates in three formats, ASN.1 time in two, and the refusals. |
| [`format`](src/examples/format) | One moment through all five styles: `%` directives, Go layout, LDML pattern, ECMAScript. |
| [`schedule`](src/examples/schedule) | Cron expressions: what they mean, the next few firings, the or-rule, the refusals. |
| [`worldclock`](src/examples/worldclock) | Five cities at one instant, and the two hours of the year that need a decision. |

## cron

```moonbit
let every_quarter = @cron.parse("*/15 9-17 * * MON-FRI")
let now = @moondate.Moment::of_epoch(1790058605)  // what the caller's clock said
let next = every_quarter.next(now)                // the next firing after it
```

Five fields as crontab(5) defines them, or six with seconds in front. `*`, `n`,
`a-b`, `*/n`, `a-b/n`, lists of those, month and day names, `?` for a day field
that is not in use, and the `@` shorthands. Both 0 and 7 are Sunday.

Day-of-month and day-of-week are or-ed when both are restricted, which is Vixie
cron's rule: `0 0 13 * 5` fires on the thirteenth or on any Friday, not only on
Friday the thirteenth. When one of them is `*` they are and-ed. This surprises
everyone once, so it has a test that says so.

An expression naming a day that does not exist — `0 0 30 2 *` — answers `None`
instead of searching forever.

## Reading the code

The calendar is `date.mbt`, the wire formats are `text.mbt`, the `%` directives
are `strftime.mbt`, the Go layout is `layout.mbt`, the LDML pattern is
`pattern.mbt`, the rest of the surface is `python.mbt`, a length's arithmetic is
`period_measure.mbt` and `period_arithmetic.mbt`, the schedule is `cron/`, the
TZif reader, the POSIX rules and the rounding of a zoned difference are `zone/`,
and the database is `tzdata/`.
Each public item has a doc comment saying what it does and, where there is a rule
behind it, which specification the rule comes from.

## Extended packages and open seams

Fourteen library packages keep each concern isolated so lightweight consumers only
link what they need:

| Package | Role |
|:--|:--|
| `moonbitstack/moondate` | Core value types (`Date`, `Time`, `Instant`, `Span`, `Period`, `Moment`, `Zone`, `DateConfig`) and formatting entry points |
| `moonbitstack/moondate/period` | Calendar `Period` arithmetic with `Overflow` (`Constrain` / `Reject`), anchor measurement, rounding, and ISO 8601 duration text |
| `moonbitstack/moondate/fmt` | RFC 9557 IXDTF calendar dispatch (`[u-ca=...]`, critical `[!...]`), locale-aware `strftime`/`strptime`, precompiled `CompiledLayout`/`CompiledPattern`, HTTP, ASN.1 |
| `moonbitstack/moondate/cal` | Fifteen calendar systems (`iso8601`, `gregory`, `japanese`, `buddhist`, `roc`, `chinese`, `dangi`, `islamic-civil`, `islamic-umalqura`, `hebrew`, `persian`, `indian`, `coptic`, `ethiopic`, `ethioaa`) and open `CalendarSystem` |
| `moonbitstack/moondate/scale` | Injectable IERS `LeapTable`, lossless `Instant` / `TaiInstant` / `GpsTime` / `TerrestrialTime` conversions, and two-part `JulianDate` / `ModifiedJulianDate` |
| `moonbitstack/moondate/zone` | RFC 9636 TZif reader, POSIX `TZ` rules, `ZonedDateTime`, open `TzSource`, and `MemoryTzSource` |
| `moonbitstack/moondate/tzdata` | Embedded zero-I/O IANA database implementing `@zone.TzSource` |
| `moonbitstack/moondate/zoneinfo` | Dependency-injected `Loader` implementing `@zone.TzSource` and isolated host OS zoneinfo adapter |
| `moonbitstack/moondate/cron` | 5/6-field Vixie & Quartz cron (`@daily`, `L`, `W`, `#`), `next`/`prev`, and DST-aware lazy `iter_from` |
| `moonbitstack/moondate/rrule` | RFC 5545 & RFC 7529 `RRule` / `RRuleSet` (`BY*`, `BYSETPOS`, `WKST`, `RSCALE` + `SKIP`, `RDATE`/`EXDATE`, step-budget guard) |
| `moonbitstack/moondate/interval` | Allen's 13 interval relations, canonical disjoint `IntervalSet`, open `HolidayCalendar`, and `BusinessCalendar` (`add_business_days`, `networkdays`) |
| `moonbitstack/moondate/ical` | RFC 5545 / 7986 `iCalendar` (`VCALENDAR`, `VEVENT`, `VTODO`, `VJOURNAL`, `VFREEBUSY`, `VALARM`, `VTIMEZONE`, 75-octet UTF-8-safe folding, RFC 6868 params, lossless `X-` preservation) |
| `moonbitstack/moondate/jscal` | RFC 8984 `JSCalendar` (`JsEvent`, `JsTask`, `JsGroup`, `PatchObject` JSON-Pointer overrides) and lossless bidirectional `to_ical` / `from_ical` conversion |
| `moonbitstack/moondate/laws` | Z3-proved formal specifications for weekday arithmetic, Hinnant's bijection, DST trichotomy, rounding, TAI monotonicity, Allen converse involution, iCalendar folding, and JSCalendar progress bounds |

```moonbit
let inst = @moondate.Instant::from_unix(1483228800L)
let tai = @scale.TaiInstant::from_instant(inst)
assert_eq(tai.seconds - inst.epoch(), 37L)
let jd = @scale.JulianDate::from_instant(@moondate.Instant::from_unix(946728000L))
assert_eq(jd.day, 2451545L)

let ixdtf = @fmt.parse_ixdtf("2025-07-25T08:00:00+08:00[Asia/Shanghai][!u-ca=chinese]")
assert_eq(ixdtf.cal_date.unwrap().month_code(), "M06L")

let rule = @rrule.RRule::parse("FREQ=YEARLY;BYMONTH=11;BYDAY=TU;BYMONTHDAY=2,3,4,5,6,7,8;COUNT=2")
let utc = @zone.Tz::of(name="UTC", readings=[{ epoch: 0L, offset: 0, is_dst: false, abbrev: "UTC" }])
let start = @zone.ZonedDateTime::from_unix(1704067200L, zone=utc)
assert_eq(rule.all(start).map(z => z.date().to_string()), ["2024-11-05", "2025-11-04"])

let a = @interval.Interval::half_open(@moondate.Instant::from_unix(0L), @moondate.Instant::from_unix(10L))
let b = @interval.Interval::half_open(@moondate.Instant::from_unix(10L), @moondate.Instant::from_unix(20L))
assert_eq(a.allen(b), @interval.Meets)

let cal = @ical.parse("BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Test//EN\r\nBEGIN:VEVENT\r\nUID:e-1\r\nSUMMARY:Review\r\nDTSTART:20261229T090000Z\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n")
let objs = @jscal.from_ical(cal)
assert_eq(objs.length(), 1)
assert_eq(@jscal.to_ical(objs).components.length(), 1)
```

There is no `now()`. Reading the clock is I/O, this package has none, so a caller
passes what its own clock said to `Moment::of_epoch`.

This package never reads a file and never reads a clock. A zone database is a file,
and it is in `zone/` and `tzdata/` for the callers who need one.

## Licence

Apache-2.0. See [LICENSE](LICENSE).
