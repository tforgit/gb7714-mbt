///|
test "CSL normalization never silently chooses between competing spellings" {
  let lib = @gb7714.parse_csl(
    (
      #|[{"type":"book","id":"bad","DOI":"10.5555/A","doi":"10.5555/B"},{"ID":"ok","Type":"book","Title":"Book","Author":[{"family":"Doe","given":"Jane"}],"Issued":{"date-parts":[[2021]]}}]
    ),
    standard=Gb2025,
  )
  assert_true(lib.has_errors())
  assert_eq(lib.diagnostics[0].source, "item 1")
  assert_eq(lib.entries.length(), 1)
  assert_eq(lib.entries[0].key, "ok")
  assert_eq(lib.entries[0].authors[0], "Doe J")
  assert_eq(lib.entries[0].field("year"), "2021")
}

///|
test "malformed date objects, invalid field shapes and incomplete names are visible" {
  let lib = @gb7714.parse_csl(
    (
      #|{"type":"book","id":"b","title":"Lost","author":[{"given":"James"}],"issued":{"dates":[[2025]]},"publisher":{"name":"House"}}
    ),
    standard=Gb2025,
  )
  for code in ["invalid-date", "invalid-field", "invalid-name"] {
    assert_true(lib.diagnostics.any(d => d.code == code))
  }
  assert_eq(lib.entries[0].authors[0], "James")
}

///|
test "serial range survives CSL import and invalid intervals are not truncated" {
  let lib = @gb7714.parse_csl(
    (
      #|[{"id":"a","type":"periodical","title":"A","issued":{"date-parts":[[1990],[2004]]}},
      #|{"id":"b","type":"periodical","title":"B","issued":{"date-parts":[[2020],[2010]]}},
      #|{"id":"c","type":"periodical","title":"C","issued":{"date-parts":[[2010],[2012],[2014]]}},
      #|{"id":"d","type":"periodical","title":"D","issued":{"date-parts":[[2020],[2023,2,29]]}}]
    ),
    standard=Gb2025,
  )
  assert_eq(lib.entries[0].field("endyear"), "2004")
  assert_true(lib.render().contains("1990-2004"))
  for key in ["b", "c", "d"] {
    assert_true(
      lib.diagnostics.any(d => d.key == key && d.code == "invalid-date"),
    )
  }
}

///|
test "resolver identifiers use URI decoding once and compare across files" {
  let lib = @gb7714.parse_sources(
    [
      {
        name: "old.bib",
        kind: BibTeX,
        text: "@article{a,title={A},url={https://doi.org/10.5555%2FData%2B1%23a?format=txt}}",
      },
      {
        name: "new.json",
        kind: Csl,
        text: (
          #|{"id":"b","title":"B","type":"book","DOI":"10.5555/data+1#a"}
        ),
      },
    ],
    standard=Gb2025,
  )
  assert_eq(lib.entries[0].field("doi"), "10.5555/Data+1#a")
  assert_true(
    lib.diagnostics.any(d => {
      d.code == "duplicate-doi" && d.message.contains("old.bib:line 1")
    }),
  )
  let literal = @gb7714.parse_bibtex(
    "@book{x,doi={https://doi.org/10.5555/a%252Fb}}",
  )
  assert_eq(literal.entries[0].field("doi"), "10.5555/a%2Fb")
}

///|
test "only explicit DOI query parameters contribute to duplicate checks" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@dataset{x,title={X},url={https://example.org/data?persistentId=doi%3A10.5555%2Fb&v=1},urldate={2025-01-01}}
      #|@book{y,title={Y},doi={10.5555/B}}
      #|@book{z,title={Z},url={https://example.org/?text=10.5555/B}}
    ),
    standard=Gb2025,
  )
  assert_eq(lib.diagnostics.length(), 1)
  assert_eq(lib.diagnostics[0].code, "duplicate-doi")
  assert_eq(lib.entries[2].field("doi"), "")
  assert_false(lib.render().contains("DOI:10.5555/b."))
}

///|
test "bad DOI labels, missing suffixes and escapes are reported without erasing the record" {
  for
    raw in [
      "doi:", "not a DOI", "10.5555/", "10.A/abc", "https://doi.org/10.5555/b%ZZ",
      "https://doi.org/10.5555/a%0Ab",
    ] {
    let lib = @gb7714.parse_bibtex(
      "@book{k,title={Book},doi={" + raw + "}}",
      standard=Gb2025,
    )
    assert_true(lib.diagnostics.any(d => d.code == "invalid-doi"))
    assert_eq(lib.entries.length(), 1)
    assert_false(lib.render().contains("\n"))
  }
}

///|
test "DOI path prefixes are distinct even when the other suffix contains slashes" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@book{t,title={Test},url={https://example.org/10.5555/abc/def},doi={10.5555/abc}}
      #|@book{n,title={N},url={https://doi.org/10.5555%2Fbeta},doi={10.5555/BETA}}
    ),
    standard=Gb2025,
  )
  assert_true(lib.render().contains("/abc/def. DOI:10.5555/abc."))
  assert_false(lib.diagnostics.any(d => d.code == "doi-conflict"))
}
