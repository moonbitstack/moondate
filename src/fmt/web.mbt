// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub using @moondate {asn1, http}

///|
/// Format `moment` as an RFC 9110 §5.6.7 HTTP IMF-fixdate (`Sun, 06 Nov 1994 08:49:37 GMT`).
pub fn http_text(moment : @moondate.Moment) -> String raise @moondate.Refused {
  moment.http_text()
}

///|
/// Format `moment` as a DER ITU-T X.680 ASN.1 GeneralizedTime (`YYYYMMDDHHMMSSZ`).
pub fn asn1_text(moment : @moondate.Moment) -> String raise @moondate.Refused {
  moment.asn1_text()
}
