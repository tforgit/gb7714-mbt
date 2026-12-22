# 在中文学位论文模板里核对两版书目

两份最小工程使用发行版提供的真实文档类。两校共享[数字引用正文](../examples/university/body.tex)与[著者年正文](../examples/university/author-year-body.tex)，便于对照相同数据在不同版面下的表现。样张由本项目自行编写并编译，未使用学生论文、校徽或封面。高校名称仅用于标明文档类。下列试验覆盖引用与文末书目。另见[多文件学位论文工程](thesis.md)，包含自制文字封面、中英文摘要、目录、分章、附录和三份独立书目。学校与院系格式仍需另行核对。

| 模板入口 | 2015 样张 | 2025 样张 |
| --- | --- | --- |
| [清华数字引用](../examples/university/thuthesis.tex) | [打开 PDF](../examples/university/previews/thuthesis-2015.pdf) | [打开 PDF](../examples/university/previews/thuthesis-2025.pdf) |
| [复旦数字引用](../examples/university/fduthesis.tex) | [打开 PDF](../examples/university/previews/fduthesis-2015.pdf) | [打开 PDF](../examples/university/previews/fduthesis-2025.pdf) |
| [清华著者年](../examples/university/thuthesis-author-year.tex) | [打开 PDF](../examples/university/previews/thuthesis-author-year-2015.pdf) | [打开 PDF](../examples/university/previews/thuthesis-author-year-2025.pdf) |
| [复旦著者年](../examples/university/fduthesis-author-year.tex) | [打开 PDF](../examples/university/previews/fduthesis-author-year-2015.pdf) | [打开 PDF](../examples/university/previews/fduthesis-author-year-2025.pdf) |

## 不安装 TeX 也能核对

打开前两行任一数字书目 PDF。第 1 页先合并引用中文和英文论文，再引用两篇模拟章节，重复的中文论文仍为第 1 条。第 2 页对照两版的第 2 条姓氏和第 4 条引用日期。可以在解压目录执行以下命令，独立生成相同的书目并核对差异。

```sh
node bin/gb7714.cjs examples/verified.bib examples/chapters.json --order examples/university/keys.txt --compare
node bin/gb7714.cjs examples/verified.bib examples/chapters.json --order examples/university/keys.txt --standard 2025 --strict --format bbl
```

再看后两行著者年样张。正文先引用 Water maps，显示 2024b，随后是 2024a，重引第一本书仍是 2024b。文末两条中文文献在先，同年两本书按题名排序。核对中文作者“钟赛香等”和两条期刊 DOI。著者年样张使用 Tectonic 0.17.0、biblatex 3.21、Biber 2.21 和下述两校文档类。手工复现、排序依据和数据约束见[著者年说明](biblatex.md)。

## 重新编译

准备 XeLaTeX、ctex、Fandol、Latin Modern、两份文档类及其依赖、natbib、biblatex、Biber 和 Poppler 的 pdftotext。采用精简安装时还需确认 ulem.sty 可用，Ubuntu 可安装 [texlive-plain-generic](https://packages.ubuntu.com/noble/all/texlive-plain-generic/filelist)。Windows 的 PowerShell 步骤和中文 PDF 提取方式见[原生验证](latex.md)。Linux 安装清单见[工作流](../.github/workflows/verify.yml)。在源码根目录先执行 `moon build --release` 和 `node scripts/university.mjs xelatex`。作品包可直接运行下面的命令。

```sh
node scripts/university.mjs xelatex bin/gb7714.cjs
```

[验证脚本](../scripts/university.mjs)为每个组合新建临时目录，关闭 shell escape。先从空书目编译真实 .aux，再按该文件选取记录，与上面手写清单导出的内容逐字比较。最后核对文档类标识、页数、编号、书目文字、警告和重读稳定性。设置 `GB7714_PDF_DIR` 可保存样张，请指定空目录，脚本拒绝覆盖同名 PDF。

- 两份模板都使用 natbib 数字引用。复旦模板在载入文档类之前传递 `numbers`，通过 `\fdusetup` 指定字体并关闭自动封面。正文用 `\IfFileExists` 引入独立的 refs.bbl。这里由本工具直接生成书目，无需再运行 BibTeX。
- 清华模板加载 natbib 时，新版可能同时启用 [bibunits](https://ctan.org/pkg/bibunits)。本例只有一个文末书目，直接引入 refs.bbl。因此在文档类加载前传入 `\PassOptionsToPackage{labelstoglobalaux}{bibunits}`，使四个标签写回主 .aux。否则可能出现书目已排出、正文引用却未定义的情况。按章或附录独立编号的论文需保留原有分区设计，不宜直接套用这一选项。
- XeLaTeX 还运行[清华模板的 biblatex 入口](../examples/university/thuthesis-biber.tex)。在同一正文上导出 edition.bib，由真实 Biber 生成 paper.bbl。模板延迟分配编号时需额外编译一次。另有两校各两版著者年入口。XeLaTeX 共验证 10 个组合，数字引用 6 个，著者年 4 个。检查原生 Biber 同年标记、正文引文、书目次序和期刊 DOI。参见[驱动和使用限制](biblatex.md)。已有学校指定样式时，建议保留原始样式与文献库，用 `--aux` 和 `--compare` 单独核对。
- 可选的 `node scripts/university.mjs tectonic bin/gb7714.cjs` 只运行两校的 natbib 工程。缓存准备好后可设 `GB7714_TEX_OFFLINE=1`。四份数字引用样张使用 Tectonic 0.17.0、thuthesis 7.2.4、fduthesis 0.9a。旧缓存中的 fduthesis 0.7e 可能在 ctex 版本检查处停止。可将 `GB7714_FDU_DIR` 指向包含同一版原始 fduthesis.cls 和 fduthesis.def 的 TeX Live 安装目录。脚本仅在临时目录使用这两个文件。

## 模板来源

[清华大学 TUNA 协会维护的 thuthesis](https://ctan.org/pkg/thuthesis) 与 [Xiangdong Zeng 维护的 fduthesis](https://ctan.org/pkg/fduthesis) 分别采用 [LaTeX Project Public License 1.3c 或后续版本](https://www.latex-project.org/lppl/)。作品包仅附自建测试入口、正文与生成的 PDF，未打包上游文档类和字体安装包。期刊元数据和出版方链接见[样例来源](sources.md)。
