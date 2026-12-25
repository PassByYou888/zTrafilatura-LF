# Build and Run

## 1. Python worker environment

Create a virtual environment on a portable or local drive and install trafilatura 2.4.0:

```powershell
python -m venv <env-dir>
<env-dir>\Scripts\python.exe -m pip install -r requirements\worker-trafilatura.txt
```

`config\service.local.json` records the local worker interpreter path and is not committed. The launcher uses the system Python (with the `lingofuse` Python package available) for the service process and spawns the U-drive venv interpreter for worker jobs.

## 2. Start the service

```powershell
python trafilatura_lf_service.py
python trafilatura_lf_service.py --info
```

Optional background start on Windows:

```powershell
.\scripts\start_service.ps1 -Python "<python-exe>"
```

The service prints its App `Trafilatura`, endpoint `ipc:trafilatura`, backend version and spool directory in `--info` mode. Logs are written under `logs\`.

## 3. Service smoke test

```powershell
python tests\lf_client_smoke.py ipc:trafilatura
```

Expected result: `SMOKE PASS passed=13/13`.

## 4. Build the Pascal demos

Requirements: FPC 3.2.2 and Lazarus with LCL. The complete Z core library is bundled in the repository at `demos\pascal\zcore`. For the optional Delphi demo, Delphi 37 Win64 (`dcc64`) must be installed.

```powershell
powershell -File demos\pascal\build_demo.ps1
```

The script builds eight Lazarus/FPC projects (1510-1517) with `lazbuild`, then builds the Delphi compatibility demo (1518) when `dcc64` is found. Output executables go to `demos\pascal\Binary\`; DLLs from `deploy\` are copied there too.

## 5. Run the demos

CLI:

```powershell
demos\pascal\Binary\_1510_zTrafilatura_CLI.exe --mode=all --json=result.json --log=run.log
```

GUI auto mode:

```powershell
demos\pascal\Binary\_1511_zTrafilatura_Studio.exe --auto --url=https://www.gutenberg.org/about/ --format=markdown
demos\pascal\Binary\_1512_zTrafilatura_Reader.exe --auto --url=https://www.gutenberg.org/about/
demos\pascal\Binary\_1513_zTrafilatura_Meta.exe --auto --url=https://www.gutenberg.org/about/
demos\pascal\Binary\_1514_zTrafilatura_LinkFeed.exe --auto --url=https://quotes.toscrape.com/ --filter=tag/
demos\pascal\Binary\_1515_zTrafilatura_Batch.exe --auto
demos\pascal\Binary\_1516_zTrafilatura_Cleaner.exe --auto
demos\pascal\Binary\_1517_zTrafilatura_Blob.exe --auto --url=https://www.gutenberg.org/about/
```

Delphi compatibility:

```powershell
demos\pascal\Binary\zTrafilatura_Compat.exe <repo-dir>
```

Common options: `--base=<repo-dir>`, `--json=<result.json>`, `--log=<run.log>`, `--shot=<screen.png>`, `--out=<output-file>`, `--url=<url>`, `--format=<txt|markdown|json>`.

## Notes

- The Pascal service manager can start `trafilatura_lf_service.py` automatically; pass `--base=<repo-dir>` if the executable is far from the repository.
- Large payloads use spool files under `spool\`; the service removes stale files after 24 hours.
- Running new GUI executables directly from a network share can trigger Windows security prompts; copy `Binary\` to a local folder first if needed.
- Only public test pages are used in smoke and demos (`https://www.gutenberg.org/about/`, `https://quotes.toscrape.com/`, `https://docs.python.org/3/library/urllib.request.html`).