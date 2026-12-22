# 三分钟演示

在项目根目录打开终端，先执行 `sh scripts/demo.sh`。用[出版方记录](sources.md)核验 Turing 的两个首字母和中文五人作者截断，再观察中英文顺序切换。使用 Node.js 24 或更高版本即可演示发布包。源码用户先运行 `moon build --release`，将下文的 `bin/gb7714.cjs` 替换成 `_build/js/release/build/cmd/gb7714/gb7714.js`。

## 1. 从混合文献生成论文清单

```sh
node bin/gb7714.cjs examples/mixed.bib --strict
node bin/gb7714.cjs examples/conference.bib --strict
```

展示 [原始记录](../examples/mixed.bib) 的宏和四名作者，核对第 1 条作者截断、页码和 DOI，第 5 条会议录分隔符，第 13 条双日期。第一份共 16 行。第二份用 3 行展示两篇论文继承同一会议录，第二篇保留自己填写的出版地 Leeds。

## 2. 切换输入、体制和输出

```sh
node bin/gb7714.cjs examples/mixed.json --style author-year
node bin/gb7714.cjs examples/mixed.json --style author-year --format markdown -o references.md
```

预览 references.md。检查中文在前，首条为东湖实验室，西文从 DOE 开始。对照第 1 步同一篇期刊论文的年份位置。

## 3. 定位重复、阻止错误输出

```sh
node bin/gb7714.cjs examples/issues.bib --check --report-json
node bin/gb7714.cjs examples/issues.bib --report
node bin/gb7714.cjs examples/issues.bib --strict -o references.md
echo $?
```

第一条命令只输出诊断到 stderr，返回 3。第二条记录会指回第一条。严格模式应返回 3，上一步生成的文件保持不变。演示时可打开文件确认。

## 4. 用正文中的四次引用生成三条文献

```sh
node bin/gb7714.cjs examples/conference.bib examples/chapters.json --order examples/order.txt --strict
printf 'river\nmissing\n' | node bin/gb7714.cjs examples/chapters.json --order - --check --report-json
```

对照[清单](../examples/order.txt)和[预期输出](../examples/ordered.txt)。第 1 条章节和第 3 条章节来自 JSON，第 2 条会议论文来自 BibTeX。river 出现两次，会议录只提供出版信息。第二条命令故意写错一个键，报告应定位到清单第 2 行并返回 1。

## 5. 对照标准版本

```sh
node bin/gb7714.cjs examples/verified.bib --strict
node bin/gb7714.cjs examples/verified.bib --standard 2025 --strict
node bin/gb7714.cjs examples/gb2025.json --standard 2025 --style author-year --strict
```

先比较两行 Turing 姓氏，再找新样例中的标准编号、数据集平台与 CSTR、预印本版本和 DOI 链接。两篇 Doe 的作品按题名分配 2024a 和 2024b。试着在临时副本中删掉预印本的 accessed，再运行 `--standard 2025 --check --report-json`，应指向第 3 条并返回 3。规则依据见[两版差异](standards.md)。

## 6. 复核分章引用、迁移影响与真实资源

```sh
node bin/gb7714.cjs examples/conference.bib examples/chapters.json --aux examples/thesis.aux --aux examples/chapter.aux --strict
node bin/gb7714.cjs examples/mixed.bib --compare
node bin/gb7714.cjs examples/research.json --standard 2025 --style author-year --strict
```

第一条与第 4 步的三条结果相同。第二条显示 16 条记录中 10 条文字有变化，位置变化为 0。两份报告 demo15、demo16 在新版需复核日期。第三条可对照[元数据来源](sources.md)，核验 Iris 的年份、预印本的 v1 和完整日期。用 `--compare --format json` 可以把两版差异交给下游工具。

## 7. 检查正文编号与文末书目

已有 TeX 环境时运行 `node scripts/latex.mjs pdflatex bin/gb7714.cjs` 或 `node scripts/latex.mjs tectonic bin/gb7714.cjs`，核对两版各 5 个编号。无 TeX 环境时可执行下列命令，查看与实际工程相同的书目输出。该命令只核对导出，不执行编译。详见[工程说明](latex.md)。

```sh
node bin/gb7714.cjs examples/verified.bib examples/chapters.json examples/conference.bib examples/latex/symbols.json --order examples/latex/keys.txt --format bbl --standard 2025 --strict
```

## 8. 核对中文论文与独立文献分区

打开[两校的四份样张](university.md)，从第 1 页的重复引用回查第 2 页的四个标签。再运行下面的命令，检查仅选择第 1 分区时能否过滤其他分区的引用。去掉 `--refsection 1` 后，多分区应明确报错，避免误合并编号。

```sh
node bin/gb7714.cjs examples/verified.bib examples/chapters.json examples/conference.bib --aux examples/biblatex/sections.aux --refsection 1 --compare
```

对照下面的输出和[著者年正文](../examples/university/author-year-body.tex)。先引用 doe-b，重引时后缀仍为 b。文末共五条，两个中文条目在前，随后是 River maps 和 Water maps，最后是 Turing。可把第二个命令的输出交给 Biber。

```sh
node bin/gb7714.cjs examples/verified.bib examples/chapters.json examples/biblatex/peers.bib --order examples/biblatex/author-year.keys --standard 2025 --style author-year --strict
node bin/gb7714.cjs examples/verified.bib examples/chapters.json examples/biblatex/peers.bib --order examples/biblatex/author-year.keys --standard 2025 --style author-year --format biblatex --strict
```

具备相应 TeX 环境时再执行 `node scripts/biblatex.mjs bin/gb7714.cjs` 和 `node scripts/university.mjs xelatex bin/gb7714.cjs`，分别复验[Biber 数字书目](biblatex.md)和两校中文模板的数字与著者年书目。

## 9. 一篇论文使用三份独立书目

运行 `sh scripts/demo.sh`，最后会打印三个分区的键、两条 Water maps 记录。核对方法章的 2024b 和结果章的 2024。打开[七页样张与演示说明](thesis.md)，复核第 5 至 7 页的正文、书目和附录编号。具备 XeLaTeX 与 Biber 时，执行 `node scripts/thesis.mjs xelatex bin/gb7714.cjs` 可重建并验证八种组合。

## 10. 重跑验证

```sh
node scripts/verify.mjs bin/gb7714.cjs
node scripts/bench.mjs bin/gb7714.cjs
```

有 MoonBit 时再执行 `sh scripts/check.sh`。测试脚本用临时目录检查异常路径，不需要账户、密钥或联网。

建议录屏或截图依次保留宏及对应输出、Markdown 预览、带源位置的重复诊断、严格模式退出码和测试汇总。录制前关闭私人通知，避免展示本机敏感目录。
