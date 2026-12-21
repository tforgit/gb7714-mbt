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
pub fn parse_sources(sources : Array[Source]) -> Library {
  let lib : Library = { entries: [], diagnostics: [], }
  if sources.is_empty() {
    lib.warn("input", "", "invalid-record", "需要至少一个文献来源")
    return lib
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
  lib.check()
  lib
}
