///|
/// Already decoded classic BibTeX or biblatex auxiliary file. The first is the root.
/// Names are paths for matching only. No file is opened by the library.
pub(all) struct AuxFile {
  name : String
  text : String
}

///|
fn normalized_lines(s : String) -> String {
  s
  .trim_start(chars="\uFEFF")
  .to_owned()
  .replace_all(old="\r\n", new="\n")
  .replace_all(old="\r", new="\n")
}

///|
fn aux_path(path : String) -> String {
  let s = path.replace_all(old="\\", new="/")
  let parts : Array[String] = []
  for part in s.split("/") {
    if part != "" && part != "." {
      parts.push(part.to_owned())
    }
  }
  (if s.has_prefix("/") { "/" } else { "" }) + parts.join("/")
}

///|
/// Only recognize complete, single-line directives. In particular, never
/// execute TeX, follow bibdata paths or resolve includes outside this map.
fn Library::read_aux(
  selected : Library,
  files : Array[AuxFile],
  entries : Array[Entry],
  choose : (Int32, String, String) -> Unit,
  batch~ : Bool = false,
  refsection : Int32?,
) -> Unit {
  let catalog : Map[String, Int32] = Map([])
  let seen : Map[String, Bool] = Map([])
  for i, file in files {
    let id = aux_path(file.name)
    if id == "" || catalog.contains(id) {
      selected.warn(file.name, "", "aux-file", "辅助文件名为空或重复")
      return
    }
    catalog[id] = i
  }
  let root = aux_path(files[0].name)
  let base = if root.rev_split_once("/") is Some((dir, _)) {
    dir.to_owned() + "/"
  } else {
    ""
  }
  let mut all = false
  let mut classic = false
  let mut modern = false
  let mut section = ""
  let mut numbered = false
  let mut wildcard = ""
  fn include_all(source : String) -> Unit {
    if all {
      selected.warn(
        source, "*", "aux-syntax", "全库通配符只能使用一次",
      )
      return
    }
    all = true
    for e in entries {
      if e.key == "" {
        selected.warn(
          source,
          "*",
          "aux-syntax",
          "全库引用包含无键条目 " + e.source,
        )
      } else {
        choose(0, e.key, source)
      }
    }
  }
  fn scan(id : String, from : String, depth : Int32) -> Unit {
    guard catalog.get(id) is Some(index) else {
      selected.warn(from, "", "aux-missing", "请用 --aux 显式提供 " + id)
      return
    }
    if seen.contains(id) || depth > 32 {
      selected.warn(
        from,
        "",
        "aux-include",
        "重复、循环或过深的引用 " + id,
      )
      return
    }
    seen[id] = true
    let file = files[index]
    let mut line = 0
    for raw in normalized_lines(file.text).split("\n") {
      line += 1
      let s = raw.split("%").next().unwrap_or("").trim().to_owned()
      let include_file = s.has_prefix("\\@input")
      let is_cite = s.has_prefix("\\citation")
      let abx = s.has_prefix("\\abx@aux@cite") ||
        s.has_prefix("\\abx@aux@nociteall")
      if s.has_prefix("\\abx@aux@refsection") {
        numbered = true
      }
      if !include_file && !is_cite && !abx {
        continue
      }
      let source = "\{file.name}:line \{line}"
      if (classic && abx) ||
        (is_cite && (modern || batch || refsection is Some(_))) {
        selected.warn(
          source, "", "aux-syntax", "请勿混用传统引用和 biblatex 分区",
        )
        continue
      }
      if abx {
        modern = true
        // The wildcard carries no section number. Reject ambiguous scope after
        // the entire input has been examined, including later chapter files.
        if s == "\\abx@aux@nociteall" {
          wildcard = source
          include_all(source)
          continue
        }
        guard biblatex_cite(s) is Some((part, key)) else {
          selected.warn(
            source, "", "aux-syntax", "需要单条 biblatex 分区号与引用键",
          )
          continue
        }
        if part != "0" {
          numbered = true
        }
        let mut number = 0
        for digit in part {
          number = number * 10 + (digit.to_int() - 48)
        }
        if batch {
          choose(number, key, source)
          continue
        }
        if refsection is Some(n) {
          if part != n.to_string() {
            continue
          }
        } else if section != "" && part != section {
          selected.warn(
            source, key, "aux-section", "多个独立分区，请以 --refsection 指定一个分区",
          )
          continue
        }
        section = part
        choose(number, key, source)
        continue
      }
      if is_cite {
        classic = true
      }
      let command = if is_cite { "\\citation" } else { "\\@input" }
      let args = s[command.length():].trim()
      guard args.has_prefix("{") && args.has_suffix("}") else {
        selected.warn(source, "", "aux-syntax", "需要单行花括号参数")
        continue
      }
      let value = args[1:args.length() - 1].trim().to_owned()
      if value == "" ||
        value.contains_char('{') ||
        value.contains_char('}') ||
        value.contains_char('\\') {
        selected.warn(
          source, "", "aux-syntax", "参数为空或包含不支持的命令",
        )
        continue
      }
      if include_file {
        let child = aux_path(
          if value.has_prefix("/") {
            value
          } else {
            base + value
          },
        )
        scan(child, source, depth + 1)
        continue
      }
      for token in value.split(",") {
        let key = token.trim().to_owned()
        if key == "*" {
          include_all(source)
        } else if key == "" || key.iter().any(c => c.is_whitespace()) {
          selected.warn(
            source, key, "aux-syntax", "引用键为空或含空白",
          )
        } else {
          choose(0, key, source)
        }
      }
    }
  }
  scan(root, files[0].name, 0)
  if wildcard != "" && (numbered || refsection.unwrap_or(0) != 0) {
    selected.warn(
      wildcard, "*", "aux-section", "全库标记缺少分区号，不能确定所属分区",
    )
  }
  if selected.diagnostics.is_empty() &&
    refsection is Some(n) &&
    section == "" &&
    wildcard == "" {
    selected.warn(
      files[0].name,
      "",
      "aux-section",
      "分区 \{n} 没有引用记录",
    )
  }
  if selected.diagnostics.is_empty() {
    for file in files {
      if !seen.contains(aux_path(file.name)) {
        selected.warn(
          file.name,
          "",
          "aux-unused",
          "主辅助文件未引用此文件",
        )
      }
    }
  }
}

///|
/// Only accept the two flat arguments emitted by modern biblatex. The
/// accompanying segm line describes the same key, not a second citation.
fn biblatex_cite(s : String) -> (String, String)? {
  guard s.strip_prefix("\\abx@aux@cite{") is Some(args) &&
    args.strip_suffix("}") is Some(rest) &&
    rest.split_once("}{") is Some((id, key)) else {
    return None
  }
  if id.is_empty() ||
    id.length() > 10 ||
    (id.length() == 10 && lex_order(id.to_owned(), "2147483647") > 0) ||
    (id.length() > 1 && id.has_prefix("0")) ||
    !id.iter().all(c => c.is_ascii_digit()) ||
    key.is_empty() ||
    key
    .iter()
    .any(c => c.is_whitespace() || c.is_control() || "{}\\,*".contains_char(c)) {
    return None
  }
  Some((id.to_owned(), key.to_owned()))
}
