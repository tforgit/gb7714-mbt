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
fn date_part(part : Json) -> String {
  guard part is Array(parts) && !parts.is_empty() && parts.length() <= 3 else {
    return ""
  }
  let out : Array[String] = []
  for i, x in parts {
    if !(x is Number(_, ..) || x is String(_)) {
      return ""
    }
    let s = scalar(x)
    if s == "" {
      return ""
    }
    out.push(if i > 0 && s.length() == 1 { "0" + s } else { s })
  }
  out.join("-")
}

///|
fn csl_date(
  obj : Json,
  warn : (String) -> Unit,
  end_date : (String) -> Unit,
) -> String {
  if obj is Object(o) && o.get("date-parts") is Some(value) {
    guard value is Array(dates) && !dates.is_empty() && dates.length() <= 2 else {
      warn("date-parts 需要一组日期或两组起止日期")
      return ""
    }
    let start = date_part(dates[0])
    if start == "" {
      warn("date-parts 应含年、可选月和日")
      return ""
    }
    if dates.length() == 2 {
      let end = date_part(dates[1])
      if !valid_date(end, false) {
        warn("终止日期无效")
      } else if year_of(start) > year_of(end) ||
        (start.length() == end.length() && start > end) {
        warn("终止日期早于起始日期")
      } else {
        end_date(end)
      }
    }
    return start
  }
  for key in ["raw", "literal"] {
    let s = prop(obj, key)
    if s != "" {
      return s
    }
  }
  if obj is String(_) || obj is Number(_, ..) {
    return scalar(obj)
  }
  warn("无法识别日期，请核对 date-parts、raw 或 literal")
  ""
}

///|
fn expects_text(name : String) -> Bool {
  match name {
    "title"
    | "publisher"
    | "publisher-place"
    | "volume"
    | "issue"
    | "page"
    | "container-title"
    | "doi"
    | "url"
    | "cstr"
    | "urn"
    | "number"
    | "edition"
    | "version"
    | "id"
    | "type" => true
    _ => false
  }
}

///|
fn csl_author(a : Json, mode : NameMode) -> (String, String) {
  let literal = prop(a, "literal")
  if literal != "" {
    return (literal, literal)
  }
  if a is String(s) {
    return (compact(s), compact(s))
  }
  let family = compact(
    prop(a, "non-dropping-particle") + " " + prop(a, "family"),
  )
  let (full, short) = personal(family, prop(a, "given"), mode)
  (compact(full + " " + prop(a, "suffix")), short)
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
    guard obj is Object(original) else {
      lib.warn(source, "", "invalid-record", "条目必须是对象")
      continue
    }
    // Canonicalize once, including identity, dates and name roles. A collision
    // cannot be repaired by keeping the last key: it could change the work.
    let data : Map[String, Json] = Map([])
    let mut collision = false
    for k, v in original {
      let name = k.to_lower()
      if data.contains(name) {
        lib.warn(
          source,
          prop(obj, "id"),
          "invalid-record",
          "字段名忽略大小写后重复 " + name,
        )
        collision = true
      }
      data[name] = v
    }
    if collision {
      continue
    }
    let key = if data.get("id") is Some(v) { scalar(v) } else { "" }
    let ty = if data.get("type") is Some(v) { scalar(v) } else { "" }
    let fields : Map[String, String] = Map([])
    let mut last_year = ""
    for k, v in data {
      if k == "issued" ||
        k == "accessed" ||
        (
          lib.standard == Gb2025 &&
          k is ("modified" | "updated" | "created" | "event-date")
        ) {
        fields[k] = csl_date(
          v,
          msg => lib.warn(source, key, "invalid-date", k + " " + msg),
          end => {
            if k == "issued" &&
              lib.standard == Gb2025 &&
              ty.to_lower() == "periodical" {
              last_year = year_of(end)
            } else {
              lib.warn(
                source,
                key,
                "date-range",
                k + " 含日期范围，当前类型只著录起始日期",
              )
            }
          },
        )
      } else {
        if expects_text(k) &&
          !(v is String(_) || v is Number(_, ..) || v is Array([String(_)])) {
          lib.warn(source, key, "invalid-field", "请核对字段类型 " + k)
        }
        fields[k] = scalar(v)
      }
    }
    if last_year != "" {
      if fields.get("endyear") is Some(y) && y != last_year {
        lib.warn(
          source, key, "date-conflict", "endyear 与日期范围冲突，保留显式终止年",
        )
      } else {
        fields["endyear"] = last_year
      }
    }
    let mode = name_mode(lib.standard, fields)
    fn contributors(role : String) -> NameList {
      let authors : Array[String] = []
      let mut first_cite = ""
      if data.get(role) is Some(Array(names)) {
        for a in names {
          let (name, short) = if prop(a, "literal") == "" &&
            prop(a, "family") == "" &&
            prop(a, "given") != "" {
            lib.warn(
              source,
              key,
              "invalid-name",
              role + " 缺少 family，保留 given 原文",
            )
            (prop(a, "given"), prop(a, "given"))
          } else {
            csl_author(a, mode)
          }
          if name != "" {
            if authors.is_empty() {
              first_cite = short
            }
            authors.push(name)
          } else {
            lib.warn(source, key, "invalid-name", "姓名为空")
          }
        }
      } else if data.get(role) is Some(_) {
        lib.warn(source, key, "invalid-name", "字段 \{role} 应为数组")
      }
      { people: authors, more: false, first_cite, }
    }
    lib.add(
      ty,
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
