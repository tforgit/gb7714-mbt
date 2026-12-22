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
  lib.tex_export(false)
}

///|
/// Biber input for the bundled numeric driver, not Biber's private .bbl.
/// The title remains searchable; usera holds this edition's typeset text.
pub fn Library::render_biblatex(lib : Library) -> Result[String, Diagnostic] {
  lib.tex_export(true)
}

///|
fn Library::tex_export(
  lib : Library,
  biblatex : Bool,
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
  let width = "9".repeat(count.to_string().length())
  let lines : Array[String] = []
  if !biblatex {
    lines.push("\\begin{thebibliography}{\{width}}")
  }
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
