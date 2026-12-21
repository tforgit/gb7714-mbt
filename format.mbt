///|
fn chinese(e : Entry) -> Bool {
  let lang = e.field("language").to_lower()
  if lang != "" {
    return lang.has_prefix("zh") || lang == "chinese" || lang == "中文"
  }
  han(e.field("title")) || (!e.authors.is_empty() && han(e.authors[0]))
}

///|
fn names_text(people : Array[String], more : Bool, zh : Bool) -> String {
  let sep = if zh { "，" } else { ", " }
  if people.is_empty() {
    return ""
  }
  if people.length() <= 3 && !more {
    return people.join(sep)
  }
  let shown = if people.length() > 3 { people[:3].to_owned() } else { people }
  shown.join(sep) + (if zh { "，等" } else { ", et al." })
}

///|
fn author_line(e : Entry, numeric : Bool) -> String {
  let zh = chinese(e)
  if !numeric && e.authors.is_empty() {
    return if zh { "佚名" } else { "Anon" }
  }
  names_text(e.authors, e.more_authors, zh)
}

///|
fn imprint(e : Entry) -> String {
  let mut place = e.field("place")
  let mut press = e.field("publisher")
  if e.kind
    is (Book | Chapter | Thesis | Conference | Standard | Report | Proceedings) &&
    e.field("url") == "" {
    if place == "" {
      place = if chinese(e) { "[出版地不详]" } else { "[S.l.]" }
    }
    if press == "" {
      press = if chinese(e) { "[出版者不详]" } else { "[s.n.]" }
    }
  }
  join_parts(place, ": ", press)
}

///|
fn join_parts(a : String, sep : String, b : String) -> String {
  if a == "" {
    b
  } else if b == "" {
    a
  } else {
    a + sep + b
  }
}

///|
fn sentence(s : String) -> String {
  if s == "" || s.has_suffix(".") {
    s
  } else {
    s + "."
  }
}

///|
fn mark(e : Entry) -> String {
  let tag = match e.kind {
    Journal | Periodical => "J"
    Dataset => "DS"
    Preprint => "PP"
    Archive => "A"
    MapSheet => "CM"
    Newspaper => "N"
    Book | Chapter => "M"
    Conference | Proceedings => "C"
    Thesis => "D"
    Patent => "P"
    Standard => "S"
    Report => "R"
    Web => "EB"
    Other => "Z"
  }
  let medium = e.field("carrier")
  if medium != "" {
    "[\{tag}/\{medium}]"
  } else if needs_visit(e) || e.field("url") != "" {
    "[\{tag}/OL]"
  } else {
    "[\{tag}]"
  }
}

///|
fn publication(e : Entry, numeric : Bool, modern : Bool) -> String {
  let year = if numeric { e.field("year") } else { "" }
  let date = e.field("date")

  let pages = e.field("pages")
  if modern {
    let shown_date = if numeric || date.length() > 4 { date } else { "" }
    match e.kind {
      Standard | Web | Dataset | Preprint => return ""
      Newspaper => {
        let issue = e.field("issue")
        let edition = if issue == "" { "" } else { "(\{issue})" }
        return join_parts(e.field("container"), ", ", shown_date + edition)
      }
      Archive =>
        return join_parts(join_parts(imprint(e), ", ", shown_date), ": ", pages)
      MapSheet =>
        return join_parts(
          join_parts(imprint(e), ", ", year),
          ". ",
          e.field("dimensions"),
        )
      Periodical => return serial_publication(e, numeric)
      Proceedings | Conference => if meeting_only(e) { return "" }
      Patent | Report => return join_parts(shown_date, ": ", pages)
      Journal =>
        if online_first(e) {
          return join_parts(e.field("container"), ", ", shown_date)
        }
      _ => ()
    }
  }
  match e.kind {
    Journal => {
      let issue = e.field("issue")
      let mut details = join_parts(year, ", ", e.field("volume"))
      if issue != "" {
        details += "(\{issue})"
      }
      let name = e.field("container")
      let sep = if details.has_prefix("(") { "" } else { ", " }
      join_parts(join_parts(name, sep, details), ": ", pages)
    }
    Patent => if numeric || date.length() > 4 { date } else { "" }
    Web => {
      let dated = if date.length() > 4 { "(\{date})" } else { year }
      join_parts(imprint(e), if date.length() > 4 { " " } else { ", " }, dated)
    }
    _ => join_parts(join_parts(imprint(e), ", ", year), ": ", pages)
  }
}

///|
fn edition(e : Entry) -> String {
  let v = e.field("edition")
  if v == "" || v == "1" {
    return ""
  }
  if !v.iter().all(c => c.is_ascii_digit()) {
    return v
  }
  if chinese(e) {
    return v + "版"
  }
  let ending = if v.has_suffix("11") || v.has_suffix("12") || v.has_suffix("13") {
    "th"
  } else if v.has_suffix("1") {
    "st"
  } else if v.has_suffix("2") {
    "nd"
  } else if v.has_suffix("3") {
    "rd"
  } else {
    "th"
  }
  v + ending + " ed"
}

///|
fn translator_credit(e : Entry) -> String {
  let names = names_text(e.translators.people, e.translators.more, chinese(e))
  if names == "" {
    return ""
  }
  if chinese(e) {
    names + ", 译"
  } else {
    "Translated by " + names
  }
}

///|
fn render_entry(
  e : Entry,
  creator : String,
  numeric : Bool,
  suffix : String,
  modern : Bool,
) -> String {
  let mut title = e.field("title")
  let numbered_standard = modern && e.kind == Standard
  if numbered_standard {
    title = join_parts(e.field("number"), " ", title)
  } else if e.kind == MapSheet {
    title = join_parts(title, ". ", e.field("scale"))
  } else if e.kind is (Patent | Standard | Report | Archive) {
    title = join_parts(title, ": ", e.field("number"))
  }
  title += mark(e)
  if modern && meeting_only(e) {
    let event = join_parts(
      e.field("event"),
      ", ",
      if numeric {
        e.field("year")
      } else {
        ""
      },
    )
    title = join_parts(title, "//", join_parts(event, ": ", e.field("pages")))
  } else if e.kind == Conference || e.kind == Chapter {
    let credit = translator_credit(e)
    if credit != "" {
      title = sentence(title) + " " + credit
    }
    let lead = if e.kind == Chapter && !e.container_authors.people.is_empty() {
      e.container_authors
    } else {
      e.editors
    }
    let names = names_text(lead.people, lead.more, chinese(e))
    let container = join_parts(sentence(names), " ", e.field("container"))
    title = join_parts(title, "//", container)
  }
  let head = if numbered_standard {
    ""
  } else if numeric {
    creator
  } else {
    join_parts(creator, ", ", e.field("year") + suffix)
  }
  let mut body = join_parts(sentence(head), " ", title)
  if e.kind == Book || (modern && e.kind is (Journal | Newspaper)) {
    let credit = translator_credit(e)
    if credit != "" {
      body = sentence(body) + " " + credit
    }
  }
  if e.kind is (Book | Chapter | MapSheet) {
    let ed = edition(e)
    if ed != "" {
      body = sentence(body) + " " + ed
    }
  }
  let pubinfo = publication(e, numeric, modern)
  if pubinfo != "" {
    body = sentence(body) + " " + pubinfo
  }
  let accessed = e.field("accessed")
  if modern && needs_visit(e) {
    let date = e.field("date")
    let event = if date != "" && (numeric || date.length() > 4) {
      "(\{date})"
    } else {
      ""
    }
    let visit = if accessed == "" { "" } else { "[\{accessed}]" }
    let version = e.field("version")
    if version != "" {
      body = sentence(body) + " " + version
    }
    let dates = join_parts(
      e.field("platform"),
      " ",
      join_parts(event, " ", visit),
    )
    if dates != "" {
      body = sentence(body) + " " + dates
    }
  } else if !modern && accessed != "" {
    body += "[\{accessed}]"
  }
  let url = e.field("url")
  let doi = e.field("doi")
  if url != "" {
    body = sentence(body) + " " + url
  }
  if doi != "" && !doi_in_url(doi, url) {
    body = sentence(body) + " DOI:" + doi
  }
  sentence(if modern { append_pids(body, e) } else { body })
}

///|
/// Keep Markdown inert when titles contain underscores, links or inline HTML.
fn markdown(s : String) -> String {
  let out = StringBuilder()
  for c in s {
    if c == '&' {
      out.write_string("&amp;")
    } else {
      if "\\[]*_\u0060<>|~#!".contains_char(c) {
        out.write_char('\\')
      }
      out.write_char(c)
    }
  }
  out.to_string()
}

///|
/// Use one ICU collator per module. Other backends can provide explicit sortkey values.
#cfg(target="js")
extern "js" fn compare_zh(a : String, b : String) -> Int32 =
  #| (function () {
  #|   const collator = new Intl.Collator("zh-Hans-u-co-pinyin");
  #|   return (a,b) => collator.compare(a,b);
  #| })()

///|
#cfg(not(target="js"))
fn compare_zh(a : String, b : String) -> Int32 {
  lex_order(a, b)
}

///|
priv struct Row {
  entry : Entry
  creator : String
  zh : Bool
  key : String
  group : (String, String)
  index : Int32
}

///|
fn compare_rows(a : Row, b : Row) -> Int32 {
  if a.zh != b.zh {
    return if a.zh { -1 } else { 1 }
  }
  let order = if a.zh {
    compare_zh(a.key, b.key)
  } else {
    lex_order(a.key, b.key)
  }
  if order != 0 {
    return order
  }
  let years = a.entry.field("year").compare(b.entry.field("year"))
  if years != 0 {
    return years
  }
  let titles = lex_order(a.entry.field("title"), b.entry.field("title"))
  if titles != 0 {
    titles
  } else {
    a.index.compare(b.index)
  }
}

///|
fn letters(n : Int32) -> String {
  let last = (97 + n % 26).unsafe_to_char().to_string()
  if n < 26 {
    last
  } else {
    letters(n / 26 - 1) + last
  }
}

///|
/// Render a complete bibliography without a trailing newline. Does not mutate the input.
pub fn Library::render(
  lib : Library,
  style~ : Style = Numeric,
  format~ : Format = Text,
) -> String {
  let lines : Array[String] = []
  lib.each_reference(style, (_, s) => {
    lines.push(if format == Markdown { "- " + markdown(s) } else { s })
  })
  lines.join("\n")
}

///|
/// Emit the original selection index even after author-year sorting.
fn Library::each_reference(
  lib : Library,
  style : Style,
  output : (Int32, String) -> Unit,
) -> Unit {
  let modern = lib.standard == Gb2025
  let numeric = style == Numeric
  if numeric {
    for i, e in lib.entries {
      output(
        i,
        "[\{i+1}] " + render_entry(e, author_line(e, true), true, "", modern),
      )
    }
  } else {
    let totals : Map[(String, String), Int32] = Map([])
    let used : Map[(String, String), Int32] = Map([])
    let rows : Array[Row] = lib.entries.mapi((i, e) => {
      let creator = if modern && e.kind == Standard {
        e.field("number")
      } else {
        author_line(e, false)
      }
      let group = (
        creator,
        if modern && e.kind == Standard {
          ""
        } else {
          e.field("year")
        },
      )
      let explicit = e.field("sortkey")
      let key = if explicit != "" { explicit } else { creator }
      totals[group] = totals.get_or_default(group, 0) + 1
      {
        entry: e,
        creator,
        zh: chinese(e),
        key: key.to_upper(),
        group,
        index: i,
      }
    })
    rows.sort_by(compare_rows)
    for row in rows {
      let mut suffix = ""
      if totals[row.group] > 1 &&
        row.creator != "" &&
        row.entry.field("year") != "" {
        let n = used.get_or_default(row.group, 0)
        suffix = letters(n)
        used[row.group] = n + 1
      }
      output(
        row.index,
        render_entry(row.entry, row.creator, false, suffix, modern),
      )
    }
  }
}

///|
/// String.compare in the target toolchain compares length first.
fn lex_order(a : String, b : String) -> Int32 {
  for i = 0; i < a.length() && i < b.length(); i = i + 1 {
    if a[i] != b[i] {
      return a[i].compare(b[i])
    }
  }
  a.length().compare(b.length())
}
