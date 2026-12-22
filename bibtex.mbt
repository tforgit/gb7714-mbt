///|
priv struct Reader {
  prefix : String
  chars : Array[Char]
  mut pos : Int32
  mut line : Int32
  mut key : String
  mut expanded : Int32
  macros : Map[String, String]
  links : Array[(Int32, String)]
  lib : Library
}

///|
priv suberror Malformed {
  Malformed(String)
}

///|
fn Reader::peek(r : Reader) -> Char {
  if r.pos < r.chars.length() {
    r.chars[r.pos]
  } else {
    '\u0000'
  }
}

///|
fn Reader::step(r : Reader) -> Unit {
  if r.peek() == '\n' {
    r.line += 1
  }
  r.pos += 1
}

///|
fn Reader::space(r : Reader) -> Unit {
  while r.pos < r.chars.length() {
    if r.peek().is_whitespace() {
      r.step()
    } else if r.peek() == '%' {
      while r.pos < r.chars.length() && r.peek() != '\n' {
        r.step()
      }
    } else {
      break
    }
  }
}

///|
fn Reader::token(r : Reader) -> String {
  r.space()
  let start = r.pos
  while r.pos < r.chars.length() &&
        !r.peek().is_whitespace() &&
        !"@%{}()=,#\"".contains_char(r.peek()) {
    r.step()
  }
  String::from_array(r.chars[start:r.pos])
}

///|
fn Reader::expect(r : Reader, c : Char) -> Unit raise Malformed {
  r.space()
  if r.peek() != c {
    raise Malformed("需要 '\{c}'")
  }
  r.step()
}

///|
/// Scan iteratively. Quotes close only at brace depth zero. Preserve escaped delimiters.
fn Reader::group(
  r : Reader,
  close : Char,
  recover~ : Bool = true,
) -> String raise Malformed {
  let start_line = r.line
  r.step()
  let start = r.pos
  let mut depth = 0
  while r.pos < r.chars.length() {
    let c = r.peek()
    if depth == 0 && c == close {
      let s = String::from_array(r.chars[start:r.pos])
      r.step()
      return s
    }
    if c == '\\' {
      r.step()
      if r.pos == r.chars.length() {
        break
      }
    } else if c == '{' || (close == ')' && c == '(') {
      depth += 1
    } else if c == '}' || (close == ')' && c == ')') {
      if depth == 0 {
        raise Malformed("多余的结束括号")
      }
      depth -= 1
    } else if recover && c == '@' && r.pos > 0 && r.chars[r.pos - 1] == '\n' {
      // Resynchronize on a new column-one entry after an unterminated value.
      let mut i = r.pos + 1
      while i < r.chars.length() && r.chars[i].is_ascii_alphabetic() {
        i += 1
      }
      if i > r.pos + 1 &&
        i < r.chars.length() &&
        (r.chars[i] == '{' || r.chars[i] == '(') &&
        close != ')' {
        break
      }
    }
    r.step()
  }
  raise Malformed(
    "第 \{start_line} 行开始的值未闭合，缺少 '\{close}'",
  )
}

///|
fn Reader::value(r : Reader) -> String raise Malformed {
  let out = StringBuilder()
  while true {
    r.space()
    match r.peek() {
      '{' => out.write_string(r.group('}'))
      '"' => out.write_string(r.group('"'))
      _ => {
        let token = r.token()
        if token == "" {
          raise Malformed("缺少字段值")
        }
        if r.macros.get(token.to_lower()) is Some(v) {
          // Bound cumulative expansion, including references inside macro definitions.
          if v.length() > 16777216 - r.expanded {
            raise Malformed("宏展开累计超过 16 Mi 个 UTF-16 码元")
          }
          r.expanded += v.length()
          out.write_string(v)
        } else {
          if !token.iter().all(c => c.is_ascii_digit()) {
            r.lib.warn(
              r.prefix + "line \{r.line}",
              r.key,
              "undefined-macro",
              "未定义宏 \{token}，保留原文",
            )
          }
          out.write_string(token)
        }
      }
    }
    r.space()
    if r.peek() != '#' {
      break
    }
    r.step()
  }
  out.to_string()
}

///|
fn Reader::record(r : Reader) -> Unit raise Malformed {
  let source = r.prefix + "line \{r.line}"
  r.key = ""
  r.step()
  let ty = r.token().to_lower()
  if ty == "" {
    raise Malformed("缺少条目类型")
  }
  r.space()
  let close = match r.peek() {
    '{' => '}'
    '(' => ')'
    _ => raise Malformed("缺少条目起始括号")
  }
  if ty == "comment" || ty == "preamble" {
    ignore(r.group(close, recover=false))
    return
  }
  r.step()
  if ty == "string" {
    let name = r.token().to_lower()
    if name == "" {
      raise Malformed("缺少宏名")
    }
    r.expect('=')
    let v = r.value()
    if r.peek() == ',' {
      r.step()
    }
    r.expect(close)
    r.macros[name] = v
    return
  }
  r.key = r.token()
  r.space()
  let fields : Map[String, String] = Map([])
  while r.peek() != close {
    r.expect(',')
    r.space()
    if r.peek() == close {
      break
    }
    let field = r.token().to_lower()
    if field == "" {
      raise Malformed("缺少字段名")
    }
    r.expect('=')
    let v = r.value()
    if fields.contains(field) {
      r.lib.warn(
        r.prefix + "line \{r.line}",
        r.key,
        "duplicate-field",
        "重复字段 \{field}，采用最后一个值",
      )
    }
    fields[field] = v
  }
  r.step()
  let mode = name_mode(r.lib.standard, fields)
  let author = first(fields, ["author"])
  let org = first(fields, ["holder", "organization", "institution"])
  let byline : NameList = if author == "" &&
    org != "" &&
    ty != "inproceedings" &&
    ty != "conference" &&
    ty != "inbook" &&
    ty != "incollection" &&
    ty != "chapter" {
    { people: [untex(org)], more: false, first_cite: untex(org), }
  } else {
    bib_authors(author, mode)
  }
  let book_authors = bib_authors(first(fields, ["bookauthor"]), mode)
  let editors = bib_authors(first(fields, ["editor"]), mode)
  let translators = bib_authors(first(fields, ["translator"]), mode)
  for k, v in fields {
    fields[k] = if k == "url" || k == "doi" {
      let value = compact(v)
      let bare = if value.has_prefix("\\url{") && value.has_suffix("}") {
        value[5:value.length() - 1].to_owned()
      } else {
        value
      }
      bare
      .replace_all(old="\\_", new="_")
      .replace_all(old="\\&", new="&")
      .replace_all(old="\\%", new="%")
    } else {
      untex(v)
    }
  }
  if (
      r.lib.standard == Gb2025 ||
      ty == "patent" ||
      ty == "misc" ||
      ty == "online" ||
      ty == "electronic"
    ) &&
    first(fields, ["date", "issued"]) == "" &&
    fields.get("year") is Some(y) &&
    y.length() == 4 &&
    fields.get("month") is Some(m) &&
    m != "" {
    fn padded(v : String) -> String {
      if v.length() == 1 {
        "0" + v
      } else {
        v
      }
    }
    let day = first(fields, ["day"])
    fields["date"] = y +
      "-" +
      padded(m) +
      (if day == "" { "" } else { "-" + padded(day) })
  }
  if fields.get("crossref") is Some(target) {
    r.links.push((r.lib.entries.length(), target))
  }
  r.lib.add(
    ty,
    r.key,
    source,
    byline,
    editors,
    book_authors,
    translators,
    fields,
  )
}

///|
/// Parse complete records, retaining diagnostics for rejected ones.
pub fn parse_bibtex(
  text : String,
  standard~ : StandardVersion = Gb2015,
) -> Library {
  parse_sources([{ name: "", kind: BibTeX, text, }], standard~)
}

///|
fn Library::read_bibtex(
  lib : Library,
  text : String,
  prefix : String,
  links : Array[(Int32, String)],
) -> Unit {
  let start = lib.entries.length()
  let mut failed = false
  let r : Reader = {
    chars: text
    .replace_all(old="\r\n", new="\n")
    .replace_all(old="\r", new="\n")
    .to_array(),
    pos: 0,
    line: 1,
    key: "",
    expanded: 0,
    macros: {},
    links,
    prefix,
    lib,
  }
  for
    i, month in [
      "jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov",
      "dec",
    ] {
    r.macros[month] = (i + 1).to_string()
  }
  while r.pos < r.chars.length() {
    r.space()
    if r.peek() == '@' {
      r.record() catch {
        Malformed(message) => {
          failed = true
          lib.warn(r.prefix + "line \{r.line}", r.key, "syntax", message)
        }
      }
    } else {
      r.step()
    }
  }
  if lib.entries.length() == start && !failed {
    lib.warn(prefix + "line 1", "", "syntax", "未找到 BibTeX 条目")
  }
}

///|
/// One level, with type-checked edges. Never inherit a parent DOI or page range.
fn Library::resolve_links(
  lib : Library,
  links : Array[(Int32, String)],
) -> Unit {
  let entries = lib.entries
  let index : Map[String, Int32] = Map([])
  for i, e in entries {
    index[e.key] = if index.contains(e.key) { -1 } else { i }
  }
  for link in links {
    let (i, target) = link
    let paper = entries[i]
    fn warn(reason : String) -> Unit {
      lib.warn(
        paper.source,
        paper.key,
        "crossref",
        "crossref '\{target}' " + reason,
      )
    }
    if paper.kind != Conference && paper.kind != Chapter {
      warn("仅支持会议论文到会议录、书中章节到图书的引用")
      continue
    }
    guard index.get(target) is Some(parent) && target != "" else {
      warn("未找到目标条目")
      continue
    }
    if parent < 0 {
      warn("存在重名目标，未继承字段")
      continue
    }
    let book = entries[parent]
    if paper.kind == Chapter && book.kind != Book {
      warn("章节目标类型应为 book")
      continue
    }
    if paper.kind == Conference && book.kind != Proceedings {
      warn("目标类型应为 proceedings")
      continue
    }
    if paper.field("container") == "" {
      paper.fields["container"] = first(book.fields, ["container", "title"])
    }
    for name in ["publisher", "place"] {
      if paper.field(name) == "" {
        paper.fields[name] = book.field(name)
      }
    }
    if paper.field("date") == "" {
      paper.fields["date"] = book.field("date")
      paper.fields["year"] = book.field("year")
    }
    if paper.kind == Chapter && paper.field("edition") == "" {
      paper.fields["edition"] = book.field("edition")
    }
    if paper.editors.people.is_empty() &&
      paper.container_authors.people.is_empty() {
      if paper.kind == Chapter {
        let authors : NameList = {
          people: book.authors,
          more: book.more_authors,
          first_cite: book.first_cite,
        }
        entries[i] = { ..paper, container_authors: authors, }
      } else {
        entries[i] = { ..paper, editors: book.editors, }
      }
    }
  }
}
