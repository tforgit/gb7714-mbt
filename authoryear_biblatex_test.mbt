///|
fn ay_bib(lib : @gb7714.Library) -> String raise {
  guard lib.render_biblatex(style=AuthorYear) is Ok(text) else {
    fail("expected a usable author-year export")
  }
  text
}

///|
test "author-year Biber ranks, suffixes and selection follow the same ordered rows" {
  let records =
    #|@book{z, author={Jane Doe}, year=2024, title={Z}}
    #|@book{a, author={Doe, Jane}, year=2024, title={A}}
    #|@book{cn, author={钟赛香 and 曲波}, year=2023, title={地理}}
  let lib = @gb7714.parse_bibtex(records)
  let before = lib.render()
  let out = ay_bib(lib)
  assert_true(out.has_prefix("@misc{cn,"))
  assert_true(out.contains("shortauthor = {{钟赛香等}}"))
  assert_true(out.contains("shortauthor = {{DOE}}"))
  assert_true(out.contains("sortkey = {3}"))
  assert_true(out.contains("usera = {DOE J, 2024a. A[M]"))
  assert_true(out.contains("usera = {DOE J, 2024b. Z[M]"))
  assert_eq(lib.render(), before)
  let part = @gb7714.parse_sources(
    [{ name: "a", kind: BibTeX, text: records, }],
    order="z\nz\n",
  )
  assert_true(ay_bib(part).contains("usera = {DOE J, 2024. Z[M]"))
}

///|
test "keep surname particles, literal names, initials and citation language" {
  let b =
    #|@book{a,author={Anna van der Waals and John Roe},year=2017,title={Climate}}
    #|@book{b,author={{Research and Design & Co}},year=2020,title={Design}}
    #|@book{c,editor={J. {de la Cruz}},year=2019,title={Records}}
    #|@book{d,year=2018,title={History}}
  let out = ay_bib(@gb7714.parse_bibtex(b))
  assert_true(out.contains("shortauthor = {{VAN DER WAALS et al.}}"))
  assert_true(out.contains("author = {{Research and Design \\& Co}}"))
  assert_true(out.contains("shortauthor = {{DE LA CRUZ}}"))
  assert_true(out.contains("author = {{Anon}}"))
  let csl =
    #|[{"id":"a","type":"book","title":"Climate","author":[{"family":"Waals","non-dropping-particle":"van der","given":"Anna"},{"family":"Roe","given":"John"}],"issued":2017}]
  assert_true(
    ay_bib(@gb7714.parse_csl(csl)).contains(
      "shortauthor = {{VAN DER WAALS et al.}}",
    ),
  )
}

///|
test "colliding short names retain distinct displayed bylines" {
  let data =
    #|@book{a,author={Ann Ray},title={A},year=2020}
    #|@book{b,author={Bo Ray},title={B},year=2020}
    #|@book{c,author={Bo Ray},title={C},year=2020}
  let out = ay_bib(@gb7714.parse_bibtex(data, standard=Gb2025))
  assert_false(out.contains("shortauthor"))
  assert_true(out.contains("Ray A, 2020. A"))
  assert_true(out.contains("Ray B, 2020a. B"))
  assert_true(out.contains("Ray B, 2020b. C"))
}

///|
test "reject missing year or ambiguous number but keep numbered 2025 standards" {
  let undated = @gb7714.parse_bibtex("@book{a,author={Jane Doe},title={A}}")
  guard undated.render_biblatex(style=AuthorYear) is Err(d) else {
    fail("missing year")
  }
  assert_eq(d.code, "bbl-year")
  assert_true(d.is_error())
  assert_true(undated.render_biblatex() is Ok(_))
  let std = "@standard{s,number={LAB 1—2025},title={水文}}"
  assert_true(
    ay_bib(@gb7714.parse_bibtex(std, standard=Gb2025)).contains(
      "shorthand = {LAB 1—2025}",
    ),
  )
  for
    other in [
      "@standard{t,number={LAB 1—2025},title={重复}}", "@standard{t,title={缺编号}}",
    ] {
    guard @gb7714.parse_bibtex(std + other, standard=Gb2025).render_biblatex(
        style=AuthorYear,
      )
      is Err(issue) else {
      fail("number")
    }
    assert_eq(issue.code, "bbl-standard")
  }
}

///|
test "zero-padded Biber ranks preserve order past nine and z" {
  let data = StringBuilder()
  for i in 0..<27 {
    data.write_string(
      "@book{k\{i},author={Roe, Amy},year=2020,title={Title \{i}}}\n",
    )
  }
  let out = ay_bib(@gb7714.parse_bibtex(data.to_string()))
  assert_true(out.contains("sortkey = {01}"))
  assert_true(out.contains("sortkey = {27}"))
  assert_true(out.contains("ROE A, 2020aa."))
}
