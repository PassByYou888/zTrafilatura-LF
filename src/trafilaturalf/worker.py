# -*- coding: utf-8 -*-
"""Trafilatura worker process for zTrafilatura-LF.

Runs one extraction job in an isolated process (a malformed page or a hung
download must never take the resident service down).

Usage::

    python -m trafilaturalf.worker <job.json> <result.json>
"""

from __future__ import annotations

import json
import logging
import os
import re
import sys
import time
from typing import Any, Dict, List, Tuple
from urllib.parse import urljoin, urlparse

import trafilatura
from trafilatura import extract as traf_extract
from trafilatura import extract_metadata
from lxml import html as lxml_html

for _name in ("trafilatura", "trafilatura.core", "trafilatura.metadata", "htmldate"):
    logging.getLogger(_name).setLevel(logging.ERROR)


def _s(v: Any) -> str:
    if v is None:
        return ""
    if isinstance(v, (list, tuple, set)):
        return ", ".join(str(x) for x in v if x is not None)
    return str(v)


def _meta_fields(doc: Any, url: str) -> Dict[str, Any]:
    if doc is None:
        return {
            "title": "", "author": "", "date": "", "sitename": "", "hostname": "",
            "description": "", "categories": "", "tags": "", "license": "",
            "id": "", "fingerprint": "",
        }
    return {
        "title": _s(getattr(doc, "title", "")),
        "author": _s(getattr(doc, "author", "")),
        "date": _s(getattr(doc, "date", "")),
        "sitename": _s(getattr(doc, "sitename", "")),
        "hostname": _s(getattr(doc, "hostname", "")) or (urlparse(url).hostname or ""),
        "description": _s(getattr(doc, "description", "")),
        "categories": _s(getattr(doc, "categories", "")),
        "tags": _s(getattr(doc, "tags", "")),
        "license": _s(getattr(doc, "license", "")),
        "id": _s(getattr(doc, "id", "")),
        "fingerprint": _s(getattr(doc, "fingerprint", "")),
    }


def _fetch(url: str) -> Tuple[str, str]:
    try:
        html = trafilatura.fetch_url(url)
        if not html:
            return "", "fetch_failed"
        return str(html), ""
    except Exception as exc:  # noqa: BLE001
        return "", "%s: %s" % (type(exc).__name__, exc)


def _extract_item(html: str, url: str, job: Dict[str, Any]) -> Dict[str, Any]:
    started = time.perf_counter()
    item: Dict[str, Any] = {
        "url": url,
        "ok": False,
        "error": "",
        "output_format": job.get("output_format") or "txt",
        "text": "",
        "output": "",
        "text_chars": 0,
        "html_bytes": len(html.encode("utf-8", errors="replace")) if html else 0,
        "elapsed_ms": 0.0,
    }
    item.update(_meta_fields(None, url))
    if not html:
        item["error"] = "empty_html"
        item["elapsed_ms"] = round((time.perf_counter() - started) * 1000.0, 1)
        return item

    try:
        doc = extract_metadata(html, default_url=url or None, extensive=bool(job.get("extensive", True)))
        item.update(_meta_fields(doc, url))
    except Exception:  # noqa: BLE001
        pass

    try:
        out = traf_extract(
            html,
            url=url or None,
            output_format=job.get("output_format") or "txt",
            include_comments=bool(job.get("include_comments", False)),
            include_tables=bool(job.get("include_tables", True)),
            include_images=bool(job.get("include_images", False)),
            include_links=bool(job.get("include_links", False)),
            include_formatting=bool(job.get("include_formatting", False)),
            favor_precision=bool(job.get("favor_precision", False)),
            favor_recall=bool(job.get("favor_recall", False)),
            with_metadata=bool(job.get("with_metadata", True)),
            deduplicate=bool(job.get("deduplicate", False)),
            target_language=job.get("target_language") or None,
        )
    except Exception as exc:  # noqa: BLE001
        item["error"] = "%s: %s" % (type(exc).__name__, exc)
        item["elapsed_ms"] = round((time.perf_counter() - started) * 1000.0, 1)
        return item

    if out is None:
        item["error"] = "extraction_empty"
        item["elapsed_ms"] = round((time.perf_counter() - started) * 1000.0, 1)
        return item

    out = str(out)
    text = out
    if item["output_format"] == "json":
        try:
            parsed = json.loads(out)
            if isinstance(parsed, dict):
                text = _s(parsed.get("text", ""))
                for key in ("title", "author", "date", "sitename", "hostname", "description", "license", "id", "fingerprint"):
                    if not item.get(key) and parsed.get(key):
                        item[key] = _s(parsed.get(key))
        except Exception:  # noqa: BLE001
            text = out
    item["output"] = out
    item["text"] = text
    item["text_chars"] = len(text)
    item["ok"] = True
    item["elapsed_ms"] = round((time.perf_counter() - started) * 1000.0, 1)
    return item


def _load_dom(html: str) -> Any:
    try:
        return lxml_html.fromstring(html)
    except Exception:  # noqa: BLE001
        return None


def _filter_url(candidate: str, base_url: str, base_host: str, rx: Any, same_domain: bool) -> str:
    h = (candidate or "").strip()
    if not h or h.startswith(("javascript:", "mailto:", "#", "data:")):
        return ""
    absolute = urljoin(base_url, h)
    if not absolute.startswith(("http://", "https://")):
        return ""
    if same_domain and base_host:
        if (urlparse(absolute).hostname or "").lower() != base_host:
            return ""
    if rx and not rx.search(absolute):
        return ""
    return absolute


def _collect_links(dom: Any, base_url: str, job: Dict[str, Any]) -> List[Dict[str, str]]:
    out: List[Dict[str, str]] = []
    if dom is None:
        return out
    pattern = job.get("pattern") or ""
    rx = re.compile(pattern) if pattern else None
    base_host = (urlparse(base_url).hostname or "").lower()
    same_domain = bool(job.get("same_domain", True))
    max_links = int(job.get("max_links", 200))
    seen = set()
    try:
        anchors = dom.xpath("//a[@href]")
    except Exception:  # noqa: BLE001
        anchors = []
    for a in anchors:
        try:
            href = a.get("href") or ""
            text = " ".join((a.text_content() or "").split())[:200]
        except Exception:  # noqa: BLE001
            continue
        absolute = _filter_url(href, base_url, base_host, rx, same_domain)
        if not absolute or absolute in seen:
            continue
        seen.add(absolute)
        out.append({"url": absolute, "text": text})
        if len(out) >= max_links:
            break
    return out


def _collect_feeds(dom: Any, base_url: str, job: Dict[str, Any]) -> List[str]:
    out: List[str] = []
    if dom is None:
        return out
    pattern = job.get("pattern") or ""
    rx = re.compile(pattern) if pattern else None
    base_host = (urlparse(base_url).hostname or "").lower()
    same_domain = bool(job.get("same_domain", True))
    max_links = int(job.get("max_links", 200))
    seen = set()
    candidates: List[str] = []
    try:
        for link in dom.xpath("//link[@href]"):
            rel = " ".join(link.xpath("./@rel")).lower()
            typ = (link.get("type") or "").lower()
            if "alternate" in rel and any(k in typ for k in ("rss", "atom", "feed", "xml")):
                candidates.append(link.get("href") or "")
        for a in dom.xpath("//a[@href]"):
            href = a.get("href") or ""
            if re.search(r"(rss|atom|feed)(\.xml)?/?$|\.xml/?$", href, re.I):
                candidates.append(href)
    except Exception:  # noqa: BLE001
        pass
    for c in candidates:
        absolute = _filter_url(c, base_url, base_host, rx, same_domain)
        if absolute and absolute not in seen:
            seen.add(absolute)
            out.append(absolute)
            if len(out) >= max_links:
                break
    return out


class ExtractSession:
    def __init__(self, job: Dict[str, Any]):
        self.job = job
        self.mode = job["mode"]
        self.collector: List[Dict[str, Any]] = []
        self.pages_crawled = 0
        self.errors: List[str] = []
        self.links: List[Dict[str, str]] = []
        self.feeds: List[str] = []
        self.text = ""
        self.close_reason = ""

    def _sources(self) -> List[Tuple[str, str]]:
        """Return (url, html) pairs; an inline html block is used as-is."""
        inline = self.job.get("html")
        if inline:
            url = (self.job.get("urls") or [""])[0]
            return [(url, inline)]
        out: List[Tuple[str, str]] = []
        for u in self.job.get("urls") or []:
            html, err = _fetch(u)
            if err:
                self.errors.append("%s: %s" % (u, err))
            out.append((u, html))
        return out

    def run(self) -> Dict[str, Any]:
        max_items = int(self.job.get("max_items", 500))
        sources = self._sources()
        for url, html in sources:
            if self.pages_crawled >= max_items:
                self.close_reason = "max_items"
                break
            self.pages_crawled += 1
            if self.mode == "html2txt":
                try:
                    self.text = trafilatura.html2txt(html) if html else ""
                except Exception as exc:  # noqa: BLE001
                    self.errors.append("%s: html2txt: %s" % (url, exc))
                    self.text = ""
                continue

            if self.mode in ("links", "feeds"):
                dom = _load_dom(html) if html else None
                if not html:
                    continue
                if self.mode == "links":
                    self.links.extend(_collect_links(dom, url, self.job))
                else:
                    self.feeds.extend(_collect_feeds(dom, url, self.job))
                    self.links.extend(_collect_links(dom, url, self.job)[:50])
                continue

            if not html:
                if self.mode == "metadata":
                    item = {"url": url, "ok": False, "error": "fetch_failed"}
                    item.update(_meta_fields(None, url))
                    self.collector.append(item)
                else:
                    self.collector.append({"url": url, "ok": False, "error": "fetch_failed", "text": "", "output": "", "text_chars": 0})
                continue

            if self.mode == "metadata":
                try:
                    doc = extract_metadata(html, default_url=url or None, extensive=bool(self.job.get("extensive", True)))
                    item = {"url": url, "ok": True, "error": "", "html_bytes": len(html.encode("utf-8", errors="replace"))}
                    item.update(_meta_fields(doc, url))
                    self.collector.append(item)
                except Exception as exc:  # noqa: BLE001
                    item = {"url": url, "ok": False, "error": "%s: %s" % (type(exc).__name__, exc)}
                    item.update(_meta_fields(None, url))
                    self.collector.append(item)
                continue

            # mode == extract
            item = _extract_item(html, url, self.job)
            self.collector.append(item)
            if not item.get("ok"):
                self.errors.append("%s: %s" % (url, item.get("error") or "extract_failed"))

        # deduplicate links / feeds
        if self.mode == "links":
            seen = set()
            uniq = []
            for l in self.links:
                if l["url"] not in seen:
                    seen.add(l["url"])
                    uniq.append(l)
            self.links = uniq[: int(self.job.get("max_links", 200))]
        elif self.mode == "feeds":
            seen = set()
            uniq_f = []
            for u in self.feeds:
                if u not in seen:
                    seen.add(u)
                    uniq_f.append(u)
            self.feeds = uniq_f
            seen = set()
            uniq_l = []
            for l in self.links:
                if l["url"] not in seen:
                    seen.add(l["url"])
                    uniq_l.append(l)
            self.links = uniq_l[:50]

        if not self.close_reason:
            self.close_reason = "finished" if not self.errors else "finished_with_errors"
        return self._build_result()

    def _build_result(self) -> Dict[str, Any]:
        if self.mode == "html2txt":
            data: Dict[str, Any] = {
                "text": self.text,
                "text_chars": len(self.text),
                "pages_crawled": self.pages_crawled,
            }
        elif self.mode == "metadata":
            data = {
                "items": self.collector,
                "items_count": len(self.collector),
                "ok_count": sum(1 for x in self.collector if x.get("ok")),
                "error_count": sum(1 for x in self.collector if not x.get("ok")),
                "pages_crawled": self.pages_crawled,
            }
        elif self.mode == "links":
            data = {"links": self.links, "links_count": len(self.links), "pages_crawled": self.pages_crawled}
        elif self.mode == "feeds":
            data = {
                "feeds": self.feeds,
                "feeds_count": len(self.feeds),
                "links": self.links,
                "links_count": len(self.links),
                "pages_crawled": self.pages_crawled,
            }
        else:
            data = {
                "items": self.collector,
                "items_count": len(self.collector),
                "ok_count": sum(1 for x in self.collector if x.get("ok")),
                "error_count": sum(1 for x in self.collector if not x.get("ok")),
                "pages_crawled": self.pages_crawled,
                "output_format": self.job.get("output_format") or "txt",
            }
        data["close_reason"] = self.close_reason
        data["errors"] = self.errors[:20]
        return data


def run_job(job: Dict[str, Any], result_path: str) -> int:
    started = time.time()
    try:
        data = ExtractSession(job).run()
    except Exception as exc:  # noqa: BLE001
        data = {
            "error": "%s: %s" % (type(exc).__name__, exc),
            "close_reason": "worker_exception",
            "items": [],
            "items_count": 0,
            "pages_crawled": 0,
        }
    data["elapsed_ms"] = round((time.time() - started) * 1000.0, 1)
    with open(result_path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False)
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.stderr.write("usage: python -m trafilaturalf.worker <job.json> <result.json>\n")
        raise SystemExit(2)
    with open(sys.argv[1], "r", encoding="utf-8-sig") as fh:
        _job = json.load(fh)
    os.environ.setdefault("PYTHONIOENCODING", "utf-8")
    raise SystemExit(run_job(_job, sys.argv[2]))