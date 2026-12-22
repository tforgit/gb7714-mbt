///|
/// No package-specific macros, active characters or verbatim TeX from input.
/// Escape in one pass so a backslash we generate cannot be reinterpreted.
fn latex_text(text : String) -> String {
  let out = StringBuilder()
  for c in text {
    match c {
      '\\' => out.write_string("\\textbackslash{}")
      '^' => out.write_string("\\textasciicircum{}")
      '~' => out.write_string("\\textasciitilde{}")
      '<' => out.write_string("\\textless{}")
      '>' => out.write_string("\\textgreater{}")
      '|' => out.write_string("\\textbar{}")
      '#' | '$' | '%' | '&' | '_' | '{' | '}' => {
        out.write_char('\\')
        out.write_char(c)
      }
      _ if c.is_control() => out.write_char(' ')
      _ => out.write_char(c)
    }
  }
  out.to_string()
}

///|
/// Emit a classic numeric LaTeX bibliography, leaving numbering to LaTeX.
/// Never rewrite a key: it must agree with the document and be unambiguous.
/// Parsing errors block export even when the library recovered some entries.
pub fn Library::render_bbl(lib : Library) -> Result[String, Diagnostic] {
  lib.tex_export(false, Numeric)
}

///|
/// Export an edition-specific copy for Biber. In author-year mode the
/// document must select the same records as the copy for suffixes to agree.
pub fn Library::render_biblatex(
  lib : Library,
  style~ : Style = Numeric,
) -> Result[String, Diagnostic] {
  lib.tex_export(true, style)
}

///|
fn Entry::cite_name(e : Entry) -> String {
  if e.first_cite == "" {
    return author_line(e, false)
  }
  if e.more_authors || e.authors.length() > 1 {
    e.first_cite + (if chinese(e) { "等" } else { " et al." })
  } else {
    e.first_cite
  }
}

///|
/// Keep native authoryear citations (including textcite and parencite).
/// Biber's nyt sorting considers sortkey before author names. Feed it the
/// library's actual order, including ICU/sortkey and title tie-breaks.
/// Fall back to full displayed bylines for colliding short names.
fn Library::author_year_bib(lib : Library) -> Result[String, Diagnostic] {
  let short_names : Map[(String, String), String] = Map([])
  let standards : Map[String, Bool] = Map([])
  let modern = lib.standard == Gb2025
  for e in lib.entries {
    if modern && e.kind == Standard {
      let number = e.field("number")
      if number == "" || standards.contains(number) {
        return Err({
          source: e.source,
          key: e.key,
          code: "bbl-standard",
          message: "新版标准需唯一的标准编号作为引文标识",
        })
      }
      standards[number] = true
      continue
    }
    let year = e.field("year")
    if year == "" {
      return Err({
        source: e.source,
        key: e.key,
        code: "bbl-year",
        message: "biblatex 著者年引文需要明确的出版年",
      })
    }
    let id = (e.cite_name(), year)
    let full = author_line(e, false)
    if short_names.get_or_default(id, full) != full {
      short_names[id] = ""
    } else {
      short_names[id] = full
    }
  }
  let width = lib.entries.length().to_string().length()
  let lines : Array[String] = []
  let mut position = 0
  lib.each_reference(AuthorYear, (i, body) => {
    let e = lib.entries[i]
    position += 1
    let rank = position.to_string()
    lines.push("@misc{" + e.key + ",")
    lines.push("  title = {{" + latex_text(e.field("title")) + "}},")
    lines.push(
      "  sortkey = {" + "0".repeat(width - rank.length()) + rank + "},",
    )
    if modern && e.kind == Standard {
      lines.push("  shorthand = {" + latex_text(e.field("number")) + "},")
    } else {
      let full = author_line(e, false)
      let year = e.field("year")
      let short = e.cite_name()
      // A braced literal prevents another name parser from moving initials,
      // dropping surname particles or splitting an organization at "and".
      lines.push("  author = {{" + latex_text(full) + "}},")
      if short != full && short_names.get((short, year)) == Some(full) {
        lines.push("  shortauthor = {{" + latex_text(short) + "}},")
      }
      lines.push("  year = {" + year + "},")
    }
    lines.push("  usera = {" + latex_text(body) + "}")
    lines.push("}")
  })
  Ok(lines.join("\n"))
}

///|
fn Library::tex_export(
  lib : Library,
  biblatex : Bool,
  style : Style,
) -> Result[String, Diagnostic] {
  for d in lib.diagnostics {
    if d.is_error() {
      return Err(d)
    }
  }
  let count = lib.entries.length()
  if count == 0 {
    return Err({
      source: "library",
      key: "",
      code: "bbl-empty",
      message: "没有可著录的记录",
    })
  }
  let seen : Map[String, String] = Map([])
  for e in lib.entries {
    let key = e.key
    let source = e.source
    if key == "" ||
      !key
      .iter()
      .all(c => {
        c.is_ascii_alphabetic() ||
        c.is_ascii_digit() ||
        ".:_-/+".contains_char(c)
      }) {
      return Err({
        source,
        key,
        code: "bbl-key",
        message: "LaTeX 引用键须非空，仅支持 ASCII 字母、数字及 . : _ - / +",
      })
    }
    if seen.get(key) is Some(previous) {
      return Err({
        source,
        key,
        code: "bbl-duplicate",
        message: "重复的 LaTeX 引用键，首次出现于 " + previous,
      })
    }
    seen[key] = source
  }
  if style == AuthorYear {
    return lib.author_year_bib()
  }
  let lines : Array[String] = []
  if !biblatex {
    let width = "9".repeat(count.to_string().length())
    lines.push("\\begin{thebibliography}{\{width}}")
  }
  for e in lib.entries {
    let key = e.key
    let body = render_entry(
      e,
      author_line(e, true),
      true,
      "",
      lib.standard == Gb2025,
    )
    if biblatex {
      lines.push("@misc{" + key + ",")
      lines.push("  title = {{" + latex_text(e.field("title")) + "}},")
      lines.push("  usera = {" + latex_text(body) + "}")
      lines.push("}")
    } else {
      lines.push("\\bibitem{\{key}} " + latex_text(body))
    }
  }
  if !biblatex {
    lines.push("\\end{thebibliography}")
  }
  Ok(lines.join("\n"))
}
