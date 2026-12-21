///|
/// Check only the conventional shape, never contact a resolver or assume
/// that a syntactically plausible DOI is registered.
fn plausible_doi(s : String) -> Bool {
  guard s.split_once("/") is Some((prefix, suffix)) &&
    prefix.has_prefix("10.") &&
    suffix != "" else {
    return false
  }
  for segment in prefix[3:].split(".") {
    if segment == "" || !segment.iter().all(c => c.is_ascii_digit()) {
      return false
    }
  }
  !suffix
  .iter()
  .any(c => c.is_whitespace() || c.to_int() < 32 || c.to_int() == 127)
}

///|
fn resolver_prefix(url : String) -> String {
  if url == "" {
    return ""
  }
  let lower = url.to_lower()
  for
    prefix in [
      "https://doi.org/", "http://doi.org/", "http://dx.doi.org/", "https://dx.doi.org/",
    ] {
    if lower.has_prefix(prefix) {
      return prefix
    }
  }
  ""
}

///|
/// Split URL delimiters before decoding. A DOI may itself contain a slash,
/// a literal '+', or an escaped '#'. Never decode a bare DOI a second time.
fn decode_component(value : StringView) -> String {
  if !value.contains("%") {
    return value.to_owned()
  }
  let decoded = @percent.decode(value) catch { _ => return "" }
  if decoded.iter().any(c => c.to_int() < 32 || c.to_int() == 127) {
    return ""
  }
  decoded
}

///|
fn resolver_id(url : String) -> String {
  if url == "" {
    return ""
  }
  let prefix = resolver_prefix(url)
  if prefix != "" {
    let path = url[prefix.length():].split("?").next().unwrap_or("")
    return decode_component(path.split("#").next().unwrap_or(""))
  }
  if !url.contains_char('?') {
    return ""
  }
  let base = url.split("#").next().unwrap_or("")
  guard base.split_once("?") is Some((_, query)) else { return "" }
  for pair in query.split("&") {
    guard pair.split_once("=") is Some((name, raw)) else { continue }
    let key = name.to_lower()
    if key != "doi" && key != "persistentid" && key != "id" {
      continue
    }
    let decoded = decode_component(raw)
    if decoded.to_lower().has_prefix("doi:") {
      return decoded[4:].trim().to_owned()
    }
    if key == "doi" && decoded.has_prefix("10.") {
      return decoded
    }
  }
  ""
}

///|
fn doi_id(s : String) -> String {
  if s == "" {
    return ""
  }
  let value = if s.to_lower().has_prefix("doi:") {
    s[4:].trim().to_owned()
  } else {
    s
  }
  if resolver_prefix(value) != "" {
    resolver_id(value)
  } else {
    value
  }
}

///|
fn doi_in_url(doi : String, url : String) -> Bool {
  if url == "" {
    return false
  }
  let id = doi.to_lower()
  let resolved = resolver_id(url)
  if resolved != "" {
    return resolved.to_lower() == id
  }
  let path = url.split("?").next().unwrap_or("").split("#").next().unwrap_or("")
  let decoded = decode_component(path).to_lower()
  // Keep unrecognized trailing path components: they may be part of a
  // different identifier. Only allow known publisher views after a DOI.
  for prefix in ["/", "/doi:"] {
    if decoded.split_once(prefix + id) is Some((_, rest)) {
      return rest == "" ||
        rest == "/" ||
        rest == "/full" ||
        rest == "/pdf" ||
        rest == "/abstract"
    }
  }
  false
}
