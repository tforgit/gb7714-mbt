# 四条可独立复核的参考文献

## 期刊论文

这组用例与 16 条虚构的覆盖样本分开。依据出版方公开书目信息手工整理两份输入和两种体制的预期文本。程序运行时不访问这些链接。

| 条目 | 出版方记录 | 整理与复核要点 |
| --- | --- | --- |
| turing1950 | [Oxford Academic · Mind](https://academic.oup.com/mind/article/LIX/236/433/986238) | 卷 LIX 在输入中转写为阿拉伯数字 59，标题省略目录序号并采用句首大写。BibTeX 用连写首字母和 DOI 链接，CSL 用带空格的首字母和裸 DOI。两种输入都应保留 A M 及 236 期 |
| zhong2014 | [《地理学报》2014 年第 8 期](https://www.geog.com.cn/CN/10.11821/dlxb201408005) | 五位作者分别以完整姓名和姓、名分栏输入。输出取前三位及“等”。标题破折号保持原样，仅页码统一为短横线 |

核验文件为 [BibTeX](../examples/verified.bib)、[CSL-JSON](../examples/verified.json)、[顺序编码期望](../examples/verified-numeric.txt) 和 [著者年期望](../examples/verified-author-year.txt)。两种输入采用相反于语言分组的初始顺序，便于观察两种体制的差异。

运行 `sh scripts/demo.sh` 即可核对每组的四个组合。对照 [GB/T 7714—2015 全文](https://gs.bigc.edu.cn/docs/2026-09/feee1577fd53415493b33c19fbd58a99.pdf) 时，可按第 4.4 节检查期刊结构，第 8.1 节检查姓名，第 8.7 节检查 DOI，第 9 节检查排列。出版方负责提供原始书目，示例的格式和空格方案由本项目选定。

## 预印本和数据集

这组记录用于 2025 版。只整理公开书目元数据，未附论文、摘要或数据集。可分别核对[两条 BibTeX 输入](../examples/research.bib)、[配对 JSON](../examples/research.json)、[顺序编码期望](../examples/research-numeric.txt)与[著者年期望](../examples/research-author-year.txt)。日期和版本按下表选取。

| 条目 | 原始记录 | 整理与复核要点 |
| --- | --- | --- |
| vaswani2017v1 | [arXiv 第一版](https://arxiv.org/abs/1706.03762v1) | 使用第一版的提交日期 2017-06-12 和带 v1 的地址。DOI 标识整项预印本，具体版本由版本号和 URL 指明。8 位作者保留原序。BibTeX 用 archiveprefix 与 eprint，JSON 用 genre 指明预印本 |
| fisher1936 | [UCI 的 Iris 数据集](https://archive.ics.uci.edu/dataset/53/iris) | 姓名取页面列出的 R. A. Fisher，年份取推荐引文的 1936，区别于资料库收到数据的日期。分别用解析链接和裸 DOI 输入，检查最终只有一处 DOI |

顺序编码先列预印本。著者年先列 Fisher，数据集只有年份，不在平台后重复。预印本另保留完整日期。这里检验本项目的字段映射和输出约定，来源网站仅提供书目事实。访问日期为本次核对日期，离线重跑时不更新。
