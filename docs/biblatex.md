# 将已有 biblatex 工程用于版本核对

已有工程只需导出一次辅助文件就能查看两版差异。希望把本工具的顺序编码书目放回论文时，可以另生成 Biber 的输入文件。两种操作均不修改原有文献库。

## 按引用和分区核对

使用解压后的作品包运行。源码版先执行 `moon build --release`，再将 CLI 路径替换为 `_build/js/release/build/cmd/gb7714/gb7714.js`。

```sh
node bin/gb7714.cjs examples/verified.bib examples/chapters.json examples/conference.bib --aux examples/biblatex/sections.aux --refsection 0 --compare
node bin/gb7714.cjs examples/verified.bib examples/chapters.json examples/conference.bib --aux examples/biblatex/sections.aux --refsection 1 --standard 2025 --strict
```

[分区样本](../examples/biblatex/sections.aux)用于离线复核。[对应的 LaTeX 工程](../examples/biblatex/sections.tex)可生成真实辅助文件。测试会对每个分区分别导出，核对手写样本和真实编译的结果是否逐字一致。分区 0 只含 Turing，分区 1 首先引用 river 和 paper-b，第二次引用 river 不再编号。库调用 `parse_sources` 和 `compare_standards` 同样接受 `refsection=1`。分区筛选后再排序和查重，语法错误仍然阻止输出。

- 按 [biblatex 记录引用的实现](https://github.com/plk/biblatex/blob/dev/tex/latex/biblatex/biblatex.sty)读取现代 `\abx@aux@cite{分区}{键}` 单行记录。相应的 segm 元数据不重复计数。使用主 .aux，若有分章包含指令仍需显式给出各子文件。
- 多个有引用的分区必须逐个指定。辅助记录的分区号范围为 0 至 2147483647。缺少分区、编号无效、键不明确或混用传统引用会失败。全库标记 `\abx@aux@nociteall` 没有分区号，只支持无独立分区的默认工程。保留前面已选条目，再按来源顺序补入其余条目。
- 不解析 .bcf、旧版单参数记录或 TeX 宏，不按 refsegment 单独筛选。遇到不能唯一确定顺序的情况，请使用明确的 `--order` 清单。

## 用真实 Biber 生成数字书目

安装带有 biblatex 的 pdfLaTeX、匹配的 Biber 以及 Poppler 的 pdftotext。运行 `node scripts/biblatex.mjs bin/gb7714.cjs`。该脚本在临时目录复制[自建论文](../examples/biblatex/paper.tex)和[配套驱动](../examples/biblatex/gb7714-driver.tex)，依次编译、导出、运行 Biber、重编译两次，检查 Biber 接收的键、PDF 正文、顺序编号及回读结果。

已有工程接入前请保留原始数据并使用独立输出名。参考示例使用 `backend=biber,style=numeric,sorting=none`，仅加载生成的 edition.bib 和配套驱动。可先用空白 edition.bib 编译一次取得 paper.aux，在工程目录中运行以下步骤。路径按解压版的 examples/biblatex 目录示例给出。

```sh
pdflatex -no-shell-escape -interaction=nonstopmode -halt-on-error paper.tex
node ../../bin/gb7714.cjs ../verified.bib ../chapters.json ../conference.bib ../latex/symbols.json --aux paper.aux --format biblatex --standard 2025 --strict -o edition.bib
biber paper
pdflatex -no-shell-escape -interaction=nonstopmode -halt-on-error paper.tex
pdflatex -no-shell-escape -interaction=nonstopmode -halt-on-error paper.tex
```

`lib.render_biblatex()` 返回 `Result[String, Diagnostic]`。每条数据用原键与受保护的题名生成 @misc，usera 存放按本项目标准格式化并转义后的正文，驱动仅打印该字段。数字标签、交叉引用和最终 .bbl 由 biblatex 与 Biber 管理。该副本用于排版，不能还原全部源字段。驱动会接管当前工程的 misc 类型，请勿与其他原始数据混排。需要原生作者年、文献类型字段筛选、作者索引或学校专用样式时，保留原始数据与样式，仅使用本工具的诊断和对照功能。不要将传统 `--format bbl` 的文件交给 biblatex。中文 XeLaTeX 工程见[清华模板的两种接入方式](university.md)。
