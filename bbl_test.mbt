///|
test "numeric BBL uses selected keys once and the same edition as text" {
  let sources : Array[@gb7714.Source] = [
    {
      name: "lib.bib",
      kind: BibTeX,
      text: "@book{x_2,title={Other}}@book{a:b-1.0/3+,title={Data},author={Jane Doe},address={York},publisher={House},year=2025}",
    },
  ]
  let lib = @gb7714.parse_sources(
    sources,
    order="a:b-1.0/3+\na:b-1.0/3+",
    standard=Gb2025,
  )
  guard lib.render_bbl() is Ok(value) else { fail("expected BBL") }
  assert_eq(
    value,
    (
      #|\begin{thebibliography}{9}
      #|\bibitem{a:b-1.0/3+} Doe J. Data[M]. York: House, 2025.
      #|\end{thebibliography}
    ),
  )
  let legacy = @gb7714.parse_sources(sources, order="a:b-1.0/3+\nx_2")
  guard legacy.render_bbl() is Ok(old) else { fail("expected 2015 BBL") }
  assert_true(old.contains("DOE J. Data[M]"))
  assert_true(old.contains("\\bibitem{x_2}"))
  assert_false(old.contains("[1]"))
}

///|
test "bibliographic text cannot inject TeX commands, comments or superscript escapes" {
  let lib = @gb7714.parse_csl(
    (
      #|{"type":"book","id":"a","title":"Q & A 50% #2 $ _ ~ ^^^^005c {X} \\input{local} <Y> | 中文","issued":2024}
    ),
  )
  guard lib.render_bbl() is Ok(text) else { fail("expected BBL") }
  for
    expected in [
      "\\&", "\\%", "\\#", "\\$", "\\_", "\\textasciitilde{}", "\\textasciicircum{}",
      "\\{X\\}", "\\textbackslash{}input\\{local\\}", "\\textless{}Y\\textgreater{}",
      "\\textbar{}", "中文",
    ] {
    assert_true(text.contains(expected))
  }
  assert_false(text.contains("\\input"))
  assert_false(text.contains("^^"))
}

///|
test "invalid or duplicate TeX keys and damaged input never produce partial BBL" {
  for
    key in [
      "", "two words", "x,other", "bad%", "{x}", "x\\relax", "x#", "a^b", "*", "中文",
    ] {
    let data : Json = { "id": key, "type": "book", "title": "Item" }
    let lib = @gb7714.parse_csl(data.stringify())
    let n = lib.diagnostics.length()
    guard lib.render_bbl() is Err(d) else { fail("invalid key accepted") }
    assert_true(d.is_error())
    assert_eq(d.code, "bbl-key")
    assert_eq(lib.diagnostics.length(), n)
  }
  let dup = @gb7714.parse_bibtex("@book{x,title={a}}\n@book{x,title={b}}")
  guard dup.render_bbl() is Err(d) else { fail("duplicate key accepted") }
  assert_eq(d.source, "line 2")
  assert_eq(d.code, "bbl-duplicate")
  let damaged = @gb7714.parse_bibtex("@book{a,title={Good}}@book{b,title=,}")
  guard damaged.render_bbl() is Err(error) else { fail("partial BBL") }
  assert_eq(error.code, "syntax")
  let empty = @gb7714.parse_csl("[]")
  assert_true(empty.render_bbl() is Err(_))
}

///|
test "bibliography width grows when a tenth item is present" {
  let lib = @gb7714.parse_bibtex(
    Array::makei(10, i => "@book{k\{i},title={Book \{i}}}").join("\n"),
  )
  guard lib.render_bbl() is Ok(text) else { fail("valid BBL rejected") }
  assert_true(text.has_prefix("\\begin{thebibliography}{99}\n"))
  assert_eq(text.split("\\bibitem").count(), 11)
}
