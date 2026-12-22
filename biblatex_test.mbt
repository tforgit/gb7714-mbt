///|
fn citations(text : String, refsection? : Int32) -> @gb7714.Library {
  @gb7714.parse_sources(
    aux_books(),
    aux=[{ name: "paper.aux", text, }],
    refsection?,
  )
}

///|
test "biblatex cite order ignores segment metadata and repeated keys" {
  let tex = "\uFEFF\\abx@aux@refcontext{none/global//global/global}\r\n\\abx@aux@cite{0}{c}\r\n\\abx@aux@segm{0}{0}{c}\n\\abx@aux@cite{0}{a}%entry\n\\abx@aux@cite{0}{c}"
  let lib = citations(tex)
  assert_false(lib.has_errors())
  assert_eq(lib.entries.map(e => e.key).join(","), "c,a")
  let report = @gb7714.compare_standards(
    aux_books(),
    aux=[{ name: "r.aux", text: tex, }],
    refsection=0,
  )
  assert_eq(report.total, 2)
  assert_eq(report.differences[0].key, "c")
}

///|
test "independent refsections require explicit selection and scope unknown keys" {
  let text =
    #|\abx@aux@cite{0}{missing}
    #|\abx@aux@refsection{1}{2}
    #|\abx@aux@cite{1}{b}
    #|\abx@aux@cite{1}{a}
    #|\abx@aux@cite{0}{c}
  assert_true(citations(text).has_errors())
  assert_eq(
    citations(text, refsection=1).entries.map(e => e.key).join(","),
    "b,a",
  )
  let bad = citations(text, refsection=0)
  assert_eq(bad.entries.length(), 0)
  assert_eq(bad.diagnostics[0].source, "paper.aux:line 1")
  assert_eq(bad.diagnostics[0].code, "order-unknown")
  assert_true(citations(text, refsection=2).has_errors())
  assert_true(citations(text, refsection=-1).has_errors())
  assert_true(@gb7714.parse_sources(aux_books(), refsection=1).has_errors())
}

///|
test "nociteall includes remaining items but has no unambiguous section number" {
  let all = "\\abx@aux@cite{0}{b}\n\\abx@aux@nociteall"
  assert_eq(citations(all).entries.map(e => e.key).join(","), "b,a,c")
  assert_true(citations(all + "\n\\abx@aux@refsection{1}{2}").has_errors())
  assert_true(
    citations("\\abx@aux@cite{1}{a}\n" + all, refsection=1).has_errors(),
  )
}

///|
test "reject broken biblatex syntax and never mix auxiliary dialects" {
  for
    bad in [
      "\\abx@aux@cite{x}{c}", "\\abx@aux@cite{0}{a}{b}", "\\abx@aux@cite{0}{a,b}",
      "\\abx@aux@cite{0}{\\cmd}", "\\abx@aux@cite{0}{two words}", "\\abx@aux@cite{0}{}",
      "\\abx@aux@cite{1}", "\\abx@aux@nociteall{x}", "\\citation{a}",
    ] {
    let lib = citations("\\abx@aux@cite{0}{b}\n" + bad)
    assert_true(lib.has_errors())
    assert_eq(lib.entries.length(), 0)
    assert_eq(lib.diagnostics[0].source, "paper.aux:line 2")
  }
  assert_true(citations("\\citation{a}", refsection=0).has_errors())
  assert_eq(
    citations("\\abx@aux@cite{2147483648}{b}").diagnostics[0].code,
    "aux-syntax",
  )
  assert_false(
    citations("\\abx@aux@cite{2147483647}{b}", refsection=2147483647).has_errors(),
  )
}

///|
test "biblatex export retains text and protected keys without writing a backend bbl" {
  let lib = @gb7714.parse_csl(
    (
      #|{"type":"book","id":"a:key","title":"Data & cost 50% _ #2","author":[{"literal":"研发中心"}],"publisher":"书局","publisher-place":"北京","issued":2025}
    ),
  )
  guard lib.render_biblatex() is Ok(out) else { fail("expected biblatex data") }
  assert_true(out.has_prefix("@misc{a:key,"))
  assert_true(
    out.contains(
      "usera = {研发中心. Data \\& cost 50\\% \\_ \\#2[M]. 北京: 书局, 2025.}",
    ),
  )
  assert_false(out.contains("\\bibitem"))
  let invalid = @gb7714.parse_bibtex("@book{a%,title={bad}}")
  assert_true(invalid.render_biblatex() is Err(_))
  let duplicate = @gb7714.parse_bibtex("@book{a,title={A}}@book{a,title={B}}")
  assert_true(duplicate.render_biblatex() is Err(_))
}
