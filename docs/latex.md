# 从论文引用到编译后的编号

[示例工程](../examples/latex/)是自建的最小工程，包含一份主文件、两个独立包含的章节、两份 BibTeX 和两份 CSL-JSON。主文件引用真实论文，分章用合成数据测试重复引用、补列书目、父项继承和符号转义。输入文献共八条，只选中五条。不同章节的参数顺序不影响正文中的首次出现次序。

无需 TeX 即可打开 [2015 版 A4 样张](../examples/latex/previews/gb7714-2015.pdf) 与 [2025 版 A4 样张](../examples/latex/previews/gb7714-2025.pdf)。两份样张用 Tectonic 0.17.0 生成。第一条的姓氏与第二条的访问日期体现了版本差异。为了同页展示，这个没有浮动图表的演示工程仅在两次 `\include` 周围局部取消强制换页，保留分章辅助文件。真实论文可沿用模板分页规则。

## 一键复验

在作品包根目录执行 `node scripts/latex.mjs pdflatex bin/gb7714.cjs`。也可把 pdflatex 换为 tectonic。源码版先执行 `moon build --release`，再运行 `node scripts/latex.mjs pdflatex`。脚本检查 TeX 日志、编号、单页输出、PDF 文件首尾和书目全文，结束后清理临时文件。设置环境变量 `GB7714_PDF_DIR` 可将带版本号的两份 PDF 保存至指定目录，遇同名文件会停止，避免覆盖。首次编译尚无书目，允许未定义引用。最终日志必须没有未定义或重复引用、缺字与要求重跑的警告。

| 最终编号 | 文献键 | 来源和复核点 |
| --- | --- | --- |
| 1 | turing1950 | 主文件首先引用。2015 版为 TURING，2025 版为 Turing |
| 2 | river | 第一章组合引用的第一条，第二章重复引用。两版引用日期不同 |
| 3 | paper-b | 继承会议录，出版地由本条覆盖为 Leeds |
| 4 | paper-a | 第二章通过 `\nocite` 补列，沿用会议录的 York |
| 5 | audit_5 | 键含下划线，题名含 &、%、下划线和井号 |

脚本特意在磁盘上保留 results.aux，却不将其传给 CLI。期望报告 aux-missing 并保留已有 refs.bbl。随后重新编译，逐一核对主文件的 `\bibcite` 与[人工顺序](../examples/latex/keys.txt)，读回最终辅助文件再次生成书目，要求与[2015 期望](../examples/latex/expected-2015.bbl)或[2025 期望](../examples/latex/expected-2025.bbl)完全一致。

## 手工接入和排查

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

本节的 `--format bbl` 限定传统 LaTeX 顺序编码书目，字段以普通 UTF-8 文本输出并转义常见 TeX 特殊符号。示例选用西文记录以便基础 TeX 环境复现。中文排版参见[清华与复旦文档类、字体和 PDF 样张](university.md)。另提供[biblatex 数字与著者年驱动](biblatex.md)。未覆盖自定义活动字符、完整数学排版或所有院校模板。工具不会执行论文源码。只应编译可信工程。

## Windows 原生验证

在已安装 TeX Live、Biber、两校模板、中文字体与支持中文的 pdftotext 的 PowerShell 终端，从解压目录执行以下命令。只复测纯 CLI 时无需安装 TeX。

```powershell
node scripts/latex.mjs pdflatex bin/gb7714.cjs
node scripts/biblatex.mjs bin/gb7714.cjs
node scripts/university.mjs xelatex bin/gb7714.cjs
```

[Windows 运行器脚本](../scripts/windows-tex.ps1)在临时目录核验并解压 [TinyTeX-1 v2026.02](https://github.com/rstudio/tinytex-releases/releases/tag/v2026.02)，从 [TeX Live 2025 最终归档](https://ftp.math.utah.edu/pub/tex/historic/systems/texlive/2025/tlnet-final/)补齐两份文档类、Fandol、XeLaTeX、biblatex 和 Biber，检查四个程序都来自同一个目录。脚本供 GitHub 运行器使用，不改用户的全局安装或 PATH。

精简 Windows 发行包的 pdftotext 可能只提取出西文。中文断言在 Windows CI 使用独立的 [PDFium](https://pypi.org/project/pypdfium2/5.13.0/)，校验轮子 SHA-256 后装入临时目录。若本机复现相同问题，可在已安装 Python 的 Windows x64 终端使用以下方式，只为当前 PowerShell 会话指定读取器。脚本要求 python 命令可用。

```powershell
$env:GB7714_PDFIUM = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
python -m pip install --only-binary=:all: --target $env:GB7714_PDFIUM pypdfium2==5.13.0
node scripts/university.mjs xelatex bin/gb7714.cjs
Remove-Item Env:GB7714_PDFIUM
```
