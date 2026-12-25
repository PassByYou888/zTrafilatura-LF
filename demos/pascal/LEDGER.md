# Trafilatura Pascal Demo 台账

日期：2026-12-25。环境：Windows，FPC 3.2.2，Lazarus LCL，Delphi 37 Win64。后端：trafilatura 2.4.0，LingoFuse App `Trafilatura`，端点 `ipc:trafilatura`。

## 编译与运行结果

- 1510 CLI：编译通过；`--mode=all` 9/9 项通过，日志 `DEMO_OK`，结果 `Binary\1510_zTrafilatura_CLI_all_result.json`。
- 1511 Studio：编译通过；extract gutenberg about 成功，日志 `DEMO_OK`，截图 `screenshots\1511_zTrafilatura_Studio_extract.png`。
- 1512 Reader：编译通过；extract + save_blob + Reader 显示 1391 字符 Markdown，日志 `DEMO_OK`，截图 `screenshots\1512_zTrafilatura_Reader_article.png`。
- 1513 Meta：编译通过；metadata 返回 title=Project Gutenberg、date=2004-01-01，日志 `DEMO_OK`，截图 `screenshots\1513_zTrafilatura_Meta_inspect.png`。
- 1514 LinkFeed：编译通过；链接过滤 `tag/` 返回 36 条链接，Feeds 调用成功，日志 `DEMO_OK`，截图 `screenshots\1514_zTrafilatura_LinkFeed_scan.png`。
- 1515 Batch：编译通过；两个 URL 批处理 items=2 ok=2，日志 `DEMO_OK`，截图 `screenshots\1515_zTrafilatura_Batch_run.png`。
- 1516 Cleaner：编译通过；离线 HTML 清洗得到 217 字符纯文本，日志 `DEMO_OK`，截图 `screenshots\1516_zTrafilatura_Cleaner_offline.png`。
- 1517 Blob：编译通过；Markdown Blob 1391 字节成功零拷贝映射，日志 `DEMO_OK`，截图 `screenshots\1517_zTrafilatura_Blob_mmap.png`。
- 1518 DelphiCompat：dcc64 编译通过；输出 `INFO ok=TRUE`、`EXTRACT ok=TRUE` 与 `DELPHI_COMPAT_OK`。

## 截图目检

七张 GUI 截图均已逐一查看：中文界面正文 14pt 或更大，控件无重叠，窗口尺寸 980～1050 像素范围，日志区清晰显示结果与 `DEMO_OK`；1516 原先文案把 html2txt 描述成会去除导航，已改为如实说明“标签与空白整理，样板去除请用 extract”，并重新编译运行截图。

## 补充 Demo 验收（2026-12-25，1581–1584）

- **1581 ArticleDossier**：文章档案：抽取 Project Gutenberg 正文并生成档案；实跑结果：《Project Gutenberg》正文 1463 字符，已生成档案；`DEMO_OK`；截图 `screenshots\1581_zTrafilatura_ArticleDossier.png`。
- **1582 MarkdownVault**：Markdown 资料库：批量抽取 3 篇文章为 Markdown；实跑结果：归档 3 篇 Markdown，总正文 6851 字符；`DEMO_OK`；截图 `screenshots\1582_zTrafilatura_MarkdownVault.png`。
- **1583 SeoLinkMatrix**：SEO 链接矩阵：站内/站外/独立域名统计；实跑结果：站内 21 / 站外 22 / 独立域名 2；`DEMO_OK`；截图 `screenshots\1583_zTrafilatura_SeoLinkMatrix.png`。
- **1584 PrecisionBench**：抽取精度对比：default / precision / recall 三模式；实跑结果：default 4250 字符，precision 3955 字符，recall 4250 字符；`DEMO_OK`；截图 `screenshots\1584_zTrafilatura_PrecisionBench.png`。

新增 GUI 均为 `.lfm` + `.pas` 成对实现并通过实机复验，源码与截图已同步到 `demos\pascal\`；Q 盘工作副本保留各自的 `result.json` 与 `run.log`。
