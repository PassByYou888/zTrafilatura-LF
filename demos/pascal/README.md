# zTrafilatura-LF Pascal Demos

本目录是 zTrafilatura-LF 的 Pascal 演示集合：**8 个 Lazarus/FPC Demo（1510–1517）+ 1 个 Delphi 轻量兼容 Demo（1518）**。全部通过 Pascal 客户端、LingoFuse IPC 调用真实 trafilatura 2.4.0 后端，不使用模拟数据。

## 演示一览

- **1510 zTrafilatura CLI**：命令行工作台，`--mode=all` 一次覆盖 info、health、extract、metadata、links、feeds、html2txt、零拷贝 Blob 与批处理共 9 项真实调用。
- **1511 zTrafilatura Studio**：LCL 图形工作台，可选择 extract、metadata、links、feeds、html2txt，选择 txt、markdown、json 输出格式，并勾选零拷贝 Blob。
- **1512 zTrafilatura Reader**：文章阅读器，使用 extract 的 Markdown 输出和 save_blob，再从 Blob 读取正文到阅读区并保存文章文件。
- **1513 zTrafilatura Meta**：页面元数据检查器，展示 title、author、date、sitename、hostname、description 等字段。
- **1514 zTrafilatura LinkFeed**：链接与订阅源扫描器，可按过滤词筛选页面链接并解析 Feed 声明。
- **1515 zTrafilatura Batch**：多网址批量工作台，一次提交多个 URL 给服务端并发提取并保存整批 JSON。
- **1516 zTrafilatura Cleaner**：离线 HTML 清洗器，不联网，直接调用 html2txt 把本地 HTML 转成纯文本。
- **1517 zTrafilatura Blob**：零拷贝验证器，展示 spool 文件名、SHA-256、字节数与 `CreateFileMapping + MapViewOfFile` 映射指针。
- **1518 zTrafilatura DelphiCompat**：Delphi 37 Win64 兼容示例，覆盖 EnsureService、Info、ExtractUrl(save_blob) 与 BlobView 读取；主力 Demo 仍为 Lazarus/FPC。

## 图形 Demo 用法

双击对应可执行文件即可交互使用。所有图形 Demo 均支持自动运行模式：

```powershell
_1511_zTrafilatura_Studio.exe --auto --url=https://www.gutenberg.org/about/ --format=markdown
_1512_zTrafilatura_Reader.exe --auto --url=https://www.gutenberg.org/about/
_1513_zTrafilatura_Meta.exe --auto --url=https://www.gutenberg.org/about/
_1514_zTrafilatura_LinkFeed.exe --auto --url=https://quotes.toscrape.com/ --filter=tag/
_1515_zTrafilatura_Batch.exe --auto
_1516_zTrafilatura_Cleaner.exe --auto
_1517_zTrafilatura_Blob.exe --auto --url=https://www.gutenberg.org/about/
```

通用选项：`--base=<服务仓库目录>`、`--json=<result.json>`、`--log=<run.log>`、`--shot=<screen.png>`、`--out=<输出文件>`。自动模式完成后写入结果 JSON、运行日志并截取窗口 PNG，日志末尾有 `DEMO_OK`。

## 命令行 Demo 用法

```powershell
_1510_zTrafilatura_CLI.exe --mode=all --json=result.json --log=run.log
_1510_zTrafilatura_CLI.exe --mode=extract --url=https://www.gutenberg.org/about/
_1510_zTrafilatura_CLI.exe --mode=blob
```

## 构建

在 Q 盘演示目录执行 `powershell -File build_q_demo.ps1`，会用 lazbuild 编译 1510–1517，并在检测到 Delphi 37 时用 dcc64 编译 1518。公共单元 `Trafilatura.*.pas` 与 `lingofuse_*.pas` 位于 `Common\`，由仓库 `clients\pascal\` 同步生成；Z 核心单元暂存在 `Temp\zcore\`，不随仓库提交。

## 本次实跑记录

2026-12-25 在 Windows 工作站上编译并运行：1510 CLI `SUMMARY passed=9/9`，1511–1517 七个图形 Demo 全部退出码 0 且日志 `DEMO_OK`，1518 Delphi 兼容 Demo 退出码 0 且输出 `DELPHI_COMPAT_OK`。截图位于 `screenshots\`，结果与日志位于 `Binary\`。


## 2026-12-25 补充实际应用 Demo（1581–1584，实跑与截图）

本次全部新增 Demo 均按知识库 UI 刚性红线用 `.lfm` + `.pas` 成对实现（`{$R *.lfm}`、`Application.Scaled := False`、正文 `Font.Height = -16`），全部经 `lazbuild` 编译并通过 `--auto` 实跑，日志末尾 `DEMO_OK`；截图为真实窗口 PNG（归档在 `screenshots\`），业务导出文件写在 Q 盘工作副本的 `Binary\`。

- **1581 `_1581_zTrafilatura_ArticleDossier`** — 文章档案：抽取 Project Gutenberg 正文并生成档案；实跑：《Project Gutenberg》正文 1463 字符，已生成档案；截图 `screenshots\1581_zTrafilatura_ArticleDossier.png`。
- **1582 `_1582_zTrafilatura_MarkdownVault`** — Markdown 资料库：批量抽取 3 篇文章为 Markdown；实跑：归档 3 篇 Markdown，总正文 6851 字符；截图 `screenshots\1582_zTrafilatura_MarkdownVault.png`。
- **1583 `_1583_zTrafilatura_SeoLinkMatrix`** — SEO 链接矩阵：站内/站外/独立域名统计；实跑：站内 21 / 站外 22 / 独立域名 2；截图 `screenshots\1583_zTrafilatura_SeoLinkMatrix.png`。
- **1584 `_1584_zTrafilatura_PrecisionBench`** — 抽取精度对比：default / precision / recall 三模式；实跑：default 4250 字符，precision 3955 字符，recall 4250 字符；截图 `screenshots\1584_zTrafilatura_PrecisionBench.png`。

常用运行方式（示例）：

```powershell
.\Binary\_1581_zTrafilatura_ArticleDossier.exe --auto --base=<demo-dir> --json=result.json --log=run.log --shot=screen.png
```

每个新增 GUI Demo 都接受 `--auto --base=<demo-dir> --json=<result.json> --log=<run.log> --shot=<screen.png>`，并支持 `--url=` / `--input1=` / `--extra=` / `--input2=` 覆盖默认输入；默认值均指向可访问的真实公开站点，可直接点击窗口按钮复跑。
