///|
/// GB/T 7714-2025 tables 10, 11, 14 and 15. A URL alone does not imply
/// that the visit date belongs in a reference.
fn needs_visit(e : Entry) -> Bool {
  e.kind is (Web | Dataset | Preprint)
}

///|
/// Tables in section 8 distinguish mandatory from "if present" metadata.
/// Do not infer a missing conditional element from an empty export field.
fn Library::check_2025(lib : Library, e : Entry) -> Unit {
  fn warn(code : String, msg : String) -> Unit {
    lib.warn(e.source, e.key, code, msg)
  }
  fn require(name : String) -> Unit {
    if e.field(name) == "" {
      warn("missing", "缺少 \{name}")
    }
  }
  require("title")
  match e.kind {
    Standard => require("number")
    Patent => {
      if e.authors.is_empty() {
        warn("missing", "缺少专利申请者或所有者")
      }
      require("number")
    }
    Thesis => require("publisher")
    Chapter => require("container")
    MapSheet =>
      if e.field("url") == "" && e.field("carrier") == "" {
        require("dimensions")
      }
    Periodical => {
      let end = e.field("endyear")
      if end != "" && (year_of(end) != end || end < e.field("year")) {
        warn("invalid-date", "请核对终止年 " + end)
      }
    }
    _ => ()
  }
  let medium = e.field("carrier")
  if medium != "" || needs_visit(e) {
    require("url")
  }
  if needs_visit(e) {
    if medium != "" && medium != "OL" && e.kind != Dataset {
      warn("invalid-carrier", "网站、网页、预印本应使用 OL 载体")
    }
    require("accessed")
    let visit = e.field("accessed")
    if visit != "" && !valid_date(visit, true) {
      warn("invalid-date", "请核对 accessed 日期 " + visit)
    }
  }
  let date = e.field("date")
  if date != "" {
    if !valid_date(date, false) {
      warn("invalid-date", "请核对 date 日期 " + date)
    } else if date.length() != 10 &&
      (
        e.kind is (Patent | Report | Web | Preprint | Newspaper | Archive) ||
        (e.kind == Dataset && date.length() != 4) ||
        online_first(e)
      ) {
      warn("incomplete-date", "请提供完整年月日 YYYY-MM-DD")
    }
  }
}

///|
fn online_first(e : Entry) -> Bool {
  e.kind == Journal &&
  e.field("url") != "" &&
  e.field("volume") == "" &&
  e.field("issue") == "" &&
  e.field("pages") == ""
}

///|
/// Normalize only a supplied prefix, preserving the case of the identifier.
fn labeled_pid(label : String, raw : String) -> String {
  let prefix = label + ":"
  let resolved = if label == "CSTR" &&
    raw.to_lower().has_prefix("https://cstr.cn/") {
    raw["https://cstr.cn/".length():].split("?").next().unwrap_or("").to_owned()
  } else {
    raw
  }
  let value = if resolved.to_upper().has_prefix(prefix) {
    resolved[prefix.length():].trim().to_owned()
  } else {
    resolved
  }
  if value == "" {
    ""
  } else {
    prefix + value
  }
}

///|
/// Require a whole identifier: CSTR:123.4 must not match CSTR:123.40.
fn embeds_pid(url : String, pid : String) -> Bool {
  if url == "" {
    return false
  }
  let normalized = url
    .to_lower()
    .replace_all(old="%3a", new=":")
    .replace_all(old="%2f", new="/")
  let token = pid.to_lower()
  for prefix in ["/", "="] {
    if normalized.split_once(prefix + token) is Some((_, rest)) &&
      (
        rest == "" ||
        rest.has_prefix("?") ||
        rest.has_prefix("#") ||
        rest.has_prefix("&") ||
        rest.has_prefix("/")
      ) {
      return true
    }
  }
  false
}

///|
fn append_pids(text : String, e : Entry) -> String {
  let url = e.field("url")
  let mut body = text
  for name in ["cstr", "urn"] {
    let pid = e.field(name)
    if pid == "" || embeds_pid(url, pid) {
      continue
    }
    if name == "cstr" &&
      (
        url.to_lower().has_prefix("https://cstr.cn/") ||
        url.to_lower().has_prefix("http://cstr.cn/")
      ) &&
      embeds_pid(url, pid[5:].to_owned()) {
      continue
    }
    body = sentence(body) + " " + pid
  }
  body
}

///|
/// Accept explicit genre or an arXiv export with an identifier. A bare DOI
/// or the presence of an eprint alone does not make a paper a preprint.
fn is_preprint(f : Map[String, String]) -> Bool {
  let genre = first(f, ["genre", "entrysubtype"]).to_lower()
  genre == "preprint" ||
  genre == "预印本" ||
  (
    first(f, ["journal", "journaltitle", "container-title"]) == "" &&
    first(f, ["archiveprefix", "eprinttype"]).to_lower() == "arxiv" &&
    first(f, ["eprint"]) != ""
  )
}

///|
fn supplement_2025(
  kind : Kind,
  f : Map[String, String],
  fields : Map[String, String],
) -> Unit {
  match kind {
    Dataset | Preprint => {
      fields["version"] = first(f, ["version", "edition"])
      fields["platform"] = first(f, [
        "platform", "repository", "publisher", "archive", "archiveprefix", "eprinttype",
        "container-title",
      ])
    }
    Archive => {
      fields["number"] = first(f, [
        "archive_location", "archive-location", "call-number", "number",
      ])
      fields["place"] = first(f, [
        "archive-place", "publisher-place", "address", "location",
      ])
      fields["publisher"] = first(f, [
        "archive", "collection", "institution", "publisher",
      ])
    }
    MapSheet => {
      fields["dimensions"] = first(f, ["dimensions", "size"])
      fields["scale"] = first(f, ["scale"])
    }
    Conference | Proceedings =>
      fields["event"] = first(f, ["eventtitle", "event-title", "event"])
    Newspaper =>
      fields["issue"] = first(f, [
        "section", "edition", "number", "issue", "page", "pages",
      ])
    Periodical =>
      for key in ["endyear", "endvolume", "endissue"] {
        fields[key] = first(f, [key])
      }
    _ => ()
  }
}

///|
fn meeting_only(e : Entry) -> Bool {
  e.kind is (Conference | Proceedings) &&
  e.field("container") == "" &&
  e.field("event") != ""
}

///|
fn serial_publication(e : Entry, numeric : Bool) -> String {
  fn part(year : String, volume : String, issue : String) -> String {
    let label = join_parts(year, ", ", volume)
    if issue == "" {
      label
    } else {
      label + "(" + issue + ")"
    }
  }
  let start = part(e.field("year"), e.field("volume"), e.field("issue"))
  let end = part(e.field("endyear"), e.field("endvolume"), e.field("endissue"))
  let span = if start == "" { "" } else { start + "-" + end }
  let years = if !numeric || e.field("year") == "" {
    ""
  } else {
    e.field("year") + "-" + e.field("endyear")
  }
  join_parts(span, ". ", join_parts(imprint(e), ", ", years))
}
