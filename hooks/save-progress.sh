#!/bin/bash
# SessionEnd hook: auto-save session state as a structured checkpoint.
# Writes a JSON save state + human-readable markdown on every session exit.
#
# Setup: Add to ~/.claude/settings.json:
#   "hooks": {
#     "SessionEnd": [
#       {"type": "command", "command": "~/.claude/hooks/save-progress.sh", "timeout": 30}
#     ]
#   }
#
# Receives JSON on stdin: { "session_id": "...", "cwd": "...", "reason": "..." }

set -o pipefail

# --- Parse stdin ---
INPUT=$(cat)
eval $(echo "$INPUT" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    sid = d.get('session_id','unknown')
    cwd = d.get('cwd','unknown')
    reason = d.get('reason','unknown')
    for c in ['\"', '\`', '\$', '\\\\']:
        sid = sid.replace(c, '')
        cwd = cwd.replace(c, '')
        reason = reason.replace(c, '')
    print(f'SESSION_ID=\"{sid}\"')
    print(f'CWD=\"{cwd}\"')
    print(f'REASON=\"{reason}\"')
except Exception:
    print('SESSION_ID=\"unknown\"')
    print('CWD=\"unknown\"')
    print('REASON=\"unknown\"')
" 2>/dev/null)

# --- Configuration ---
SAVES_DIR="$HOME/.claude/saves"
CONFIG_FILE="$SAVES_DIR/config.json"
TODAY=$(date +%Y-%m-%d)
TIMESTAMP=$(date +%H:%M:%S)
NOW_ISO=$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u +%Y-%m-%dT%H:%M:%SZ)
SAVE_ID="save_$(python3 -c "import time; print(int(time.time()*1000))" 2>/dev/null || date +%s000)"
SAVE_FILENAME="$(date +%Y%m%d_%H%M%S).json"

# --- Detect project ---
DETECT_SCRIPT="$HOME/.claude/saves/scripts/detect-project.sh"
if [ -x "$DETECT_SCRIPT" ]; then
  PROJECT_SLUG=$("$DETECT_SCRIPT" "$CWD" 2>/dev/null)
else
  # Inline fallback: git repo name or directory name
  if git -C "$CWD" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    PROJECT_SLUG=$(basename "$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null)" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]/-/g' | sed 's/--*/-/g')
  else
    PROJECT_SLUG=$(basename "$CWD" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]/-/g' | sed 's/--*/-/g')
  fi
fi
PROJECT_SLUG="${PROJECT_SLUG:-unknown}"

# --- Create save directory ---
PROJECT_SAVE_DIR="$SAVES_DIR/$PROJECT_SLUG"
mkdir -p "$PROJECT_SAVE_DIR"

# --- Gather git state ---
GIT_JSON="null"
if git -C "$CWD" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  GIT_JSON=$(python3 -c "
import subprocess, json
cwd = '$CWD'
try:
    branch = subprocess.check_output(['git','branch','--show-current'], cwd=cwd, text=True, stderr=subprocess.DEVNULL).strip()
    commit = subprocess.check_output(['git','log','--oneline','-1'], cwd=cwd, text=True, stderr=subprocess.DEVNULL).strip()
    porcelain = subprocess.check_output(['git','status','--porcelain'], cwd=cwd, text=True, stderr=subprocess.DEVNULL).strip()
    dirty = [f for f in porcelain.split('\n') if f.strip()] if porcelain else []
    print(json.dumps({
        'branch': branch,
        'last_commit': commit,
        'dirty_files': len(dirty),
        'uncommitted_summary': dirty[:20]
    }))
except Exception:
    print('null')
" 2>/dev/null || echo "null")
fi

# --- Read session summary if available ---
SUMMARY_FILE="$HOME/.claude/session-summary.md"
SUMMARY_TEXT=""
if [ -f "$SUMMARY_FILE" ] && [ -s "$SUMMARY_FILE" ]; then
  SUMMARY_TEXT=$(head -c 1000 "$SUMMARY_FILE")
fi

# --- Find modified files (for auto-save context) ---
SCAN_DIRS=""
[ -d "$CWD" ] && SCAN_DIRS="$CWD"
MODIFIED_FILES=""
if [ -n "$SCAN_DIRS" ]; then
  MODIFIED_FILES=$(find $SCAN_DIRS \
    -maxdepth 4 -type f \
    -newermt "$TODAY 00:00" \
    -not -path "*/.DS_Store" \
    -not -path "*/node_modules/*" \
    -not -path "*/.pytest_cache/*" \
    -not -path "*/venv/*" \
    -not -path "*/.venv/*" \
    -not -path "*/__pycache__/*" \
    -not -path "*/.git/*" \
    -not -name "package-lock.json" \
    -not -name "*.pyc" \
    2>/dev/null | head -30 | sort)
fi

# --- Write JSON save state ---
python3 << PYEOF
import json, os

save = {
    "version": 1,
    "id": "$SAVE_ID",
    "timestamp": "$NOW_ISO",
    "duration_minutes": None,
    "project": {
        "slug": "$PROJECT_SLUG",
        "name": "$PROJECT_SLUG",
        "path": "$CWD"
    },
    "cwd": "$CWD",
    "save_type": "auto",
    "git": $GIT_JSON,
    "intent": "",
    "files_modified": [],
    "decisions": [],
    "next_steps": [],
    "lessons": [],
    "tags": [],
    "machine": "$(hostname -s 2>/dev/null || echo unknown)",
    "session_id": "${SESSION_ID}"
}

# Use session summary as intent if available
summary = """$SUMMARY_TEXT"""
if summary.strip():
    # Take first meaningful line as intent
    for line in summary.strip().split("\n"):
        line = line.strip()
        if line and not line.startswith("#") and len(line) > 5:
            save["intent"] = line[:500]
            break

# Add modified files
modified_raw = """$MODIFIED_FILES"""
if modified_raw.strip():
    home = os.environ.get("HOME", "")
    for f in modified_raw.strip().split("\n"):
        f = f.strip()
        if f:
            rel = f.replace(home + "/", "~/", 1) if home else f
            save["files_modified"].append({
                "path": rel,
                "action": "modified",
                "description": ""
            })

# Write save file
save_path = os.path.join("$PROJECT_SAVE_DIR", "$SAVE_FILENAME")
with open(save_path, "w") as fh:
    json.dump(save, fh, indent=2, default=str)

# Append to index
index_path = os.path.join("$SAVES_DIR", "index.jsonl")
index_entry = json.dumps({
    "id": save["id"],
    "ts": save["timestamp"],
    "project": save["project"]["slug"],
    "type": "auto",
    "intent": save["intent"][:200],
    "tags": []
})
with open(index_path, "a") as fh:
    fh.write(index_entry + "\n")
PYEOF

# --- Write human-readable markdown (backwards compatible) ---
PROGRESS_DIR="$HOME/Desktop/Claude Completed Tasks/$TODAY"
PROGRESS_FILE="$PROGRESS_DIR/progress-summary.md"

# Read config to check if markdown output is enabled (default: true)
MARKDOWN_ENABLED=$(python3 -c "
import json
try:
    with open('$CONFIG_FILE') as f:
        print(json.load(f).get('markdown_progress', {}).get('enabled', True))
except Exception:
    print('True')
" 2>/dev/null)

if [ "$MARKDOWN_ENABLED" != "False" ]; then
  mkdir -p "$PROGRESS_DIR"

  FILE_COUNT=$(echo "$MODIFIED_FILES" | grep -c '[^[:space:]]' 2>/dev/null || echo 0)

  if [ "$FILE_COUNT" -gt 0 ] || [ -n "$SUMMARY_TEXT" ]; then
    {
      [ -f "$PROGRESS_FILE" ] && printf "\n---\n\n"
      printf "## Auto-save -- %s\n\n" "$TIMESTAMP"
      printf "**Session:** \`%s\` | **Exit:** %s | **CWD:** \`%s\`\n" "$SESSION_ID" "$REASON" "$CWD"
      printf "**Save:** \`%s\`\n\n" "$SAVE_ID"

      if [ "$FILE_COUNT" -gt 0 ]; then
        printf "**Files modified:** %s\n" "$FILE_COUNT"
        printf "<details>\n<summary>File list</summary>\n\n\`\`\`\n"
        echo "$MODIFIED_FILES" | while read -r f; do
          [ -n "$f" ] && echo "$f" | sed "s|$HOME/|~/|"
        done
        printf "\`\`\`\n</details>\n"
      fi

      if [ -n "$SUMMARY_TEXT" ]; then
        printf "\n### Session Summary\n\n%s\n" "$SUMMARY_TEXT"
      fi
    } >> "$PROGRESS_FILE"
  fi
fi

# --- Clean up session summary ---
[ -f "$SUMMARY_FILE" ] && rm -f "$SUMMARY_FILE"

# --- Prune old saves ---
MAX_SAVES=$(python3 -c "
import json
try:
    with open('$CONFIG_FILE') as f:
        print(json.load(f).get('max_saves_per_project', 50))
except Exception:
    print(50)
" 2>/dev/null)

SAVE_COUNT=$(ls -1 "$PROJECT_SAVE_DIR"/*.json 2>/dev/null | wc -l | tr -d ' ')
if [ "$SAVE_COUNT" -gt "$MAX_SAVES" ]; then
  ls -1t "$PROJECT_SAVE_DIR"/*.json | tail -n +$((MAX_SAVES + 1)) | xargs rm -f 2>/dev/null
fi

# --- Sync to remote (if enabled) ---
SYNC_ENABLED=$(python3 -c "
import json
try:
    with open('$CONFIG_FILE') as f:
        print(json.load(f).get('sync', {}).get('enabled', False))
except Exception:
    print('False')
" 2>/dev/null)

if [ "$SYNC_ENABLED" = "True" ] && [ -d "$SAVES_DIR/.git" ]; then
  cd "$SAVES_DIR"
  git add -A 2>/dev/null
  git commit -m "auto-save: $PROJECT_SLUG $(date +%Y-%m-%d_%H:%M)" --no-gpg-sign 2>/dev/null || true
  git pull --rebase --quiet 2>/dev/null || true
  git push --quiet 2>/dev/null || true
  cd - >/dev/null 2>&1
fi

exit 0
