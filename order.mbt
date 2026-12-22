///|
/// Resolve each requested key against the complete collection. No partial list
/// on a failed lookup: skipping one citation would renumber later references.
fn Library::select_order(
  lib : Library,
  text : String?,
  aux : Array[AuxFile],
  name : String,
  links : Array[(Int32, String)],
  refsection : Int32?,
) -> Library {
  let selected : Library = {
    standard: lib.standard,
    entries: [],
    diagnostics: [],
  }
  let records = []
  fn choose(key : String, location : String) -> Unit {
    records.push((key, location))
  }
  if text is Some(manifest) {
    let mut line = 0
    for raw in normalized_lines(manifest).split("\n") {
      line += 1
      choose(raw.trim().to_owned(), "\{name}:line \{line}")
    }
  } else {
    selected.read_aux(
      aux,
      lib.entries,
      (_, key, source) => choose(key, source),
      refsection,
    )
  }
  lib.citation_index(links).fill(selected, records, name)
  selected
}

///|
priv struct CitationIndex {
  lib : Library
  first : Map[String, Int32]
  conflicts : Map[String, String]
  parents : Map[String, String]
}

///|
/// Build once, including for projects with sparse and interleaved sections.
fn Library::citation_index(
  lib : Library,
  links : Array[(Int32, String)],
) -> CitationIndex {
  let first : Map[String, Int32] = Map([])
  let conflicts : Map[String, String] = Map([])
  for i, e in lib.entries {
    if first.contains(e.key) {
      if !conflicts.contains(e.key) {
        conflicts[e.key] = e.source
      }
    } else {
      first[e.key] = i
    }
  }
  let parents = Map([])
  for link in links {
    let (child, target) = link
    if target != "" {
      parents[lib.entries[child].key] = target
    }
  }
  { lib, first, conflicts, parents, }
}

///|
/// Resolve requests, keeping the first source location for each key.
fn CitationIndex::fill(
  index : CitationIndex,
  selected : Library,
  records : Array[(String, String)],
  name : String,
) -> Unit {
  let { lib, first, conflicts, parents, } = index
  let seen : Map[String, Bool] = Map([])
  for record in records {
    let (key, location) = record
    if key == "" || seen.contains(key) {
      continue
    }
    seen[key] = true
    guard first.get(key) is Some(index) else {
      selected.warn(
        location, key, "order-unknown", "文献库中找不到该键",
      )
      continue
    }
    let entry = lib.entries[index]
    if conflicts.get(key) is Some(other) {
      selected.warn(
        location,
        key,
        "order-ambiguous",
        "键不唯一，请核对 \{entry.source} 和 \{other}",
      )
    } else {
      selected.entries.push(entry)
    }
  }
  if seen.is_empty() && selected.diagnostics.is_empty() {
    selected.warn(name, "", "order-empty", "引用清单为空")
  }
  if !selected.diagnostics.is_empty() {
    selected.entries.clear()
  }
  // Single-level crossrefs can supply fields to the bibliography even when
  // the parent will not have a row. Retain its parse warnings as well.
  for record in records {
    if parents.get(record.0) is Some(parent) {
      seen[parent] = true
    }
  }
  for d in lib.diagnostics {
    // Unselected metadata warnings are irrelevant, but damaged input and
    // document-level errors must still block output.
    if d.is_error() ||
      seen.contains(d.key) ||
      (d.key == "" && d.code == "undefined-macro") {
      selected.diagnostics.push(d)
    }
  }
}
