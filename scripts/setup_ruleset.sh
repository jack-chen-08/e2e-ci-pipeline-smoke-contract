#!/usr/bin/env bash
# Recreate the "main" required-check ruleset from the raw GitHub API export, so that
# anyone who clones / forks this repository can reproduce the blocked-merge state
# shown in evidence/ac2_* (PR #3: e2e-gate red -> merge box shows Required + disabled).
#
# Source of truth: evidence/api_ruleset_28216003.json (GET /repos/{owner}/{repo}/rulesets/28216003,
#                   captured 2026-11-27T06:28Z).  The export carries read-only fields
#                   (id / node_id / created_at / updated_at / _links / source) which the
#                   create endpoint rejects, so they are stripped before POST.
#
# Usage:  GITHUB_TOKEN=<token with repo administration> ./scripts/setup_ruleset.sh [owner/repo]
set -euo pipefail

REPO="${1:-jack-chen-08/e2e-ci-pipeline-smoke-contract}"
: "${GITHUB_TOKEN:?set GITHUB_TOKEN to a token with repository administration permission}"
DIR="$(cd "$(dirname "$0")/.." && pwd)"
EXPORT="$DIR/evidence/api_ruleset_28216003.json"

python3 - "$REPO" "$EXPORT" <<'PY'
import json, os, sys, urllib.request, urllib.error

repo, path = sys.argv[1], sys.argv[2]
src = json.load(open(path, encoding="utf-8"))
payload = {
    "name": src["name"],
    "target": src["target"],
    "enforcement": src["enforcement"],
    "conditions": src["conditions"],
    "rules": src["rules"],
    "bypass_actors": src.get("bypass_actors", []),
}
req = urllib.request.Request(
    f"https://api.github.com/repos/{repo}/rulesets",
    data=json.dumps(payload).encode(),
    method="POST",
    headers={
        "Authorization": "Bearer " + os.environ["GITHUB_TOKEN"],
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": "setup-ruleset/1.0",
    },
)
try:
    with urllib.request.urlopen(req, timeout=30) as r:
        out = json.loads(r.read())
        print(f"created ruleset id={out.get('id')} name={out.get('name')} "
              f"enforcement={out.get('enforcement')}")
except urllib.error.HTTPError as e:
    print("HTTP", e.code, e.read().decode()[:600], file=sys.stderr)
    raise SystemExit(1)
PY
