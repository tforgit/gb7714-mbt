///|
/// GB/T 7714-2025 tables 10, 11, 14 and 15. A URL alone does not imply
/// that the visit date belongs in a reference.
fn needs_visit(e : Entry) -> Bool {
  e.kind == Web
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
    _ => ()
  }
  let medium = e.field("carrier")
  if medium == "OL" || needs_visit(e) {
    require("url")
  }
  if needs_visit(e) {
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
      (e.kind is (Patent | Report | Web) || online_first(e)) {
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
  let value = if raw.to_upper().has_prefix(prefix) {
    raw[prefix.length():].trim().to_owned()
  } else {
    raw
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
    let value = e.field(name)
    if value == "" {
      continue
    }
    let pid = labeled_pid(name.to_upper(), value)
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
