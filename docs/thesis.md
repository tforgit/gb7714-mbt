# 同一篇论文里的三份独立书目

在[清华著者年样张](../examples/thesis/previews/thuthesis-author-year-2025.pdf)翻到 PDF 第 5 页，先找到 Water maps。第 6 页再次引用这本书，年份后缀发生了什么变化？再打开[复旦顺序编码样张](../examples/thesis/previews/fduthesis-numeric-2025.pdf)，从第 6 页到第 7 页追踪同一篇英文期刊论文的编号。

| PDF 页 | 书目与引用 | 著者年制 | 顺序编码制 |
| --- | --- | --- | --- |
| 5，方法章 | 4 次引用，3 条书目，跨两个段落分组重引 | 正文先 2024b 后 2024a，再引仍为 2024b。书目按题名先 a 后 b | 正文 [1]、[2]、[3]、[1] |
| 6，结果章 | 3 次引用，3 条书目 | 只引 Water maps，正文和书目均为 2024 | 英文论文 [1]，图集 [2]，中文章节 [3] |
| 7，附录 A | 2 次引用，2 条书目 | 仅保留中文章节与英文论文 | 中文章节 [1]，英文论文 [2]。清华数字示例用 [A.1]、[A.2] |

[清华入口](../examples/thesis/thuthesis.tex)和[复旦入口](../examples/thesis/fduthesis.tex)各自配置文档类和 biblatex，共用[主文件](../examples/thesis/thesis.tex)、[文字封面与双语摘要](../examples/thesis/front.tex)、[方法](../examples/thesis/method.tex)、[结果](../examples/thesis/results.tex)及[附录](../examples/thesis/supplement.tex)。目录、公式、表格和跨章引用由 TeX 生成。两条[期刊记录](sources.md)有可查来源，图集与章节是教学数据。封面为自制排版示例，无校徽、学生信息或院系声明。模板来源和许可证见[模板说明](university.md)。

## 免 TeX 快速核对

在解压后的作品包根目录运行下列命令。源码版先执行 `moon build --release`，将命令中的 `bin/gb7714.cjs` 换成 `_build/js/release/build/cmd/gb7714/gb7714.js`。也可直接运行 `sh scripts/demo.sh`。

```sh
node bin/gb7714.cjs examples/verified.bib examples/chapters.json examples/biblatex/peers.bib --aux examples/thesis/citations.aux --refsection all --format biblatex --style author-year --standard 2025 --strict -o refs
```

[简化辅助文件](../examples/thesis/citations.aux)只保存演示用的引用与分区指令。目录 `refs` 必须尚不存在。打开 `index.json` 查看标准、体制和按分区号排列的文件清单。`keys` 保留分区内首次引用顺序，著者年书目的实际排列见各文件中的 `sortkey`。同一键 `doe-b` 在 `section-1.bib` 和 `section-2.bib` 的 `usera` 应分别出现 `2024b. Water maps` 和 `2024. Water maps`。第 3 份文件只含 `zhou` 与 `turing1950`。

- 仅检查时将 `-o refs` 换成 `--check --report-json`。缺键、重名、语法错误或无法生成著者年字段时整批失败。严格模式还阻止带警告的输出。修正后使用新的输出路径，旧目录不会被合并或清空。
- 只处理有实际引用的分区，包括编号 0。保留稀疏编号。`refsegment` 在同一 `refsection` 内共享编号与消歧。要获得独立书目，请为每组设置 `refsection`。不接受多区归属不明的 `\nocite{*}`、传统 `\citation` 或未提供的子文件。
- `--refsection all` 只配合 `--format biblatex`。文本、Markdown、版本比较或只想检查一章时，仍用 [`--refsection N`](biblatex.md)。省略选择器会拒绝合并多个有引用的分区。

## 从真实工程重新生成

安装[两校模板与 TeX 依赖](university.md)，准备 XeLaTeX、匹配的 biblatex 和 Biber，以及能读取中文的 pdftotext。以下命令按两种文档类、两版标准、两种体制编译八份论文，每次使用独立临时目录。第二条命令在源码构建后使用，任选一条。若需保存 PDF，先设置环境变量 `GB7714_PDF_DIR` 指向空目录。

```sh
node scripts/thesis.mjs xelatex bin/gb7714.cjs
node scripts/thesis.mjs xelatex
```

[测试脚本](../scripts/thesis.mjs)直接读取 TeX 生成的主文件和三个子文件。先核对各区的第一手引文键，再检查 Biber 输出、PDF 正文和书目，最后重读辅助文件，重新导出的清单和三份书目必须逐字相同。Windows 云端使用与[原生验证](latex.md)相同的 PDFium。可选的 `tectonic` 模式依赖匹配的 Biber 和字体缓存。旧缓存可将 `GB7714_BIBLATEX_DIR` 指向本机平铺的 biblatex 运行文件，将 `GB7714_FDU_DIR` 指向 fduthesis 类和定义所在目录。工具链与第三方类文件均不随包分发。

## 接入自己的论文

1. 在工作副本中保留原始文献库，使用[排版驱动](../examples/biblatex/gb7714-driver.tex)。每份独立书目使用 `\newrefsection[refs/section-1.bib]` 这样的局部资源，章末 `\printbibliography` 后接 `\endrefsection`。本例在清华模板自动新开附录分区时沿用该分区和默认附录资源。旧版清华模板未自动开启时，示例补充分区和附录前缀。复旦模板显式开启第 3 区。各章的完整资源不要通过 `\addglobalbib` 合并。
2. 先完整编译一遍主文件，暂缓 Biber。核对实际分区号。新插入空分区也可能改变编号。全量生成前请停用 `\includeonly`，避免沿用过期的子文件。用下列命令替换上面的简化样例，假定论文副本位于 work，且 work/refs 尚不存在。
3. 在 work 下运行一次 `biber paper`，然后运行三遍 `xelatex -no-shell-escape -halt-on-error paper.tex`，使目录、交叉引用和延迟编号稳定。更换标准、分区或引用集合后，在新工作目录重新生成。

```sh
node bin/gb7714.cjs examples/verified.bib examples/chapters.json examples/biblatex/peers.bib --aux work/paper.aux --aux work/method.aux --aux work/results.aux --aux work/supplement.aux --refsection all --format biblatex --style author-year --standard 2025 --strict -o work/refs
```

若在 `.bbl` 里看到附录键出现两次，先检查是否处于不同的 `\datalist`。带有编号前缀的模板可以同时保存默认和附录上下文。[复验依据](../TESTS.md)包括每个上下文内的条目顺序、最终 PDF 标签与书目条数。

项目校验指定两种模板的书目工作流。学校封面、学位声明、学院细则、全部 biblatex 样式以及原生 BibTeX 的 chapterbib 或 bibunits 分章模式仍需单独验证。
