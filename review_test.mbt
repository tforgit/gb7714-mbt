///|
test "8.1.3 anonymous papers use a language-specific byline only for author-year" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@article{a,title={调查},journal={季刊},year=2024,volume=1,pages=4}
      #|@article{b,title={Study},journal={Review},year=2024,volume=2,pages=5}
    ),
  )
  assert_eq(
    lib.render(style=AuthorYear),
    (
      #|佚名, 2024. 调查[J]. 季刊, 1: 4.
      #|Anon, 2024. Study[J]. Review, 2: 5.
    ),
  )
  assert_true(lib.render().has_prefix("[1] 调查[J]"))
  assert_true(lib.diagnostics.any(d => d.code == "missing"))
}

///|
test "8.4 missing print publication data and electronic exception" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@book{a,author={王明},title={图书},year=2022,address={上海}}
      #|@book{b,author={M. Kay},title={Book},year=2022,publisher={Press}}
      #|@book{c,author={M. Kay},title={Online},year=2022,url={https://example.org},urldate={2023-03-05}}
    ),
  )
  assert_eq(
    lib.render(),
    (
      #|[1] 王明. 图书[M]. 上海: [出版者不详], 2022.
      #|[2] KAY M. Book[M]. [S.l.]: Press, 2022.
      #|[3] KAY M. Online[M/OL]. 2022[2023-03-05]. https://example.org.
    ),
  )
  assert_eq(lib.diagnostics.length(), 2)
}

///|
test "8.1.1 initials, particles, protected surnames, explicit truncation" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@article{x,author={Augustus De Morgan and J.R.R. Tolkien and Jane {Van Dyke}},title={Title}}
      #|@article{y,author={Doe, J.P. and others},title={Other}}
      #|@article{z,author={张三 and others},title={文章}}
      #|@article{w,author={{Others}},title={Notes}}
    ),
  )
  assert_eq(
    lib.render(),
    (
      #|[1] DE MORGAN A, TOLKIEN J R R, VAN DYKE J. Title[J].
      #|[2] DOE J P, et al. Other[J].
      #|[3] 张三，等. 文章[J].
      #|[4] Others. Notes[J].
    ),
  )
}

///|
test "4.2.2 conference editor follows separator and never replaces the paper author" {
  let bib = @gb7714.parse_bibtex(
    "@inproceedings{a,author={Ada Jones},editor={Tim Lee},title={Trial},booktitle={Works},address={York},publisher={Press},year=2019,pages={1--3}}",
  )
  let csl = @gb7714.parse_csl(
    (
      #|{"id":"a","type":"paper-conference","author":[{"family":"Jones","given":"Ada"}],"editor":[{"family":"Lee","given":"Tim"}],"title":"Trial","container-title":"Works","publisher-place":"York","publisher":"Press","issued":{"date-parts":[[2019]]},"page":"1-3"}
    ),
  )
  assert_eq(
    bib.render(),
    "[1] JONES A. Trial[C]//LEE T. Works. York: Press, 2019: 1-3.",
  )
  assert_eq(csl.render(), bib.render())
  assert_eq(csl.render(style=AuthorYear), bib.render(style=AuthorYear))
  let missing = @gb7714.parse_bibtex(
    "@inproceedings{x,editor={Tim Lee},title={Trial}}",
  )
  assert_true(missing.entries[0].authors.is_empty())
}

///|
test "translated books preserve both contributors" {
  let lib = @gb7714.parse_bibtex(
    "@book{k,author={甲},title={例},translator={乙 and 丙},address={北京},publisher={书局},year=2021,edition=2}",
  )
  assert_eq(
    lib.render(),
    "[1] 甲. 例[M]. 乙，丙, 译. 2版. 北京: 书局, 2021.",
  )
}

///|
test "resolver query and fragment are not part of the DOI" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@article{a,url={https://doi.org/10.5555/ABC?from=ref#page}}
      #|@article{b,doi={10.5555/abc}}
    ),
  )
  assert_eq(lib.entries[0].field("doi"), "10.5555/ABC")
  assert_true(lib.diagnostics.any(d => d.code == "duplicate-doi"))
}

///|
test "a DOI prefix in a different identifier is not a match" {
  let lib = @gb7714.parse_bibtex(
    "@article{x,title={Paper},doi={10.5555/abc},url={https://doi.org/10.5555/abc2}}",
  )
  assert_true(lib.render().has_suffix(". DOI:10.5555/abc."))
  assert_true(lib.diagnostics.any(d => d.code == "doi-conflict"))
}

///|
test "CSL malformed date-parts cannot silently turn into a valid year" {
  for
    p in [
      "[2024,null,3]", "[2024,1,1,1]", "[2024,{}]", "[2024,[]]", "[]", "2024",
    ] {
    let lib = @gb7714.parse_csl("{\"issued\":{\"date-parts\":[" + p + "]}}")
    assert_true(lib.diagnostics.any(d => d.code == "invalid-date"))
  }
}

///|
test "CSL publication dates with valid month precision and compact initials" {
  let lib = @gb7714.parse_csl(
    (
      #|{"type":"book","id":"b","title":"Test","author":[{"family":"Wang","given":"J.R."}],"issued":{"date-parts":[[2024,2]]},"publisher":"House","publisher-place":"York"}
    ),
  )
  assert_eq(lib.entries[0].field("date"), "2024-02")
  assert_eq(lib.diagnostics.length(), 0)
  assert_eq(lib.render(), "[1] WANG J R. Test[M]. York: House, 2024.")
}

///|
test "common TeX accents agree with UTF-8 names and titles" {
  let bib = @gb7714.parse_bibtex(
    (
      #|@book{x,author={M{\"u}ller, Hans and Ren{\'e} Durand and Fran\c{c}ois Garc\'{i}a},title={The Caf\'e},year=2024,address={York},publisher={Press}}
    ),
  )
  let utf = @gb7714.parse_bibtex(
    "@book{x,author={Müller, Hans and René Durand and François García},title={The Café},year=2024,address={York},publisher={Press}}",
  )
  assert_eq(bib.render(), utf.render())
  assert_eq(
    utf.render(),
    "[1] MÜLLER H, DURAND R, GARCÍA F. The Café[M]. York: Press, 2024.",
  )
}

///|
test "patent and web dates combine separate fields without manufacturing a day" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@patent{p,holder={研究所},title={装置},number={P1},year=2024,month=feb,day=29}
      #|@misc{w,author={机构},title={手册},year=2024,month=6,url={https://example.org},urldate={2025-01-01}}
    ),
  )
  assert_eq(lib.entries[0].field("date"), "2024-02-29")
  assert_eq(lib.entries[1].field("date"), "2024-06")
  assert_true(
    lib.diagnostics.any(d => d.key == "w" && d.code == "incomplete-date"),
  )
  assert_false(lib.diagnostics.any(d => d.key == "p"))
}

///|
test "escaped TeX symbols and URL wrapper remain literal" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@misc{x,title={A \& B},url={\url{https://example.org/~a/foo\_bar?q=1\&v=2}}}
    ),
  )
  assert_eq(
    lib.entries[0].field("url"),
    "https://example.org/~a/foo_bar?q=1&v=2",
  )
}

///|
test "bad BibTeX syntax stays localized and a trailing macro comma is allowed" {
  for
    bad in [
      "@{}", "@book x", "@string{=x}", "@book{x,,}", "@article{x,title \"T\"}", "@article{x,title=\"abc}\"}",
      "@book{a,title={end\\",
    ] {
    let lib = @gb7714.parse_bibtex("% comment\n" + bad)
    assert_true(lib.has_errors())
    assert_eq(lib.diagnostics[0].source, "line 2")
  }
  let lib = @gb7714.parse_bibtex(
    "@string{X={Ok},} @book{k,title=X,crossref={none}}",
  )
  assert_eq(lib.entries[0].field("title"), "Ok")
  assert_true(lib.diagnostics.any(d => d.code == "crossref"))
}

///|
test "CSL date alternatives, arrays and contributor warnings" {
  let lib = @gb7714.parse_csl(
    (
      #|[{"id":"a","type":"book","title":"Book","author":"oops","editor":[{}, "Lab"],"issued":{"raw":"2024"},"publisher-place":"York","publisher":"Press"},
      #|{"id":"b","type":"article-journal","title":"Article","author":[{"family":"Weiß","given":"Jane"}],"container-title":["J"],"issued":{"literal":"2021"},"volume":"1","page":"2","URL":"https://publisher.example/doi/10.5555/A/full","DOI":"10.5555/a","accessed":"2025-01-02"}]
    ),
  )
  assert_eq(lib.diagnostics.filter(d => d.code == "invalid-name").length(), 2)
  assert_eq(
    lib.render(),
    (
      #|[1] Lab. Book[M]. York: Press, 2024.
      #|[2] WEISS J. Article[J/OL]. J, 2021, 1: 2[2025-01-02]. https://publisher.example/doi/10.5555/A/full.
    ),
  )
}

///|
test "editions, English translator and Markdown entities" {
  for
    pair in [
      ("1", ""),
      ("2", "2nd ed. "),
      ("3", "3rd ed. "),
      ("4", "4th ed. "),
      ("11", "11th ed. "),
      ("21", "21st ed. "),
      ("Rev.", "Rev. "),
    ] {
    let (v, expected) = pair
    let lib = @gb7714.parse_bibtex(
      "@book{x,langid={english},author={A. Li},translator={Sam Lee},title={A \\& B},edition={" +
      v +
      "},address={York},publisher={Press},year=2021}",
    )
    assert_eq(
      lib.render(),
      "[1] LI A. A & B[M]. Translated by LEE S. " +
      expected +
      "York: Press, 2021.",
    )
    assert_true(lib.render(format=Markdown).contains("A &amp; B"))
  }
}

///|
test "invalid publication dates cannot pass checks or synthesize a patent day" {
  for d in ["202X", "202", "2023-0a-04", "2023-1-06"] {
    let lib = @gb7714.parse_bibtex("@book{a,date={" + d + "}}")
    assert_true(lib.diagnostics.any(x => x.code == "invalid-date"))
  }
  let lib = @gb7714.parse_bibtex(
    "@patent{k,author={机构},title={笔},number={P1},year=2025}",
  )
  assert_true(lib.diagnostics.any(d => d.code == "incomplete-date"))
  assert_eq(lib.render(style=AuthorYear), "机构, 2025. 笔: P1[P].")
}

///|
test "explicit sorting overrides and language choice" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@article{a,author={张一},sortkey={A},title={One},year=2024,language={zh-CN}}
      #|@article{b,author={陈二},sortkey={B},title={Two},year=2024,language={zh-CN}}
    ),
  )
  assert_true(lib.render(style=AuthorYear).has_prefix("张一"))
}
