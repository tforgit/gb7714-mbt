# 两条可独立复核的参考文献

这组用例与 16 条虚构的覆盖样本分开。依据出版方公开书目信息手工整理两份输入和两种体制的预期文本。程序运行时不访问这些链接。

| 条目 | 出版方记录 | 整理与复核要点 |
| --- | --- | --- |
| turing1950 | [Oxford Academic · Mind](https://academic.oup.com/mind/article/LIX/236/433/986238) | 卷 LIX 在输入中转写为阿拉伯数字 59，标题省略目录序号并采用句首大写。BibTeX 用连写首字母和 DOI 链接，CSL 用带空格的首字母和裸 DOI。两种输入都应保留 A M 及 236 期 |
| zhong2014 | [《地理学报》2014 年第 8 期](https://www.geog.com.cn/CN/10.11821/dlxb201408005) | 五位作者分别以完整姓名和姓、名分栏输入。输出取前三位及“等”。标题破折号保持原样，仅页码统一为短横线 |

核验文件为 [BibTeX](../examples/verified.bib)、[CSL-JSON](../examples/verified.json)、[顺序编码期望](../examples/verified-numeric.txt) 和 [著者年期望](../examples/verified-author-year.txt)。两种输入采用相反于语言分组的初始顺序，便于观察两种体制的差异。

运行 `sh scripts/demo.sh` 即可核对四个组合。对照 [GB/T 7714—2015 全文](https://gs.bigc.edu.cn/docs/2026-09/feee1577fd53415493b33c19fbd58a99.pdf) 时，可按第 4.4 节检查期刊结构，第 8.1 节检查姓名，第 8.7 节检查 DOI，第 9 节检查排列。出版方负责提供原始书目，示例的格式和空格方案由本项目选定。
