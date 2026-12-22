# gb7714-mbt

用 MoonBit 编写的离线参考文献工具库和 CLI。将 BibTeX 或 CSL-JSON 转换为 GB/T 7714—2015 或 2025 版常用中英文参考文献表，支持顺序编码与著者年两种体制，输出纯文本、Markdown、传统数字书目或 biblatex 排版数据。文献留在本地，运行时不联网。

**0.5.0 可以逐条核对换版影响。** 用 `--compare` 查看两版文字、位置和诊断的差异。用 `--aux` 从传统 BibTeX 或现代 biblatex 辅助文件取得引用顺序，按需选择分区。传统 .bbl 只用于顺序编码。使用 biblatex 时可选择顺序编码或著者年。旧命令默认使用 2015 版，按新版交稿时加 `--standard 2025`。详见[标准差异和字段说明](docs/standards.md)。

| 同一输入 | 默认 2015 | 选择 2025 |
| --- | --- | --- |
| 西文作者 Turing, A.M. | TURING A M | Turing A M |
| 有 URL 的图书、期刊论文 | 检查并输出引用日期 | 省略引用日期 |
| 标准 | 责任者、标准名、编号及出版项 | 编号在前，后接标准名和类型标识 |
| 预印本与数据集 | 沿用原有未知类型提示 | 独立的 [PP/OL]、[DS/OL] 模板 |

[三平台构建与测试](https://github.com/tforgit/gb7714-mbt/actions/workflows/verify.yml) · [LaTeX 工程](docs/latex.md) · [2015 版 PDF](examples/latex/previews/gb7714-2015.pdf) · [2025 版 PDF](examples/latex/previews/gb7714-2025.pdf)

**分章与附录独立书目**　[七页清华著者年样张](examples/thesis/previews/thuthesis-author-year-2025.pdf)的第 5、6 页引用同一本书。第一章有两部同年著作，书名 Water maps 对应 2024b。第二章只引用其中一本，年份恢复为 2024。[复旦顺序编码样张](examples/thesis/previews/fduthesis-numeric-2025.pdf)第 6、7 页中，英文论文由正文的 [1] 变成附录的 [2]。使用 `--refsection all` 一次生成各分区的独立资源。[免 TeX 演示及完整工程](docs/thesis.md)

**双页样张**　[清华模板样张](examples/university/previews/thuthesis-2025.pdf)和[复旦模板样张](examples/university/previews/fduthesis-2025.pdf)各含一页正文和一页书目。用[两版对照及编译步骤](docs/university.md)检查重复引用、中文作者截断和日期变化。可对照[清华著者年](examples/university/previews/thuthesis-author-year-2025.pdf)与[复旦著者年](examples/university/previews/fduthesis-author-year-2025.pdf)两份 PDF。[著者年样例](examples/university/author-year-body.tex)故意先引用题名排在后面的书，可以验证正文先出现 2024b、文末仍按 2024a 和 2024b 排列。

## 快速复核四条真实书目和分章引用

源码用户需准备 [MoonBit](https://www.moonbitlang.com/download) 和带完整 ICU 的 [Node.js](https://nodejs.org/en/download) 22.3+，建议 24 或更高。无需 npm 安装。在已克隆的仓库或作品包根目录执行

```sh
sh scripts/demo.sh
```

演示先逐字核对两篇真实论文的四组输出，再用一份包含重复引用的清单，从两份示例文件中选出三条文献。另用 12 条模拟样例、1 篇预印本和 1 个数据集核对 2025 版两种输入及体制，并比对分章辅助文件与手写清单。任意一处差异都会让脚本失败。[原始书目、出版方链接及手写期望](docs/sources.md) 可供独立复核。发布包内已有编译结果时，演示仅使用 Node.js 和常用 Shell 工具。

[运行与安装](#运行) · [命令行参数](#命令行) · [库接口](#作为库使用) · [实测报告](TESTS.md) · [演示指南](docs/demo.md)

## 先看一条结果

[混合示例](examples/mixed.bib) 的第一条引用了期刊名宏，包含四名作者和双连字符页码。

```bibtex
@string{journalName = "信息" # "技术"}
@article{demo1,
  author = {林青 and 陈江 and 王维 and 李明},
  title = {离线检索研究},
  journal = journalName,
  year = 2024,
  volume = 18,
  number = 2,
  pages = {11--19},
  doi = {10.5555/demo.01}
}
```

顺序编码制下，该条输出为

```text
[1] 林青，陈江，王维，等. 离线检索研究[J]. 信息技术, 2024, 18(2): 11-19. DOI:10.5555/demo.01.
```

切换著者-出版年制后，年份移到作者后，卷期页仍保留在刊名后。

```text
林青，陈江，王维，等, 2024. 离线检索研究[J]. 信息技术, 18(2): 11-19. DOI:10.5555/demo.01.
```

全部 16 条虚构样例同时提供 [BibTeX](examples/mixed.bib)、[CSL-JSON](examples/mixed.json)、[顺序编码结果](examples/numeric.txt) 和 [著者年结果](examples/author-year.txt)。

## 运行

**带预编译程序的作品包**可直接运行以下命令。若使用 GitHub 的 Download ZIP 或 git clone，请按后面的源码版步骤运行。

```sh
node bin/gb7714.cjs examples/gb2025.bib --standard 2025 --strict
node bin/gb7714.cjs examples/mixed.bib --strict
node bin/gb7714.cjs examples/mixed.json --style author-year --format markdown -o references.md
node bin/gb7714.cjs examples/issues.bib --report
node scripts/verify.mjs bin/gb7714.cjs
```

**源码版**使用 Git 和 MoonBit 官方工具链。实测 moon 0.1.20261207、moonc 1.0.0-rc2、Node 26.13.1。默认目标为 JS，使用 MoonBit 标准库，无外部 Mooncakes 包。

```sh
moon version --all
moon run cmd/gb7714 -- examples/mixed.bib --strict
moon run cmd/gb7714 -- examples/mixed.json --style author-year --format markdown -o references.md
moon test
sh scripts/check.sh
```

完整回归脚本会自动识别已有的项目专用工具链。若希望直接在本机复用该工具链，请先在同一终端运行 `export MOON_HOME="$PWD/.tools/moon"` 及 `export PATH="$MOON_HOME/bin:$PATH"`。Windows 可在 Git Bash 中运行脚本。[跨平台验证](.github/workflows/verify.yml)分别在 Linux、Windows 和 macOS 从源码构建。测试数据与结果见 [测试报告](TESTS.md)，验收演示见 [演示指南](docs/demo.md)。

## 命令行

| 选项 | 行为 |
| --- | --- |
| `FILE` | 一个或多个 UTF-8 文件，按 .bib 或 .json 后缀识别。标准输入 `-` 最多用一次 |
| `--input bibtex\|csl` | 单文件时指定格式。多文件时仅用于 stdin 和未知后缀，这两者必须指定 |
| `--aux PATH` | 从传统 BibTeX 或 biblatex 辅助文件取得引用顺序。先列主文件，再列所需子文件 |
| `--refsection N` | 选择 biblatex 文献分区，需与 `--aux` 同用 |
| `--refsection all` | 搭配 `--aux --format biblatex`，用 `-o 新目录` 批量生成或用 `--check` 整批检查 |
| `--order PATH` | 按引用清单选取文献。每行一个键，`-` 表示从标准输入读取清单 |
| `--compare` | 两版迁移对照。可用 text、markdown 或仅对照模式支持的 json |
| `--standard 2015\|2025` | 默认保持 2015 版。显式选 2025 会同时切换姓名、字段检查和著录模板 |
| `--style numeric\|author-year` | 默认顺序编码，可切换著者-出版年 |
| `--format text\|markdown\|bbl\|biblatex` | 纯文本（默认）、Markdown、传统 LaTeX 书目或 Biber 输入副本 |
| `-o PATH` / `--output PATH` | 默认 stdout。写文件时成功后替换目标普通文件，拒绝输入本身、硬链接别名和符号链接 |
| `--report` / `--report-json` | 二选一，在 stderr 输出可读诊断或 JSON 数组 |
| `--check` | 只检查，不输出正文，自动严格检查，不能与 `-o` 并用 |
| `--strict` | 任何文献诊断都阻止生成正文，适合自动检查 |
| `--help` / `--version` | 帮助或版本 |

例如从管道读取，将报告与正文分别保存。诊断文件中的 `source` 为 BibTeX 的行号或 CSL 的条目序号，均从 1 开始。用 Node 直接运行可以避免构建器日志混入 JSON。

```sh
node bin/gb7714.cjs - --input bibtex --report-json < examples/issues.bib > refs.txt 2> issues.json
```

默认保留有缺项的条目。语法错误或无效记录会停止 CLI 输出。退出码 0 表示成功，1 表示解析、引用清单或读写失败，2 表示参数错误，3 表示严格检查发现警告。参数错误使用纯文本 stderr。指定 `--report-json` 后，文件读写错误会以 `io` 代码追加到同一个 JSON 数组中。推荐用 `-o` 写文件，Shell 的 `>` 会在程序启动前清空目标。

## 合并不同来源的文献

```sh
moon run cmd/gb7714 -- examples/verified.json examples/chapters.bib --strict
moon run cmd/gb7714 -- examples/verified.bib examples/verified.json --check
```

第一条生成连续编号的四条文献。第二条故意输入同一组文献的两种导出结果，CLI 返回 3，列出六条重复提示。每条提示都标出本次与首次出现的文件及位置。顺序编码默认按文件和文件内的条目顺序，著者年排序和同年后缀在合并后统一计算。工具保留疑似重复条目供核查。BibTeX 宏仅在各自文件生效，crossref 可引用其他来源的图书或会议录。

## 按正文引用顺序生成书目

[引用清单](examples/order.txt) 中依次写入 `river`、`paper-b`、`river`、`zhou`，每行一个键。运行下列命令后应得到[三条结果](examples/ordered.txt)。第二次引用 river 沿用编号 1。paper-b 从未单独列出的会议录取得编者、出版者和年份，保留论文自己填写的 Leeds。

```sh
moon run cmd/gb7714 -- examples/conference.bib examples/chapters.json --order examples/order.txt --strict
```

- 清单采用 UTF-8，键区分大小写，忽略首尾空白和空行。使用 `--order -` 时文献必须来自文件。用清单时需自行提供键，也可直接读取下述辅助文件。
- 顺序编码按首次出现编号。著者年制仅对选中条目排序并重新计算同年后缀。解析先处理全部来源，保留语法错误和相关父条目的解析提示，缺项和重复检查仅作用于入选条目。
- 清单为空、键不存在或重名时，CLI 返回 1，不生成部分书目。可用 `--check --report-json` 查找问题行和重名来源。`-o` 同时保护文献输入和清单文件。

## 直接使用 LaTeX 辅助文件

已有传统 BibTeX 工程可使用 LaTeX 编译生成的 .aux 文件，省去手工整理顺序。仓库附带[主文件](examples/thesis.aux)和[分章文件](examples/chapter.aux)，运行以下示例无需安装 TeX。

```sh
moon run cmd/gb7714 -- examples/conference.bib examples/chapters.json --aux examples/thesis.aux --aux examples/chapter.aux --strict
```

- 按 `\citation{key1,key2}` 出现顺序选取，重复键只列一次。`\citation{*}` 在当前位置按来源顺序插入尚未选取的全部记录。键区分大小写。
- `\@input{chapter.aux}` 按主文件所在目录匹配显式提供的路径。主文件放在第一个 `--aux`，其他文件顺序不限。不自动访问任何文件，也不执行 TeX。缺少子文件、循环、未用子文件、重复通配符或引用行损坏时返回 1，拒绝部分输出。
- 与 `--order` 二选一，可搭配 `--compare`。支持传统单行指令和行尾注释，不展开宏或多行指令，不直接解析 .tex。现代 biblatex 工程可使用下面的分区和导出功能。库调用传 `aux=[{name: "main.aux", text: aux_text}]`。

### 使用 biblatex 和 Biber

`--aux` 可读取 biblatex 的引用记录。多个分区可用 `--refsection 1` 等逐个核对，也可一次导出全部非空分区。原始文献库可以继续使用自己的 biblatex 样式。用 `--format biblatex` 另存供 Biber 编译的排版副本，默认顺序编码，添加 `--style author-year` 可使用原生著者年引文。两种体制共用[随附驱动](examples/biblatex/gb7714-driver.tex)，请保留原始文献库。

```sh
moon run cmd/gb7714 -- examples/verified.bib examples/chapters.json examples/biblatex/peers.bib --order examples/biblatex/author-year.keys --style author-year --standard 2025 --format biblatex --strict
```

批量示例在作品包根目录执行。`refs` 需为新路径。`index.json` 中记录每区的原始分区号、文件名和首引键序。单区失败会阻止整批写入。

```sh
node bin/gb7714.cjs examples/verified.bib examples/chapters.json examples/biblatex/peers.bib --aux examples/thesis/citations.aux --refsection all --format biblatex --style author-year --standard 2025 --strict -o refs
```

库调用 `@gb.parse_refsections(sources, aux=files, standard=Gb2025)` 返回按分区号排列的 `RefSection` 数组或诊断数组。对每个 `section.library` 调用 `lib.render_biblatex(style=AuthorYear)`。请对实际引用的文献集合导出，配合 `style=authoryear,sorting=nyt` 使用。更改引用范围后需重新生成，以免正文与文末同年后缀不一致。[分区、重编译流程与限制](docs/biblatex.md)。

### 把书目编译回论文

在作品包根目录执行以下任一命令。需要本地已有相应的 TeX 引擎。源码用户先运行 `moon build --release`，再省略末尾的 CLI 路径。

```sh
node scripts/latex.mjs pdflatex bin/gb7714.cjs
node scripts/latex.mjs tectonic bin/gb7714.cjs
```

脚本将[主文件和两章正文](examples/latex/)复制到临时目录，分别编译两版。用真实的辅助文件生成书目，逐字比对预期，再编译两次并核验五个文献编号。Tectonic 初次使用可能下载基础资源。已缓存时可设置环境变量 `GB7714_TEX_OFFLINE=1`。常规格式化和 `sh scripts/demo.sh` 无需安装 TeX。详见[工程复现与接入说明](docs/latex.md)。

`--format bbl` 使用顺序编码。键须唯一且只含 ASCII 字母、数字或 `.:_-/+`。正文按普通文本转义，避免将文献字段当作 LaTeX 宏执行。非法键、重复键、空书目或结构错误返回 1。可与 `--strict`、`--check` 和 `--report-json` 配合。著者年制和版本对照请另用文本或 Markdown。库接口为 `lib.render_bbl()`，返回 `Result[String, Diagnostic]`，不会修改输入。见[导出测试](bbl_test.mbt)。

## 作为库使用

在同一模块的其他包中，将 `"tforgit/gb7714" @gb` 放入 `moon.pkg` 的 import 块。以下为可直接放入该包的函数。

```moonbit
fn bibliography(input : String) -> String {
  let lib = @gb.parse_bibtex(input)
  if lib.has_errors() {
    return "输入无法完整解析"
  }
  lib.render(style=AuthorYear, format=Text)
}
```

多来源用 `@gb.parse_sources([{name: "a.bib", kind: BibTeX, text: a}, {name: "b.json", kind: Csl, text: b}])`，其中 a、b 是解码后的字符串。已有来源数组时可调用 `@gb.parse_sources(sources, order=keys, order_name="refs.txt")`，keys 是整份清单文本。单个 CSL 使用 `@gb.parse_csl(input)`。解析结果同时提供 `entries` 和 `diagnostics`，可检查 `e.field("year")`、`e.authors` 或 `d.code`。解析失败时库保留已恢复的完整条目，由调用者决定是否展示。典型 API 与精确类型见 [接口文件](pkg.generated.mbti) 和 [黑盒测试](format_test.mbt)。

## 升级前逐条比较

```sh
moon run cmd/gb7714 -- examples/verified.bib --compare
moon run cmd/gb7714 -- examples/mixed.bib --compare --style author-year --format markdown -o changes.md
```

同一组输入分别按两版解析、排序和渲染。对照报告列出文字变化或位置变化的记录、两个版本的位置、原文件和两版全部诊断。文字与位置变化可以重叠。仅有诊断变化的条目可在诊断区查看。支持多文件、`--order`、`--aux`、标准输入及 `-o`。自动化可选 `--format json` 或调用 `@gb.compare_standards(sources, style=AuthorYear)`。详见[对照测试](compare_test.mbt)。

对照模式下，两版任一方遇到语法或选取错误都会返回 1，不写入目标。一般警告随报告一起输出，成功生成报告返回 0。请单独用 `--standard 2025 --check` 执行提交前检查。对照模式不可与 `--standard`、`--check`、`--strict` 或报告选项并用。

## 切换著录标准

```sh
moon run cmd/gb7714 -- examples/verified.bib --standard 2015 --strict
moon run cmd/gb7714 -- examples/verified.bib --standard 2025 --strict
moon run cmd/gb7714 -- examples/gb2025.json --standard 2025 --style author-year --strict
```

比较第一位作者的姓氏大小写。库调用在解析时传入 `standard=Gb2025`，例如 `@gb.parse_csl(text, standard=Gb2025)`。未指定时全部入口采用 `Gb2015`。切换标准需重新解析原始文献，避免姓名缩写造成不可逆的信息损失。版本与顺序编码或著者年体制分别设置。

2025 版支持[新样例](examples/gb2025.bib)及其[等价 JSON](examples/gb2025.json)。可在[顺序编码](examples/gb2025-numeric.txt)和[著者年输出](examples/gb2025-author-year.txt)中对照使用效果。迁移前用 `--standard 2025 --check --report-json` 检查原有输入，尤其注意预印本、数据集的引用日期和报告的完整发布日期。

## 2015 版著录规则和数据约定

本项目针对 [GB/T 7714—2015](https://gs.bigc.edu.cn/docs/2026-09/feee1577fd53415493b33c19fbd58a99.pdf) 第 4、8、9、10 章的常用中英文情形。著录采用以下映射，未识别类型标为 `[Z]` 并提示。

| 标志 | BibTeX | CSL-JSON | 重点字段 |
| --- | --- | --- | --- |
| [J] | article | article-journal | 刊名、卷或期、页码或文章号 |
| [M] | book | book | 出版地、出版者，支持版次与引文页码 |
| [M]// | incollection / inbook | chapter | 章名、书名、母书作者或编者、版次、章节页码 |
| [C] | inproceedings / conference | paper-conference | 析出论文用 // 连接编者、会议录名、出版信息和页码 |
| [C] | proceedings | — | 独立会议录，可通过 crossref 为论文提供共享字段 |
| [D] | phdthesis / mastersthesis / thesis | thesis | 地点与学位授予单位 |
| [P] | patent | patent | 专利号、完整公告日期 |
| [S] | standard | standard | 标准号、出版地、出版者 |
| [EB/OL] | misc / online / electronic | webpage | 更新日期、引用日期、URL |
| [R] | techreport / report | report | 出版地、机构，可附报告号 |

- 作者不超过三人时全列。超出时取前三人，加“等”或“et al.”。中文按原名，西文姓大写、名取首字母。用 `author={{Research and Design}}` 或 CSL 的 `literal` 保留机构。BibTeX 姓名前后顺序可用逗号明确。末尾的 `and others` 表示名单省略。无作者时仍报告缺项，著者年模式会标出“佚名”或“Anon”。
- 纸本专著缺少出版地或出版者时，显示方括号标记并报告缺项。在线资源允许省略这两项。图书支持 `translator`，会议论文支持 `editor`。同一会议录的多篇论文可[复用共享字段](examples/conference.bib)，程序保留全部输入条目，包括会议录本身。
- [书中章节示例](examples/chapters.bib)与 [CSL 版本](examples/chapters.json)采用同一份[核对文本](examples/chapters.txt)。章节用 title 记录章名，用 booktitle 或 container-title 记录书名，母书作者用 bookauthor 或 container-author，缺省时用 editor。章名与书名须分开，不能从传统 inbook 的单一书名和章节号推测章名。
- 顺序编码默认按输入先后编号，提供 `--order` 时按清单首次引用编号。著者年模式按中文、西文分组，组内按作者、年份、题名、输入序号排序。同一显示作者同年用 a、b 等区分。显式 `language` 或 `langid` 优先，否则根据题名及首位作者是否含汉字推断。JS 用 ICU 拼音排序，多音字可在同组统一提供 `sortkey`。其他后端默认按 UTF-16 码元排序。
- BibTeX 支持前置 `@string`、`#`、嵌套分组、引号、跨行、数字、注释和常用转义。CSL 接收单个对象或数组，识别 `issued` 和 `accessed` 的首组 `date-parts`。日期建议用 YYYY、YYYY-MM 或 YYYY-MM-DD，引用日和专利公告日用完整日期。专利、网页可用独立的 year、month、day 组合日期，显式 date 优先。
- 有 URL 的其他类型增加 /OL。仅有 DOI 时保留原类型，移除常见 DOI 前缀。若 URL 已含对应 DOI，末尾省略重复 DOI。解析链接与显式 DOI 冲突时保留两者并标记 `doi-conflict`。页码的双连字符和长横线统一为短横线。
- 检查 key、作者、标题、年份及表中类型相关信息。key 区分大小写，DOI 忽略大小写，题名压缩空白并转小写后结合年份比较。查重只提示，不删除条目。遇到非标准元数据可先用 `--report` 核对。

## 导入完整性

导入 CSL-JSON 时忽略顶层字段名的 ASCII 大小写。同条记录中若同时出现 DOI 和 doi 等冲突键，返回 1，避免键值被覆盖。姓名仅含 given 时保留原文并提示复核。日期结构、常见字段类型和 DOI 形态异常可用 `--check --report-json` 定位。

DOI 解析器先分离链接参数，再对 URL 中的标识符做一次 UTF-8 百分号解码。支持 doi.org、dx.doi.org 及明确的 doi 参数、含 doi: 前缀的 id 或 persistentId 参数。裸 DOI 不解码，保留加号。根据 [DOI Handbook 第 2 章](https://www.doi.org/doi-handbook/DOIHandbook_2025.pdf)检查常见 10. 数字段和非空后缀，离线检查无法证明标识符已登记。见[导入反例](integrity_test.mbt)。

## 从 Git 提交构建作品包

在干净的 Git 工作区运行 `sh scripts/package.sh`。需有上述工具链，以及 Git、zip、unzip 和 shasum。脚本先运行测试，再导出当前提交的源文件、编译后的 CLI 和 MoonBit 核心库版权文件。附加文件使用提交时间和统一权限，便于相同环境下核对两次打包的结果。执行 `(cd dist && shasum -a 256 -c SHA256SUMS)` 检查 ZIP 和独立 CLI。已解压的作品包没有 Git 历史，可用 `sh scripts/check.sh` 复建并验证源码。

## 适用边界

两版均实现常用中英文书目子集。2025 版的字段映射、严格模式检查项与未覆盖情形见[版本说明](docs/standards.md)。未覆盖多卷书、完整 TeX 宏、数学排版或正文引文提取。crossref 支持会议论文到会议录、书中章节到图书的单层继承。重音命令和字母大小写处理限于常见拉丁字符。2025 版整刊可从 CSL issued 的两组日期读取起止年。其他日期范围只用首组并提示复核。简写姓名、姓名词缀和多音字需要人工复核。缺项不会联网补全，期刊无卷期的连续出版记录可能触发提示。mixed 与 issues 中的 DOI、网址和出版信息仅供测试。投稿前请按目标院校或期刊细则复核。

## 实现与来源

原创 MoonBit 实现，AI 参与接口设计、代码、测试和文档。输入适配后共用一套模板，查重使用哈希索引，排序仅作用于副本。JS 互操作限于 Node 文件与进程操作、ICU 排序。详见 [技术方案和答辩要点](docs/design.md)。格式参考上述标准，字段参考 [CSL 数据模式](https://github.com/citation-style-language/schema/blob/master/schemas/input/csl-data.json)。未移植第三方格式化器。

源代码采用 [MIT](LICENSE) 许可证。发布包中的 JS 包含 MoonBit 标准库编译结果，随包附上相应许可证和 NOTICE。
