# 参考文献与 EndNote 字段说明（R15）

本目录提供 2026-12-08 二次修改（R15）所用参考文献的可移植副本与字段映射。

## 文件

| 文件 | 用途 |
|---|---|
| `References_Final_Canonical.ris` | 88 条 EndNote/RIS 记录，UTF-8；含 MAN/SI/RESP 全部 83 条唯一被引文献、5 条库中原有但未引用记录，以及本轮新增的 Lakens (2017)、Schuirmann (1987)、MacKinnon et al. (2017, 2023)、Pew (2005–2019)。Gerner 年份为 2009，Pew 为机构作者，MacKinnon 作者缩写已规范化。 |
| `EndNote_fields_map.csv` | 五份 docx 的每个 `EN.CITE` / `EN.REFLIST` 字段：字段序号、`<RecNum>`、缓存显示文本。用于核对 Word 字段与 RIS/EndNote 记录的一一对应。 |

## 字段结构

- 正文：每个引注组是一个 EndNote 复杂字段 `ADDIN EN.CITE <EndNote>…</EndNote>`；字段代码含一个或多个 `<Cite>`，每个 `<Cite>` 有 `<RecNum>`、`<DisplayText>` 与记录 XML。
- 文末：每份文档只有一个跨段落的 `ADDIN EN.REFLIST` 字段，缓存结果为该文档的完整文献表。
- 缓存显示文本就是 R14 已审计的 Frontiers Harvard 文本；打开文档即可正确显示，不需要 EndNote 重新套用输出样式。
- 字段计数：MAN 36 个引注 + 1 个文献表（67 条唯一文献）；SI 33 + 1（SI 文献表 80 条，正文实际引用 53 条）；RESP 8 + 1（10 条唯一文献）。MAN 67/67、RESP 10/10 均有字段引用，字段结果无空值。

## 如何在本机重建 EndNote 库

1. EndNote 20：`File → New…` 新建空库。
2. `File → Import → File…`，选择 `References_Final_Canonical.ris`，Import Option 选 `Reference Manager (RIS)`，Text Translation 选 `Unicode (UTF-8)`。
3. 导入后记录按 RIS 顺序编号；本包 Word 字段的 `<RecNum>` 即该顺序（1–88），可直接与字段对应。若导入顺序不同，以 `EndNote_fields_map.csv` 的标题/作者/年份为准核对。
4. 本包不附带 `.enl` 二进制库，以避免 EndNote 本机索引（`.Data/sdb`）与库文件不一致；RIS 是可移植、可复核的完整记录源。

## 说明

- 文献表顺序、条目文本与 R14 审计结果一致；本轮只把纯文本引注/文献表转换为 EndNote 字段，未改文献内容（Gerner 2009 年份与新增 5 条为 R14/R15 已确认修订）。
- Word 文件中的编辑标记（¶/↵）是视图显示，不打印、不进入 PDF；标题样式的 `outlineLvl` 已移除，Word 导航/折叠三角形不再出现。
