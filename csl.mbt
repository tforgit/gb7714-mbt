///|
fn scalar(value : Json) -> String {
  match value {
    String(s) => compact(s)
    Number(_, ..) => value.stringify()
    Array([String(s), ..]) => compact(s)
    _ => ""
  }
}

///|
fn prop(obj : Json, key : String) -> String {
  if obj is Object(o) && o.get(key) is Some(v) {
    scalar(v)
  } else {
    ""
  }
}

///|
fn csl_date(obj : Json, warn : (String) -> Unit) -> String {
  if obj is Object(o) && o.get("date-parts") is Some(value) {
    guard value is Array([Array(parts), ..]) &&
      !parts.is_empty() &&
      parts.length() <= 3 else {
      warn("date-parts 应含年、可选月和日")
      return ""
    }
    let out : Array[String] = []
    for i, part in parts {
      if !(part is Number(_, ..) || part is String(_)) || scalar(part) == "" {
        warn("date-parts 含空值或错误类型")
        return ""
      }
      let s = scalar(part)
      out.push(if i > 0 && s.length() == 1 { "0" + s } else { s })
    }
    return out.join("-")
  }
  for key in ["raw", "literal"] {
    let s = prop(obj, key)
    if s != "" {
      return s
    }
  }
  scalar(obj)
}

///|
fn csl_author(a : Json, mode : NameMode) -> String {
  let literal = prop(a, "literal")
  if literal != "" {
    return literal
  }
  if a is String(s) {
    return compact(s)
  }
  let family = compact(
    prop(a, "non-dropping-particle") + " " + prop(a, "family"),
  )
  compact(personal(family, prop(a, "given"), mode) + " " + prop(a, "suffix"))
}

///|
pub fn parse_csl(
  text : String,
  standard~ : StandardVersion = Gb2015,
) -> Library {
  parse_sources([{ name: "", kind: Csl, text, }], standard~)
}

///|
fn Library::read_csl(lib : Library, text : String, prefix : String) -> Unit {
  let root = @json.parse(
    text.trim_start(chars="\uFEFF"),
    reject_duplicate_keys=true,
    preserve_number_repr=true,
  ) catch {
    e => {
      lib.warn(prefix + "JSON", "", "syntax", e.to_string())
      return
    }
  }
  let items = match root {
    Array(a) => a
    Object(_) => [root]
    _ => []
  }
  if items.is_empty() {
    lib.warn(
      prefix + "JSON",
      "",
      "invalid-record",
      "需要非空 CSL 数组或单条对象",
    )
  }
  for i, obj in items {
    let source = prefix + "item \{i+1}"
    guard obj is Object(data) else {
      lib.warn(source, "", "invalid-record", "条目必须是对象")
      continue
    }
    let key = prop(obj, "id")
    let fields : Map[String, String] = Map([])
    for k, v in data {
      fields[k.to_lower()] = if k == "issued" ||
        k == "accessed" ||
        (
          lib.standard == Gb2025 &&
          ["modified", "updated", "created", "event-date"].contains(k)
        ) {
        csl_date(v, msg => lib.warn(source, key, "invalid-date", k + " " + msg))
      } else {
        scalar(v)
      }
    }
    let mode = name_mode(lib.standard, fields)
    fn contributors(role : String) -> NameList {
      let authors : Array[String] = []
      if data.get(role) is Some(Array(names)) {
        for a in names {
          let name = csl_author(a, mode)
          if name != "" {
            authors.push(name)
          } else {
            lib.warn(source, key, "invalid-name", "姓名为空")
          }
        }
      } else if data.get(role) is Some(_) {
        lib.warn(source, key, "invalid-name", "字段 \{role} 应为数组")
      }
      { people: authors, more: false, }
    }
    lib.add(
      prop(obj, "type"),
      key,
      source,
      contributors("author"),
      contributors("editor"),
      contributors("container-author"),
      contributors("translator"),
      fields,
    )
  }
}
