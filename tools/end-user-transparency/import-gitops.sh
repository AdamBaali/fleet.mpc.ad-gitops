#!/bin/sh
# Builds reports.json from one or more Fleet GitOps folders, so the app can show
# each report's published description and prove its SQL matches the source.
# Runs on an admin machine. Needs yq and python3.
# Usage: import-gitops.sh <gitops-dir> [<gitops-dir> ...] > reports.json
set -eu
[ $# -ge 1 ] || { echo "Usage: $0 <gitops-dir> [...] > reports.json" >&2; exit 1; }
command -v yq >/dev/null || { echo "yq is required: brew install yq" >&2; exit 1; }

for dir in "$@"; do
  root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null || (cd "$dir" && pwd))
  remote=$(git -C "$dir" remote get-url origin 2>/dev/null || true)
  find "$dir" -name '*.yml' -not -path '*/.git/*' | while read -r f; do
    rel=$(python3 -I -c 'import os,sys; print(os.path.relpath(os.path.realpath(sys.argv[1]), os.path.realpath(sys.argv[2])))' "$f" "$root")
    yq -o=json -I=0 '.' "$f" 2>/dev/null | python3 -I -c '
import json, sys
doc = json.loads(sys.stdin.read() or "null")
items = doc if isinstance(doc, list) else (doc.get("reports") or doc.get("queries") or []) if isinstance(doc, dict) else []
# Policies and labels also have name and query. Skip them by path or by their own keys.
if "/policies/" in "/" + sys.argv[1] or "/labels/" in "/" + sys.argv[1]:
    items = []
for r in items:
    if isinstance(r, dict) and r.get("name") and r.get("query") \
            and not {"resolution", "critical", "label_membership_type"} & r.keys():
        r["_path"], r["_remote"] = sys.argv[1], sys.argv[2]
        print(json.dumps(r))' "$rel" "$remote"
  done
done | python3 -I -c '
import hashlib, json, re, sys

def norm(q):
    # Same normalization as the app: collapse whitespace, drop a trailing semicolon.
    return re.sub(r"\s+", " ", q).strip().rstrip(";").strip()

def url(remote, path):
    m = re.match(r"(?:git@github\.com:|https://github\.com/)(.+?)(?:\.git)?$", remote or "")
    return f"https://github.com/{m.group(1)}/blob/main/{path}" if m else path

out = {}
for line in sys.stdin:
    r = json.loads(line)
    out[r["name"]] = {
        "description": (r.get("description") or "").strip(),
        "interval": r.get("interval"),
        "logging": r.get("logging") or "snapshot",
        "automations_enabled": bool(r.get("automations_enabled")),
        "discard_data": bool(r.get("discard_data")),
        "platform": r.get("platform") or "",
        "query_sha256": hashlib.sha256(norm(r["query"]).encode()).hexdigest(),
        "source": url(r["_remote"], r["_path"]),
    }
json.dump({"version": 1, "reports": dict(sorted(out.items()))}, sys.stdout, indent=1, ensure_ascii=False)
print()
print(f"{len(out)} reports", file=sys.stderr)'
