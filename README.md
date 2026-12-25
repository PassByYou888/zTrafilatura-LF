# zTrafilatura-LF

> **Z 系开源项目导航**：本项目属于 Z 系开源生态。项目入口 [zpascal.net](https://zpascal.net) · 能力与下载总览 [zpascal.net](https://zpascal.net/) · 桌面工作台 [Z-Studio](https://zpascal.net/zstudio.html) · 开源主页 [GitHub @PassByYou888](https://github.com/PassByYou888) · 问题反馈 [Issues](https://github.com/PassByYou888/zTrafilatura-LF/issues)

> 中文版：[README.md](README.md) | English version: [README_en.md](README_en.md)

把 **trafilatura 2.4.0** 网页正文抽取能力，通过 **LingoFuse** 接入 **Pascal** 的多语言接口工程：服务端固定为 LingoFuse JSON v1 协议（App `Trafilatura`，端点 `ipc:trafilatura`），今天只有 Pascal 客户端，未来可按同一协议接入 30 多种语言。

## 能做什么

- 网页正文抽取：`trafilatura.extract` 支持单 URL、URL 列表（最多 50 条）或原始 HTML，输出 `txt`、`markdown`、`json`、`xml`、`xmltei`、`csv`。
- 页面元数据：`trafilatura.metadata` 返回 title、author、date、sitename、hostname、description、categories、tags、license、fingerprint 等字段。
- 链接与订阅发现：`trafilatura.links` 扫描页面链接并按正则过滤；`trafilatura.feeds` 解析 HTML 里的 RSS / Atom 声明。
- 离线 HTML 转文本：`trafilatura.html2txt` 不联网，直接把本地 HTML 转为纯文本。
- 零拷贝大结果：`save_blob=true` 时服务端把正文或 JSON 写入 spool 文件并返回路径、大小、SHA-256；Pascal 端用 `CreateFileMapping + MapViewOfFile` 只读映射读取，不经过 LingoFuse 复制整份正文。
- Pascal 客户端：`clients\pascal\` 下 7 个单元，支持 Delphi 与 FPC/Lazarus；服务管理器可自动查找并拉起 `trafilatura_lf_service.py`。

## 快速开始

1. 准备 U 盘 Python 虚拟环境并安装 trafilatura 2.4.0：

```powershell
python -m venv <env-dir>
<env-dir>\Scripts\python.exe -m pip install -r requirements\worker-trafilatura.txt
```

2. 在仓库根目录启动服务：

```powershell
python trafilatura_lf_service.py
python trafilatura_lf_service.py --info
```

3. 运行服务冒烟测试：

```powershell
python tests\lf_client_smoke.py ipc:trafilatura
```

4. 编译并运行 Pascal Demo（源码在 `demos\pascal\`，Q 盘工作副本的说明在 `demos\pascal\README.md`）：

```powershell
$env:Z_CORE_DIR = '<zcore-dir>'
powershell -File demos\pascal\build_demo.ps1
<demo-dir>\Binary\_1510_zTrafilatura_CLI.exe --mode=all --json=result.json --log=run.log
<demo-dir>\Binary\_1511_zTrafilatura_Studio.exe --auto --url=https://www.gutenberg.org/about/ --format=markdown
```

## 服务 API 摘要

请求为 LingoFuse call：`app=Trafilatura`，API 名如 `trafilatura.extract`，参数是 JSON 对象；响应统一为 `{ "ok": true, "v": 1, "api": "...", "data": {...}, "meta": {...} }`，失败为 `{ "ok": false, "v": 1, "error": {"code":"...","message":"...","detail":"..."} }`。

- `trafilatura.info`：服务名、版本、App、端点、后端版本、spool 目录与并发上限。
- `trafilatura.health`：`status`、`backend_ready`、`active_jobs`、`jobs_total`、`jobs_ok`、`jobs_failed`、`uptime_s`。
- `trafilatura.ping`：返回 `{pong:true, ts}`。
- `trafilatura.extract`：`{url | urls[] | html, output_format?, include_comments?, include_tables?, include_images?, include_links?, include_formatting?, favor_precision?, favor_recall?, with_metadata?, deduplicate?, target_language?, max_items?, timeout_s?, save_blob?, blob_format?}`；返回 `items` 或 `blob`、`items_count`、`ok_count`、`error_count`、`pages_crawled`。
- `trafilatura.metadata`：`{url | urls[] | html, extensive?}`；返回元数据条目数组或 Blob。
- `trafilatura.links`：`{url | urls[] | html, pattern?, same_domain?, max_links?, save_blob?}`；返回 `{url,text}` 链接数组。
- `trafilatura.feeds`：`{url | urls[] | html, max_links?, save_blob?}`；返回 `feeds` 数组、`links` 数组与计数。
- `trafilatura.html2txt`：`{html | url, save_blob?}`；返回 `text` 与 `text_chars`。
- `trafilatura.bye`、`trafilatura.shutdown`：客户端告别与服务正常退出。

错误码：`BAD_REQUEST`、`INVALID_URL`、`INVALID_RULE`、`BACKEND_UNAVAILABLE`、`JOB_TIMEOUT`、`JOB_FAILED`、`TOO_MANY_URLS`、`HTTP_ERROR`、`BUSY`、`INTERNAL`。完整字段与示例见 `docs\API.md`。

## 仓库结构

- `trafilatura_lf_service.py`：LingoFuse 服务入口（App `Trafilatura`）。
- `src\trafilaturalf\`：`config.py`、`proto.py`、`rules.py`、`worker.py`（trafilatura 子进程）、`engine.py`（任务队列、信号量并发、超时、spool 清理）、`lfbridge.py`。
- `clients\pascal\`：`Trafilatura.Types`、`Trafilatura.Json`、`Trafilatura.Protocol`、`Trafilatura.Client`、`Trafilatura.Blob`、`Trafilatura.Service.Manager`、`Trafilatura.Facade` 与 `lf\` 绑定。
- `demos\pascal\`：12 个 Lazarus/FPC Demo（1510–1517、1581–1584）、1 个 Delphi 兼容示例（1518）、共享 Demo Kit、实跑截图与说明。
- `docs\`：`API.md`、`PASCAL_CLIENT.md`、`BUILD_AND_RUN.md`、`ECOSYSTEM.md`。
- `tests\lf_client_smoke.py`：13 项服务冒烟。
- `scripts\start_service.ps1`、`source-data\`、`requirements\`、`LICENSES\`、`THIRD_PARTY_NOTICES.md`、`LICENSE`、`llms.txt`。

## 依赖关系

- Python 运行时依赖：`trafilatura==2.4.0`（Apache-2.0）及其传递依赖（lxml、htmldate、courlan、dateparser、urllib3、certifi、charset-normalizer、regex、pytz、tzdata、tzlocal 等，随 pip 安装）；不依赖模型权重或 GPU。
- LingoFuse：Python 侧从本机已安装的 `lingofuse` 包导入绑定（MIT，不随仓库分发）；原生侧使用 `deploy\` 中四个 DLL（不随 Git 分发）；Pascal 侧使用 `clients\pascal\lf\lingofuse_import.pas` 与 `lingofuse_helper.pas`（MIT，未修改）。
- Pascal 编译依赖：FPC 3.2.2、Lazarus LCL（1511–1517）、Delphi 37 Win64（可选，仅 1518）、Z 核心单元（`Z.Core` 等，来自本机核心库，不随仓库分发）。
- 参考项目：zScrapling-LF（服务端骨架、Pascal 客户端单元与 Q 盘 Demo 布局）、zCrawl-LF、zCaption-LF；上游 trafilatura 2.4.0（https://github.com/adbar/trafilatura）。

## 技术体系构成

- **S07 跨语言 RPC 与分布式系统**：LingoFuse 服务（App `Trafilatura`，端点 `ipc:trafilatura`）、JSON envelope v1 协议、Pascal 客户端 7 单元、服务自动拉起管理与零拷贝 Blob 映射。
- **信息抽取与网页清洗**：trafilatura 2.4.0 子进程 worker、正文/元数据/链接/Feed/离线 HTML 清洗接口、多 URL 批处理、并发信号量与任务超时、spool 大结果文件与 SHA-256 校验。

## 代码量统计

只统计仓库内源码文件（排除 `Binary`、`Temp`、`logs`、`deploy`、`spool`、`__pycache__`、配置文件、文档与图片）。统计口径：物理行数；代码行排除空行与纯注释行。

- 共 53 个代码文件，18,215 物理行，15,625 代码行。
- Pascal：35 个文件，15,629 物理行，13,268 代码行（客户端 7 单元、LingoFuse 绑定 2 单元、Demo 1510–1518 与 `TrafilaturaDemo.Kit`、`demos\pascal\Common` 库副本）。
- Python：9 个文件，1,486 物理行，1,269 代码行（服务入口、`src\trafilaturalf\*`、`tests\lf_client_smoke.py`）。
- PowerShell：2 个文件，111 物理行，99 代码行（`scripts\start_service.ps1`、`demos\pascal\build_demo.ps1`）。
- Lazarus 窗体：7 个文件，989 物理行（1511–1517 的 `.lfm`）。

## AI 重生成成本假设估算

以下为假设性估算，不代表实际发生费用，代码不一定全部由 AI 生成。沿用保守口径：阅读按 20 倍输入 token、生成按 8 倍输出 token 计。

- 工程输入约 200,000 × 20 = 4,000,000 tokens；输出约 200,000 × 8 = 1,600,000 tokens。
- 低价编码套餐价格约 CNY 184 / 464k 源 token：约 CNY 80（USD 11）。
- 高档前沿模型价格约 CNY 395 / 464k 源 token：约 CNY 171（USD 24）。
- 另需人工审阅、U 盘虚拟环境搭建、真实站点抓取调试、多平台编译与多 Demo 截图验证，均未计入上述金额。

## Demo 与真实截图

Demo 编号沿用 z 系列 Q 盘约定。主力为 8 个 Lazarus/FPC Demo（1510–1517），另附 1 个 Delphi 兼容示例（1518）。全部使用真实 trafilatura 2.4.0 后端与真实公开站点（`https://www.gutenberg.org/about/`、`https://quotes.toscrape.com/`）运行，日志均出现 `DEMO_OK`。

**1510 zTrafilatura CLI**：命令行工作台，`--mode=all` 覆盖 info、health、extract、metadata、links、feeds、html2txt、零拷贝 Blob、批处理共 9 项，`SUMMARY passed=9/9`。

**1511 zTrafilatura Studio**：网页正文抽取工作台，切换 extract、metadata、links、feeds、html2txt，选择 txt、markdown、json 格式并支持零拷贝 Blob。

![zTrafilatura Studio 1511](demos/pascal/screenshots/1511_zTrafilatura_Studio_extract.png)

**1512 zTrafilatura Reader**：文章阅读器，把 Markdown 正文从 Blob 读入阅读区并另存文章文件，显示 1391 字符。

![zTrafilatura Reader 1512](demos/pascal/screenshots/1512_zTrafilatura_Reader_article.png)

**1513 zTrafilatura Meta**：页面元数据检查器，展示 title、author、date、sitename、hostname、description 等字段。

![zTrafilatura Meta 1513](demos/pascal/screenshots/1513_zTrafilatura_Meta_inspect.png)

**1514 zTrafilatura LinkFeed**：链接与订阅源扫描器，按过滤词筛出 36 条链接并同时解析 Feed 声明。

![zTrafilatura LinkFeed 1514](demos/pascal/screenshots/1514_zTrafilatura_LinkFeed_scan.png)

**1515 zTrafilatura Batch**：多网址批量提取工作台，一次提交 2 个 URL 并保存整批 JSON。

![zTrafilatura Batch 1515](demos/pascal/screenshots/1515_zTrafilatura_Batch_run.png)

**1516 zTrafilatura Cleaner**：离线 HTML 清洗器，不联网调用 html2txt 把本地 HTML 转为纯文本。

![zTrafilatura Cleaner 1516](demos/pascal/screenshots/1516_zTrafilatura_Cleaner_offline.png)

**1517 zTrafilatura Blob**：零拷贝验证器，显示 Blob 文件名、SHA-256、1391 字节映射与映射首字节。

![zTrafilatura Blob 1517](demos/pascal/screenshots/1517_zTrafilatura_Blob_mmap.png)

**1518 zTrafilatura DelphiCompat**：Delphi 37 Win64 兼容示例，覆盖 EnsureService、Info、ExtractUrl(save_blob) 与 BlobView，输出 `DELPHI_COMPAT_OK`。

## 关于作者

**老张（Lao Zhang）** — 独立开发者，z 系列开源工具。

- QQ: 600585
- GitHub: [PassByYou888](https://github.com/PassByYou888)
- ModelScope: [PassByYou888](https://www.modelscope.cn/models/PassByYou888)
