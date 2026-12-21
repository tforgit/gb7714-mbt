///|
/// Resolve each requested key against the complete collection. No partial list
/// on a failed lookup: skipping one citation would renumber later references.
fn Library::select_order(
  lib : Library,
  text : String,
  name : String,
  links : Array[(Int32, String)],
) -> Library {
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
  let selected : Library = {
    standard: lib.standard,
    entries: [],
    diagnostics: [],
  }
  let seen : Map[String, Bool] = Map([])
  let lines = text
    .trim_start(chars="\uFEFF")
    .to_owned()
    .replace_all(old="\r\n", new="\n")
    .replace_all(old="\r", new="\n")
  let mut line = 0
  for raw in lines.split("\n") {
    line += 1
    let key = raw.trim().to_owned()
    if key == "" || seen.contains(key) {
      continue
    }
    seen[key] = true
    let location = "\{name}:line \{line}"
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
  if seen.is_empty() {
    selected.warn(name, "", "order-empty", "引用清单为空")
  }
  if !selected.diagnostics.is_empty() {
    selected.entries.clear()
  }
  // Single-level crossrefs can supply fields to the bibliography even when
  // the parent will not have a row. Retain its parse warnings as well.
  let parents : Map[String, Bool] = Map([])
  for link in links {
    let (child, target) = link
    if target != "" && seen.contains(lib.entries[child].key) {
      parents[target] = true
    }
  }
  for d in lib.diagnostics {
    // Unselected metadata warnings are irrelevant, but damaged input and
    // document-level errors must still block output.
    if d.is_error() ||
      seen.contains(d.key) ||
      parents.contains(d.key) ||
      (d.key == "" && d.code == "undefined-macro") {
      selected.diagnostics.push(d)
    }
  }
  selected
}
