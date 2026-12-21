///|
fn Library::check(lib : Library) -> Unit {
  let keys : Map[String, String] = Map([])
  let dois : Map[String, String] = Map([])
  let pids : Map[String, String] = Map([])
  let titles : Map[String, String] = Map([])
  for e in lib.entries {
    fn warn(code : String, msg : String) -> Unit {
      lib.warn(e.source, e.key, code, msg)
    }
    fn index(
      seen : Map[String, String],
      value : String,
      code : String,
    ) -> Unit {
      if value == "" {
        return
      }
      if seen.get(value) is Some(prev) {
        warn(code, "与 \{prev} 重复，请核对")
      } else {
        seen[value] = "\{e.source} (\{e.key})"
      }
    }
    if e.key == "" {
      warn("missing", "缺少 key/id")
    }
    if lib.standard == Gb2025 {
      lib.check_2025(e)
      for name in ["cstr", "urn"] {
        if e.fields.get(name) is Some(pid) {
          index(pids, pid, "duplicate-" + name)
        }
      }
    } else {
      let required = ["title", "year"]
      let extra = match e.kind {
        Journal => ["container", "pages"]
        Chapter | Conference => ["container", "place", "publisher", "pages"]
        Book | Thesis | Report | Proceedings => ["place", "publisher"]
        Standard => ["number", "place", "publisher"]
        Patent => ["number"]
        Web => ["url"]
        _ => []
      }
      required.append(extra)
      if e.kind == Web || e.field("url") != "" {
        required.push("accessed")
      }
      if e.authors.is_empty() {
        warn("missing", "缺少 author")
      }
      for name in required {
        if (name == "place" || name == "publisher") && e.field("url") != "" {
          continue
        }
        if e.field(name) == "" {
          warn("missing", "缺少 \{name}")
        }
      }
      if e.kind == Journal && e.field("volume") == "" && e.field("issue") == "" {
        warn("missing", "缺少 volume 或 issue")
      }
      for field in ["date", "accessed"] {
        let value = e.field(field)
        if value != "" && !valid_date(value, field == "accessed") {
          warn("invalid-date", "请核对 " + field + " 日期 " + value)
        }
      }
      if e.kind == Patent && e.field("date").length() < 10 {
        warn("incomplete-date", "专利公告日应包含年月日")
      }
      if e.kind == Web &&
        e.field("date").length() > 4 &&
        e.field("date").length() < 10 {
        warn("incomplete-date", "网页更新日应包含年月日")
      }
    }
    index(keys, e.key, "duplicate-key")
    if e.field("doi") != "" && plausible_doi(e.field("doi")) {
      index(dois, e.field("doi").to_lower(), "duplicate-doi")
    }
    let title = e.field("title").to_lower()
    let year = e.field("year")
    if title != "" && year != "" {
      index(titles, title + "|" + year, "duplicate-title-year")
    }
  }
}

///|
/// Publication dates can be partial. Access dates must identify a calendar day.
fn valid_date(s : String, full : Bool) -> Bool {
  let parts = s.split("-").collect()
  if parts.length() > 3 || (full && parts.length() != 3) {
    return false
  }
  let values : Array[Int32] = []
  for i, part in parts {
    let width = if i == 0 { 4 } else { 2 }
    if part.length() != width {
      return false
    }
    let mut n = 0
    for c in part {
      if !c.is_ascii_digit() {
        return false
      }
      n = n * 10 + (c.to_int() - 48)
    }
    if n == 0 {
      return false
    }
    values.push(n)
  }
  if values.length() < 2 {
    return true
  }
  let month = values[1]
  if month > 12 {
    return false
  }
  if values.length() == 2 {
    return true
  }
  let y = values[0]
  let leap = y % 4 == 0 && (y % 100 != 0 || y % 400 == 0)
  let days = match month {
    2 => if leap { 29 } else { 28 }
    4 | 6 | 9 | 11 => 30
    _ => 31
  }
  values[2] <= days
}
