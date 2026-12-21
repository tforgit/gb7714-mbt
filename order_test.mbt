///|
test "first use assigns numbers, repeated keys share a single row" {
  let lib = @gb7714.parse_sources(
    [
      {
        name: "one.bib",
        kind: BibTeX,
        text: "@article{A,title={First}}@article{a,title={Second}}",
      },
      {
        name: "two.json",
        kind: Csl,
        text: "{\"id\":\"文 献\",\"type\":\"article-journal\",\"title\":\"第三\"}",
      },
    ],
    order="\uFEFF 文 献  \r\n\r\na\n文 献\rA\na\n",
  )
  assert_false(lib.has_errors())
  assert_eq(lib.render(), "[1] 第三[J].\n[2] Second[J].\n[3] First[J].")
  assert_eq(lib.entries[0].source, "two.json:item 1")
}

///|
test "resolve parents before filtering and validate only the selected records" {
  let lib = @gb7714.parse_sources(
    [
      {
        name: "file.bib",
        kind: BibTeX,
        text: (
          #|@incollection{ch,title={Chapter},author={Sam Lee},crossref={book},pages={10--14}}
          #|@book{book,editor={A. West},title={Manual},address={Bath},publisher={Press},year=2024}
          #|@weird{skip,year=202Q,title=undefined}
        ),
      },
    ],
    order="ch",
  )
  assert_eq(lib.diagnostics.length(), 0)
  assert_eq(
    lib.render(),
    "[1] LEE S. Chapter[M]//WEST A. Manual. Bath: Press, 2024: 10-14.",
  )
}

///|
test "missing and ambiguous selection report manifest lines and both conflicting sources" {
  let lib = @gb7714.parse_sources(
    [
      { name: "a.bib", kind: BibTeX, text: "@book{a}@book{b}", },
      { name: "b.bib", kind: BibTeX, text: "\n@book{a}", },
    ],
    order="b\n\nmissing\na\nmissing",
    order_name="refs.txt",
  )
  assert_true(lib.has_errors())
  assert_eq(lib.entries.length(), 0)
  assert_eq(lib.diagnostics.length(), 2)
  assert_eq(lib.diagnostics[0].code, "order-unknown")
  assert_eq(lib.diagnostics[0].source, "refs.txt:line 3")
  assert_eq(lib.diagnostics[1].code, "order-ambiguous")
  assert_eq(lib.diagnostics[1].source, "refs.txt:line 4")
  assert_true(lib.diagnostics[1].message.contains("a.bib:line 1"))
  assert_true(lib.diagnostics[1].message.contains("b.bib:line 2"))
}

///|
test "empty list never expands to the entire library" {
  let lib = @gb7714.parse_sources(
    [{ name: "x", kind: BibTeX, text: "@book{b}", }],
    order="\n \t \n",
  )
  assert_true(lib.has_errors())
  assert_eq(lib.diagnostics[0].code, "order-empty")
  assert_eq(lib.render(), "")
}

///|
test "selection recalculates year suffixes and the duplicate baseline" {
  let data : Array[@gb7714.Source] = [
    {
      name: "one",
      kind: BibTeX,
      text: (
        #|@article{a,title={A},author={Jane Doe},year=2024,doi={10.5555/q}}
        #|@article{b,title={B},author={Jane Doe},year=2024,doi={10.5555/q}}
        #|@article{c,title={C},author={Jane Doe},year=2024,doi={10.5555/q}}
      ),
    },
  ]
  let one = @gb7714.parse_sources(data, order="c")
  assert_eq(one.render(style=AuthorYear), "DOE J, 2024. C[J]. DOI:10.5555/q.")
  assert_false(one.diagnostics.any(d => d.code == "duplicate-doi"))
  let two = @gb7714.parse_sources(data, order="c\nb\nc")
  assert_eq(
    two.render(style=AuthorYear),
    "DOE J, 2024a. B[J]. DOI:10.5555/q.\nDOE J, 2024b. C[J]. DOI:10.5555/q.",
  )
  let hits = two.diagnostics.filter(d => d.code == "duplicate-doi")
  assert_eq(hits.length(), 1)
  assert_true(hits[0].message.contains("one:line 3"))
  assert_eq(hits[0].source, "one:line 2")
}

///|
test "selection cannot hide a damaged source or warnings on selected records" {
  let lib = @gb7714.parse_sources(
    [
      {
        name: "one",
        kind: BibTeX,
        text: "@book{bad,title=,}\n@article{x,title=unknown}",
      },
    ],
    order="x",
  )
  assert_true(lib.has_errors())
  assert_true(lib.diagnostics.any(d => d.code == "syntax" && d.key == "bad"))
  assert_true(
    lib.diagnostics.any(d => d.code == "undefined-macro" && d.key == "x"),
  )
}

///|
test "a parent can affect output even when its own row is omitted" {
  let lib = @gb7714.parse_sources(
    [
      {
        name: "paper.bib",
        kind: BibTeX,
        text: "@incollection{p,title={Chapter},author={Sam Lee},crossref={b},pages={1--5}}",
      },
      {
        name: "books.bib",
        kind: BibTeX,
        text: "@book{b,title=missingMacro,editor={Bob Roe},address={York},publisher={Press},year=2024}",
      },
    ],
    order="p",
  )
  assert_eq(lib.entries.length(), 1)
  assert_eq(lib.diagnostics.length(), 1)
  assert_eq(lib.diagnostics[0].source, "books.bib:line 1")
  assert_eq(lib.diagnostics[0].code, "undefined-macro")
}
