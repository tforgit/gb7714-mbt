# 从论文引用到编译后的编号

[示例工程](../examples/latex/)是自建的最小工程，包含一份主文件、两个独立包含的章节、两份 BibTeX 和两份 CSL-JSON。主文件引用真实论文，分章用合成数据测试重复引用、补列书目、父项继承和符号转义。输入文献共八条，只选中五条。不同章节的参数顺序不影响正文中的首次出现次序。

## 一键复验

在作品包根目录执行 `node scripts/latex.mjs pdflatex bin/gb7714.cjs`。也可把 pdflatex 换为 tectonic。源码版先执行 `moon build --release`，再运行 `node scripts/latex.mjs pdflatex`。脚本检查 TeX 日志、编号、生成的 PDF 文件头和书目全文，结束后清理临时文件。首次编译尚无书目，允许未定义引用。最终日志必须没有未定义或重复引用、缺字与要求重跑的警告。

| 最终编号 | 文献键 | 来源和复核点 |
| --- | --- | --- |
| 1 | turing1950 | 主文件首先引用。2015 版为 TURING，2025 版为 Turing |
| 2 | river | 第一章组合引用的第一条，第二章重复引用。两版引用日期不同 |
| 3 | paper-b | 继承会议录，出版地由本条覆盖为 Leeds |
| 4 | paper-a | 第二章通过 `\nocite` 补列，沿用会议录的 York |
| 5 | audit_5 | 键含下划线，题名含 &、%、下划线和井号 |

脚本特意在磁盘上保留 results.aux，却不将其传给 CLI。期望报告 aux-missing 并保留已有 refs.bbl。随后重新编译，逐一核对主文件的 `\bibcite` 与[人工顺序](../examples/latex/keys.txt)，读回最终辅助文件再次生成书目，要求与[2015 期望](../examples/latex/expected-2015.bbl)或[2025 期望](../examples/latex/expected-2025.bbl)完全一致。

## 保留 PDF 并人工检查

在解压版的 `examples/latex` 目录运行。以下步骤假设可用 pdfLaTeX，结果留在当前目录。源码版将 CLI 路径替换成 `../../_build/js/release/build/cmd/gb7714/gb7714.js`。

```sh
pdflatex -no-shell-escape -halt-on-error -interaction=nonstopmode paper.tex
node ../../bin/gb7714.cjs ../verified.bib ../chapters.json ../conference.bib symbols.json --aux paper.aux --aux results.aux --aux methods.aux --standard 2025 --strict --format bbl -o refs.bbl
pdflatex -no-shell-escape -halt-on-error -interaction=nonstopmode paper.tex
pdflatex -no-shell-escape -halt-on-error -interaction=nonstopmode paper.tex
```

另一种方法是用 `tectonic --untrusted -k --keep-logs --reruns 0 paper.tex` 替换每次 pdflatex 调用。查看 paper.pdf，核对正文编号、文末五条、特殊符号，以及同一章节再次被引用时仍为 2。切回旧版时替换标准参数并重复生成书目及后两次编译。

## 接入已有工程

1. 将 `\IfFileExists{refs.bbl}{\input{refs.bbl}}{}` 放在正文末尾，避免同时让其他工具覆盖同一份书目。先完整编译所有章节，避免旧的辅助文件影响判断。
2. 用第一个 `--aux` 指定主文件，其余各自指定需要的分章。CLI 只读取显式列出的文件。使用完整路径或相对于工作目录的路径。LaTeX 中的包含路径相对于主辅助文件目录。
3. 再编译两次，让 LaTeX 根据[thebibliography 与 bibitem](https://latexref.xyz/thebibliography.html)建立标签。不要同时运行 BibTeX 或 Biber 重写生成的文件。

当前导出限定传统 LaTeX 顺序编码书目，字段以普通 UTF-8 文本输出并转义常见 TeX 特殊符号。示例选用西文记录以便基础 TeX 环境复现。中文排版需用户工程配置相应字体和引擎。未覆盖 biblatex 数据模型、自定义活动字符、完整数学排版或所有院校模板。工具不会执行论文源码。只应编译可信工程。
