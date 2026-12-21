///|
test "explicit 2015 is default, 2025 uses standard number and title alone" {
  let src = "@standard{gb,author={{Team Lab}},title={交换数据},number={GB/T 1—2026},year=2026,address={北京},publisher={社}}"
  let old = @gb7714.parse_bibtex(src)
  assert_eq(old.render(), @gb7714.parse_bibtex(src, standard=Gb2015).render())
  assert_eq(
    old.render(),
    "[1] Team Lab. 交换数据: GB/T 1—2026[S]. 北京: 社, 2026.",
  )
  let lib = @gb7714.parse_bibtex(src, standard=Gb2025)
  assert_eq(lib.render(), "[1] GB/T 1—2026 交换数据[S].")
  assert_eq(lib.render(style=AuthorYear), "GB/T 1—2026 交换数据[S].")
  assert_eq(
    @gb7714.parse_bibtex("@standard{x,number={T 1},title={T}}", standard=Gb2025).diagnostics.length(),
    0,
  )
}

///|
test "version selected before parsing all roles and retained through order selection" {
  let lib = @gb7714.parse_sources(
    [
      {
        name: "lab.bib",
        kind: BibTeX,
        text: (
          #|@incollection{k,author={Jean-Luc GODARD and Ada McDonald and {CSI Team}},title={Notes},crossref={b},pages={8}}
          #|@book{b,title={Readings},editor={Augustus De Morgan},year=2024,publisher={Lab},address={Bath}}
        ),
      },
    ],
    standard=Gb2025,
    order="k",
  )
  assert_true(lib.standard == Gb2025)
  assert_eq(
    lib.render(),
    "[1] Godard J-L, McDonald A, CSI Team. Notes[M]//De Morgan A. Readings. Bath: Lab, 2024: 8.",
  )
  assert_eq(lib.diagnostics.length(), 0)
}

///|
test "pinyin is explicit and not inferred from a family name" {
  let lib = @gb7714.parse_csl(
    (
      #|[{"id":"a","type":"book","author":[{"family":"LI","given":"Jiangning"}],"language":"zh-Latn","title":"A","issued":{"date-parts":[[2024]]}},{"id":"b","type":"book","author":[{"family":"li","given":"Ann"}],"title":"B","issued":{"date-parts":[[2024]]}}]
    ),
    standard=Gb2025,
  )
  assert_eq(lib.entries[0].authors[0], "Li Jiangning")
  assert_eq(lib.entries[1].authors[0], "Li A")
  assert_eq(
    @gb7714.parse_bibtex(
      "@book{k,author={Li, Jiangning},nameformat={pinyin}}",
      standard=Gb2025,
    ).entries[0].authors[0],
    "Li Jiangning",
  )
}

///|
test "journal dates and identifiers are independent of visit dates" {
  let src = "@article{a,author={Jane Doe},title={Draft},journal={Review},date={2024-02-29},url={https://example.org/a},urldate={2025-01-01},cstr={123.test}}"
  let lib = @gb7714.parse_bibtex(src, standard=Gb2025)
  assert_eq(lib.diagnostics.length(), 0)
  assert_eq(
    lib.render(),
    "[1] Doe J. Draft[J/OL]. Review, 2024-02-29. https://example.org/a. CSTR:123.test.",
  )
  assert_true(@gb7714.parse_bibtex(src).render().contains("[2025-01-01]"))
}

///|
test "2025 accesses are required for web only among the original templates" {
  let src = "@book{b,title={Data},year=2023,url={https://urn.fi/URN:ISBN:123},urn={urn:ISBN:123}}@online{x,title={Site},url={https://example.org}}"
  let lib = @gb7714.parse_bibtex(src, standard=Gb2025)
  assert_eq(lib.diagnostics.length(), 1)
  assert_eq(lib.diagnostics[0].key, "x")
  assert_eq(lib.diagnostics[0].message, "缺少 accessed")
  assert_eq(
    lib.render(),
    "[1] Data[M/OL]. 2023. https://urn.fi/URN:ISBN:123.\n[2] Site[EB/OL]. https://example.org.",
  )
}

///|
test "web without a creation date and report with full publication date" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@online{w,title={主页},url={https://example.org/},urldate={2025-02-03}}
      #|@report{r,title={结果},number={R-7},date={2025-01-02},pages={4--9},institution={研究所}}
    ),
    standard=Gb2025,
  )
  assert_eq(lib.diagnostics.length(), 0)
  assert_eq(
    lib.render(),
    "[1] 主页[EB/OL]. [2025-02-03]. https://example.org/.\n[2] 研究所. 结果: R-7[R]. 2025-01-02: 4-9.",
  )
}

///|
test "standard-specific missing and invalid fields keep their locator" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@standard{s,title={Sample}}
      #|@patent{p,title={A},date={2024-02-30},number={P-01}}
      #|@thesis{t,title={T}}
      #|@report{r,title={R},year=2025}
    ),
    standard=Gb2025,
  )
  assert_eq(lib.diagnostics.length(), 5)
  assert_eq(lib.diagnostics[0].message, "缺少 number")
  assert_eq(lib.diagnostics[1].source, "line 2")
  assert_eq(lib.diagnostics[2].code, "invalid-date")
  assert_eq(lib.diagnostics[3].message, "缺少 publisher")
  assert_eq(lib.diagnostics[4].code, "incomplete-date")
}
