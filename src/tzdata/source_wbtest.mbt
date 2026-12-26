// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "embedded tzdata source satisfies TzSource LSP parity with MemoryTzSource" {
  let embedded : &@zone.TzSource = source
  let ny = embedded.load_zone("America/New_York")
  let mem = @zone.MemoryTzSource::of([ny])
  let mem_src : &@zone.TzSource = mem
  let from_mem = mem_src.load_zone("america/new_york")
  assert_eq(ny.at(1700000000L), from_mem.at(1700000000L))
  assert_eq(ny.at(1772955000L), from_mem.at(1772955000L))
  assert_true(embedded.list_zones().contains("Asia/Shanghai"))
  assert_eq(embedded.find_zone("Not/AZone"), None)
}
