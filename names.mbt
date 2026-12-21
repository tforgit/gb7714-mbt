///|
fn untex(s : String) -> String {
  let out = StringBuilder()
  let mut escape = false
  for c in s {
    if escape {
      if !"&%$#_{}\\".contains_char(c) {
        out.write_char('\\')
      }
      out.write_char(c)
      escape = false
    } else if c == '\\' {
      escape = true
    } else if c != '{' && c != '}' {
      out.write_char(if c == '~' { ' ' } else { c })
    }
  }
  if escape {
    out.write_char('\\')
  }
  compact(out.to_string())
}

///|
fn personal(family : String, given : String) -> String {
  if han(family) || han(given) {
    return family + given
  }
  let words = [family.to_upper()]
  for part in given.split(" ") {
    let initials : Array[String] = []
    for piece in part.split("-") {
      for c in piece {
        if c != '.' {
          initials.push(c.to_string().to_upper())
          break
        }
      }
    }
    if initials.length() > 0 {
      words.push(initials.join("-"))
    }
  }
  words.join(" ").trim().to_owned()
}

///|
fn bib_name(raw : String) -> String {
  let s = untex(raw)
  if raw.has_prefix("{") && raw.has_suffix("}") {
    return s
  }
  let parts = s.split(",").map(x => x.trim().to_owned()).collect()
  if parts.length() >= 2 {
    let suffix = if parts.length() == 3 { " " + parts[1] } else { "" }
    return personal(parts[0], parts[parts.length() - 1]) + suffix
  }
  if han(s) {
    return s.replace_all(old=" ", new="")
  }
  let words = s.split(" ").map(x => x.to_owned()).collect()
  let mut i = words.length() - 1
  while i > 1 && words[i - 1].iter().next().unwrap_or(' ').is_ascii_lowercase() {
    i -= 1
  }
  personal(words[i:].to_owned().join(" "), words[:i].to_owned().join(" "))
}

///|
/// The delimiter is a word outside protected groups, e.g. {Research and Design}.
fn bib_authors(raw : String) -> Array[String] {
  let names : Array[String] = []
  let buf = StringBuilder()
  let mut depth = 0
  for word in compact(raw).split(" ") {
    if depth == 0 && word.to_lower() == "and" {
      if !buf.is_empty() {
        names.push(bib_name(buf.to_string()))
      }
      buf.reset()
    } else {
      for c in word {
        if c == '{' {
          depth += 1
        } else if c == '}' {
          depth -= 1
        }
      }
      if !buf.is_empty() {
        buf.write_char(' ')
      }
      buf.write_view(word)
    }
  }
  if !buf.is_empty() {
    names.push(bib_name(buf.to_string()))
  }
  names.filter(s => s != "")
}
