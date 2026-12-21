///|
#derive(Eq)
pub(all) enum Kind {
  Journal
  Book
  Conference
  Thesis
  Patent
  Standard
  Web
  Report
  Other
}

///|
#derive(Eq)
pub(all) enum Style {
  Numeric
  AuthorYear
}

///|
#derive(Eq)
pub(all) enum Format {
  Text
  Markdown
}

///|
/// Author names are already normalized. Position is a BibTeX line or CSL item (1-based).
pub struct Entry {
  key : String
  kind : Kind
  source : String
  authors : Array[String]
  fields : Map[String, String]
}

///|
#derive(ToJson)
pub struct Diagnostic {
  source : String
  key : String
  code : String
  message : String
}

///|
pub struct Library {
  entries : Array[Entry]
  diagnostics : Array[Diagnostic]
}

///|
pub fn Library::has_errors(self : Library) -> Bool {
  self.diagnostics.any(d => d.code == "syntax" || d.code == "invalid-record")
}

///|
fn Library::warn(
  self : Library,
  source : String,
  key : String,
  code : String,
  message : String,
) -> Unit {
  self.diagnostics.push({ source, key, code, message, })
}

///|
pub fn Entry::field(self : Entry, name : String) -> String {
  self.fields.get_or_default(name, "")
}

///|
fn compact(s : String) -> String {
  let b = StringBuilder()
  let mut space = false
  for c in s {
    if c.is_whitespace() {
      space = !b.is_empty()
    } else {
      if space {
        b.write_char(' ')
      }
      space = false
      b.write_char(c)
    }
  }
  b.to_string()
}

///|
fn han(s : String) -> Bool {
  s
  .iter()
  .any(c => {
    (c >= '㐀' && c <= '鿿') ||
    (c.to_int() >= 0x20000 && c.to_int() <= 0x323af)
  })
}

///|
fn first(fields : Map[String, String], names : Array[String]) -> String {
  for n in names {
    if fields.get(n) is Some(v) && v != "" {
      return v
    }
  }
  ""
}

///|
fn year_of(date : String) -> String {
  let y = date.split("-").next().unwrap_or("").to_owned()
  if y.length() == 4 && y.iter().all(c => c.is_ascii_digit()) {
    y
  } else {
    ""
  }
}

///|
fn doi_id(s : String) -> String {
  for
    prefix in [
      "https://doi.org/", "http://doi.org/", "http://dx.doi.org/", "https://dx.doi.org/",
      "doi:",
    ] {
    if s.to_lower().has_prefix(prefix) {
      return s[prefix.length():].trim().to_owned()
    }
  }
  s
}

///|
/// Keep the aliases at the input boundary. "number" means issue only for journals.
fn Library::add(
  self : Library,
  raw : String,
  key : String,
  source : String,
  authors : Array[String],
  f : Map[String, String],
) -> Unit {
  let kind = match raw.to_lower() {
    "article" | "article-journal" => Journal
    "book" => Book
    "inproceedings" | "conference" | "paper-conference" => Conference
    "mastersthesis" | "phdthesis" | "thesis" => Thesis
    "patent" => Patent
    "standard" => Standard
    "misc" | "online" | "webpage" | "electronic" => Web
    "techreport" | "report" => Report
    _ => {
      self.warn(
        source,
        key,
        "unknown-type",
        "未知类型 '\{raw}'，保留为 [Z]",
      )
      Other
    }
  }
  let date = first(f, ["date", "issued", "year"])
  let year = year_of(date)
  let url = first(f, ["url"])
  let supplied = doi_id(first(f, ["doi"]))
  let doi = if supplied == "" && doi_id(url) != url {
    doi_id(url)
  } else {
    supplied
  }
  let fields = {
    "title": first(f, ["title"]),
    "year": year,
    "date": date,
    "container": first(f, [
      "container-title", "journal", "journaltitle", "booktitle",
    ]),
    "volume": first(f, ["volume"]),
    "issue": first(f, ["issue", "number"]),
    "number": first(f, ["number", "patentnumber", "standardnumber"]),
    "place": first(f, ["publisher-place", "address", "location"]),
    "publisher": first(f, ["publisher", "school", "institution", "organization"]),
    "pages": first(f, ["page", "pages", "article-number", "eid"])
    .replace_all(old="--", new="-")
    .replace_all(old="–", new="-")
    .replace_all(old="—", new="-"),
    "url": url,
    "doi": doi,
    "accessed": first(f, ["accessed", "urldate"]),
    "edition": first(f, ["edition"]),
    "language": first(f, ["language", "langid"]),
    "sortkey": first(f, ["sortkey"]),
  }
  self.entries.push({ key, kind, source, authors, fields, })
}
