// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Why a zone could not be read from this machine.
///
/// The files here fail in ways a database compiled into the program cannot: the
/// file is not there, the file is there and unreadable, the environment names
/// something that is neither a zone nor a rule, and a machine may name nothing at
/// all. Each says which, and the reader is left to decide what to do about it.
#derive(Eq, Debug)
pub suberror Refused {
  /// No file at that path.
  Missing(path~ : String)
  /// A file that is there and could not be read. `said` is what the filesystem
  /// said, which is the only thing that distinguishes a permission problem from a
  /// directory that is really a directory.
  Unreadable(path~ : String, said~ : String)
  /// Bytes that are not a TZif file, or a `TZ` that is not a POSIX rule.
  BadZone(@zone.Refused)
  /// Neither `TZ` nor `/etc/localtime` says what this machine's zone is.
  Unset
}

///|
pub impl Show for Refused with fn output(self, logger) {
  match self {
    Missing(path~) => logger.write_string("no such file: \{path}")
    Unreadable(path~, said~) =>
      logger.write_string("could not read \{path}: \{said}")
    BadZone(e) => logger.write_string(e.to_string())
    Unset =>
      logger.write_string(
        "this machine names no zone: TZ is unset and /etc/localtime is not there",
      )
  }
}

///|
pub extend Refused with Debug::{to_repr}

///|
pub extend Refused with Show::{to_string, output}

///|
pub extend Refused with Eq::{not_equal, equal}

///|
let beginning : Int64 = -9223372036854775808L

///|
/// A dependency-injected TZif & `TZ` rule loader implementing [`@zone.TzSource`].
///
/// Supplying `read_bytes` and `get_env` closures decouples TZif directory and
/// `TZ` resolution from the host operating system, enabling pure in-memory or
/// virtual-filesystem time-zone loading on Wasm and JS targets.
pub(all) struct Loader {
  read_bytes : (String) -> Bytes raise Refused
  get_env : (String) -> String?
  default_dir : String
}

///|
/// Build a closure-injected `Loader` with no implicit host OS access.
pub fn Loader::new(
  read_bytes~ : (String) -> Bytes raise Refused,
  get_env~ : (String) -> String? = _ => None,
  default_dir~ : String = "/usr/share/zoneinfo",
) -> Loader {
  { read_bytes, get_env, default_dir, }
}

///|
/// The directory this loader resolves zone names under (`TZDIR` or `default_dir`).
pub fn Loader::directory(self : Loader) -> String {
  match (self.get_env)("TZDIR") {
    Some(dir) if dir != "" => dir
    _ => self.default_dir
  }
}

///|
/// Read a TZif file at `path` through the injected byte reader.
pub fn Loader::open(
  self : Loader,
  path : StringView,
  name~ : String = "",
) -> @zone.Tz raise Refused {
  let file = path.to_owned()
  let bytes = (self.read_bytes)(file)
  let filed_as = if name == "" { file } else { name }
  @zone.Tz::parse(bytes, name=filed_as) catch {
    e => raise BadZone(e)
  }
}

///|
/// Read the zone named `name` from [`Loader::directory`].
pub fn Loader::named(
  self : Loader,
  name : StringView,
) -> @zone.Tz raise Refused {
  let wanted = name.to_owned()
  self.open(self.directory() + "/" + wanted, name=wanted)
}

///|
/// Resolve the system zone using `TZ` from the injected environment reader,
/// falling back to `/etc/localtime`, and raising `Unset` if neither exists.
pub fn Loader::system(self : Loader) -> @zone.Tz raise Refused {
  match (self.get_env)("TZ") {
    Some(text) => self.from_text(text)
    None =>
      self.open("/etc/localtime") catch {
        Missing(_) => raise Unset
        e => raise e
      }
  }
}

///|
fn Loader::from_text(self : Loader, text : String) -> @zone.Tz raise Refused {
  let written = if text.length() > 0 && text[0].unsafe_to_char() == ':' {
    text[1:].to_owned()
  } else {
    text
  }
  if written == "" {
    return from_rule("UTC0", "UTC")
  }
  if written[0].unsafe_to_char() == '/' {
    return self.open(written)
  }
  let from_file : @zone.Tz? = Some(self.named(written)) catch {
    Missing(_) | Unreadable(_) => None
    e => raise e
  }
  match from_file {
    Some(tz) => tz
    None => from_rule(written, written)
  }
}

///|
pub impl @zone.TzSource for Loader with fn load_zone(self, name) {
  let wanted = name.to_owned()
  self.named(wanted) catch {
    Missing(_) => raise @zone.Unknown(name=wanted)
    Unreadable(path~, said~) =>
      raise @zone.Malformed(kind="unreadable " + path + ": " + said, at=0)
    BadZone(e) => raise e
    Unset => raise @zone.Unknown(name=wanted)
  }
}

///|
pub impl @zone.TzSource for Loader with fn find_zone(self, name) {
  Some(self.load_zone(name)) catch {
    _ => None
  }
}

///|
pub impl @zone.TzSource for Loader with fn list_zones(_self) {
  []
}

///|
pub extend Loader with @zone.TzSource::{load_zone, find_zone, list_zones}

///|
/// `@zone.TzSource` implementation backed by the host machine's zoneinfo
/// directory (`/usr/share/zoneinfo` or `TZDIR`).
#derive(Default, Eq, Debug)
pub(all) struct SystemTzSource {}

///|
pub extend SystemTzSource with Debug::{to_repr}

///|
pub extend SystemTzSource with Eq::{not_equal, equal}

///|
pub extend SystemTzSource with Default::{default}

///|
/// Singleton [`SystemTzSource`] handle for passing to generic `&@zone.TzSource`
/// consumers.
pub let source : SystemTzSource = SystemTzSource::{ }

///|
pub impl @zone.TzSource for SystemTzSource with fn load_zone(_self, name) {
  host_loader().load_zone(name)
}

///|
pub impl @zone.TzSource for SystemTzSource with fn find_zone(_self, name) {
  host_loader().find_zone(name)
}

///|
pub impl @zone.TzSource for SystemTzSource with fn list_zones(_self) {
  []
}

///|
pub extend SystemTzSource with @zone.TzSource::{
  load_zone,
  find_zone,
  list_zones,
}

///|
/// The directory the zones are filed in.
///
/// `TZDIR` when the environment names one, and `/usr/share/zoneinfo` otherwise,
/// which is where the IANA release is installed on every system that has one. A
/// machine that keeps them elsewhere — a container with a copy in the image, a
/// program that carries its own — says so with `TZDIR`.
pub fn directory() -> String {
  host_loader().directory()
}

///|
/// A zone read from the TZif file at `path`.
///
///     let tz = @zoneinfo.open("/etc/localtime")
///     tz.abbrev(1790058605)          // EDT, on a machine set to New York
///
/// `name` is what the zone is filed under, and the path is what it is filed under
/// by default: a TZif file carries no name of its own, so the only name there is
/// is the one it was found by. [`named`] passes the zone's name instead.
pub fn open(path : StringView, name~ : String = "") -> @zone.Tz raise Refused {
  host_loader().open(path, name~)
}

///|
/// The zone filed under `name` in [`directory`], which is what a zone name means
/// to the system: `Asia/Shanghai`, `America/New_York`, `Etc/UTC`.
pub fn named(name : StringView) -> @zone.Tz raise Refused {
  host_loader().named(name)
}

///|
/// The zone this machine is set to.
///
/// What `TZ` says, and `/etc/localtime` when it says nothing — the two answers
/// every other library's `localtime` gives, in that order:
///
/// - `TZ` unset: the file at `/etc/localtime`, which is how a system states its
///   zone to everything that asks.
/// - `TZ` empty: UTC, which POSIX says outright rather than by omission.
/// - `TZ` a name, with or without the leading `:` glibc allows: the file of that
///   name in [`directory`].
/// - `TZ` a path, starting at `/`: that file, wherever it is.
/// - `TZ` anything else: a POSIX TZ rule, which is how `CST-8` and
///   `EST5EDT,M3.2.0,M11.1.0` are written and how a container states a zone
///   without carrying a database.
///
/// A machine that names nothing is `Unset` rather than UTC. Guessing UTC is how a
/// program silently writes timestamps eight hours out; a caller that wants UTC can
/// say so, and a machine whose `TZ` is empty has said it.
pub fn system() -> @zone.Tz raise Refused {
  host_loader().system()
}

///|
fn from_rule(text : String, name : String) -> @zone.Tz raise Refused {
  let rule = @zone.Rule::parse(text) catch { e => raise BadZone(e) }
  let opening : @zone.Reading = {
    epoch: beginning,
    offset: rule.std_offset,
    is_dst: false,
    abbrev: rule.std_abbrev,
  }
  @zone.Tz::of(name~, readings=[opening], rule~)
}
