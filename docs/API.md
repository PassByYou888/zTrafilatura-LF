# zTrafilatura-LF Service API

App: `Trafilatura`. Endpoint: `ipc:trafilatura`. Protocol version: `1`.

Every call carries UTF-8 JSON text through LingoFuse string-bytes handles.

Request envelope:

```json
{"v": 1, "seq": 7, "data": {"url": "https://www.gutenberg.org/about/", "output_format": "markdown"}}
```

Success response:

```json
{"ok": true, "v": 1, "api": "trafilatura.extract", "data": {}, "meta": {"elapsed_ms": 420.5, "ts": 1766600000}}
```

Failure response:

```json
{"ok": false, "v": 1, "api": "trafilatura.extract", "error": {"code": "INVALID_URL", "message": "..."}, "meta": {}}
```

## Common parameters

- `url`: single HTTP/HTTPS URL.
- `urls`: array of URLs, maximum 50 after de-duplication.
- `html`: raw HTML string; extract, metadata, links, feeds and html2txt accept it without a URL.
- `output_format`: `txt` (default), `markdown` (alias `md`), `json`, `xml`, `xmltei`, `csv`.
- `save_blob`: when true, large payloads go to spool files instead of the inline response.
- `blob_format`: `json` (default) or `text`; `text` writes each result as a separate `.md` or `.txt` file for zero-copy reading.
- `max_items`: maximum items per job, default 500, range 1 to 5000.
- `timeout_s`: per-job timeout, default 20, clamped to 1 to 120.
- `headers`, `user_agent`: optional HTTP fetch overrides.

## `trafilatura.info`

Returns `service`, `version`, `app`, `endpoint`, `backend`, `backend_version`, `python`, `spool_dir`, `max_parallel`, `clients`.

## `trafilatura.health`

Returns `status`, `backend_ready`, `active_jobs`, `jobs_total`, `jobs_ok`, `jobs_failed`, `uptime_s`.

## `trafilatura.ping`

Returns `{pong: true, ts: ...}`.

## `trafilatura.extract`

Extract main text from one URL, a URL list or raw HTML.

Options: `include_comments` (default false), `include_tables` (true), `include_images` (false), `include_links` (false), `include_formatting` (false), `favor_precision` (false), `favor_recall` (false), `with_metadata` (true), `deduplicate` (false), `target_language`.

Response `data` fields: `items` (or `blob` when save_blob is true), `items_count`, `ok_count`, `error_count`, `pages_crawled`, `job_id`, `close_reason`, `elapsed_ms`.

Each item contains `url`, `ok`, `error`, `output_format`, `text` (or `metadata` when json), and optional metadata fields.

## `trafilatura.metadata`

Read structured page metadata.

Options: `extensive` (default true), `with_metadata` (default true), `max_items`, `timeout_s`, `save_blob`, `blob_format`.

Each item contains `url`, `ok`, `error`, `html_bytes`, `title`, `author`, `date`, `sitename`, `hostname`, `description`, `categories`, `tags`, `license`, `id`, `fingerprint`.

## `trafilatura.links`

Collect page anchors.

Options: `pattern` (regular expression applied to absolute URLs), `same_domain` (default true), `max_links` (default 200, maximum 5000), `save_blob`.

Response `data.links` is an array of `{url, text}` objects.

## `trafilatura.feeds`

Parse feed declarations from the supplied HTML (or fetched page).

Response `data.feeds` is an array of feed URLs, `data.links` is an array of page links, plus `feeds_count`, `links_count`, `pages_crawled`, `job_id`, `elapsed_ms`.

## `trafilatura.html2txt`

Convert HTML to plain text without network access. Requires `html` (or a URL to fetch).

Response `data.text`, `data.text_chars`, `job_id`, `elapsed_ms`, optional `blob`.

## `trafilatura.bye` and `trafilatura.shutdown`

`bye` records a client goodbye; `shutdown` asks the service to exit gracefully.

## Error codes

`BAD_REQUEST`, `INVALID_URL`, `INVALID_RULE`, `BACKEND_UNAVAILABLE`, `JOB_TIMEOUT`, `JOB_FAILED`, `TOO_MANY_URLS`, `HTTP_ERROR`, `BUSY`, `INTERNAL`.

Known error examples: a non-HTTP URL returns `INVALID_URL`; an unsupported `output_format` or `blob_format` returns `INVALID_RULE`; no URL and no HTML returns `INVALID_URL` or `BAD_REQUEST` depending on the API.