///|
test "each duplicate points to the original file, once per rule" {
  let lib = @gb7714.parse_sources([
    {
      name: "a.bib",
      kind: BibTeX,
      text: "\n@book{ref,title={Two Words},year=2022,doi={10.5555/Id}}",
    },
    {
      name: "b.json",
      kind: Csl,
      text: (
        #|[{"id":"ref","type":"book","title":"two   words","issued":2022,"DOI":"https://doi.org/10.5555/id"}]
      ),
    },
    {
      name: "c.bib",
      kind: BibTeX,
      text: "@book{ref,title={Two Words},year=2022,doi={10.5555/ID}}",
    },
  ])
  assert_eq(lib.entries.length(), 3)
  for code in ["duplicate-key", "duplicate-doi", "duplicate-title-year"] {
    let ds = lib.diagnostics.filter(d => d.code == code)
    assert_eq(ds.length(), 2)
    assert_eq(ds[0].source, "b.json:item 1")
    assert_eq(ds[1].source, "c.bib:line 1")
    assert_true(ds.all(d => d.message.contains("a.bib:line 2")))
  }
}

///|
test "resolve a BibTeX chapter against a later CSL book before validation" {
  let lib = @gb7714.parse_sources([
    {
      name: "part.bib",
      kind: BibTeX,
      text: "@incollection{c,author={周南},title={主题},pages=6,crossref={p}}",
    },
    {
      name: "parent.json",
      kind: Csl,
      text: (
        #|{"id":"p","type":"book","title":"目录","editor":[{"literal":"图书馆"}],"publisher-place":"杭州","publisher":"书局","issued":{"date-parts":[[2024]]}}
      ),
    },
  ])
  assert_eq(lib.diagnostics.length(), 0)
  assert_eq(
    lib.render(),
    (
      #|[1] 周南. 主题[M]//图书馆. 目录. 杭州: 书局, 2024: 6.
      #|[2] 图书馆. 目录[M]. 杭州: 书局, 2024.
    ),
  )
}

///|
test "macro namespace is local even when the same token appears across files" {
  let lib = @gb7714.parse_sources([
    {
      name: "",
      kind: BibTeX,
      text: "@string{journal={Local}}@article{first,title=journal}",
    },
    { name: "", kind: BibTeX, text: "@article{second,title=journal}", },
  ])
  assert_eq(lib.entries[0].field("title"), "Local")
  assert_eq(lib.entries[1].field("title"), "journal")
  assert_true(
    lib.diagnostics.any(d => {
      d.code == "undefined-macro" && d.source == "source 2:line 1"
    }),
  )
}

///|
test "parse errors from individual sources survive aggregation and recovery" {
  let lib = @gb7714.parse_sources([
    { name: "a.json", kind: Csl, text: "[", },
    { name: "b.bib", kind: BibTeX, text: "% blank", },
    {
      name: "c.bib",
      kind: BibTeX,
      text: "@book{x,\ntitle=,}\n@book{valid,title={Ok}}",
    },
  ])
  assert_true(lib.has_errors())
  assert_eq(lib.entries[0].source, "c.bib:line 3")
  assert_eq(lib.diagnostics[0].source, "a.json:JSON")
  assert_eq(lib.diagnostics[1].source, "b.bib:line 1")
  assert_eq(lib.diagnostics[2].source, "c.bib:line 2")
  assert_true(@gb7714.parse_sources([]).has_errors())
}

///|
test "author year suffixes are assigned across sources only after merging" {
  let lib = @gb7714.parse_sources([
    {
      name: "a.bib",
      kind: BibTeX,
      text: "@article{z,author={Tim Doe},year=2024,title={Z}}",
    },
    {
      name: "b.bib",
      kind: BibTeX,
      text: "@article{a,author={Tim Doe},year=2024,title={A}}",
    },
  ])
  assert_eq(
    lib.render(style=AuthorYear),
    "DOE T, 2024a. A[J].\nDOE T, 2024b. Z[J].",
  )
  assert_true(lib.render().has_prefix("[1] DOE T. Z[J]"))
}
