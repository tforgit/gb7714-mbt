///|
/// Already decoded classic BibTeX auxiliary file. The first is the root.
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
  choose : (String, String) -> Unit,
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
      if !include_file && !is_cite && !s.has_prefix("\\abx@aux@cite") {
        continue
      }
      let source = "\{file.name}:line \{line}"
      if !include_file && !is_cite {
        selected.warn(
          source, "", "aux-syntax", "不支持 biblatex 记录，请改用 --order",
        )
        continue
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
          if all {
            selected.warn(
              source, key, "aux-syntax", "全库通配符只能使用一次",
            )
            continue
          }
          all = true
          for e in entries {
            if e.key == "" {
              selected.warn(
                source,
                key,
                "aux-syntax",
                "全库引用包含无键条目 " + e.source,
              )
            } else {
              choose(e.key, source)
            }
          }
        } else if key == "" || key.iter().any(c => c.is_whitespace()) {
          selected.warn(
            source, key, "aux-syntax", "引用键为空或含空白",
          )
        } else {
          choose(key, source)
        }
      }
    }
  }
  scan(root, files[0].name, 0)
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
