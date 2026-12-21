///|
fn aux_books() -> Array[@gb7714.Source] {
  [
    {
      name: "all.bib",
      kind: BibTeX,
      text: (
        #|@book{a,title={A},author={Jane Doe},year=2024}
        #|@book{b,title={B},author={Jane Doe},year=2024}
        #|@book{c,title={C},author={Jane Doe},year=2024}
      ),
    },
  ]
}

///|
test "classic aux traversal is in document order; ignore unrelated directives and comments" {
  let files : Array[@gb7714.AuxFile] = [
    {
      name: "docs/main.aux",
      text: "\uFEFF\\relax\r\n% \\citation{missing}\r\\citation{ b, a,b } % test\n\\@input{chapters/part.aux}\n\\citation{c}\n\\bibdata{ignored}",
    },
    {
      name: "docs/./chapters/part.aux",
      text: "\\@writefile{toc}{\\citation{missing}}\n\\citation{c,a}",
    },
  ]
  let lib = @gb7714.parse_sources(aux_books(), aux=files, standard=Gb2025)
  assert_eq(lib.entries.map(e => e.key).join(","), "b,a,c")
  assert_eq(lib.diagnostics.length(), 0)
  let diff = @gb7714.compare_standards(aux_books(), aux=files)
  assert_eq(diff.total, 3)
  assert_eq(diff.differences[0].key, "b")
}

///|
test "a wildcard includes all remaining entries in database order" {
  let lib = @gb7714.parse_sources(aux_books(), aux=[
    { name: "main.aux", text: "\\citation{c,*,a}", },
  ])
  assert_eq(lib.entries.map(e => e.key).join(","), "c,a,b")
  let bad = @gb7714.parse_sources(
    [{ name: "x", kind: BibTeX, text: "@book{,title={X}}", }],
    aux=[{ name: "main.aux", text: "\\citation{*}", }],
  )
  assert_true(bad.has_errors())
}

///|
test "unknown key in a child carries its actual file and line; no partial output" {
  let lib = @gb7714.parse_sources(aux_books(), aux=[
    { name: "main.aux", text: "\\citation{a}\n\\@input{child.aux}", },
    { name: "child.aux", text: "\\relax\n\n\\citation{b,X}", },
  ])
  assert_eq(lib.render(), "")
  assert_eq(lib.diagnostics[0].source, "child.aux:line 3")
  assert_eq(lib.diagnostics[0].code, "order-unknown")
  assert_true(lib.has_errors())
}

///|
test "invalid citation directives and unsupported dialects are fatal" {
  for
    bad in [
      "\\citation{}", "\\citation{*}\n\\citation{*}", "\\citation{b", "\\citation{a,,b}",
      "\\citation{a b}", "\\citation{a}\\citation{b}", "\\citation{\\macro}", "\\abx@aux@cite{0}{a}",
    ] {
    let lib = @gb7714.parse_sources(aux_books(), aux=[
      { name: "x", text: "\\citation{a}\n" + bad, },
    ])
    assert_true(lib.has_errors())
    assert_eq(lib.diagnostics[0].code, "aux-syntax")
    assert_eq(lib.entries.length(), 0)
  }
}

///|
test "explicit auxiliary file set rejects missing, cyclic, duplicate and unreferenced files" {
  for
    (body, other, code) in [
      ("\\@input{outside.aux}", "part.aux", "aux-missing"),
      ("\\@input{part.aux}", "part.aux", "aux-include"),
      ("\\citation{a}", "./root.aux", "aux-file"),
      ("\\citation{a}", "part.aux", "aux-unused"),
    ] {
    let lib = @gb7714.parse_sources(aux_books(), aux=[
      { name: "root.aux", text: body, },
      { name: other, text: "\\@input{root.aux}", },
    ])
    assert_true(lib.has_errors())
    assert_eq(lib.diagnostics[0].code, code)
  }
  let files : Array[@gb7714.AuxFile] = [
    { name: "doc.aux", text: "\\relax\n\\bibcite{a}{1}", },
  ]
  assert_eq(
    @gb7714.parse_sources(aux_books(), aux=files).diagnostics[0].code,
    "order-empty",
  )
  assert_true(
    @gb7714.parse_sources(aux_books(), aux=files, order="a").has_errors(),
  )
}
