// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "rfc 9557 ixdtf calendar dispatch and critical annotation rules" {
  let jp = @fmt.parse_ixdtf(
    "2026-12-26T14:00:00+09:00[Asia/Tokyo][u-ca=japanese]",
  )
  assert_eq(jp.calendar, Some(@cal.Japanese))
  match jp.cal_date {
    Some(cd) => {
      assert_eq(cd.era, "reiwa")
      assert_eq(cd.era_year, 8)
      assert_eq(cd.month, 12)
      assert_eq(cd.day, 26)
    }
    None => fail("expected Japanese CalDate")
  }
  assert_eq(
    @fmt.format_ixdtf(jp),
    "2026-12-26T14:00:00+09:00[Asia/Tokyo][u-ca=japanese]",
  )
  assert_eq(
    @fmt.format_calendar(jp.moment, @cal.Japanese, critical=true),
    "2026-12-26T14:00:00+09:00[Asia/Tokyo][!u-ca=japanese]",
  )
  // Chinese leap month end-to-end
  let cn = @fmt.parse_ixdtf(
    "2025-07-25T08:00:00+08:00[Asia/Shanghai][!u-ca=chinese]",
  )
  assert_eq(cn.calendar, Some(@cal.Chinese))
  assert_eq(cn.cal_date.unwrap().month_code(), "M06L")
  assert_eq(cn.cal_date.unwrap().day, 1)
  // Hebrew calendar with non-critical unknown annotation preserved/ignored per RFC 9557 §4.1
  let hb = @fmt.parse_ixdtf("2024-02-10T12:00:00Z[u-ca=hebrew][foo=bar]")
  assert_eq(hb.calendar, Some(@cal.Hebrew))
  assert_eq(hb.cal_date.unwrap().month_code(), "M05L")
  assert_eq(hb.annotations.length(), 1)
  assert_eq(hb.annotations[0].key, "foo")
  // Unknown critical [!foo=bar] MUST be rejected per RFC 9557 §4.1
  let reject_crit = try {
    let _ = @fmt.parse_ixdtf("2026-12-26T14:00:00Z[!foo=bar]")
    false
  } catch {
    @moondate.Malformed(_) => true
    _ => false
  }
  assert_true(reject_crit)
  // Unknown critical [!u-ca=unknown] MUST be rejected
  let reject_cal = try {
    let _ = @fmt.parse_ixdtf("2026-12-26T14:00:00Z[!u-ca=unknown]")
    false
  } catch {
    @moondate.Malformed(_) => true
    _ => false
  }
  assert_true(reject_cal)
  // Non-critical unknown [u-ca=mars] is ignored per RFC 9557 §4.1
  let ignore_noncrit_cal = @fmt.parse_ixdtf("2026-12-26T14:00:00Z[u-ca=mars]")
  assert_eq(ignore_noncrit_cal.calendar, None)
}

///|
test "fmt subpackage compiled layout, pattern, strftime, http, asn1" {
  let m = @fmt.parse("2026-12-26T14:05:09Z")
  let cl = @fmt.compile_layout(@fmt.RFC3339)
  assert_eq(cl.format(m), "2026-12-26T14:05:09Z")
  assert_eq(cl.parse("2026-12-26T14:05:09Z"), m)
  let cp = @fmt.compile_pattern("yyyy/MM/dd HH:mm:ss")
  assert_eq(cp.format(m), "2026/12/26 14:05:09")
  let http_s = @fmt.http_text(m)
  assert_eq(http_s, "Sat, 26 Dec 2026 14:05:09 GMT")
  assert_eq(@fmt.http(http_s), m)
  let asn1_s = @fmt.asn1_text(m)
  assert_eq(asn1_s, "20261226140509Z")
  assert_eq(@fmt.asn1(asn1_s), m)
  assert_eq(@fmt.strftime(m, "%Y-%m-%d %H:%M:%S"), "2026-12-26 14:05:09")
}
