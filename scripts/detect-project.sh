#!/bin/bash
# Detect project slug from a directory path.
# Usage: detect-project.sh /path/to/cwd
# Outputs: project-slug (kebab-case)
#
# Detection priority:
#   1. .claude-save-config.json in CWD or parent directories
#   2. ~/.claude/saves/config.json project mappings
#   3. Git repository name
#   4. Directory name (fallback)

CWD="${1:-.}"
CWD="$(cd "$CWD" 2>/dev/null && pwd || echo "$CWD")"
CONFIG="$HOME/.claude/saves/config.json"

# 1. Walk up from CWD looking for .claude-save-config.json
DIR="$CWD"
while [ "$DIR" != "/" ] && [ "$DIR" != "." ]; do
  if [ -f "$DIR/.claude-save-config.json" ]; then
    SLUG=$(python3 -c "
import json, sys
try:
    with open('$DIR/.claude-save-config.json') as f:
        print(json.load(f)['project']['slug'])
except (KeyError, json.JSONDecodeError):
    sys.exit(1)
" 2>/dev/null)
    if [ -n "$SLUG" ]; then
      echo "$SLUG"
      exit 0
    fi
  fi
  DIR=$(dirname "$DIR")
done

# 2. Check config.json project mappings
if [ -f "$CONFIG" ]; then
  SLUG=$(python3 -c "
import json, sys
cwd = '$CWD'
try:
    with open('$CONFIG') as f:
        projects = json.load(f).get('projects', {})
    for slug, patterns in projects.items():
        if isinstance(patterns, str):
            patterns = [patterns]
        for p in patterns:
            # Expand ~ in patterns
            import os
            p = os.path.expanduser(p)
            if cwd.startswith(p) or cwd == p:
                print(slug)
                sys.exit(0)
except (json.JSONDecodeError, KeyError):
    pass
sys.exit(1)
" 2>/dev/null)
  if [ -n "$SLUG" ]; then
    echo "$SLUG"
    exit 0
  fi
fi

# 3. Use git repo name
if git -C "$CWD" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  REPO=$(basename "$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null)")
  if [ -n "$REPO" ]; then
    # Convert to kebab-case
    echo "$REPO" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]/-/g' | sed 's/--*/-/g' | sed 's/^-//;s/-$//'
    exit 0
  fi
fi

# 4. Fallback: directory name
basename "$CWD" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]/-/g' | sed 's/--*/-/g' | sed 's/^-//;s/-$//'
