///|
test "forward proceedings reference fills only shared publication fields" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@inproceedings{a,title={A},author={Sam Fox},pages={1--3},crossref={p}}
      #|@proceedings{p,title={Full name},booktitle={Forum},editor={Ada Lee},year=2024,address={York},publisher={Press},doi={10.5555/id}}
    ),
  )
  assert_eq(lib.diagnostics.length(), 0)
  assert_eq(
    lib.render(),
    (
      #|[1] FOX S. A[C]//LEE A. Forum. York: Press, 2024: 1-3.
      #|[2] LEE A. Full name[C]. York: Press, 2024. DOI:10.5555/id.
    ),
  )
  assert_eq(lib.entries[0].field("doi"), "")
  assert_eq(lib.entries[0].source, "line 1")
}

///|
test "child fields and editors override defaults independently" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@proceedings{p,title={Forum},editor={Ada Lee},year=2024,address={York},publisher={Press}}
      #|@inproceedings{x,title={X},author={Tim Li},editor={Sam Doe},year=2023,address={Bath},pages=3,crossref={p}}
    ),
  )
  assert_eq(lib.diagnostics.length(), 0)
  assert_true(
    lib
    .render(style=AuthorYear)
    .contains("LI T, 2023. X[C]//DOE S. Forum. Bath: Press: 3."),
  )
}

///|
test "bad references stay diagnosable without accidental inheritance" {
  for
    tail in [
      "", "@book{p,title={Book}}", "@proceedings{p,title={A}}@proceedings{p,title={B}}",
      "@inproceedings{p,crossref={x}}",
    ] {
    let lib = @gb7714.parse_bibtex("@inproceedings{x,crossref={p}}\n" + tail)
    assert_true(lib.diagnostics.any(d => d.key == "x" && d.code == "crossref"))
    assert_eq(lib.entries[0].field("container"), "")
  }
}
