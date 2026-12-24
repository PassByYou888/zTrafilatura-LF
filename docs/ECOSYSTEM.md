# zTrafilatura-LF Ecosystem Position

zTrafilatura-LF is the third LingoFuse-backed crawler project in the z-series, after zCrawl-LF (Scrapy) and zScrapling-LF (Scrapling).

## Role in the crawler series

- zCrawl-LF covers rule-driven crawling and scraping workflows with Scrapy 2.20.0.
- zScrapling-LF covers adaptive CSS/XPath extraction and browser-fingerprint fetching with Scrapling 0.5.4.
- zTrafilatura-LF focuses on **clean main-text extraction, metadata, links/feed discovery and offline HTML cleanup** with trafilatura 2.4.0. It avoids a browser stack, needs no GPU or model weights, and produces compact Markdown/txt/json suitable for search, knowledge bases and LLM ingestion.

All three expose the same shape: a Python LingoFuse service with a JSON v1 envelope, a Pascal client library, a zero-copy blob path for large payloads, and a Q-drive demo set. Languages beyond Pascal can be added later without changing the service protocol.

## Upstream project

- trafilatura 2.4.0, Apache-2.0, https://github.com/adbar/trafilatura.
- Built on lxml and htmldate/courlan/dateparser; no JavaScript execution.

## Series conventions

- Endpoint naming: `ipc:<project>`; here `ipc:trafilatura`.
- App name: `Trafilatura`.
- Client units: `Trafilatura.Types`, `Trafilatura.Json`, `Trafilatura.Protocol`, `Trafilatura.Client`, `Trafilatura.Blob`, `Trafilatura.Service.Manager`, `Trafilatura.Facade`.
- Demo numbering continues the z-series Q-drive ledger from 1510 upward.
- API names are stable, lower-case `trafilatura.<method>` strings in the JSON envelope.

## Relationship to other projects

- zScrapling-LF provided the service skeleton, protocol conventions and Pascal client structure adapted here.
- zCrawl-LF established the Q-drive demo ledger and LingoFuse service deployment pattern.
- zCaption-LF / zTTS are earlier LingoFuse service references for the author.
- Shared LingoFuse bindings are reused unmodified from the local LingoFuse project.

## Extending to more languages

A new client language only needs to implement the JSON envelope (section "Service API" in the README and `docs\API.md`), connect to `ipc:trafilatura`, and call the same API names. Large payloads can either parse the inline JSON or open the spool path returned in `data.blob`.