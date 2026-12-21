# GB/T 7714 两版对照与使用范围

[全国标准信息公共服务平台](https://std.samr.gov.cn/gb/search/gbDetailedCNF?id=4507EFE13D37CB6AE06397BE0A0A601F)列明 GB/T 7714—2025 于 2025-12-02 发布，2026-07-01 起实施，全部代替 2015 版。本工具保留 `--standard 2015` 为默认值，便于复现原有书目。使用新要求时显式传入 `--standard 2025`。交稿前请核对目标单位的模板和细则。

依据 [2015 版原文](https://gs.bigc.edu.cn/docs/2026-09/feee1577fd53415493b33c19fbd58a99.pdf)和 [2025 版原文](https://library.suda.edu.cn/_upload/article/files/02/da/9cb404ca436785662c23c2c596b6/4ba3cec4-281f-4428-889a-554389d5e0fe.pdf)的前言、正文、附录核对。下列比较区分标准变化和本工具的实现取舍。所有样例均为项目另行整理，未将标准原文打包分发。

## 主要变化与程序行为

| 主题 | 2015 版和旧程序 | 2025 版条款及实现 |
| --- | --- | --- |
| 姓名 | 6.3、8.1.1，西文姓全部大写，名缩写 | 5.3、7.1，姓首字母大写，名可缩写。保留原有混合大小写和机构名。显式拼音保留全名 |
| 著录项目 | 第 4 章以专著、连续出版物等分类，另设电子资源 | 第 8 章按类型列出字段表，区分必备、有则必备、可选。程序不会凭空补全未导出的条件字段 |
| 日期 | 4.1–4.6、8.4，旧程序对所有带 URL 的记录检查引用日期 | 7.5.4、7.6 及表 10、11、14、15，网站、网页、数据集、预印本需要引用日期。其他已支持类型不输出引用日期 |
| 标识符 | 8.7 处理 DOI | 7.9 引入更一般的永久标识符。支持 DOI、CSTR、URN。已完整嵌入 URL 的标识符可省去，保留其他不同标识符 |
| 期刊及报纸 | 4.4、8.8，原程序支持常见期刊卷期页 | 7.7、8.5，区分在线优先发表的日期和正式卷期，支持文章编号与报纸日期、版次 |
| 会议录、报告 | 2015 版按专著等形式处理，旧程序输出出版信息 | 8.6、8.8，已出版会议录与仅有会议名的记录分开处理。独立报告按编号、发布日期和页码输出 |
| 标准、专利 | 旧程序在题名后追加文献编号 | 8.9 标准编号在前，省略责任者和出版项。8.10 优先申请者或所有者及申请号，保留公告日和引文页码 |
| 新增和细化类型 | 2015 附录 B 已有 DS、A、CM 等代码，旧程序没有这些独立模板 | 8.12–8.15 分别给出档案、地图、数据集、预印本模板。附录 A 新增 PP 和缩微资料 MM，EB 指网站和网页 |
| 编排 | 第 9、10 章分别说明文献表及标注 | 第 9 章整合标引体系。两版均提供顺序编码与著者年书目，正文标注和脚注排版不在工具范围内 |

## 2025 版输入约定

参考[两种输入](../examples/gb2025.bib)及其[配对 JSON](../examples/gb2025.json)。这些是本工具接受的字段别名，部分为扩展字段。文献管理器不一定导出所有字段。CSL 日期可使用 date-parts，BibTeX 可提供 date 或 year、month、day。

| 类型 | 输入映射及需检查的字段 |
| --- | --- |
| 图书与章节、学位论文 | 沿用 2015 模型。章名和书名分开，保留母书单层继承。学位论文需要授予单位，使用 school 或 publisher |
| 网站、网页 EB | website、webpage、online 等。可无创建日，必须有 URL 和 accessed 或 urldate |
| 数据集 DS、预印本 PP | dataset、preprint。也识别带 genre=preprint 的 CSL article 和无刊名且同时提供 archiveprefix=arXiv、eprint 的常见导出。建议显式给出类型、version、platform 或 publisher、URL 和引用日期。平台也可取 repository、archive、archiveprefix 等 |
| 图 CM、档案 A | map 使用 scale、dimensions。无 URL 和载体时按纸质单幅地图检查尺寸。archive 使用 archive_location 或 number、archive-place 或 address、archive 或 institution，以及形成日期 |
| 报纸 N、整刊 J | newspaper 或 article-newspaper 使用 section、edition、number 等作为版次。periodical 支持 year、volume、issue 及 endyear、endvolume、endissue，也可由 CSL issued 的两组 date-parts 给出起止年，未填终止年表示仍在出版 |
| 期刊文献 J | 没有卷、期及页码且有 URL 时按在线优先发表处理。使用 page、pages、article-number 或 eid 作为页码或文章编号 |
| 会议录 C | eventtitle 或 event-title 指会议名，eventdate 或 event-date 指会议日期。若有会议录书名或父项，优先按出版资料处理 |
| 技术报告 R、标准 S、专利 P | number 保存编号。专利另支持 holder、assignee 及 application-number。报告采用独立报告模板。标准两种体制均保留编号在前，排序可指定 sortkey |
| 通用扩展 | subtitle 补充副题名。carrier 可选 OL、MT、DK、CD、MM。cstr、urn 可带相应标签，另支持 https://cstr.cn/ 形式的 cstr 输入。重复提示按标识符类型独立计算，仅供人工核对 |

- **姓名**　BibTeX 拼音建议用 `author={Wang, Shanshan}` 并标注 `nameformat={pinyin}`，CSL 可用 family、given 和 nameformat。也支持文章级 language=zh-Latn。标记对整条记录的所有人名生效，未标注的拉丁字母姓名按西文处理。混排姓名可用机构保护括号或 CSL literal 保留原文。工具不自动音译，也不恢复已缩写的全名。
- **日期**　网页、预印本、数据集先取 modified 或 updated，再取 date、issued、created、year。引用日期要求合法的年月日。按 7.5.4、7.6，报告、专利、档案、报纸、在线优先期刊等若只给出不完整的日期，会提示复核。对数据集兼容附录 B.13 的仅年份样例。没有日时不补造 01。除整刊出版区间外，CSL 日期范围使用首组日期并提示人工复核。著者年体制保留含月日的完整日期，只有年份时避免重复。
- **校验与选择**　`--check` 可在迁移前检查。新旧两版的告警数可能不同。表 1–15 中条件必备字段无法仅凭导出数据推断原件是否载明。除文献类型自身的字段要求外，程序还检查引用键、重复项、无效日期及不支持的类型。缺项诊断不代表原始出版物违规。
- **库升级**　普通的旧解析调用无须增加参数。对新版本显式传入 `standard=Gb2025`，并按需重用同一个 Library 生成两种体制。Kind 新增六个分支，对该枚举做穷举匹配的调用方需要补充分支或使用兜底。将解析器直接当作固定签名回调传递时，可套一层仅接收文本的函数。
- **边界**　支持常见中英文书目，未实现全部条款、全语种排序、每种载体转换、多卷嵌套和正文引文提取。可选标点采用统一的半角句点和空格。工具不访问链接，不判断 URL 真实性，也不自动生成缺失的标识符。未单独实现的类型会标为 [Z] 并产生诊断。

## 复核入口

在解压后的作品包根目录运行以下命令。源码版运行方法见 [README](../README.md)。

```sh
node bin/gb7714.cjs examples/mixed.bib --compare
node bin/gb7714.cjs examples/gb2025.bib --standard 2025 --check --report-json
node bin/gb7714.cjs examples/gb2025.json --standard 2025 --strict
node bin/gb7714.cjs examples/gb2025.bib --standard 2025 --style author-year --strict
```

[顺序编码期望](../examples/gb2025-numeric.txt)与[著者年期望](../examples/gb2025-author-year.txt)使用虚构记录。对照[规则测试](../standard_test.mbt)、[资源类型测试](../resources_test.mbt)及[测试报告](../TESTS.md)可复查版本差异与兼容性。

### 迁移时可能遇到的差异

运行 `node bin/gb7714.cjs examples/mixed.bib --standard 2025 --check --report-json`。旧样例的两份技术报告 demo15、demo16 仅含年份，在新版完整日期检查下应返回 3，给出两条 incomplete-date。改用 mixed.json 应定位到第 15、16 条。若要补充日期，请核对原始报告，程序不会假定是当年元旦。保留 2015 版时这两条原样通过校验。
