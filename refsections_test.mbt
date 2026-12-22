///|
test "batch groups sparse ids across includes, deduplicating within each section only" {
  let aux : Array[@gb7714.AuxFile] = [
    {
      name: "main.aux",
      text: (
        #|\abx@aux@cite{2147483647}{b}
        #|\abx@aux@refsection{2}{1}
        #|\abx@aux@cite{0}{c}
        #|\@input{chapter.aux}
        #|\abx@aux@cite{0}{b}
        #|\abx@aux@cite{2147483647}{b}
      ),
    },
    {
      name: "chapter.aux",
      text: (
        #|\abx@aux@cite{10}{b}
        #|\abx@aux@segm{10}{1}{b}
        #|\abx@aux@cite{2147483647}{a}
        #|\abx@aux@cite{3}{a}
      ),
    },
  ]
  for edition in [@gb7714.Gb2015, @gb7714.Gb2025] {
    let parts = @gb7714.parse_refsections(aux_books(), aux~, standard=edition).unwrap()
    assert_eq(parts.map(p => p.id.to_string()).join(","), "0,3,10,2147483647")
    assert_eq(
      parts.map(p => p.library.entries.map(e => e.key).join(",")).join(";"),
      "c,b;a;b;b,a",
    )
    for p in parts {
      let single = @gb7714.parse_sources(
        aux_books(),
        aux~,
        standard=edition,
        refsection=p.id,
      )
      for style in [@gb7714.Numeric, @gb7714.AuthorYear] {
        assert_eq(
          p.library.render_biblatex(style~).unwrap(),
          single.render_biblatex(style~).unwrap(),
        )
      }
    }
    assert_true(
      parts[3].library
      .render_biblatex(style=AuthorYear)
      .unwrap()
      .contains("2024b. B"),
    )
    assert_true(
      parts[2].library
      .render_biblatex(style=AuthorYear)
      .unwrap()
      .contains("2024. B"),
    )
  }
}

///|
test "batch fails as one unit and reports all unresolved sections with locations" {
  let aux : Array[@gb7714.AuxFile] = [
    {
      name: "root.aux",
      text: (
        #|\abx@aux@cite{1}{a}
        #|\abx@aux@cite{9}{unknown}
        #|\abx@aux@cite{2}{absent}
        #|\abx@aux@cite{2}{absent}
      ),
    },
  ]
  guard @gb7714.parse_refsections(aux_books(), aux~) is Err(ds) else {
    fail("partial result")
  }
  assert_eq(ds.length(), 2)
  assert_eq(ds[0].source, "root.aux:line 3")
  assert_eq(ds[0].key, "absent")
  assert_true(ds[0].message.contains("分区 2"))
  assert_eq(ds[1].code, "order-unknown")
  assert_true(ds[1].message.contains("分区 9"))
}

///|
test "batch rejects missing, orphaned, classic or ambiguous auxiliary data" {
  assert_true(@gb7714.parse_refsections(aux_books(), aux=[]) is Err(_))
  for
    text in [
      "", "\\citation{a}", "\\abx@aux@cite{2147483648}{a}", "\\abx@aux@refsection{1}{1}\n\\abx@aux@nociteall",
      "\\abx@aux@cite{4}{a}\n\\@input{other.aux}", "\\abx@aux@cite{2}{b}\n\\citation{c}",
    ] {
    assert_true(
      @gb7714.parse_refsections(aux_books(), aux=[{ name: "root.aux", text, }])
      is Err(_),
    )
  }
  let root : @gb7714.AuxFile = {
    name: "main.aux",
    text: "\\abx@aux@nociteall",
  }
  let all = @gb7714.parse_refsections(aux_books(), aux=[root]).unwrap()
  assert_eq(all[0].id, 0)
  assert_eq(all[0].library.entries.length(), 3)
  assert_true(
    @gb7714.parse_refsections(aux_books(), aux=[
      root,
      { name: "extra", text: "", },
    ])
    is Err(_),
  )
  assert_true(@gb7714.parse_refsections([], aux=[root]) is Err(_))
}

///|
test "batch scopes parent dependencies and ignores unrelated warnings" {
  let sources : Array[@gb7714.Source] = [
    {
      name: "book.bib",
      kind: BibTeX,
      text: (
        #|@book{p,title={Proceedings},publisher=unknown,year=2023,address={London}}
        #|@book{other,title={Unrelated},publisher=unresolved}
      ),
    },
    {
      name: "paper.bib",
      kind: BibTeX,
      text: (
        #|@incollection{part,author={J Doe},title={Paper},crossref={p},pages={1--3}}
        #|@book{b,author={J Doe},title={B},year=2023,address={York},publisher={Lab}}
      ),
    },
  ]
  let aux : Array[@gb7714.AuxFile] = [
    {
      name: "paper.aux",
      text: "\\abx@aux@cite{1}{part}\n\\abx@aux@cite{2}{b}",
    },
  ]
  let parts = @gb7714.parse_refsections(sources, aux~).unwrap()
  assert_eq(parts[0].library.entries[0].field("container"), "Proceedings")
  assert_true(
    parts[0].library.diagnostics.any(d => {
      d.key == "p" && d.code == "undefined-macro"
    }),
  )
  assert_false(parts[0].library.diagnostics.any(d => d.key == "other"))
  assert_eq(parts[1].library.diagnostics.length(), 0)
}
