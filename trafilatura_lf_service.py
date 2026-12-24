# -*- coding: utf-8 -*-
"""Command line entry point for the zTrafilatura-LF service (App "Trafilatura", endpoint ipc:trafilatura).

    python trafilatura_lf_service.py                 # bind ipc:trafilatura and serve
    python trafilatura_lf_service.py --endpoint ipc:trafilatura_dev
    python trafilatura_lf_service.py --info
    python trafilatura_lf_service.py --health
    python trafilatura_lf_service.py --selftest --url https://www.gutenberg.org/about/
"""

from __future__ import annotations

import argparse
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "src")
if SRC not in sys.path:
    sys.path.insert(0, SRC)

DEPLOY = os.path.join(HERE, "deploy")
if os.name == "nt":
    try:
        os.add_dll_directory(DEPLOY)
    except Exception:  # noqa: BLE001
        pass
    os.environ["PATH"] = DEPLOY + os.pathsep + os.environ.get("PATH", "")


class _Tee:
    def __init__(self, path):
        os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
        self._fh = open(path, "a", encoding="utf-8", buffering=1)
        self._lock = __import__("threading").Lock()

    def log(self, msg):
        import time

        line = "%s %s" % (time.strftime("%Y-%m-%d %H:%M:%S"), msg)
        with self._lock:
            try:
                print(msg, flush=True)
            except Exception:  # noqa: BLE001
                pass
            try:
                self._fh.write(line + "\n")
                self._fh.flush()
            except Exception:  # noqa: BLE001
                pass


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(prog="trafilatura_lf_service", description="zTrafilatura-LF web content extraction service over LingoFuse (Trafilatura backend)")
    ap.add_argument("--config", default=None)
    ap.add_argument("--endpoint", default=None)
    ap.add_argument("--info", action="store_true")
    ap.add_argument("--health", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--url", default="https://www.gutenberg.org/about/")
    ap.add_argument("--verbose", action="store_true")
    args = ap.parse_args(argv)

    from trafilaturalf import config
    from trafilaturalf.engine import TrafilaturaEngine

    cfg = config.load_config(args.config)
    if args.info or args.health or args.selftest:
        eng = TrafilaturaEngine(cfg)
        try:
            if args.info:
                print(json.dumps(eng.info(), ensure_ascii=False, indent=2))
                return 0
            if args.health:
                print(json.dumps(eng.health(), ensure_ascii=False, indent=2))
                return 0
            res = eng.extract({
                "url": args.url,
                "output_format": "json",
                "include_tables": True,
                "include_comments": False,
            })
            item = (res.get("items") or [{}])[0]
            print(json.dumps({
                "ok": bool(item.get("ok")),
                "title": item.get("title"),
                "date": item.get("date"),
                "text_chars": item.get("text_chars"),
                "text_head": (item.get("text") or "")[:300],
                "elapsed_ms": res.get("elapsed_ms"),
            }, ensure_ascii=False, indent=2))
            return 0 if item.get("ok") else 1
        except Exception as exc:  # noqa: BLE001
            code = getattr(exc, "code", type(exc).__name__)
            print(json.dumps({"ok": False, "error": code, "message": str(exc)}, ensure_ascii=False))
            return 1

    from trafilaturalf.lfbridge import TrafilaturaService

    log_path = os.path.join(cfg.get("log_dir") or os.path.join(HERE, "logs"), "trafilatura_service.log")
    tee = _Tee(log_path)
    svc = TrafilaturaService(cfg, endpoint=args.endpoint, logger=tee.log, verbose=args.verbose)
    try:
        svc.start()
    except Exception as exc:  # noqa: BLE001
        tee.log("[trafilatura.service] failed to start: %s: %s" % (type(exc).__name__, exc))
        return 2
    try:
        while True:
            import time

            time.sleep(0.5)
    except KeyboardInterrupt:
        svc.stop()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())