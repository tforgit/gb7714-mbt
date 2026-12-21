///|
test "chapter inherits book data after parsing but not its identity or pagination" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@incollection{part,author={周南},title={文献去重},pages={11--23},crossref={manual}}
      #|@book{manual,editor={李林},title={数字图书馆},edition=2,year=2024,address={北京},publisher={书局},pages={1--400},doi={10.5555/whole}}
    ),
  )
  assert_eq(lib.diagnostics.length(), 0)
  assert_eq(
    lib.render(),
    (
      #|[1] 周南. 文献去重[M]//李林. 数字图书馆. 2版. 北京: 书局, 2024: 11-23.
      #|[2] 李林. 数字图书馆[M]. 2版. 北京: 书局, 2024: 1-400. DOI:10.5555/whole.
    ),
  )
  assert_true(
    lib
    .render(style=AuthorYear)
    .contains(
      "周南, 2024. 文献去重[M]//李林. 数字图书馆. 2版. 北京: 书局: 11-23.",
    ),
  )
}

///|
test "container-author is separate from the chapter author and editor" {
  let csl = @gb7714.parse_csl(
    (
      #|{"type":"chapter","id":"s","author":[{"family":"Ray","given":"Jane"}],"container-author":[{"family":"Fox","given":"Chris"}],"editor":[{"literal":"Lab"}],"title":"Study","container-title":"Data","edition":3,"publisher-place":"York","publisher":"Press","issued":{"date-parts":[[2022]]},"page":"1-10"}
    ),
  )
  let bib = @gb7714.parse_bibtex(
    "@inbook{s,author={Jane Ray},bookauthor={Chris Fox},title={Study},booktitle={Data},edition=3,address={York},publisher={Press},year=2022,pages={1--10}}",
  )
  assert_eq(
    csl.render(),
    "[1] RAY J. Study[M]//FOX C. Data. 3rd ed. York: Press, 2022: 1-10.",
  )
  assert_eq(csl.render(style=AuthorYear), bib.render(style=AuthorYear))
  assert_eq(csl.diagnostics.length(), 0)
}

///|
test "chapter metadata overrides its parent; chapter author never taken from book" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@book{b,author={Alan Doe},title={Base},edition=4,year=2021,address={York},publisher={Press}}
      #|@inbook{a,title={Topic},editor={Jane Hill},booktitle={Reissue},edition=1,year=2024,pages=88,crossref={b}}
      #|@inbook{c,author={Sam Fox},title={Next},pages=89,crossref={b}}
    ),
  )
  assert_eq(lib.diagnostics.length(), 1)
  assert_eq(lib.diagnostics[0].key, "a")
  assert_true(
    lib
    .render()
    .contains("[2] Topic[M]//HILL J. Reissue. York: Press, 2024: 88."),
  )
  assert_true(
    lib
    .render()
    .contains("[3] FOX S. Next[M]//DOE A. Base. 4th ed. York: Press, 2021: 89."),
  )
}

///|
test "wrong parent and incomplete chapters retain diagnostic locations" {
  let lib = @gb7714.parse_bibtex(
    "@proceedings{p,title={Forum}}\n@incollection{x,author={Jane Ray},title={Topic},crossref={p}}",
  )
  assert_true(
    lib.diagnostics.any(d => d.source == "line 2" && d.code == "crossref"),
  )
  for field in ["container", "pages", "year"] {
    assert_true(
      lib.diagnostics.any(d => d.key == "x" && d.message.contains(field)),
    )
  }
}

///|
test "translated electronic chapter does not invent a source author" {
  let lib = @gb7714.parse_bibtex(
    "@incollection{x,title={一章},author={李明},translator={张林},booktitle={读本},year=2025,pages=30,url={https://example.org},urldate={2026-03-02}}",
  )
  assert_eq(
    lib.render(),
    "[1] 李明. 一章[M/OL]. 张林, 译//读本. 2025: 30[2026-03-02]. https://example.org.",
  )
}
