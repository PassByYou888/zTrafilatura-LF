# -*- coding: utf-8 -*-
"""End-to-end smoke test: talk to a running zTrafilatura-LF service over LingoFuse.

Usage:  python tests/lf_client_smoke.py [endpoint] [--shutdown-server]
"""

from __future__ import annotations

import json
import os
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(HERE, "src"))
if os.name == "nt":
    try:
        os.add_dll_directory(os.path.join(HERE, "deploy"))
    except Exception:  # noqa: BLE001
        pass
    os.environ["PATH"] = os.path.join(HERE, "deploy") + os.pathsep + os.environ.get("PATH", "")

from trafilaturalf import config  # noqa: E402

config.ensure_lingofuse_importable()
from lingofuse import C4  # noqa: E402

URL_OK = "https://www.gutenberg.org/about/"
URL_QUOTES = "https://quotes.toscrape.com/"


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    endpoint = args[0] if args else "ipc:trafilatura"
    shutdown = "--shutdown-server" in sys.argv
    client = C4("Trafilatura", endpoint, timeout=180000)
    checks = []

    def check(name, cond, detail=""):
        checks.append((name, bool(cond)))
        print("[%s] %s %s" % ("PASS" if cond else "FAIL", name, detail))

    info = client.json_call("trafilatura.info", {})
    idata = info.get("data", {})
    check("info", info.get("ok") and idata.get("backend") == "trafilatura", "version=%s backend=%s" % (idata.get("version"), idata.get("backend_version")))

    health = client.json_call("trafilatura.health", {})
    check("health", health.get("ok") and health.get("data", {}).get("backend_ready") is True, "status=%s" % health.get("data", {}).get("status"))

    ping = client.json_call("trafilatura.ping", {"note": "smoke"})
    check("ping", ping.get("ok") and ping.get("data", {}).get("pong") is True)

    ext = client.json_call("trafilatura.extract", {"url": URL_OK, "output_format": "txt", "include_comments": False, "include_tables": True})
    ed = ext.get("data", {})
    item = (ed.get("items") or [{}])[0]
    check("extract", ext.get("ok") and item.get("ok") and "Project Gutenberg" in (item.get("title") or "") and item.get("text_chars", 0) > 300, "title=%r chars=%s" % (item.get("title"), item.get("text_chars")))

    blob_json = client.json_call("trafilatura.extract", {"url": URL_OK, "output_format": "json", "save_blob": True})
    bjd = blob_json.get("data", {})
    bj = bjd.get("blob", {})
    check("extract_save_blob_json", blob_json.get("ok") and bool(bj.get("path")) and os.path.isfile(bj.get("path", "")) and os.path.getsize(bj.get("path")) == bj.get("size") and "items" not in bjd, "size=%s path=%s" % (bj.get("size"), bj.get("name")))

    blob_md = client.json_call("trafilatura.extract", {"url": URL_OK, "output_format": "markdown", "save_blob": True, "blob_format": "text"})
    bmd = blob_md.get("data", {})
    bm = bmd.get("blob", {})
    md_text = ""
    if bm.get("path") and os.path.isfile(bm.get("path")):
        with open(bm.get("path"), "r", encoding="utf-8", errors="replace") as f:
            md_text = f.read(5000)
    check("extract_save_blob_markdown", blob_md.get("ok") and bm.get("name", "").endswith(".md") and "Project Gutenberg" in md_text and "items" not in bmd, "size=%s chars=%s" % (bm.get("size"), bmd.get("text_chars")))

    batch = client.json_call("trafilatura.extract", {"urls": [URL_OK, URL_QUOTES], "output_format": "txt", "max_items": 5})
    bd = batch.get("data", {})
    check("batch_extract", batch.get("ok") and bd.get("items_count") == 2 and bd.get("ok_count") == 2, "items=%s ok=%s pages=%s" % (bd.get("items_count"), bd.get("ok_count"), bd.get("pages_crawled")))

    meta = client.json_call("trafilatura.metadata", {"url": URL_OK})
    md = meta.get("data", {})
    mitem = (md.get("items") or [{}])[0]
    check("metadata", meta.get("ok") and mitem.get("ok") and "Project Gutenberg" in (mitem.get("title") or "") and bool(mitem.get("date")), "title=%r date=%s sitename=%s" % (mitem.get("title"), mitem.get("date"), mitem.get("sitename")))

    links = client.json_call("trafilatura.links", {"url": URL_QUOTES, "same_domain": True, "max_links": 100})
    ld = links.get("data", {})
    check("links", links.get("ok") and ld.get("links_count", 0) >= 5, "links=%s first=%s" % (ld.get("links_count"), (ld.get("links") or [{}])[0].get("url")))

    feed_html = '<html><head><link rel="alternate" type="application/rss+xml" title="Feed" href="/feed.xml"></head><body><a href="https://example.com/rss.xml">RSS</a></body></html>'
    feeds = client.json_call("trafilatura.feeds", {"html": feed_html, "url": "https://example.com/"})
    fd = feeds.get("data", {})
    check("feeds", feeds.get("ok") and fd.get("feeds_count", 0) >= 2, "feeds=%s" % fd.get("feeds"))

    h2t = client.json_call("trafilatura.html2txt", {"html": "<html><body><h1>Title</h1><p>Hello <b>world</b>.</p></body></html>"})
    hd = h2t.get("data", {})
    check("html2txt", h2t.get("ok") and "Hello" in (hd.get("text") or "") and "world" in (hd.get("text") or ""), "chars=%s" % hd.get("text_chars"))

    bad = client.json_call("trafilatura.extract", {"url": "not-a-url"})
    check("error_invalid_url", bad.get("ok") is False and bad.get("error", {}).get("code") == "INVALID_URL", "code=%s" % bad.get("error", {}).get("code"))

    badfmt = client.json_call("trafilatura.extract", {"url": URL_OK, "output_format": "docx"})
    check("error_invalid_option", badfmt.get("ok") is False and badfmt.get("error", {}).get("code") == "INVALID_RULE", "code=%s" % badfmt.get("error", {}).get("code"))

    passed = sum(1 for _, c in checks if c)
    print("SMOKE %s passed=%d/%d" % ("PASS" if passed == len(checks) else "FAIL", passed, len(checks)))
    if shutdown:
        try:
            client.json_call("trafilatura.shutdown", {"reason": "smoke"})
            print("shutdown requested")
        except Exception as exc:  # noqa: BLE001
            print("shutdown call error (expected on teardown):", exc)
    else:
        try:
            client.json_call("trafilatura.bye", {"reason": "smoke"})
        except Exception as exc:  # noqa: BLE001
            print("bye call error:", exc)
    try:
        C4.full_cleanup()
    except Exception as exc:  # noqa: BLE001
        print("full_cleanup error:", exc)
    return 0 if passed == len(checks) else 1


if __name__ == "__main__":
    try:
        code = main()
    except Exception as exc:  # noqa: BLE001
        print("SMOKE FAIL:", type(exc).__name__, exc)
        code = 1
    sys.stdout.flush()
    sys.stderr.flush()
    os._exit(code)