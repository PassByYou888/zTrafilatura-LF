# zTrafilatura-LF

> **Z-series open-source navigation**: this project is part of the Z-series open-source ecosystem. Project entry [zpascal.net](https://zpascal.net) · Capability and download overview [zpascal.net](https://zpascal.net/) · Desktop workbench [Z-Studio](https://zpascal.net/zstudio.html) · GitHub [@PassByYou888](https://github.com/PassByYou888) · Feedback [Issues](https://github.com/PassByYou888/zTrafilatura-LF/issues)

> Chinese version: [README.md](README.md) | English version: [README_en.md](README_en.md)

Bring **trafilatura 2.4.0** web text extraction into **Pascal** through **LingoFuse**. The server speaks a fixed JSON v1 protocol (app `Trafilatura`, endpoint `ipc:trafilatura`). Pascal is the only client today; the same protocol leaves room for 30+ languages later.

## What it does

- Main text extraction: `trafilatura.extract` accepts one URL, a URL list (up to 50) or raw HTML and outputs `txt`, `markdown`, `json`, `xml`, `xmltei` or `csv`.
- Page metadata: `trafilatura.metadata` returns title, author, date, sitename, hostname, description, categories, tags, license, fingerprint and more.
- Links and feeds: `trafilatura.links` collects anchors with an optional regex filter; `trafilatura.feeds` discovers RSS / Atom declarations in HTML.
- Offline HTML cleanup: `trafilatura.html2txt` turns local HTML into plain text without network access.
- Zero-copy large payloads: with `save_blob=true` the service writes extracted text or JSON to a spool file and returns path, size and SHA-256; the Pascal side reads it through `CreateFileMapping + MapViewOfFile` instead of copying the payload over LingoFuse.
- Pascal client: seven units under `clients\pascal\`, compatible with Delphi and FPC/Lazarus, plus a service manager that finds and starts `trafilatura_lf_service.py`.

## Quick start

1. Create a Python virtual environment and install trafilatura 2.4.0:

```powershell
python -m venv <env-dir>
<env-dir>\Scripts\python.exe -m pip install -r requirements\worker-trafilatura.txt
```

2. Start the service from the repository root:

```powershell
python trafilatura_lf_service.py
python trafilatura_lf_service.py --info
```

3. Run the service smoke test:

```powershell
python tests\lf_client_smoke.py ipc:trafilatura
```

4. Build and run the Pascal demos (source under `demos\pascal\`, Q-drive working copy described in `demos\pascal\README.md`):

```powershell
$env:Z_CORE_DIR = '<zcore-dir>'
powershell -File demos\pascal\build_demo.ps1
<demo-dir>\Binary\_1510_zTrafilatura_CLI.exe --mode=all --json=result.json --log=run.log
<demo-dir>\Binary\_1511_zTrafilatura_Studio.exe --auto --url=https://www.gutenberg.org/about/ --format=markdown
```

## API summary

Requests are LingoFuse calls to app `Trafilatura` with a JSON object; responses are `{ok,v,api,data,meta}` or `{ok:false,v,error:{code,message,detail}}`.

- `trafilatura.info`, `trafilatura.health`, `trafilatura.ping`: identity, readiness and metrics, liveness.
- `trafilatura.extract`: `{url | urls[] | html, output_format?, ...options, save_blob?, blob_format?}`.
- `trafilatura.metadata`: `{url | urls[] | html, extensive?}`.
- `trafilatura.links`: `{url | urls[] | html, pattern?, same_domain?, max_links?, save_blob?}`.
- `trafilatura.feeds`: `{url | urls[] | html, max_links?, save_blob?}`.
- `trafilatura.html2txt`: `{html | url, save_blob?}`.
- `trafilatura.bye`, `trafilatura.shutdown`: goodbye and graceful exit.

Error codes: `BAD_REQUEST`, `INVALID_URL`, `INVALID_RULE`, `BACKEND_UNAVAILABLE`, `JOB_TIMEOUT`, `JOB_FAILED`, `TOO_MANY_URLS`, `HTTP_ERROR`, `BUSY`, `INTERNAL`. See `docs\API.md` for fields and examples.

## Repository layout

- `trafilatura_lf_service.py`: LingoFuse service entry (app `Trafilatura`).
- `src\trafilaturalf\`: `config.py`, `proto.py`, `rules.py`, `worker.py`, `engine.py`, `lfbridge.py`.
- `clients\pascal\`: `Trafilatura.Types`, `Trafilatura.Json`, `Trafilatura.Protocol`, `Trafilatura.Client`, `Trafilatura.Blob`, `Trafilatura.Service.Manager`, `Trafilatura.Facade` and `lf\` bindings.
- `demos\pascal\`: twelve Lazarus/FPC demos (1510-1517, 1581-1584), one Delphi compatibility demo (1518), shared demo kit, real screenshots and notes.
- `docs\`: `API.md`, `PASCAL_CLIENT.md`, `BUILD_AND_RUN.md`, `ECOSYSTEM.md`.
- `tests\lf_client_smoke.py`: 13-check service smoke.
- `scripts\start_service.ps1`, `source-data\`, `requirements\`, `LICENSES\`, `THIRD_PARTY_NOTICES.md`, `LICENSE`, `llms.txt`.

## Dependencies

- Python: `trafilatura==2.4.0` (Apache-2.0) and its transitive dependencies installed by pip (lxml, htmldate, courlan, dateparser, urllib3, certifi, charset-normalizer, regex, pytz, tzdata, tzlocal); no model weights, no GPU.
- LingoFuse: local `lingofuse` Python package (MIT, not bundled), four native DLLs in `deploy\` (not committed), and the two MIT Pascal binding units under `clients\pascal\lf\` (unmodified).
- Pascal: FPC 3.2.2, Lazarus LCL (1511-1517), optional Delphi 37 Win64 for 1518, Z core units from the local core library.
- Related projects: zScrapling-LF (service skeleton, Pascal client style, Q-drive demo layout), zCrawl-LF, zCaption-LF; upstream trafilatura 2.4.0 (https://github.com/adbar/trafilatura).

## Technical systems

- **S07 Cross-Language RPC and Distributed System**: LingoFuse service (`Trafilatura`, `ipc:trafilatura`), JSON envelope v1, seven Pascal client units, attach-or-start manager, zero-copy blob view.
- **Information extraction and web cleaning**: trafilatura 2.4.0 child-process worker, extraction/metadata/links/feeds/offline cleanup APIs, multi-URL batches, concurrency semaphore and job timeout, hashed spool files.

## Code statistics

Tracked source files only; runtime folders (`Binary`, `Temp`, `logs`, `deploy`, `spool`), docs, config and images excluded. Physical lines; code lines exclude blank and comment-only lines.

- 53 code files, 18,215 physical lines, 15,625 code lines in total.
- Pascal: 35 files, 15,629 physical lines, 13,268 code lines (7 client units, 2 LingoFuse binding units, demos 1510-1518, `TrafilaturaDemo.Kit`, and `demos\pascal\Common` library copies).
- Python: 9 files, 1,486 physical lines, 1,269 code lines.
- PowerShell: 2 files, 111 physical lines, 99 code lines.
- Lazarus forms: 7 files, 989 physical lines.

## Hypothetical AI regeneration cost estimate

This is a hypothetical estimate for regenerating the tracked code from scratch with a large language model; it is not a record of actual spending and does not claim all code was AI-generated. Conservative convention: reading at 20x input tokens, generation at about 8x output tokens.

- Engineering input about 200,000 × 20 = 4,000,000 tokens; output about 200,000 × 8 = 1,600,000 tokens.
- Low-cost coding-plan rate (about CNY 184 per 464k source tokens): about CNY 80 (USD 11).
- Upper-tier frontier rate (about CNY 395 per 464k source tokens): about CNY 171 (USD 24).
- Human review, U-drive venv setup, live-site debugging, multi-compiler builds and screenshot verification are not included.

## Demos and real screenshots

Demo numbers follow the z-series Q-drive convention. The main set has eight Lazarus/FPC demos (1510-1517) plus one lightweight Delphi compatibility demo (1518). All ran against the real trafilatura 2.4.0 backend and real public sites (`https://www.gutenberg.org/about/`, `https://quotes.toscrape.com/`), with `DEMO_OK` in every log.

**1510 zTrafilatura CLI**: `--mode=all` covers info, health, extract, metadata, links, feeds, html2txt, zero-copy blob and batch extraction; `SUMMARY passed=9/9`.

**1511 zTrafilatura Studio**: multi-mode workbench for extract, metadata, links, feeds and html2txt with txt/markdown/json output and optional zero-copy blob.

![zTrafilatura Studio 1511](demos/pascal/screenshots/1511_zTrafilatura_Studio_extract.png)

**1512 zTrafilatura Reader**: reads Markdown article text from a zero-copy blob into the reader and saves the article (1391 chars).

![zTrafilatura Reader 1512](demos/pascal/screenshots/1512_zTrafilatura_Reader_article.png)

**1513 zTrafilatura Meta**: metadata inspector showing title, author, date, sitename, hostname and description.

![zTrafilatura Meta 1513](demos/pascal/screenshots/1513_zTrafilatura_Meta_inspect.png)

**1514 zTrafilatura LinkFeed**: link scanner with filter (36 links) plus feed discovery result.

![zTrafilatura LinkFeed 1514](demos/pascal/screenshots/1514_zTrafilatura_LinkFeed_scan.png)

**1515 zTrafilatura Batch**: submits two URLs at once and saves the batch JSON.

![zTrafilatura Batch 1515](demos/pascal/screenshots/1515_zTrafilatura_Batch_run.png)

**1516 zTrafilatura Cleaner**: offline HTML to plain text via html2txt without network access.

![zTrafilatura Cleaner 1516](demos/pascal/screenshots/1516_zTrafilatura_Cleaner_offline.png)

**1517 zTrafilatura Blob**: zero-copy verifier showing blob name, SHA-256, 1391 mapped bytes and mapped head bytes.

![zTrafilatura Blob 1517](demos/pascal/screenshots/1517_zTrafilatura_Blob_mmap.png)

**1518 zTrafilatura DelphiCompat**: Delphi 37 Win64 compatibility demo covering EnsureService, Info, ExtractUrl(save_blob) and BlobView; prints `DELPHI_COMPAT_OK`.

## About the author

**Lao Zhang** — independent developer, z-series open-source tools.

- QQ: 600585
- GitHub: [PassByYou888](https://github.com/PassByYou888)
- ModelScope: [PassByYou888](https://www.modelscope.cn/models/PassByYou888)
