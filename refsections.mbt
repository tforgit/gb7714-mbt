///|
/// One nonempty biblatex refsection. The id is the original number in the
/// auxiliary file, never an inferred chapter index. Treat shared entries as
/// read-only. Each section owns its citation order and checks.
pub struct RefSection {
  id : Int32
  library : Library
}

///|
/// Collect all explicit biblatex citations in a single traversal. Return
/// nonempty sections by numeric id. An incomplete project returns errors
/// instead of a partial set of bibliographies.
pub fn parse_refsections(
  sources : Array[Source],
  aux~ : Array[AuxFile],
  standard~ : StandardVersion = Gb2015,
) -> Result[Array[RefSection], Array[Diagnostic]] {
  let lib : Library = { standard, entries: [], diagnostics: [], }
  let links = lib.load_sources(sources)
  if aux.is_empty() {
    lib.warn("input", "", "aux-file", "需要主辅助文件")
  }
  if lib.has_errors() {
    return Err(lib.diagnostics)
  }
  let groups : Map[Int32, Array[(String, String)]] = Map([])
  fn collect(id : Int32, key : String, source : String) -> Unit {
    if groups.get(id) is Some(records) {
      records.push((key, source))
    } else {
      groups[id] = [(key, source)]
    }
  }
  lib.read_aux(aux, lib.entries, collect, None, batch=true)
  if lib.has_errors() {
    return Err(lib.diagnostics)
  }
  if groups.is_empty() {
    lib.warn(aux[0].name, "", "order-empty", "没有分区引用记录")
    return Err(lib.diagnostics)
  }
  let index = lib.citation_index(links)
  let ids = groups.keys().collect()
  ids.sort()
  let sections = []
  let errors = []
  for id in ids {
    let library : Library = { standard, entries: [], diagnostics: [], }
    index.fill(library, groups[id], aux[0].name)
    if library.has_errors() {
      for d in library.diagnostics {
        errors.push(d.in_section(id))
      }
    } else {
      library.check()
      sections.push({ id, library, })
    }
  }
  if errors.is_empty() {
    Ok(sections)
  } else {
    Err(errors)
  }
}

///|
/// Preserve the original source and machine-readable code in a batch report.
pub fn Diagnostic::in_section(d : Diagnostic, id : Int32) -> Diagnostic {
  { ..d, message: "分区 \{id} · " + d.message, }
}
