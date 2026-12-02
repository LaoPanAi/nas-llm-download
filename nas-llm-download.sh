#!/bin/sh
# Download a Hugging Face model on the NAS itself (NAS WAN + hf-mirror + wget -c).
# Do not run this on a Mac that is writing to an SMB mount if you want NAS bandwidth.
set -eu

HF_ENDPOINT="${HF_ENDPOINT:-https://hf-mirror.com}"
REVISION="${REVISION:-main}"

usage() {
  cat <<'EOF'
Usage:
  nas-llm-download.sh <owner/repo> [dest-dir]

Environment:
  HF_ENDPOINT   default https://hf-mirror.com
  REVISION      default main
  HF_TOKEN      optional, only for gated repos (do not commit this)

Example (on the NAS, after SSH):
  mkdir -p /volume1/DAVID/omlx-models
  cd /volume1/DAVID/omlx-models
  sh nas-llm-download.sh Jundot/Muse-Glimmer-30B-oQ4e
EOF
  exit 1
}

[ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ] && usage
REPO="${1:-}"
[ -n "$REPO" ] || usage
case "$REPO" in
  */*) ;;
  *) echo "repo must look like owner/name" >&2; exit 1 ;;
esac

DEST="${2:-$PWD/${REPO#*/}}"
API="$HF_ENDPOINT/api/models/$REPO"
BASE="$HF_ENDPOINT/$REPO/resolve/$REVISION"
LIST="$DEST/.download-files.txt"

command -v wget >/dev/null 2>&1 || { echo "wget not found" >&2; exit 1; }

mkdir -p "$DEST"
echo "endpoint: $HF_ENDPOINT"
echo "repo:     $REPO"
echo "dest:     $DEST"
echo "listing files..."

WGET_HDR=""
if [ -n "${HF_TOKEN:-}" ]; then
  WGET_HDR="--header=Authorization: Bearer $HF_TOKEN"
fi

# shellcheck disable=SC2086
wget -q $WGET_HDR -O "$DEST/.model.json" "$API" || {
  echo "failed to fetch $API" >&2
  exit 1
}

if command -v python3 >/dev/null 2>&1; then
  python3 - "$DEST/.model.json" "$LIST" <<'PY'
import json, sys
src, dest = sys.argv[1], sys.argv[2]
data = json.load(open(src, encoding="utf-8"))
names = []
for item in data.get("siblings") or []:
    name = item.get("rfilename") or item.get("path")
    if not name or name.startswith("/") or ".." in name.split("/"):
        continue
    names.append(name)
if not names:
    raise SystemExit("empty file list (wrong repo, gated, or API changed)")
open(dest, "w", encoding="utf-8").write("\n".join(names) + "\n")
print("files:", len(names))
PY
else
  grep -o '"rfilename": "[^"]*"' "$DEST/.model.json" | sed 's/"rfilename": "//;s/"$//' > "$LIST"
  [ -s "$LIST" ] || { echo "empty file list and no python3 to parse JSON" >&2; exit 1; }
  echo "files: $(wc -l < "$LIST")"
fi

ok=0
fail=0
while IFS= read -r f || [ -n "$f" ]; do
  [ -n "$f" ] || continue
  subdir=$(dirname "$f")
  mkdir -p "$DEST/$subdir"
  echo "---- $f"
  # shellcheck disable=SC2086
  if wget -c $WGET_HDR -O "$DEST/$f" "$BASE/$f"; then
    ok=$((ok + 1))
  else
    echo "FAILED $f" >&2
    fail=$((fail + 1))
  fi
done < "$LIST"

echo "done ok=$ok fail=$fail dest=$DEST"
[ "$fail" -eq 0 ]
