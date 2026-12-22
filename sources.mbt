///|
#derive(Eq)
pub(all) enum InputKind {
  BibTeX
  Csl
}

///|
/// A named UTF-8 text after decoding. Names qualify diagnostics, not citation keys.
pub(all) struct Source {
  name : String
  kind : InputKind
  text : String
}

///|
/// Preserve document and record order. Expand macros within a single file,
/// then resolve parents and check duplicates once across the entire collection.
/// An optional order list contains one case-sensitive key per line. Resolve
/// inheritance first, then restrict validation and suffixes to the selected set.
pub fn parse_sources(
  sources : Array[Source],
  standard~ : StandardVersion = Gb2015,
  order? : String,
  aux~ : Array[AuxFile] = [],
  refsection? : Int32,
  order_name~ : String = "order",
) -> Library {
  let lib : Library = { standard, entries: [], diagnostics: [], }
  if refsection is Some(n) && (n < 0 || aux.is_empty()) {
    lib.warn(
      "input", "", "aux-section", "refsection 必须非负且与辅助文件一起使用",
    )
    return lib
  }
  if order is Some(_) && !aux.is_empty() {
    lib.warn("input", "", "aux-file", "不能同时指定清单和辅助文件")
    return lib
  }
  let links = lib.load_sources(sources)
  if sources.is_empty() {
    return lib
  }
  let result = if order is Some(_) || !aux.is_empty() {
    lib.select_order(
      order,
      aux,
      if aux.is_empty() {
        order_name
      } else {
        aux[0].name
      },
      links,
      refsection,
    )
  } else {
    lib
  }
  result.check()
  result
}

///|
/// Parse and resolve the complete collection before filtering any citations.
fn Library::load_sources(
  lib : Library,
  sources : Array[Source],
) -> Array[(Int32, String)] {
  if sources.is_empty() {
    lib.warn("input", "", "invalid-record", "需要至少一个文献来源")
    return []
  }
  let links : Array[(Int32, String)] = []
  for i, source in sources {
    let prefix = if source.name != "" {
      source.name + ":"
    } else if sources.length() > 1 {
      "source \{i+1}:"
    } else {
      ""
    }
    match source.kind {
      BibTeX => lib.read_bibtex(source.text, prefix, links)
      Csl => lib.read_csl(source.text, prefix)
    }
  }
  if !links.is_empty() {
    lib.resolve_links(links)
  }
  links
}
