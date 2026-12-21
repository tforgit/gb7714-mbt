///|
test "BibTeX groups, macros, quotes, comments, protected institutions and LaTeX" {
  let lib = @gb7714.parse_bibtex(
    (
      #|% @book{ignored}
      #|@comment{skip {nested}}
      #|@preamble{"ignore"}
      #|@STRING{j = "Computing" # { Today}}
      #|@article(k,
      #|  author = {{Research and Design} and Jean-Paul van Dam and 王明},
      #|  title = "An {A, {B}} \& C
      #|  study \_ \% \{x\}", % trailing
      #|  journal = J, year=2025, volume=1, pages="1--3",)
    ),
  )
  assert_eq(lib.diagnostics.length(), 0)
  let e = lib.entries[0]
  assert_eq(e.field("title"), "An A, B & C study _ % {x}")
  assert_eq(e.field("container"), "Computing Today")
  assert_eq(e.field("pages"), "1-3")
  assert_eq(e.authors.join("|"), "Research and Design|VAN DAM J-P|王明")
  assert_eq(e.source, "line 5")
}

///|
test "malformed input recovers at next entry with line information" {
  let lib = @gb7714.parse_bibtex(
    "@book{bad,\ntitle=,\n}\n@book{ok,title={good}}",
  )
  assert_true(lib.has_errors())
  assert_eq(lib.diagnostics[0].source, "line 2")
  assert_eq(lib.diagnostics[0].key, "bad")
  assert_eq(lib.entries[0].key, "ok")
  let more = @gb7714.parse_bibtex("@book{x,title={bad\n@book{y,title={good}}")
  assert_true(more.has_errors())
  assert_eq(more.entries[0].key, "y")
}

///|
test "CSL numbers, date-parts and names" {
  let lib = @gb7714.parse_csl(
    (
      #|{"id":12,"type":"article-journal","title":"结果","container-title":"刊","volume":2,"issue":"4","page":"6–9","author":[{"family":"李","given":"一"},{"family":"Doe","given":"Jane Ann"},{"literal":"Data Lab"}],"issued":{"date-parts":[[2024,3,2]]},"URL":"https://example.org","accessed":{"date-parts":[[2025,11,1]]},"DOI":"https://doi.org/10.1/Test"}
    ),
  )
  assert_eq(lib.diagnostics.length(), 0)
  let e = lib.entries[0]
  assert_eq(e.key, "12")
  assert_eq(e.field("date"), "2024-03-02")
  assert_eq(e.field("accessed"), "2025-11-01")
  assert_eq(e.field("doi"), "10.1/Test")
  assert_eq(e.authors.join("|"), "李一|DOE J A|Data Lab")
}

///|
test "strict JSON structure and bad input" {
  for s in ["", "[]", "[null]", "true", "{", "{\"id\":1,\"id\":2}"] {
    assert_true(@gb7714.parse_csl(s).has_errors())
  }
  assert_true(@gb7714.parse_bibtex("no records").has_errors())
}

///|
test "duplicates preserve all entries and reference the first" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@book{k,title="A Study",year=2024,doi={doi:10.1/abc}}
      #|@weird{k,title="a  study",year=2024,doi={https://doi.org/10.1/ABC}}
    ),
  )
  assert_eq(lib.entries.length(), 2)
  for code in ["duplicate-doi", "duplicate-title-year", "duplicate-key"] {
    let hits = lib.diagnostics.filter(d => d.code == code)
    assert_eq(hits.length(), 1)
    assert_true(hits[0].message.contains("line 1"))
    assert_eq(hits[0].source, "line 2")
  }
  assert_true(lib.diagnostics.any(d => d.code == "unknown-type"))
  assert_true(lib.diagnostics.any(d => d.code == "missing"))
}

///|
test "empty fields do not trigger false duplicate matches" {
  let lib = @gb7714.parse_csl("[{},{}]")
  assert_false(lib.diagnostics.any(d => d.code.has_prefix("duplicate")))
  assert_true(
    lib.diagnostics.any(d => d.source == "item 2" && d.message.contains("title")),
  )
}

///|
test "undefined macros and duplicate fields" {
  let lib = @gb7714.parse_bibtex(
    "@phdthesis{x,title=undef,title={OK},school={A}}",
  )
  assert_eq(lib.diagnostics[0].code, "undefined-macro")
  assert_eq(lib.diagnostics[1].code, "duplicate-field")
  assert_eq(lib.entries[0].field("title"), "OK")
  assert_eq(lib.entries[0].field("publisher"), "A")
}

///|
test "commented records stay hidden, CRLF line count remains accurate" {
  let lib = @gb7714.parse_bibtex(
    "@comment{\r\n@book{hide,title={no}}\r\n}\r\n@book{ok,title={yes}}",
  )
  assert_eq(lib.entries.length(), 1)
  assert_eq(lib.entries[0].source, "line 4")
  assert_false(lib.has_errors())
}

///|
test "date precision and leap years" {
  for
    value in [
      "2023-02-29", "1900-02-29", "2024-04-31", "2024-13-01", "2025-02", "2025-00-12",
    ] {
    let lib = @gb7714.parse_bibtex("@misc{x,urldate={" + value + "}}")
    assert_true(lib.diagnostics.any(d => d.code == "invalid-date"))
  }
  let lib = @gb7714.parse_bibtex("@misc{x,urldate={2000-02-29},date={2025-02}}")
  assert_false(lib.diagnostics.any(d => d.code == "invalid-date"))
}

///|
test "a resolver link matches a plain DOI across records" {
  let lib = @gb7714.parse_bibtex(
    "@book{x,url={https://doi.org/10.5555/A}}@book{y,doi={10.5555/a}}",
  )
  assert_true(lib.diagnostics.any(d => d.code == "duplicate-doi"))
}

///|
test "nested values are scanned iteratively" {
  let opening = Array::make(3000, "{").join("")
  let closing = Array::make(3000, "}").join("")
  let lib = @gb7714.parse_bibtex(
    "@book{x,title=" + opening + "🌙" + closing + "}",
  )
  assert_eq(lib.entries[0].field("title"), "🌙")
}
