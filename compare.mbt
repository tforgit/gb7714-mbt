///|
/// Positions are one-based and refer to rendered order, not input order.
#derive(ToJson)
pub struct Difference {
  key : String
  source : String
  position_2015 : Int32
  position_2025 : Int32
  text_2015 : String
  text_2025 : String
}

///|
#derive(ToJson)
pub struct Comparison {
  total : Int32
  changed : Int32
  moved : Int32
  differences : Array[Difference]
  diagnostics_2015 : Array[Diagnostic]
  diagnostics_2025 : Array[Diagnostic]
}

///|
pub fn Comparison::has_errors(self : Comparison) -> Bool {
  self.diagnostics_2015.any(d => d.is_error()) ||
  self.diagnostics_2025.any(d => d.is_error())
}

///|
/// Reparse exactly the same in-memory inputs. Align by selection index, not
/// by key (possibly duplicated) or rendered line number (possibly reordered).
pub fn compare_standards(
  sources : Array[Source],
  style~ : Style = Numeric,
  order? : String,
  aux~ : Array[AuxFile] = [],
  refsection? : Int32,
  order_name~ : String = "order",
) -> Comparison {
  let old = parse_sources(
    sources,
    standard=Gb2015,
    order?,
    aux~,
    refsection?,
    order_name~,
  )
  let current = parse_sources(
    sources,
    standard=Gb2025,
    order?,
    aux~,
    refsection?,
    order_name~,
  )
  let result : Comparison = {
    total: 0,
    changed: 0,
    moved: 0,
    differences: [],
    diagnostics_2015: old.diagnostics,
    diagnostics_2025: current.diagnostics,
  }
  if result.has_errors() {
    return result
  }
  let total = old.entries.length()
  let before = Array::make(total, (0, ""))
  let mut n = 0
  old.each_reference(style, (i, text) => {
    n += 1
    before[i] = (n, text)
  })
  let mut changed = 0
  let mut moved = 0
  let mut position = 0
  current.each_reference(style, (i, text) => {
    position += 1
    let (old_position, previous) = before[i]
    if previous != text {
      changed += 1
    }
    if old_position != position {
      moved += 1
    }
    if previous != text || old_position != position {
      let entry = current.entries[i]
      result.differences.push({
        source: entry.source,
        key: entry.key,
        position_2015: old_position,
        position_2025: position,
        text_2015: previous,
        text_2025: text,
      })
    }
  })
  { ..result, total, changed, moved, }
}

///|
pub fn Comparison::render(self : Comparison, format~ : Format = Text) -> String {
  let lines : Array[String] = []
  let md = format == Markdown
  fn section(title : String) -> Unit {
    lines.push(if md { "## " + markdown(title) } else { title })
  }
  fn item(text : String) -> Unit {
    lines.push(if md { "- " + markdown(text) } else { text })
  }
  section("GB/T 7714 版本对照")
  if self.has_errors() {
    item("输入存在错误，未生成差异清单")
  } else {
    item(
      "共 \{self.total} 条，文字变化 \{self.changed} 条，位置变化 \{self.moved} 条",
    )
  }
  for diff in self.differences {
    lines.push("")
    section("\{diff.key}  \{diff.source}")
    item("2015 · 第 \{diff.position_2015} 条  \{diff.text_2015}")
    item("2025 · 第 \{diff.position_2025} 条  \{diff.text_2025}")
  }
  for
    (year, ds) in [
      ("2015", self.diagnostics_2015),
      ("2025", self.diagnostics_2025),
    ] {
    lines.push("")
    section("\{year} 版诊断（\{ds.length()}）")
    for d in ds {
      item("\{d.source} [\{d.code}] \{d.key} \{d.message}")
    }
  }
  lines.join("\n")
}
