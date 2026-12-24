# -*- coding: utf-8 -*-
"""Trafilatura engine: runs extraction jobs in isolated worker processes."""

from __future__ import annotations

import hashlib
import json
import os
import shutil
import subprocess
import threading
import time
import uuid
from typing import Any, Dict

from . import __version__, config, proto, rules


class TrafilaturaEngine:
    def __init__(self, cfg: Dict[str, Any], logger=None) -> None:
        self.cfg = cfg
        self.root = cfg.get("root") or config._find_root()
        self.spool_dir = cfg.get("spool_dir") or os.path.join(self.root, "spool")
        os.makedirs(self.spool_dir, exist_ok=True)
        self.log = logger or (lambda msg: print(msg, flush=True))
        self.started_at = time.time()
        self._stats_lock = threading.Lock()
        self._job_seq = 0
        self._jobs_total = 0
        self._jobs_ok = 0
        self._jobs_failed = 0
        self._active = 0
        self._sem = threading.BoundedSemaphore(max(1, int(cfg.get("max_parallel", 3))))
        self._python = ""
        self._python_lock = threading.Lock()
        self._backend_ver = ""
        self._clean_old_spool()

    # ------------------------------------------------------------- helpers
    def _clean_old_spool(self) -> None:
        try:
            cutoff = time.time() - 24 * 3600
            for name in os.listdir(self.spool_dir):
                p = os.path.join(self.spool_dir, name)
                try:
                    if os.path.isfile(p) and os.path.getmtime(p) < cutoff:
                        os.remove(p)
                except Exception:  # noqa: BLE001
                    pass
        except Exception:  # noqa: BLE001
            pass

    def _worker_python(self) -> str:
        with self._python_lock:
            if not self._python:
                self._python = config.find_worker_python(self.cfg)
            return self._python

    def _backend_version(self) -> str:
        if self._backend_ver:
            return self._backend_ver
        py = self._worker_python()
        if not py:
            self._backend_ver = "unavailable"
            return self._backend_ver
        try:
            r = subprocess.run(
                [py, "-c", "import trafilatura;print(trafilatura.__version__)"],
                capture_output=True,
                text=True,
                timeout=30,
            )
            self._backend_ver = (r.stdout or "").strip() or "unknown"
        except Exception:  # noqa: BLE001
            self._backend_ver = "unknown"
        return self._backend_ver

    def _next_job_id(self) -> str:
        with self._stats_lock:
            self._job_seq += 1
            return "j%06d_%s" % (self._job_seq, uuid.uuid4().hex[:8])

    def _make_blob(self, data: bytes, suffix: str, mime: str) -> Dict[str, Any]:
        name = "blob_%s%s" % (uuid.uuid4().hex[:12], suffix)
        path = os.path.join(self.spool_dir, name)
        with open(path, "wb") as f:
            f.write(data)
        return {
            "path": path,
            "name": name,
            "size": len(data),
            "sha256": hashlib.sha256(data).hexdigest(),
            "mime": mime,
        }

    # ------------------------------------------------------------- public API
    def info(self) -> Dict[str, Any]:
        return {
            "service": "zTrafilatura-LF",
            "version": __version__,
            "app": self.cfg.get("app") or config.SERVICE_APP_NAME,
            "endpoint": self.cfg.get("endpoint") or config.DEFAULT_ENDPOINT,
            "backend": "trafilatura",
            "backend_version": self._backend_version(),
            "python": self._worker_python(),
            "apis": list(config.ALL_APIS),
            "modes": list(rules.MODES),
            "output_formats": list(rules.OUTPUT_FORMATS),
            "max_parallel": int(self.cfg.get("max_parallel", 3)),
            "spool_dir": self.spool_dir,
        }

    def health(self) -> Dict[str, Any]:
        with self._stats_lock:
            active = self._active
            total = self._jobs_total
            ok = self._jobs_ok
            failed = self._jobs_failed
        return {
            "status": "ready" if self._worker_python() else "degraded",
            "backend_ready": bool(self._worker_python()),
            "active_jobs": active,
            "jobs_total": total,
            "jobs_ok": ok,
            "jobs_failed": failed,
            "uptime_s": round(time.time() - self.started_at, 1),
        }

    def ping(self) -> Dict[str, Any]:
        return {"pong": True, "service": "zTrafilatura-LF", "version": __version__}

    def extract(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("extract", params)

    def metadata(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("metadata", params)

    def links(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("links", params)

    def feeds(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("feeds", params)

    def html2txt(self, params: Dict[str, Any]) -> Dict[str, Any]:
        return self._run("html2txt", params)

    # ------------------------------------------------------------- job runner
    def _run(self, mode: str, params: Dict[str, Any]) -> Dict[str, Any]:
        py = self._worker_python()
        if not py:
            raise proto.ProtocolError(
                proto.E_BACKEND_UNAVAILABLE,
                "Trafilatura worker interpreter not found; set TRAFILATURA_LF_PYTHON or install envs/trafilatura",
            )
        if not isinstance(params, dict):
            raise proto.ProtocolError(proto.E_BAD_REQUEST, "params must be an object")
        job = rules.build_job(mode, params, self.cfg)
        job_id = self._next_job_id()
        job_dir = os.path.join(self.spool_dir, job_id)
        os.makedirs(job_dir, exist_ok=True)
        job_path = os.path.join(job_dir, "job.json")
        result_path = os.path.join(job_dir, "result.json")
        with open(job_path, "w", encoding="utf-8") as f:
            json.dump(job, f, ensure_ascii=False)

        timeout_s = float(self.cfg.get("job_timeout_s", 120))
        acquired = self._sem.acquire(timeout=timeout_s)
        if not acquired:
            raise proto.ProtocolError(proto.E_BUSY, "too many concurrent extraction jobs")
        with self._stats_lock:
            self._active += 1
            self._jobs_total += 1
        started = time.perf_counter()
        try:
            env = dict(os.environ)
            src = os.path.join(self.root, "src")
            env["PYTHONPATH"] = src + os.pathsep + env.get("PYTHONPATH", "")
            env["PYTHONIOENCODING"] = "utf-8"
            env["PYTHONUTF8"] = "1"
            r = subprocess.run(
                [py, "-m", "trafilaturalf.worker", job_path, result_path],
                cwd=job_dir,
                env=env,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=timeout_s,
            )
            if r.returncode != 0 or not os.path.isfile(result_path):
                detail = ((r.stderr or "") + "\n" + (r.stdout or "")).strip()
                with self._stats_lock:
                    self._jobs_failed += 1
                raise proto.ProtocolError(proto.E_JOB_FAILED, "trafilatura worker failed (exit %s)" % r.returncode, detail)
            with open(result_path, "r", encoding="utf-8") as f:
                data = json.load(f)
            with self._stats_lock:
                self._jobs_ok += 1
            data["job_id"] = job_id
            data["mode"] = mode
            data["backend"] = "trafilatura"
            data["wall_ms"] = round((time.perf_counter() - started) * 1000.0, 1)
            return self._apply_blob(data, params, job)
        except subprocess.TimeoutExpired:
            with self._stats_lock:
                self._jobs_failed += 1
            raise proto.ProtocolError(proto.E_JOB_TIMEOUT, "trafilatura job timed out after %.0fs" % timeout_s)
        finally:
            with self._stats_lock:
                self._active -= 1
            self._sem.release()
            try:
                shutil.rmtree(job_dir, ignore_errors=True)
            except Exception:  # noqa: BLE001
                pass

    def _apply_blob(self, data: Dict[str, Any], params: Dict[str, Any], job: Dict[str, Any]) -> Dict[str, Any]:
        """Write large payloads to spool files and return a zero-copy blob ref."""
        if not bool(params.get("save_blob", False)):
            return data
        blob_format = job.get("blob_format") or "json"
        if blob_format == "text":
            if data.get("mode") == "html2txt":
                text = data.get("text") or ""
            else:
                items = data.get("items") or []
                text = ""
                if items and isinstance(items[0], dict):
                    text = items[0].get("output") or items[0].get("text") or ""
            suffix = ".md" if job.get("output_format") == "markdown" else ".txt"
            mime = "text/markdown; charset=utf-8" if suffix == ".md" else "text/plain; charset=utf-8"
            blob = self._make_blob(text.encode("utf-8"), suffix, mime)
            out: Dict[str, Any] = {
                "blob": blob,
                "items_count": data.get("items_count"),
                "ok_count": data.get("ok_count"),
                "error_count": data.get("error_count"),
                "pages_crawled": data.get("pages_crawled"),
                "text_chars": len(text),
                "output_format": data.get("output_format"),
            }
        else:
            payload = json.dumps(data, ensure_ascii=False, indent=2).encode("utf-8")
            blob = self._make_blob(payload, ".json", "application/json; charset=utf-8")
            out = {
                "blob": blob,
                "items_count": data.get("items_count"),
                "ok_count": data.get("ok_count"),
                "error_count": data.get("error_count"),
                "pages_crawled": data.get("pages_crawled"),
                "links_count": data.get("links_count"),
                "feeds_count": data.get("feeds_count"),
                "text_chars": data.get("text_chars"),
                "output_format": data.get("output_format"),
                "close_reason": data.get("close_reason"),
            }
        out["job_id"] = data.get("job_id")
        out["mode"] = data.get("mode")
        out["backend"] = data.get("backend")
        out["elapsed_ms"] = data.get("elapsed_ms")
        out["wall_ms"] = data.get("wall_ms")
        return out