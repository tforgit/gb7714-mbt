///|
test "author-year sorting, title tie-breaker and stable input" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@article{z,author="Jane Doe",year=2023,title="Z",journal="Data",volume=4,number=2,pages={6--8}}
      #|@book{m,author={林青},title={中文},year=2025,publisher={书局},address={北京}}
      #|@book{a,author="Doe, Jane",year=2023,title="A",publisher={Press},address={York}}
      #|@book{b,author="Jane Doe",year=2020,title="B",publisher={Press},address={York}}
    ),
  )
  assert_eq(
    lib.render(style=AuthorYear),
    (
      #|林青, 2025. 中文[M]. 北京: 书局.
      #|DOE J, 2020. B[M]. York: Press.
      #|DOE J, 2023a. A[M]. York: Press.
      #|DOE J, 2023b. Z[J]. Data, 4(2): 6-8.
    ),
  )
  assert_eq(
    lib.render(),
    (
      #|[1] DOE J. Z[J]. Data, 2023, 4(2): 6-8.
      #|[2] 林青. 中文[M]. 北京: 书局, 2025.
      #|[3] DOE J. A[M]. York: Press, 2023.
      #|[4] DOE J. B[M]. York: Press, 2020.
    ),
  )
}

///|
test "truncate authors in document language and retain exactly three" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@book{x,author={甲 and 乙 and 丙 and 丁},title={书}}
      #|@book{y,author={Jane Doe and James A Lee and Sam Li},title={Book}}
      #|@book{z,author={Jane Doe and James A Lee and Sam Li and Tom Hill},title={More}}
    ),
  )
  assert_eq(
    lib.render(),
    (
      #|[1] 甲，乙，丙，等. 书[M]. [出版地不详]: [出版者不详].
      #|[2] DOE J, LEE J A, LI S. Book[M]. [S.l.]: [s.n.].
      #|[3] DOE J, LEE J A, LI S, et al. More[M]. [S.l.]: [s.n.].
    ),
  )
}

///|
test "Markdown escapes brackets, code and HTML" {
  let lib = @gb7714.parse_bibtex("@book{x,title={A_B <b> [x](y)}}")
  assert_eq(
    lib.render(format=Markdown),
    (
      #|- \[1\] A\_B \<b\> \[x\](y)\[M\]. \[S.l.\]: \[s.n.\].
    ),
  )
}

///|
test "same DOI in URL is not repeated" {
  let lib = @gb7714.parse_bibtex(
    "@article{x,title={T},doi={10.1/X},url={https://doi.org/10.1/x},urldate={2024-07-05}}",
  )
  assert_eq(lib.render(), "[1] T[J/OL][2024-07-05]. https://doi.org/10.1/x.")
}

///|
test "suffixes past z and no suffix for anonymous work" {
  let data = Array::make(27, "@book{x,author={Tim Doe},title={Work},year=2023}").join(
    "\n",
  )
  assert_true(
    @gb7714.parse_bibtex(data).render(style=AuthorYear).contains("2023aa."),
  )
  assert_eq(
    @gb7714.parse_bibtex("@unknown{x,title={Test}}").render(style=AuthorYear),
    "Anon. Test[Z].",
  )
}

///|
#cfg(target="js")
test "Chinese names use pinyin" {
  let lib = @gb7714.parse_bibtex(
    "@book{x,author={张一}}@book{y,author={陈二}}",
  )
  assert_true(lib.render(style=AuthorYear).has_prefix("陈二"))
}

///|
test "alphabetical ordering ignores string length for surnames and titles" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@book{z,author={Tim Yu},title={Z},year=2024}
      #|@book{a,author={Tim Anderson},title={Z},year=2024}
      #|@book{b,author={Tim Anderson},title={Alpha},year=2024}
    ),
  )
  assert_eq(
    lib.render(style=AuthorYear),
    (
      #|ANDERSON T, 2024a. Alpha[M]. [S.l.]: [s.n.].
      #|ANDERSON T, 2024b. Z[M]. [S.l.]: [s.n.].
      #|YU T, 2024. Z[M]. [S.l.]: [s.n.].
    ),
  )
}

///|
test "conference, thesis, patent, standard, web and report templates" {
  let lib = @gb7714.parse_bibtex(
    (
      #|@inproceedings{c,author={李雨},title={项},booktitle={集},year=2022,address={北京},publisher={书局},pages={1--2}}
      #|@phdthesis{d,author={王一},title={篇},school={大学},address={上海},year=2020}
      #|@patent{p,holder={机构},title={设备},number={CN1},date={2021-04-30}}
      #|@standard{s,author={研究所},title={标准},number={ABC},year=2025,address={武汉},publisher={书局}}
      #|@online{w,author={张三},title={指南},date={2020-05-06},urldate={2024-01-01},url={https://example.org}}
      #|@techreport{r,author={张四},title={报告},year=2023,address={苏州},institution={学院}}
    ),
  )
  assert_eq(lib.diagnostics.length(), 0)
  assert_eq(
    lib.render(),
    (
      #|[1] 李雨. 项[C]//集. 北京: 书局, 2022: 1-2.
      #|[2] 王一. 篇[D]. 上海: 大学, 2020.
      #|[3] 机构. 设备: CN1[P]. 2021-04-30.
      #|[4] 研究所. 标准: ABC[S]. 武汉: 书局, 2025.
      #|[5] 张三. 指南[EB/OL]. (2020-05-06)[2024-01-01]. https://example.org.
      #|[6] 张四. 报告[R]. 苏州: 学院, 2023.
    ),
  )
}
