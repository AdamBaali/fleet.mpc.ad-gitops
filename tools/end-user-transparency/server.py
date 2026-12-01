#!/usr/bin/env python3
"""End User Transparency: shows a Mac user every Fleet report that runs on
their Mac, how often it runs, the exact data it sent, and a plain-language
explanation written by Claude.

Standard library only, so it runs on the python3 that ships with macOS.
"""
import argparse
import hashlib
import json
import os
import pwd
import re
import shlex
import shutil
import subprocess
import sys
import threading
import time
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
APP_DIR = Path.home() / "Library" / "Application Support" / "EndUserTransparency"
DATA_DIR = APP_DIR / "data"
CACHE_FILE = APP_DIR / "summaries.json"
# Keep prompts small. Claude only needs a sample of rows to explain a report.
MAX_ROWS_IN_PROMPT = 25
MAX_PROMPT_DATA_CHARS = 7000

_cache_lock = threading.Lock()


# ---------- data loading ----------

def parse_name(name):
    """Fleet writes report names as pack/<scope>/<name> or pack_<scope>_<name>."""
    m = re.match(r"^pack[/_](Global|team-\d+)[/_](.*)$", name or "")
    if not m:
        return {"scope": "Other", "title": name}
    scope = m.group(1)
    scope = "All hosts" if scope == "Global" else "Team " + scope.split("-")[1]
    return {"scope": scope, "title": m.group(2)}


def human_interval(sec):
    try:
        sec = int(sec)
    except (TypeError, ValueError):
        return "unknown"
    if sec <= 0:
        return "not scheduled"
    for unit, size in (("day", 86400), ("hour", 3600), ("minute", 60)):
        if sec >= size and sec % size == 0:
            n = sec // size
            return f"every {n} {unit}" if n == 1 else f"every {n} {unit}s"
    return f"every {sec} seconds"


def row_key(row):
    return json.dumps(row, sort_keys=True)


def load_data():
    schedule = []
    sched_file = DATA_DIR / "schedule.json"
    if sched_file.exists():
        text = sched_file.read_text()
        # osqueryi --connect prints a banner on stdout before the JSON.
        text = text[text.find("["):] if "[" in text else "[]"
        try:
            schedule = json.loads(text)
        except json.JSONDecodeError:
            schedule = []

    runs = {}  # name -> list of log entries
    for fname in ("osqueryd.snapshots.log", "osqueryd.results.log"):
        path = DATA_DIR / fname
        if not path.exists():
            continue
        with path.open(errors="replace") as fh:
            for line in fh:
                try:
                    d = json.loads(line)
                except json.JSONDecodeError:
                    continue
                name = d.get("name")
                if not name:
                    continue
                if "snapshot" in d:
                    rows = d.get("snapshot") or []
                    kind = "snapshot"
                else:
                    # Differential logging: one line per added or removed row.
                    rows = [d.get("columns") or {}]
                    kind = d.get("action", "diff")
                runs.setdefault(name, []).append({
                    "time": int(d.get("unixTime") or 0),
                    "kind": kind,
                    "rows": rows,
                    "raw": line.strip(),
                })

    reports = {}
    for s in schedule:
        name = s.get("name")
        reports[name] = {"name": name, "scheduled": True, **s}
    for name in runs:
        reports.setdefault(name, {"name": name, "scheduled": False})

    out = []
    for name, r in reports.items():
        history = sorted(runs.get(name, []), key=lambda x: x["time"])
        latest = history[-1] if history else None
        prev = history[-2] if len(history) > 1 else None
        added, removed = [], []
        if latest and prev and latest["kind"] == "snapshot":
            a = {row_key(x): x for x in latest["rows"]}
            b = {row_key(x): x for x in prev["rows"]}
            added = [a[k] for k in a.keys() - b.keys()]
            removed = [b[k] for k in b.keys() - a.keys()]
        times = [h["time"] for h in history]
        gaps = sorted(y - x for x, y in zip(times, times[1:]))
        out.append({
            **parse_name(name),
            "name": name,
            "scheduled": r.get("scheduled", False),
            "query": r.get("query", ""),
            "interval": r.get("interval"),
            "interval_human": human_interval(r.get("interval")),
            "executions": r.get("executions"),
            "last_executed": r.get("last_executed"),
            "wall_time_ms": r.get("wall_time_ms"),
            "denylisted": r.get("denylisted"),
            "logged_runs": len(history),
            "median_gap": gaps[len(gaps) // 2] if gaps else None,
            "history": [{"t": h["time"], "n": len(h["rows"])} for h in history[-60:]],
            "latest_time": latest["time"] if latest else None,
            "latest_rows": latest["rows"] if latest else [],
            "latest_raw": latest["raw"] if latest else "",
            "added": added[:200],
            "removed": removed[:200],
        })
    out.sort(key=lambda x: (x["scope"], x["title"].lower()))
    collected = DATA_DIR / "collected_at"
    return {
        "collected_at": int(collected.read_text().strip()) if collected.exists() else None,
        "reports": out,
    }


# ---------- Claude summaries ----------

def find_claude():
    # Apps opened from Finder get a minimal PATH, so check the usual install spots.
    candidates = [shutil.which("claude"),
                  str(Path.home() / ".local/bin/claude"),
                  str(Path.home() / ".claude/local/claude"),
                  "/opt/homebrew/bin/claude", "/usr/local/bin/claude"]
    for c in candidates:
        if c and os.access(c, os.X_OK):
            return c
    return None


def run_claude(prompt):
    claude = find_claude()
    if not claude:
        raise RuntimeError("Claude Code CLI not found. Install it, then sign in once with `claude`.")
    # Run outside any repo so no project instructions leak into the answer.
    proc = subprocess.run(
        [claude, "-p", "--model", "sonnet", "--output-format", "text"],
        input=prompt, capture_output=True, text=True, timeout=180, cwd=str(APP_DIR),
    )
    if proc.returncode != 0:
        raise RuntimeError((proc.stderr or proc.stdout or "claude failed").strip()[:500])
    return proc.stdout.strip()


def load_cache():
    try:
        return json.loads(CACHE_FILE.read_text())
    except (FileNotFoundError, json.JSONDecodeError):
        return {}


def save_cache(cache):
    with _cache_lock:
        CACHE_FILE.write_text(json.dumps(cache, indent=1))


REPORT_PROMPT = """You explain IT monitoring to the employee who uses this Mac.
Fleet (device management software) runs the report below on their Mac and sends the result to their organization.
Be accurate and calm. Base every claim on the SQL and the sample data. If something is unclear, say so.
Do not invent purposes the SQL does not support. Use plain words, no jargon, no em dashes.

Answer in Markdown with exactly these headings, short bullets, under 220 words total:
### What it looks at
### How often
### What it found on this Mac
### Why your organization likely runs this
### What it cannot see
### Personal data level
(one of Low, Medium, High, then one sentence why)

Report name: {title}
Scope: {scope}
Schedule: {interval_human} (interval {interval} seconds). Runs so far since osquery started: {executions}.
Logged runs on disk: {logged_runs}. Rows in latest result: {nrows}.
Changes since previous run: {nadded} rows added, {nremoved} rows removed.

SQL:
```sql
{query}
```

Latest result sample (JSON, up to {maxrows} rows):
{sample}
"""

OVERVIEW_PROMPT = """You explain IT monitoring to the employee who uses this Mac.
Below is every Fleet report scheduled on this Mac, with how often it runs and which columns it returns.
Write a Markdown overview, under 300 words, no em dashes, with these headings:
### In one sentence
### What gets collected, grouped by theme
(group the reports into 3 to 6 themes such as security, apps, network, hardware; say how often each theme runs)
### What is not collected
(only claims you can support from the list, for example no report reads message or document contents if that is true)
### Worth a closer look
(the 1 to 3 reports with the most personal detail, and why)

Reports:
{lines}
"""


def summarize_report(r, force=False):
    sample = json.dumps(r["latest_rows"][:MAX_ROWS_IN_PROMPT], indent=0)[:MAX_PROMPT_DATA_CHARS]
    key = hashlib.sha256((r["name"] + r["query"] + sample).encode()).hexdigest()
    cache = load_cache()
    hit = cache.get(r["name"])
    if hit and hit.get("key") == key and not force:
        return hit
    prompt = REPORT_PROMPT.format(
        title=r["title"], scope=r["scope"], interval_human=r["interval_human"],
        interval=r["interval"], executions=r["executions"], logged_runs=r["logged_runs"],
        nrows=len(r["latest_rows"]), nadded=len(r["added"]), nremoved=len(r["removed"]),
        query=r["query"] or "(not in the live schedule; it no longer runs)",
        maxrows=MAX_ROWS_IN_PROMPT, sample=sample or "[] (no rows)")
    entry = {"key": key, "text": run_claude(prompt), "at": int(time.time())}
    cache[r["name"]] = entry
    save_cache(cache)
    return entry


def summarize_overview(data, force=False):
    lines = []
    for r in data["reports"]:
        if not r["scheduled"]:
            continue
        cols = sorted(r["latest_rows"][0].keys()) if r["latest_rows"] else []
        lines.append(f"- {r['title']} ({r['scope']}, {r['interval_human']}, "
                     f"{len(r['latest_rows'])} rows) columns: {', '.join(cols) or 'none yet'}")
    body = "\n".join(lines)
    key = hashlib.sha256(body.encode()).hexdigest()
    cache = load_cache()
    hit = cache.get("__overview__")
    if hit and hit.get("key") == key and not force:
        return hit
    entry = {"key": key, "text": run_claude(OVERVIEW_PROMPT.format(lines=body)), "at": int(time.time())}
    cache["__overview__"] = entry
    save_cache(cache)
    return entry


# ---------- HTTP ----------

class Handler(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def send_json(self, obj, code=200):
        body = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path in ("/", "/index.html"):
            body = (HERE / "index.html").read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.end_headers()
            self.wfile.write(body)
        elif self.path == "/api/data":
            data = load_data()
            cache = load_cache()
            for r in data["reports"]:
                r["summary"] = cache.get(r["name"], {}).get("text")
            data["overview"] = cache.get("__overview__", {}).get("text")
            self.send_json(data)
        else:
            self.send_json({"error": "not found"}, 404)

    def do_POST(self):
        # Only the app's own page may trigger Claude calls.
        if self.headers.get("X-EUT") != "1":
            return self.send_json({"error": "forbidden"}, 403)
        length = int(self.headers.get("Content-Length") or 0)
        req = json.loads(self.rfile.read(length) or b"{}")
        force = bool(req.get("force"))
        try:
            data = load_data()
            if self.path == "/api/summarize":
                r = next((x for x in data["reports"] if x["name"] == req.get("name")), None)
                if not r:
                    return self.send_json({"error": "unknown report"}, 404)
                self.send_json(summarize_report(r, force))
            elif self.path == "/api/overview":
                self.send_json(summarize_overview(data, force))
            else:
                self.send_json({"error": "not found"}, 404)
        except Exception as e:  # surface the reason in the UI instead of a blank card
            self.send_json({"error": str(e)}, 500)


def start_collector(elevate):
    user = pwd.getpwuid(os.getuid()).pw_name
    args = [str(HERE / "collector.sh"), str(DATA_DIR), user, str(os.getpid())]
    cmd = "/bin/sh " + " ".join(shlex.quote(a) for a in args) + " >/dev/null 2>&1 &"
    if elevate == "sudo":
        subprocess.run(["sudo", "-n", "/bin/sh", "-c", cmd], check=False)
    else:
        # One admin prompt per launch. The collector exits when this process does.
        esc = cmd.replace("\\", "\\\\").replace('"', '\\"')
        subprocess.run(["osascript", "-e",
                        f'do shell script "{esc}" with administrator privileges '
                        f'with prompt "End User Transparency needs to read the Fleet logs on this Mac."'],
                       check=False)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=47821)
    ap.add_argument("--elevate", choices=["prompt", "sudo", "none"], default="prompt")
    ap.add_argument("--open", action="store_true", help="open the page in the default browser")
    args = ap.parse_args()

    DATA_DIR.mkdir(parents=True, exist_ok=True)
    if args.elevate != "none":
        start_collector(args.elevate)
    srv = ThreadingHTTPServer(("127.0.0.1", args.port), Handler)
    url = f"http://127.0.0.1:{args.port}/"
    print("READY", url, flush=True)
    if args.open:
        webbrowser.open(url)
    srv.serve_forever()


if __name__ == "__main__":
    sys.exit(main())
