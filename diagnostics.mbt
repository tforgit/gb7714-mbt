///|
fn Library::check(lib : Library) -> Unit {
  let keys : Map[String, String] = Map([])
  let dois : Map[String, String] = Map([])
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
    let required = ["title", "year"]
    let extra = match e.kind {
      Journal => ["container", "volume", "pages"]
      Conference => ["container", "place", "publisher", "pages"]
      Book | Thesis | Report => ["place", "publisher"]
      Standard => ["number", "place", "publisher"]
      Patent => ["number"]
      Web => ["url"]
      Other => []
    }
    required.append(extra)
    if e.kind == Web || e.field("url") != "" {
      required.push("accessed")
    }
    if e.key == "" {
      warn("missing", "缺少 key/id")
    }
    if e.authors.is_empty() {
      warn("missing", "缺少 author")
    }
    for name in required {
      if e.field(name) == "" {
        warn("missing", "缺少 \{name}")
      }
    }
    if e.kind == Patent && e.field("date").length() < 10 {
      warn("incomplete-date", "专利公告日应包含年月日")
    }
    index(keys, e.key, "duplicate-key")
    index(dois, e.field("doi").to_lower(), "duplicate-doi")
    let title = e.field("title").to_lower()
    let year = e.field("year")
    if title != "" && year != "" {
      index(titles, title + "|" + year, "duplicate-title-year")
    }
  }
}
