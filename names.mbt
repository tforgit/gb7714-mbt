///|
/// Accent commands are decoded only for known pairs. Keep unknown macros intact.
let accents : Map[Char, (String, String)] = {
  '"': ("AEIOUYaeiouy", "ÄËÏÖÜŸäëïöüÿ"),
  '\'': ("AEIOUYaeiouy", "ÁÉÍÓÚÝáéíóúý"),
  '\u0060': ("AEIOUaeiou", "ÀÈÌÒÙàèìòù"),
  '^': ("AEIOUaeiou", "ÂÊÎÔÛâêîôû"),
  '~': ("ANOano", "ÃÑÕãñõ"),
  'c': ("Cc", "Çç"),
}

///|
fn decode_accents(text : String) -> String {
  let chars = text.to_array()
  let out = StringBuilder()
  let mut i = 0
  while i < chars.length() {
    if chars[i] == '\\' && i + 1 < chars.length() {
      let mark = chars[i + 1]
      if i + 2 < chars.length() && accents.get(mark) is Some((plain, accented)) {
        let braced = chars[i + 2] == '{' &&
          i + 4 < chars.length() &&
          chars[i + 4] == '}'
        let letter = chars[if braced { i + 3 } else { i + 2 }]
        if (braced || mark != 'c') &&
          plain.find(letter.to_string()) is Some(index) {
          out.write_char(accented.get_char(index).unwrap_or(letter))
          i += if braced { 5 } else { 3 }
          continue
        }
      }
      // Copy escaped pairs together to keep a doubled slash from starting a command.
      out.write_char(chars[i])
      i += 1
    }
    out.write_char(chars[i])
    i += 1
  }
  out.to_string()
}

///|
/// Core string case conversion is ASCII-only on the supported toolchain.
fn upper_name(text : String) -> String {
  let out = StringBuilder()
  for c in text {
    if (c >= 'à' && c <= 'ö') || (c >= 'ø' && c <= 'þ') {
      out.write_char((c.to_int() - 32).unsafe_to_char())
    } else if c == 'ÿ' {
      out.write_char('Ÿ')
    } else if c == 'ß' {
      out.write_string("SS")
    } else {
      out.write_char(c.to_ascii_uppercase())
    }
  }
  out.to_string()
}

///|
fn untex(raw : String) -> String {
  let s = if raw.contains_char('\\') { decode_accents(raw) } else { raw }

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
#derive(Eq)
priv enum NameMode {
  Legacy
  Western
  Pinyin
}

///|
/// A romanized name cannot reliably be classified from its spelling.
fn name_mode(
  standard : StandardVersion,
  fields : Map[String, String],
) -> NameMode {
  if standard == Gb2015 {
    return Legacy
  }
  let lang = first(fields, ["language", "langid"]).to_lower()
  if first(fields, ["nameformat"]).to_lower() == "pinyin" ||
    lang.has_prefix("zh-latn") {
    Pinyin
  } else {
    Western
  }
}

///|
/// Keep mixed case (McDonald). Only restore lower-case letters for all-caps input.
fn family_2025(s : String) -> String {
  let out = StringBuilder()
  let caps = upper_name(s) == s
  let mut start = true
  for c in s {
    if start {
      out.write_string(upper_name(c.to_string()))
    } else if caps {
      if (c >= 'À' && c <= 'Ö') || (c >= 'Ø' && c <= 'Þ') {
        out.write_char((c.to_int() + 32).unsafe_to_char())
      } else if c == 'Ÿ' {
        out.write_char('ÿ')
      } else {
        out.write_char(c.to_ascii_lowercase())
      }
    } else {
      out.write_char(c)
    }
    start = c == '-' || c == ' ' || c.to_int() == 39 || c == '’'
  }
  out.to_string()
}

///|
/// Keep the short form while the surname boundary is still known. It is
/// unsafe to infer it later from initials, particles or corporate names.
fn personal(
  family : String,
  given : String,
  mode : NameMode,
) -> (String, String) {
  if han(family) || han(given) {
    return (family + given, family + given)
  }
  let surname = if mode == Legacy {
    upper_name(family)
  } else {
    family_2025(family)
  }
  if mode == Pinyin {
    return (compact(surname + " " + given), surname)
  }
  let words = [surname]
  for
    part in given
    .replace_all(old=".-", new="-")
    .replace_all(old=".", new=" ")
    .split(" ") {
    let initials : Array[String] = []
    for piece in part.split("-") {
      for c in piece {
        initials.push(upper_name(c.to_string()))
        break
      }
    }
    if initials.length() > 0 {
      words.push(initials.join("-"))
    }
  }
  (words.join(" ").trim().to_owned(), surname)
}

///|
fn bib_name(raw : String, mode : NameMode) -> (String, String) {
  let s = untex(raw)
  if raw.has_prefix("{") && raw.has_suffix("}") {
    return (s, s)
  }
  let parts = s.split(",").map(x => x.trim().to_owned()).collect()
  if parts.length() >= 2 {
    let suffix = if parts.length() == 3 { " " + parts[1] } else { "" }
    let (full, short) = personal(parts[0], parts[parts.length() - 1], mode)
    return (full + suffix, short)
  }
  if han(s) {
    let full = s.replace_all(old=" ", new="")
    return (full, full)
  }

  // A protected multi-word surname remains one unit after the given names.
  if raw.has_suffix("}") && raw.rev_split_once(" {") is Some((prefix, rest)) {
    return personal(untex(rest.to_owned()), untex(prefix.to_owned()), mode)
  }
  let words = s.split(" ").map(x => x.to_owned()).collect()
  let mut i = words.length() - 1
  let particles = [
    "De", "Da", "Di", "Del", "Van", "Von", "Der", "Den", "Du", "La", "Le",
  ]
  while i > 1 {
    let prev = words[i - 1]
    if !prev.iter().next().unwrap_or(' ').is_ascii_lowercase() &&
      !particles.contains(prev) {
      break
    }
    i -= 1
  }
  personal(words[i:].to_owned().join(" "), words[:i].to_owned().join(" "), mode)
}

///|
/// The delimiter is a word outside protected groups, e.g. {Research and Design}.
fn bib_authors(raw : String, mode : NameMode) -> NameList {
  if raw == "" {
    return { people: [], more: false, first_cite: "", }
  }
  let names : Array[String] = []
  let mut first_cite = ""
  fn append_name(raw : String) -> Unit {
    let (name, short) = bib_name(raw, mode)
    if name != "" {
      if names.is_empty() {
        first_cite = short
      }
      names.push(name)
    }
  }
  let buf = StringBuilder()
  let mut depth = 0
  let mut escape = false
  for word in compact(raw).split(" ") {
    if depth == 0 && word.to_lower() == "and" {
      if !buf.is_empty() {
        append_name(buf.to_string())
      }
      buf.reset()
    } else {
      for c in word {
        if escape {
          escape = false
        } else if c == '\\' {
          escape = true
        } else if c == '{' {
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
  let tail = buf.to_string()
  let more = !names.is_empty() && tail.to_lower() == "others"
  if tail != "" && !more {
    append_name(tail)
  }
  { people: names, more, first_cite, }
}
