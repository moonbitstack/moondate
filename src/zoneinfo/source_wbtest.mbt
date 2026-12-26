// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "closure-injected zoneinfo Loader implements TzSource without OS FS" {
  let mut env_val : String? = None
  let loader = Loader::new(read_bytes=path => raise Missing(path~), get_env=key => {
    if key == "TZ" {
      env_val
    } else {
      None
    }
  })
  // Unset TZ + missing /etc/localtime raises Unset deterministically (never silently UTC!)
  let unset_ok = try {
    let _ = loader.system()
    false
  } catch {
    Unset => true
    _ => false
  }
  assert_true(unset_ok)
  // Explicit TZ=EST5EDT rule resolves cleanly without any filesystem access
  env_val = Some("EST5EDT,M3.2.0/2,M11.1.0/2")
  let local_tz = loader.system()
  assert_eq(local_tz.offset(1700000000L), -18000)
  // Empty TZ="" explicitly means UTC
  env_val = Some("")
  assert_eq(loader.system().offset(1700000000L), 0)
  // Polymorphic &TzSource dispatch works via closure-injected Loader
  let src : &@zone.TzSource = loader
  assert_eq(src.find_zone("No/SuchZone"), None)
}
