///|
test "compare tracks moves separately from text and retains duplicate keys" {
  let input : Array[@gb7714.Source] = [
    {
      name: "one.bib",
      kind: BibTeX,
      text: "@book{x,title={Book},author={{Lab}},year=2021,publisher={Lab},address={York}}",
    },
    {
      name: "two.bib",
      kind: BibTeX,
      text: "@standard{x,title={Rules},author={{Zed}},number={ABC 1},year=2024,address={York},publisher={Zed}}",
    },
  ]
  let report = @gb7714.compare_standards(input, style=AuthorYear)
  assert_false(report.has_errors())
  assert_eq(report.total, 2)
  assert_eq(report.changed, 1)
  assert_eq(report.moved, 2)
  assert_eq(report.differences[0].source, "two.bib:line 1")
  assert_eq(report.differences[0].text_2025, "ABC 1 Rules[S].")
  assert_eq(report.differences[0].position_2015, 2)
  assert_eq(report.differences[1].text_2015, report.differences[1].text_2025)
  assert_eq(report.diagnostics_2025[0].code, "duplicate-key")
  let bad = @gb7714.compare_standards(input, order="x")
  assert_true(bad.has_errors())
  assert_eq(bad.differences.length(), 0)
}

///|
test "diagnostic changes are visible even if rendered text is identical" {
  let result = @gb7714.compare_standards([
    {
      name: "a.json",
      kind: Csl,
      text: (
        #|{"type":"book","id":"a","title":"Notes","issued":2024,"publisher":"House","publisher-place":"York"}
      ),
    },
  ])
  assert_eq(result.changed, 0)
  assert_eq(result.differences.length(), 0)
  assert_eq(result.diagnostics_2015.length(), 1)
  assert_eq(result.diagnostics_2025.length(), 0)
  assert_true(result.render().contains("缺少 author"))
}

///|
test "order is applied before comparing the two fully formatted results" {
  let sources : Array[@gb7714.Source] = [
    {
      name: "<test>.bib",
      kind: BibTeX,
      text: (
        #|@article{x,title={First},author={Jane Doe},year=2022}
        #|@article{y,title={Next},author={Jane Doe},year=2022}
      ),
    },
  ]
  let diff = @gb7714.compare_standards(sources, style=AuthorYear, order="y\ny")
  assert_eq(diff.total, 1)
  assert_eq(diff.changed, 1)
  assert_eq(diff.differences[0].text_2015, "DOE J, 2022. Next[J].")
  assert_eq(diff.differences[0].text_2025, "Doe J, 2022. Next[J].")
  assert_true(diff.render(format=Markdown).contains("\\<test\\>.bib"))
  let all = @gb7714.compare_standards(sources, style=AuthorYear)
  assert_true(all.differences[1].text_2025.contains("2022b"))
}

///|
test "damaged documents never produce a partial migration comparison" {
  let diff = @gb7714.compare_standards([
    {
      name: "broken.bib",
      kind: BibTeX,
      text: "@book{a,title={A}}@book{b,title=,}",
    },
  ])
  assert_true(diff.has_errors())
  assert_eq(diff.total, 0)
  assert_true(diff.render().contains("未生成差异清单"))
  assert_eq(diff.diagnostics_2025[0].key, "b")
}
