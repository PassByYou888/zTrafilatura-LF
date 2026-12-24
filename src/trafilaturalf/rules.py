# -*- coding: utf-8 -*-
"""Job validation and option normalisation for zTrafilatura-LF."""

from __future__ import annotations

from typing import Any, Dict, List
from urllib.parse import urlparse

from . import proto

MAX_URLS = 50
MAX_PAGES_LIMIT = 500
OUTPUT_FORMATS = ("txt", "markdown", "json", "xml", "xmltei", "csv")
MODES = ("extract", "metadata", "links", "feeds", "html2txt")


def _check_url(u: Any) -> str:
    if not isinstance(u, str):
        raise proto.ProtocolError(proto.E_INVALID_URL, "url must be a string")
    u = u.strip()
    p = urlparse(u)
    if p.scheme not in ("http", "https") or not p.netloc:
        raise proto.ProtocolError(proto.E_INVALID_URL, "only http/https URLs are supported: %s" % u[:200])
    return u


def normalise_urls(params: Dict[str, Any], allow_empty: bool = False) -> List[str]:
    urls: List[str] = []
    raw = params.get("urls")
    if isinstance(raw, str):
        raw = [raw]
    if isinstance(raw, list):
        for u in raw:
            urls.append(_check_url(u))
    if params.get("url"):
        urls.append(_check_url(params.get("url")))
    # de-dup, keep order
    seen = set()
    out = []
    for u in urls:
        if u not in seen:
            seen.add(u)
            out.append(u)
    if not out and not allow_empty:
        raise proto.ProtocolError(proto.E_INVALID_URL, "at least one url is required (params.url or params.urls)")
    if len(out) > MAX_URLS:
        raise proto.ProtocolError(proto.E_TOO_MANY_URLS, "too many urls: %d (max %d)" % (len(out), MAX_URLS))
    return out


def _bool(params: Dict[str, Any], key: str, default: bool) -> bool:
    v = params.get(key, default)
    if isinstance(v, str):
        return v.strip().lower() in ("1", "true", "yes", "on")
    return bool(v)


def build_job(mode: str, params: Dict[str, Any], cfg: Dict[str, Any]) -> Dict[str, Any]:
    if mode not in MODES:
        raise proto.ProtocolError(proto.E_BAD_REQUEST, "unsupported mode: %s" % mode)
    if not isinstance(params, dict):
        raise proto.ProtocolError(proto.E_BAD_REQUEST, "params must be an object")

    html = params.get("html")
    if html is not None and not isinstance(html, str):
        raise proto.ProtocolError(proto.E_BAD_REQUEST, "html must be a string")
    html = html or ""
    if mode == "html2txt" and not html and not params.get("url") and not params.get("urls"):
        raise proto.ProtocolError(proto.E_BAD_REQUEST, "html or url is required")
    urls = normalise_urls(params, allow_empty=bool(html) or mode == "html2txt")
    if mode != "html2txt" and not urls and not html:
        raise proto.ProtocolError(proto.E_INVALID_URL, "at least one url or html is required")

    timeout = params.get("timeout_s", 20)
    try:
        timeout = max(1.0, min(120.0, float(timeout)))
    except Exception:  # noqa: BLE001
        timeout = 20.0
    max_items = params.get("max_items", 500)
    try:
        max_items = max(1, min(5000, int(max_items)))
    except Exception:  # noqa: BLE001
        max_items = 500

    output_format = str(params.get("output_format") or "txt").strip().lower()
    if output_format == "md":
        output_format = "markdown"
    if output_format not in OUTPUT_FORMATS:
        raise proto.ProtocolError(proto.E_INVALID_RULE, "unsupported output_format: %s (use one of %s)" % (output_format, ", ".join(OUTPUT_FORMATS)))

    blob_format = str(params.get("blob_format") or "json").strip().lower()
    if blob_format not in ("json", "text"):
        raise proto.ProtocolError(proto.E_INVALID_RULE, "blob_format must be json or text")

    pattern = params.get("pattern")
    if pattern is not None:
        try:
            import re

            re.compile(str(pattern))
        except re.error as exc:
            raise proto.ProtocolError(proto.E_INVALID_RULE, "invalid pattern regex: %s" % exc)

    job: Dict[str, Any] = {
        "mode": mode,
        "urls": urls,
        "html": html if html else None,
        "timeout_s": timeout,
        "max_items": max_items,
        "save_blob": _bool(params, "save_blob", False),
        "blob_format": blob_format,
        "user_agent": params.get("user_agent") or cfg.get("user_agent") or "zTrafilatura-LF/0.1",
        "headers": params.get("headers") if isinstance(params.get("headers"), dict) else {},
        # extract options
        "output_format": output_format,
        "include_comments": _bool(params, "include_comments", False),
        "include_tables": _bool(params, "include_tables", True),
        "include_images": _bool(params, "include_images", False),
        "include_links": _bool(params, "include_links", False),
        "include_formatting": _bool(params, "include_formatting", False),
        "favor_precision": _bool(params, "favor_precision", False),
        "favor_recall": _bool(params, "favor_recall", False),
        "with_metadata": _bool(params, "with_metadata", True),
        "deduplicate": _bool(params, "deduplicate", False),
        "target_language": (str(params.get("target_language")).strip() or None) if params.get("target_language") else None,
        # metadata options
        "extensive": _bool(params, "extensive", True),
        # links / feeds options
        "pattern": str(pattern) if pattern else None,
        "same_domain": _bool(params, "same_domain", True),
        "max_links": max(1, min(5000, int(params.get("max_links", 200) or 200))),
    }
    return job