// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 8984 JSCalendar enum/primitive JSON helpers, parse entry, and trait impls.

///|
fn status_to_str(s : Status) -> String {
  match s {
    Tentative => "tentative"
    Confirmed => "confirmed"
    Cancelled => "cancelled"
    NeedsAction => "needs-action"
    InProcess => "in-process"
    Completed => "completed"
    Failed => "failed"
    Custom(c) => c
  }
}

///|
fn str_to_status(s : String) -> Status {
  match s.to_lower() {
    "tentative" => Tentative
    "confirmed" => Confirmed
    "cancelled" | "canceled" => Cancelled
    "needs-action" => NeedsAction
    "in-process" => InProcess
    "completed" => Completed
    "failed" => Failed
    _ => Custom(s)
  }
}

///|
fn privacy_to_str(p : Privacy) -> String {
  match p {
    Public => "public"
    Private => "private"
    Secret => "secret"
    Custom(c) => c
  }
}

///|
fn str_to_privacy(s : String) -> Privacy {
  match s.to_lower() {
    "public" => Public
    "private" => Private
    "secret" | "confidential" => Secret
    _ => Custom(s)
  }
}

///|
fn fb_to_str(f : FreeBusyStatus) -> String {
  match f {
    Free => "free"
    Busy => "busy"
    Custom(c) => c
  }
}

///|
fn str_to_fb(s : String) -> FreeBusyStatus {
  match s.to_lower() {
    "free" => Free
    "busy" => Busy
    _ => Custom(s)
  }
}

///|
fn rel_to_str(r : Relation) -> String {
  match r {
    First => "first"
    Next => "next"
    Child => "child"
    Parent => "parent"
    Custom(c) => c
  }
}

///|
fn str_to_rel(s : String) -> Relation {
  match s.to_lower() {
    "first" => First
    "next" => Next
    "child" => Child
    "parent" => Parent
    _ => Custom(s)
  }
}

///|
fn jstr(s : String) -> @json.Json {
  Json::string(s)
}

///|
fn opt_str(m : Map[String, @json.Json], k : String, v : String?) -> Unit {
  match v {
    Some(s) => m[k] = jstr(s)
    None => ()
  }
}

///|
fn opt_int(m : Map[String, @json.Json], k : String, v : Int32?) -> Unit {
  match v {
    Some(n) => m[k] = Json::number(n.to_double())
    None => ()
  }
}

///|
fn get_str(m : Map[String, @json.Json], k : String) -> String? {
  match m.get(k) {
    Some(String(s)) => Some(s)
    _ => None
  }
}

///|
fn get_int(m : Map[String, @json.Json], k : String) -> Int32? {
  match m.get(k) {
    Some(Number(n, ..)) => Some(n.to_int())
    _ => None
  }
}

///|
fn get_str_arr(m : Map[String, @json.Json], k : String) -> Array[String] {
  let out : Array[String] = []
  match m.get(k) {
    Some(Array(arr)) =>
      for item in arr {
        match item {
          String(s) => out.push(s)
          _ => ()
        }
      }
    Some(Object(obj)) =>
      obj.each(fn(key, val) {
        match val {
          True => out.push(key)
          _ => ()
        }
      })
    _ => ()
  }
  out
}

///|
/// Serialize a `JsObject` to a JSON string.
pub fn JsObject::to_json_string(self : JsObject) -> String {
  self.to_json().stringify()
}

///|
/// Parse a JSON string into a `JsObject`.
pub fn parse(input : StringView) -> JsObject raise Refused {
  let json = @json.parse(input) catch { e => raise Malformed(e.to_string()) }
  JsObject::from_json_value(json)
}

///|
pub impl @json.ToJson for JsObject with fn to_json(self) {
  self.to_json()
}

///|
pub impl @json.FromJson for JsObject with fn from_json(json, path) {
  JsObject::from_json_value(json) catch {
    e => raise @json.JsonDecodeError((path, e.to_string()))
  }
}
