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