// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

// RFC 7529 non-Gregorian `RSCALE` + `SKIP` expansion using `moondate/cal`.

///|
fn expand_yearly_rscale(
  rule : RRule,
  cal : @cal.Calendar,
  era : String,
  cal_year : Int32,
  start_cal : @cal.CalDate,
) -> Array[@moondate.Date] {
  let months : Array[MonthSpec] = if rule.bymonth.length() > 0 {
    rule.bymonth
  } else {
    let mc = start_cal.month_code()
    let leap = mc.has_suffix("L")
    let num = (mc[1].to_int() - 48) * 10 + (mc[2].to_int() - 48)
    [{ month: num, leap, }]
  }
  let days : Array[Int32] = if rule.bymonthday.length() > 0 {
    rule.bymonthday
  } else {
    [start_cal.day]
  }
  let raw : Array[@moondate.Date] = []
  for ms in months {
    let code = "M" + pad2(ms.month) + (if ms.leap { "L" } else { "" })
    match resolve_cal_month(cal, era, cal_year, code, ms, rule.skip) {
      None => ()
      Some((resolved_y, resolved_code, shifted_to_first)) => {
        let mlen = cal_month_length(cal, era, resolved_y, resolved_code)
        if mlen <= 0 {
          continue
        }
        for raw_d in days {
          let d = if shifted_to_first {
            1
          } else if raw_d > 0 {
            raw_d
          } else {
            mlen + 1 + raw_d
          }
          match
            resolve_cal_day(
              cal,
              era,
              resolved_y,
              resolved_code,
              d,
              mlen,
              rule.skip,
            ) {
            Some(dt) => raw.push(dt)
            None => ()
          }
        }
      }
    }
  }
  let out : Array[@moondate.Date] = []
  for dt in raw {
    if rule.byday.length() == 0 || matches_byday_plain(rule.byday, dt) {
      out.push(dt)
    }
  }
  sort_unique_dates(out)
}

///|
fn resolve_cal_day(
  cal : @cal.Calendar,
  era : String,
  cal_year : Int32,
  code : String,
  d : Int32,
  mlen : Int32,
  skip : Skip,
) -> @moondate.Date? {
  if d >= 1 && d <= mlen {
    return Some(
      @cal.CalDate::from_month_code(cal, era, cal_year, code, d).to_iso(),
    ) catch {
      _ => None
    }
  }
  if d > mlen {
    match skip {
      Omit => None
      Backward =>
        Some(
          @cal.CalDate::from_month_code(cal, era, cal_year, code, mlen).to_iso(),
        ) catch {
          _ => None
        }
      Forward =>
        Some(
          @cal.CalDate::from_month_code(cal, era, cal_year, code, mlen)
          .to_iso()
          .plus_days(1),
        ) catch {
          _ => None
        }
    }
  } else {
    None
  }
}

///|
fn resolve_cal_month(
  cal : @cal.Calendar,
  era : String,
  cal_year : Int32,
  code : String,
  ms : MonthSpec,
  skip : Skip,
) -> (Int32, String, Bool)? {
  let exists = try {
    let _ = @cal.CalDate::from_month_code(cal, era, cal_year, code, 1)
    true
  } catch {
    _ => false
  }
  if exists {
    return Some((cal_year, code, false))
  }
  match skip {
    Omit => None
    Backward => {
      let back_code = if ms.leap { "M" + pad2(ms.month) } else { "M12" }
      Some((cal_year, back_code, false))
    }
    Forward =>
      if ms.month >= 12 {
        Some((cal_year + 1, "M01", true))
      } else {
        Some((cal_year, "M" + pad2(ms.month + 1), true))
      }
  }
}

///|
fn cal_month_length(
  cal : @cal.Calendar,
  era : String,
  cal_year : Int32,
  code : String,
) -> Int32 {
  for d = 31; d >= 1; d = d - 1 {
    let ok = try {
      let _ = @cal.CalDate::from_month_code(cal, era, cal_year, code, d)
      true
    } catch {
      _ => false
    }
    if ok {
      return d
    }
  }
  0
}
