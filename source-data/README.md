# Source Data Notes

This folder holds small provenance notes for the project; it does not redistribute web page content.

## Upstream

- Project: trafilatura
- Version tested: 2.4.0
- License: Apache-2.0
- Repository: https://github.com/adbar/trafilatura

## Public pages used for real smoke and demo runs

- `https://www.gutenberg.org/about/` — Project Gutenberg about page; extract returns about 1,391 characters of Markdown/txt; metadata returns title "Project Gutenberg", date "2004-01-01", sitename "Project Gutenberg".
- `https://quotes.toscrape.com/` — Quotes to Scrape practice site; links API returns 47 anchors (36 after `tag/` regex filter); used for link and feed discovery demos.
- `https://docs.python.org/3/library/urllib.request.html` — Python documentation page; used in the U-drive worker smoke (about 52,180 extracted characters).

## Evidence

- `tests/lf_client_smoke.py`: 13 service checks; recorded result `SMOKE PASS passed=13/13`.
- Pascal client smoke: 7 checks; recorded result `CLIENT_SMOKE 7/7`.
- Demo results and screenshots under `demos/pascal/` (screenshots) and the Q-drive working copy `Binary/` (JSON results and run logs).