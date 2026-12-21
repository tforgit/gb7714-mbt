///|
/// Choose before parsing so contributor normalization, validation and output agree.
#derive(Eq)
pub(all) enum StandardVersion {
  Gb2015
  Gb2025
}

///|
#derive(Eq)
pub(all) enum Kind {
  Journal
  Book
  Chapter
  Conference
  Proceedings
  Thesis
  Patent
  Standard
  Web
  Report
  Dataset
  Preprint
  Archive
  MapSheet
  Newspaper
  Periodical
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
/// The BibTeX sentinel "and others" indicates an incomplete list, never a person.
pub struct NameList {
  people : Array[String]
  more : Bool
}

///|
/// Author names are already normalized. Position is a BibTeX line or CSL item (1-based).
pub struct Entry {
  key : String
  kind : Kind
  source : String
  authors : Array[String]
  more_authors : Bool
  editors : NameList
  container_authors : NameList
  translators : NameList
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
  standard : StandardVersion
  entries : Array[Entry]
  diagnostics : Array[Diagnostic]
}

///|
pub fn Library::has_errors(self : Library) -> Bool {
  self.diagnostics.any(d => d.is_error())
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
/// A resolver query controls navigation and is not part of the DOI.
fn resolver_id(s : String) -> String {
  if s == "" {
    return ""
  }
  let lower = s.to_lower()
  for
    prefix in [
      "https://doi.org/", "http://doi.org/", "http://dx.doi.org/", "https://dx.doi.org/",
    ] {
    if lower.has_prefix(prefix) {
      let path = s[prefix.length():].split("?").next().unwrap_or("")
      return path.split("#").next().unwrap_or("").trim().to_owned()
    }
  }
  ""
}

///|
fn doi_id(s : String) -> String {
  let value = if s.to_lower().has_prefix("doi:") {
    s[4:].trim().to_owned()
  } else {
    s
  }
  let resolved = resolver_id(value)
  if resolved != "" {
    resolved
  } else {
    value
  }
}

///|
fn doi_in_url(doi : String, url : String) -> Bool {
  let id = doi.to_lower()
  let resolved = resolver_id(url)
  if resolved != "" {
    return resolved.to_lower() == id
  }
  // Publisher links can carry a complete DOI followed by /full or a query.
  if url.to_lower().split_once("/" + id) is Some((_, rest)) {
    return rest == "" ||
      rest.has_prefix("/") ||
      rest.has_prefix("?") ||
      rest.has_prefix("#")
  }
  false
}

///|
/// Keep the aliases at the input boundary. "number" means issue only for journals.
fn Library::add(
  self : Library,
  raw : String,
  key : String,
  source : String,
  byline : NameList,
  editors : NameList,
  container_authors : NameList,
  translators : NameList,
  f : Map[String, String],
) -> Unit {
  let ty = raw.to_lower()
  let modern = self.standard == Gb2025
  let kind = match ty {
    "dataset" if modern => Dataset
    "preprint" if modern => Preprint
    "archive" | "archival-document" if modern => Archive
    "map" if modern => MapSheet
    "newspaper" | "article-newspaper" | "newsarticle" if modern => Newspaper
    "periodical" if modern => Periodical
    "website" if modern => Web
    "article" | "misc" | "online" | "unpublished" if modern && is_preprint(f) =>
      Preprint
    "article" | "article-journal" => Journal
    "book" => Book
    "chapter" | "incollection" | "inbook" => Chapter
    "proceedings" => Proceedings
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
  let date = if modern && kind is (Web | Preprint | Dataset) {
    first(f, ["modified", "updated", "date", "issued", "created", "year"])
  } else if modern &&
    kind is (Conference | Proceedings) &&
    first(f, ["eventtitle", "event-title", "event"]) != "" &&
    first(f, ["booktitle", "container-title", "crossref"]) == "" {
    first(f, ["eventdate", "event-date", "date", "issued", "year"])
  } else {
    first(f, ["date", "issued", "year"])
  }
  let year = year_of(date)
  let url = first(f, ["url"])
  let supplied = doi_id(first(f, ["doi"]))
  let resolved = resolver_id(url)
  let doi = if supplied == "" { resolved } else { supplied }
  if supplied != "" &&
    resolved != "" &&
    supplied.to_lower() != resolved.to_lower() {
    self.warn(
      source, key, "doi-conflict", "DOI 与解析链接不一致，保留两者",
    )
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
  if modern {
    supplement_2025(kind, f, fields)
    for name in ["cstr", "urn"] {
      if f.get(name) is Some(v) && v != "" {
        let pid = labeled_pid(name.to_upper(), v)
        if pid == "" {
          self.warn(source, key, "invalid-pid", "空的永久标识符 " + name)
        } else {
          fields[name] = pid
        }
      }
    }
    let carrier = first(f, ["carrier"]).to_upper()
    if ["CD", "MT", "DK", "MM", "OL"].contains(carrier) {
      fields["carrier"] = carrier
    } else if carrier != "" {
      self.warn(
        source, key, "invalid-carrier", "载体应为 MT、DK、CD、OL 或 MM",
      )
    }
    let subtitle = first(f, ["subtitle"])
    if subtitle != "" && fields["title"] != "" {
      fields["title"] = fields["title"] + ": " + subtitle
    }
    if kind == Patent {
      let applicant = first(f, ["holder", "assignee"])
      if applicant != "" {
        fields["applicant"] = applicant
      }
      let number = first(f, ["application-number", "applicationnumber"])
      if number != "" {
        fields["number"] = number
      }
    }
  }
  let lead = if fields.get("applicant") is Some(holder) {
    { people: [holder], more: false, }
  } else if byline.people.is_empty() && kind is (Book | Report | Proceedings) {
    editors
  } else {
    byline
  }
  self.entries.push({
    key,
    kind,
    source,
    authors: lead.people,
    more_authors: lead.more,
    editors,
    container_authors,
    translators,
    fields,
  })
}

///|
/// Fatal diagnostics prevent complete and unambiguous output.
pub fn Diagnostic::is_error(d : Diagnostic) -> Bool {
  match d.code {
    "syntax"
    | "invalid-record"
    | "order-unknown"
    | "order-empty"
    | "order-ambiguous" => true
    _ => false
  }
}
