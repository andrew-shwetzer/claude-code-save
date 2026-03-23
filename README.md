# /save — Session Checkpoint for Claude Code

Save your Claude Code session progress like a video game checkpoint. Never lose context on what you built, decided, or learned.

## What it does

1. **Detects** which project you're working on from file paths and context
2. **Logs** files modified, tasks completed, key decisions to a daily progress file
3. **Captures lessons** (technical pitfalls, strategic decisions) to per-project memory
4. **Writes a session summary** for continuity across sessions

## Files

| File | Type | Description |
|------|------|-------------|
| `save.md` | Claude Code command | The `/save` slash command prompt |
| `save-progress.sh` | SessionEnd hook | Auto-logs modified files on session exit |

## Installation

### The command

Copy `save.md` to your Claude Code commands directory:

```bash
cp save.md ~/.claude/commands/save.md
```

Then use `/save` in any Claude Code session.

### The hook (optional)

The hook runs automatically when a session ends, logging which files were modified. It's a safety net: even if you forget to `/save`, you get a record.

```bash
cp save-progress.sh ~/.claude/hooks/save-progress.sh
chmod +x ~/.claude/hooks/save-progress.sh
```

Add to `~/.claude/settings.json`:

```json
{
  "hooks": {
    "SessionEnd": [
      {
        "type": "command",
        "command": "~/.claude/hooks/save-progress.sh"
      }
    ]
  }
}
```

### Configure scan directories

Edit the `SCAN_DIRS` variable in `save-progress.sh` to match where your projects live:

```bash
SCAN_DIRS="$HOME/Desktop $HOME/Documents $HOME/projects"
```

## Output

Progress entries are saved to:
```
~/Desktop/Claude Completed Tasks/YYYY-MM-DD/progress-summary.md
```

Each entry includes:
- Timestamp and project name
- Files created/modified with descriptions
- Tasks completed
- Key decisions made
- Current status and blockers

## Customization ideas

- **Project slug mapping:** Edit the slug table in `save.md` to match your projects
- **Lessons directory:** Change where per-project lessons are stored
- **Git auto-sync:** Add a git commit/push block at the end of the hook
- **Dashboard integration:** Pipe session entries to JSON for a local status dashboard
- **XP tracking:** Gamify your sessions by awarding points per save

## Requirements

- Claude Code CLI
- Python 3 (for the hook's file grouping logic)
- macOS or Linux

## License

MIT
