///|
test "a previously unknown dataset only changes meaning on explicit opt-in" {
  let text = "@dataset{d,author={Jane Doe},title={Ice},version={V1},publisher={Repository},year=2024,urldate={2025-04-01},url={https://cstr.cn/123.X},cstr={CSTR:123.X}}"
  let old = @gb7714.parse_bibtex(text)
  assert_true(old.entries[0].kind == Other)
  assert_true(old.diagnostics.any(d => d.code == "unknown-type"))
  let lib = @gb7714.parse_bibtex(text, standard=Gb2025)
  assert_true(lib.entries[0].kind == Dataset)
  assert_eq(lib.diagnostics.length(), 0)
  assert_eq(
    lib.render(),
    "[1] Doe J. Ice[DS/OL]. V1. Repository (2024) [2025-04-01]. https://cstr.cn/123.X.",
  )
}

///|
test "arXiv metadata cannot override a published journal or hide incomplete preprints" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@article{j,title={Final},journal={Data},volume=2,date={2025},pages={5},eprint={1234.5},archiveprefix={arXiv}}
      #|@misc{p,title={Draft},archiveprefix={arXiv},eprint={1234.5},year=2024}
      #|@misc{m,title={Web},eprint={1234.5},url={https://example.org},urldate={2026-08-05}}
    ),
    standard=Gb2025,
  )
  assert_true(lib.entries[0].kind == Journal)
  assert_true(lib.entries[1].kind == Preprint)
  assert_true(lib.entries[2].kind == Web)
  assert_eq(lib.diagnostics.length(), 3)
  assert_true(lib.diagnostics.all(d => d.key == "p"))
}

///|
test "conditional visit validation, calendar dates and modified over issued" {
  let lib = @gb7714.parse_csl(
    (
      #|[{"id":"p","type":"preprint","title":"X","issued":{"date-parts":[[2024]]},"modified":{"date-parts":[[2025,2,3]]},"URL":"https://example.org/v2","accessed":{"date-parts":[[2025,2,29]]}},
      #|{"id":"d","type":"dataset","title":"D","URL":"https://example.org/d","issued":{"date-parts":[[2024,8]]}},
      #|{"id":"t","type":"thesis","title":"T","publisher":"School","URL":"https://example.org/t","accessed":{"date-parts":[[2025,1,2]]}}]
    ),
    standard=Gb2025,
  )
  assert_eq(lib.entries[0].field("date"), "2025-02-03")
  assert_eq(lib.diagnostics.length(), 3)
  assert_eq(lib.diagnostics[0].source, "item 1")
  assert_eq(lib.diagnostics[0].code, "invalid-date")
  assert_eq(lib.diagnostics[1].message, "缺少 accessed")
  assert_eq(lib.diagnostics[2].code, "incomplete-date")
  assert_false(lib.render().contains("[2025-01-02]"))
}

///|
test "a PID prefix is not a match, encoded query identifiers are not repeated" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@dataset{a,title={A},cstr={12.3},url={https://cstr.cn/12.30},urldate={2026-01-01}}
      #|@dataset{b,title={B},doi={10.5555/B},url={https://example.org/data?id=doi%3A10.5555%2Fb},urldate={2026-01-01}}
      #|@book{c,title={C},url={https://example.org/file},urn={URN:ISBN:234}}
    ),
    standard=Gb2025,
  )
  let text = lib.render()
  assert_true(text.contains("CSTR:12.3."))
  assert_false(text.contains("DOI:"))
  assert_true(text.contains("URN:ISBN:234."))
}

///|
test "paper map needs dimensions, electronic map uses its carrier" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@map{print,title={纸图},scale={1:2500}}
      #|@map{online,title={电子图},url={https://example.org/map}}
      #|@archive{film,title={旧档},carrier={mm},date={2023-01-02},archive={馆},address={市},url={https://example.org/a}}
      #|@book{bad,title={Bad},carrier={XX}}
    ),
    standard=Gb2025,
  )
  assert_eq(lib.diagnostics.length(), 2)
  assert_eq(lib.diagnostics[0].code, "invalid-carrier")
  assert_eq(lib.diagnostics[1].message, "缺少 dimensions")
  assert_true(
    lib.render().contains("电子图[CM/OL]. https://example.org/map."),
  )
  assert_true(lib.render().contains("旧档[A/MM]. 市: 馆, 2023-01-02."))
}

///|
test "serial intervals and newspaper editions remain distinct" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@periodical{a,title={Notes},year=2022,volume=3,number=2,publisher={Lab},address={York}}
      #|@periodical{b,title={Past},year=2020,endyear=2010}
      #|@newspaper{n,title={Article},journal={News},year=2024,month=feb,day=29,number=12}
    ),
    standard=Gb2025,
  )
  assert_eq(lib.diagnostics.length(), 1)
  assert_eq(lib.diagnostics[0].key, "b")
  assert_true(lib.render().contains("Notes[J]. 2022, 3(2)-. York: Lab, 2022-."))
  assert_true(lib.render().contains("Article[N]. News, 2024-02-29(12)."))
}

///|
test "a named meeting uses event date but a published conference uses the proceedings" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@inproceedings{a,title={Talk},eventtitle={Forum},eventdate={2022-03-05},year=2024,pages={4}}
      #|@inproceedings{b,title={Paper},eventtitle={Forum},eventdate={2022-03-05},year=2024,crossref={c},pages={2--8}}
      #|@proceedings{c,title={Notes},publisher={Lab},address={York},year=2024}
    ),
    standard=Gb2025,
  )
  assert_true(lib.render().contains("Talk[C]//Forum, 2022: 4."))
  assert_true(lib.render().contains("Paper[C]//Notes. York: Lab, 2024: 2-8."))
}

///|
test "patent holder, application number, publication date and pages" {
  let lib = @gb7714.parse_bibtex(
    "@patent{p,author={Author},holder={{A Lab}},title={Device},number={pub},applicationnumber={App-3},date={2022-01-02},pages={5}}",
    standard=Gb2025,
  )
  assert_eq(lib.render(), "[1] A Lab. Device: App-3[P]. 2022-01-02: 5.")
}

///|
test "two exports, mixed order, same-year suffixes and Markdown escaping" {
  let lib = @gb7714.parse_sources(
    [
      {
        name: "a",
        kind: BibTeX,
        text: "@preprint{p,title={Weave},author={Jane Doe},date={2024-04-01},urldate={2024-04-05},url={https://example.org/p}}",
      },
      {
        name: "b",
        kind: Csl,
        text: (
          #|{"id":"d","type":"dataset","title":"Data_set","author":[{"given":"Jane","family":"Doe"}],"issued":{"date-parts":[[2024,1,1]]},"accessed":{"date-parts":[[2024,2,2]]},"URL":"https://example.org/d"}
        ),
      },
    ],
    standard=Gb2025,
    order="p\nd\np",
  )
  assert_eq(lib.diagnostics.length(), 0)
  assert_eq(lib.entries.length(), 2)
  assert_true(lib.render().has_prefix("[1] Doe J. Weave[PP/OL]"))
  let md = lib.render(style=AuthorYear, format=Markdown)
  assert_true(md.has_prefix("- Doe J, 2024a. Data\\_set\\[DS/OL\\]"))
  assert_true(md.contains("Doe J, 2024b. Weave"))
}

///|
test "visit date, invalid carrier and subtitle on a website" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@website{w,title={World},subtitle={Today},url={https://example.org},carrier={cd},urldate={2026-07-02}}
    ),
    standard=Gb2025,
  )
  assert_eq(lib.entries[0].field("title"), "World: Today")
  assert_eq(lib.diagnostics[0].code, "invalid-carrier")
}

///|
test "CSTR and URN deduplication works across exports and after selection" {
  let sources : Array[@gb7714.Source] = [
    {
      name: "a",
      kind: BibTeX,
      text: "@book{a,title={A},cstr={https://cstr.cn/123.test},urn={ISBN:456}}",
    },
    {
      name: "b",
      kind: Csl,
      text: (
        #|{"type":"book","id":"b","title":"B","CSTR":"cstr:123.test","URN":"urn:ISBN:456"}
      ),
    },
  ]
  let lib = @gb7714.parse_sources(sources, standard=Gb2025)
  assert_eq(lib.diagnostics.length(), 2)
  assert_eq(lib.diagnostics[0].code, "duplicate-cstr")
  assert_eq(lib.diagnostics[1].code, "duplicate-urn")
  assert_true(lib.diagnostics[1].message.contains("a:line 1"))
  assert_eq(
    @gb7714.parse_sources(sources, standard=Gb2025, order="b").diagnostics.length(),
    0,
  )
  let bad = @gb7714.parse_bibtex(
    "@book{b,title={B},cstr={CSTR:}}",
    standard=Gb2025,
  )
  assert_eq(bad.diagnostics[0].code, "invalid-pid")
  assert_false(bad.render().contains("CSTR:"))
}

///|
test "accented names and query links are stable in 2025" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@article{a,title={A},author={René MÉNDEZ and Zoë HAŸ},year=2024,volume=4,journal={Reports},eid={e77},url={https://example.org/10.5555/x?view=full},doi={10.5555/x}}
    ),
    standard=Gb2025,
  )
  assert_eq(
    lib.render(),
    "[1] Méndez R, Haÿ Z. A[J/OL]. Reports, 2024, 4: e77. https://example.org/10.5555/x?view=full.",
  )
}
