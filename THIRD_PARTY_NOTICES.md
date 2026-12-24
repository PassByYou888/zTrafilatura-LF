# Third-Party Notices

Original code and documentation in zTrafilatura-LF (`trafilatura_lf_service.py`, `src/trafilaturalf/`, `clients/pascal/Trafilatura.*.pas`, `demos/pascal/`, `scripts/`, `docs/`, `tests/`) are released under Apache-2.0; see `LICENSE`. The service/client skeleton follows the conventions of the author's earlier zScrapling-LF / zCrawl-LF / zCaption-LF projects; the Pascal client and demos were adapted for trafilatura.

## 1. Third-party source included in the repository

- **LingoFuse Pascal bindings `clients/pascal/lf/lingofuse_import.pas` and `clients/pascal/lf/lingofuse_helper.pas`** (also copied to `demos/pascal/Common/`): from the LingoFuse project, MIT license, Copyright (c) 2026 Lao Zhang. Unmodified; full license text in `LICENSES/lingofuse-MIT.txt`.
- **Demo code under `demos/pascal/`** is original work for this project.

## 2. Runtime dependency: trafilatura (not bundled)

- **trafilatura 2.4.0** — Apache-2.0, Copyright (c) Adrien Barbaresi, https://github.com/adbar/trafilatura. Installed by the user with `pip install -r requirements/worker-trafilatura.txt`; license text in `LICENSES/Trafilatura-Apache-2.0.txt`.
- trafilatura's transitive dependencies (lxml, htmldate, courlan, dateparser, urllib3, certifi, charset-normalizer, regex, pytz, tzdata, tzlocal, etc.) are installed from official PyPI distributions and are not bundled here.

## 3. Binaries and runtime not distributed in the repository

- **LingoFuse native runtime**: `LingoFuse64.dll`, `z_ipc_64.dll`, `mimalloc64.dll`, `mimalloc-redirect.dll`. They are copied from a local LingoFuse distribution into `deploy/`; they are not committed to Git. LingoFuse is MIT; mimalloc is MIT (https://github.com/microsoft/mimalloc).
- **LingoFuse Python binding**: the `lingofuse` package is imported from the local LingoFuse Python installation and is not bundled in this repository.
- **Pascal toolchain**: Lazarus and Free Pascal Compiler (GPL/LGPL with linking exception) and Delphi are not distributed here. Z core library units referenced through compiler configuration are not redistributed here either.

## 4. Test data

- Smoke tests and demos download public pages including `https://www.gutenberg.org/about/`, `https://quotes.toscrape.com/` and `https://docs.python.org/3/library/urllib.request.html`. No scraped page content is redistributed in this repository; screenshots show only small excerpts rendered by the demo applications.