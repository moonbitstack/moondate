// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 8984 PatchObject and RFC 6901 JSON Pointer application.

///|
/// Construct a `PatchObject`.
pub fn PatchObject::new(
  patches~ : Map[String, @json.Json] = Map([]),
) -> PatchObject {
  { patches, }
}

///|
/// Unescape a single RFC 6901 reference token (`~1` -> `/`, `~0` -> `~`).
pub fn unescape_pointer(token : StringView) -> String {
  let chars : Array[Char] = []
  for ch in token {
    chars.push(ch)
  }
  let buf = StringBuilder()
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '~' && i + 1 < chars.length() {
      if chars[i + 1] == '1' {
        buf.write_char('/')
        i = i + 2
      } else if chars[i + 1] == '0' {
        buf.write_char('~')
        i = i + 2
      } else {
        buf.write_char(chars[i])
        i = i + 1
      }
    } else {
      buf.write_char(chars[i])
      i = i + 1
    }
  }
  buf.to_string()
}

///|
/// Escape a single RFC 6901 reference token (`~` -> `~0`, `/` -> `~1`).
pub fn escape_pointer(token : StringView) -> String {
  let buf = StringBuilder()
  for ch in token {
    if ch == '~' {
      buf.write_string("~0")
    } else if ch == '/' {
      buf.write_string("~1")
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
/// Split an RFC 8984 patch key (JSON Pointer without leading `/`) into decoded
/// reference tokens.
pub fn split_pointer(pointer : StringView) -> Array[String] raise Refused {
  let raw = pointer.to_owned()
  if raw.length() == 0 {
    raise BadPatch("empty JSON pointer")
  }
  let clean = if raw.has_prefix("/") { raw[1:].to_owned() } else { raw }
  let parts : Array[String] = []
  let cur = StringBuilder()
  for ch in clean {
    if ch == '/' {
      parts.push(unescape_pointer(cur.to_string()))
      cur.reset()
    } else {
      cur.write_char(ch)
    }
  }
  parts.push(unescape_pointer(cur.to_string()))
  parts
}

///|
fn clone_json(v : @json.Json) -> @json.Json {
  match v {
    Object(m) => {
      let copy : Map[String, @json.Json] = Map([])
      m.each(fn(k, val) { copy[k] = clone_json(val) })
      Json::object(copy)
    }
    Array(arr) => {
      let copy : Array[@json.Json] = []
      for item in arr {
        copy.push(clone_json(item))
      }
      Json::array(copy)
    }
    _ => v
  }
}

///|
fn set_at_path(
  root : Map[String, @json.Json],
  tokens : Array[String],
  idx : Int32,
  value : @json.Json,
) -> Unit raise Refused {
  let key = tokens[idx]
  if idx == tokens.length() - 1 {
    match value {
      Null => root.remove(key)
      _ => root[key] = clone_json(value)
    }
    return
  }
  let next_map : Map[String, @json.Json] = match root.get(key) {
    Some(Object(m)) => m
    None =>
      match value {
        Null => return
        _ => {
          let m : Map[String, @json.Json] = Map([])
          root[key] = Json::object(m)
          m
        }
      }
    Some(_) => raise BadPatch("cannot traverse non-object at token: " + key)
  }
  set_at_path(next_map, tokens, idx + 1, value)
}

///|
/// Apply an RFC 8984 `PatchObject` onto a JSON object (non-mutating copy).
/// Setting a target pointer to `Json::null()` deletes that property.
pub fn apply_patch(
  doc : @json.Json,
  patch : PatchObject,
) -> @json.Json raise Refused {
  let cloned = clone_json(doc)
  let root = match cloned {
    Object(m) => m
    _ => raise BadPatch("patch target must be a JSON object")
  }
  let mut err : Refused? = None
  patch.patches.each(fn(ptr, val) {
    if err is None {
      let tokens = split_pointer(ptr) catch {
        e => {
          err = Some(e)
          return
        }
      }
      set_at_path(root, tokens, 0, val) catch {
        e => err = Some(e)
      }
    }
  })
  match err {
    Some(e) => raise e
    None => Json::object(root)
  }
}
