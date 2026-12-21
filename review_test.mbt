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
