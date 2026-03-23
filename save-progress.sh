#!/bin/bash
# SessionEnd hook: auto-save modified files to daily progress folder
# Runs on every session exit as a safety net
#
# Setup: Add this as a SessionEnd hook in ~/.claude/settings.json:
#   "hooks": {
#     "SessionEnd": [{ "type": "command", "command": "~/.claude/hooks/save-progress.sh" }]
#   }
#
# The hook receives JSON on stdin with: session_id, cwd, reason

# Read stdin once, parse all fields with python
INPUT=$(cat)
eval $(echo "$INPUT" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
    sid = d.get('session_id','unknown')
    cwd = d.get('cwd','unknown')
    reason = d.get('reason','unknown')
    # Sanitize for shell safety
    for c in ['\"', '\`', '\$', '\\\\']:
        sid = sid.replace(c, '')
        cwd = cwd.replace(c, '')
        reason = reason.replace(c, '')
    print(f'SESSION_ID=\"{sid}\"')
    print(f'CWD=\"{cwd}\"')
    print(f'REASON=\"{reason}\"')
except:
    print('SESSION_ID=\"unknown\"')
    print('CWD=\"unknown\"')
    print('REASON=\"unknown\"')
" 2>/dev/null)

TODAY=$(date +%Y-%m-%d)
TIMESTAMP=$(date +%H:%M:%S)
PROGRESS_DIR="$HOME/Desktop/Claude Completed Tasks/$TODAY"
PROGRESS_FILE="$PROGRESS_DIR/progress-summary.md"

mkdir -p "$PROGRESS_DIR"

# ─── Configurable: directories to scan for modified files ───
# Add or remove directories to match your project layout
SCAN_DIRS="$HOME/Desktop $HOME/Documents $HOME/projects"

# Find files modified today, excluding noise
MODIFIED_FILES=$(find $SCAN_DIRS \
  -maxdepth 4 -type f \
  -newermt "$TODAY 00:00" ! -newermt "$TODAY 23:59:59" \
  -not -path "*/.DS_Store" \
  -not -path "*/node_modules/*" \
  -not -path "*/.pytest_cache/*" \
  -not -path "*/venv/*" \
  -not -path "*/.venv/*" \
  -not -path "*/__pycache__/*" \
  -not -path "*/.git/*" \
  -not -name "package-lock.json" \
  2>/dev/null | sort)

# Count files
FILE_COUNT=$(echo "$MODIFIED_FILES" | grep -c '[^[:space:]]' 2>/dev/null || echo 0)

# Only append if we found modified files
if [ "$FILE_COUNT" -gt 0 ]; then
  echo "$MODIFIED_FILES" | python3 -c "
import sys, os
from collections import Counter

home = os.environ['HOME']
modified = [line.strip() for line in sys.stdin if line.strip()]
file_count = len(modified)

# Group by top-level project folder
projects = Counter()
for f in modified:
    rel = f.replace(home + '/', '', 1)
    project = rel.split('/')[0] if '/' in rel else rel
    projects[project] += 1

# Build output
lines = []

session_id = '${SESSION_ID}'
reason = '${REASON}'
cwd = '${CWD}'
timestamp = '${TIMESTAMP}'

lines.append(f'## Auto-logged Session — {timestamp}')
lines.append('')
lines.append(f'**Session:** \`{session_id}\` | **Exit:** {reason} | **CWD:** \`{cwd}\`')
lines.append(f'**Files modified today:** {file_count}')
lines.append('')
lines.append('### Projects touched')
for project, count in projects.most_common():
    lines.append(f'- **{project}** ({count} files)')
lines.append('')
lines.append(f'<details>')
lines.append(f'<summary>Full file list ({file_count} files)</summary>')
lines.append('')
lines.append('\`\`\`')
for f in modified:
    lines.append(f.replace(home + '/', '', 1))
lines.append('\`\`\`')
lines.append('')
lines.append('</details>')

print('\n'.join(lines))
" > /tmp/claude_progress_entry.md

  # Append to progress file
  if [ -f "$PROGRESS_FILE" ]; then
    printf "\n---\n\n" >> "$PROGRESS_FILE"
  fi
  cat /tmp/claude_progress_entry.md >> "$PROGRESS_FILE"
  rm -f /tmp/claude_progress_entry.md
fi

# Include session summary (discussion, decisions, outcomes) if it exists
SUMMARY_FILE="$HOME/.claude/session-summary.md"
if [ -f "$SUMMARY_FILE" ] && [ -s "$SUMMARY_FILE" ]; then
  if [ ! -f "$PROGRESS_FILE" ]; then
    mkdir -p "$PROGRESS_DIR"
    printf "# Claude Session Progress — $TODAY\n\n" > "$PROGRESS_FILE"
  fi

  if [ "$FILE_COUNT" -eq 0 ]; then
    printf "## Auto-logged Session — $TIMESTAMP\n\n" >> "$PROGRESS_FILE"
    printf "**Session:** \`$SESSION_ID\` | **Exit:** $REASON | **CWD:** \`$CWD\`\n\n" >> "$PROGRESS_FILE"
  fi

  printf "\n### Discussion & Decisions\n\n" >> "$PROGRESS_FILE"
  cat "$SUMMARY_FILE" >> "$PROGRESS_FILE"
  printf "\n" >> "$PROGRESS_FILE"

  # Clear the summary for the next session
  rm -f "$SUMMARY_FILE"
fi

exit 0
